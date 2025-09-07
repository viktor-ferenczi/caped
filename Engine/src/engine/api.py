""" CAP Engine Python API Wrapper

Cellular Automata Program model: https://caped.ferenczi.eu

(C) 2025 - Viktor Ferenczi - All rights reserved.

"""
from concurrent.futures import ThreadPoolExecutor, Future
from dataclasses import dataclass, field
from enum import Enum
from hashlib import sha256
from math import log2, ceil
from typing import Tuple, List, Union, Iterable, Optional, Dict, Set, Any

import cap_engine
import numpy as np

# These serve only as defaults
MAX_ITERATIONS = 1000000
MAX_STEPS = 4096
MAX_REPETITIONS = 4096
MAX_DEPTH = 15
ALLOW_RECORDING = False

# Printout options
PRINT_MARKER_COLORS = True
MATCH_SPACING = '   ' if PRINT_MARKER_COLORS else '  '

# Types

Grid = np.ndarray
Conditions = np.ndarray
Matches = np.ndarray
Shape = Tuple[int, int]
Orientation = int
Color = int
Marker = int
MarkerShape = int
NodeMap = Dict[int, 'Node']
JsonData = Dict[str, any]

# Constants

COLOR_EMPTY = 0xe
COLOR_NONE = 0xf

MARKER_DELETE = 0xfd
MARKER_MISSING = 0xfe
MARKER_NONE = 0xff

ARRAY_PADDING = 0xfb0b

COLORS = r"0123456789abcde•"  # 0..0xf
MARKER_SHAPES = r"0123456789←→↑↓↖↗↙↘-|+/\XO"  # 0..24
MARKER_SPECIALS = r"ABCDM•"  # 250..255

assert len(COLORS) == 16
assert len(MARKER_SHAPES) == 25
assert len(MARKER_SPECIALS) == 6

LARGEST_GRID_MEMORY_USAGE = 2 + 2048  # bytes

# Program object hashes are 256-bits and consider only the fields affecting CA logic. Disabled nodes are not hashed.
# It should only be used to identify programs of the same functionality.
HASH_PRIME = 104729  # 10000th prime
HASH_MASK = (1 << 256) - 1

CAPED_JSON_HEADER = dict(
    application="CAPED",
    format_version="caped-0.1",
)


def is_valid_color(color: Color) -> bool:
    return 0 <= color < 10 or color in (COLOR_EMPTY, COLOR_NONE)


def is_valid_marker(marker: Marker) -> bool:
    return 0 <= marker < 250 or marker in (MARKER_DELETE, MARKER_MISSING, MARKER_NONE)


def is_valid_marker_shape(marker_shape: MarkerShape) -> bool:
    return 0 <= marker_shape < 25


def is_valid_grid(grid: Grid) -> bool:
    return (
            isinstance(grid, Grid) and
            grid.dtype == np.uint8 and
            len(grid.shape) == 3 and
            1 <= grid.shape[0] <= 32 and
            1 <= grid.shape[1] <= 32 and
            grid.shape[2] == 2
    )


def add_marker_layer(grid: Grid) -> Grid:
    h, w = grid.shape
    grid = grid.reshape((h, w, 1))
    return np.concatenate([grid, np.full_like(grid, MARKER_NONE)], axis=2)


def prepare_for_array(grid: Grid) -> Grid:
    if len(grid.shape) == 2:
        grid = add_marker_layer(grid)
    h, w, _ = grid.shape
    return grid.view(np.uint16).reshape((h, w))


# CAPED stores the grids as hex dumps of RGBA images for game engine reasons

def grid_from_caped_hex_format(d) -> np.ndarray:
    s = d["size"]
    h = s["y"]
    w = s["x"]
    return np.frombuffer(bytes.fromhex(d["cells"]), dtype=np.uint8).reshape((h, w, 4))[:, :, :2]


def grid_to_caped_hex_format(grid: np.ndarray) -> JsonData:
    h, w, c = grid.shape
    assert c == 2
    # CAPED stores the grids as hex dumps of RGBA images for game engine reasons
    image = np.concatenate([grid, np.zeros_like(grid)], axis=2)
    return dict(
        cells=image.tobytes().hex(),
        size=dict(x=w, y=h),
    )


def center_in_array(a: np.ndarray, grid: np.ndarray):
    ah, aw = a.shape
    gh, gw = grid.shape
    oy, ox = (ah - gh) // 2, (aw - gw) // 2
    a[oy:oy + gh, ox:ox + gw] = grid


class ComplexityCalculation:
    rule_base_complexity = 4.0 + log2(48)  # 9.584962500721156

    def __init__(self):
        self.cell_complexity: float = 0.0
        self.permutation_complexity: float = 0.0
        self.used_colors: Set[int] = set()
        self.used_markers: Set[int] = set()

    def count_colors_and_markers(self, root: 'Group') -> None:
        root.count_colors_and_markers(self)

        if 0xfd in self.used_markers and 0xfe in self.used_markers:
            self.used_markers.remove(0xfd)

        different_colors_count = max(1, len(self.used_colors))
        different_markers_count = max(1, len(self.used_markers))

        color_complexity = log2(different_colors_count) if different_colors_count > 1 else 0.0
        marker_complexity = log2(different_markers_count) if different_markers_count > 1 else 0.0

        self.cell_complexity = color_complexity + marker_complexity
        self.permutation_complexity = self.cell_complexity + 3.0


@dataclass(slots=True)
class Cell:
    color: Color = COLOR_NONE
    marker: Marker = MARKER_NONE

    def __init__(self, color: Union[int, np.uint8], marker: Union[int, np.uint8]):
        assert is_valid_color(color)
        assert is_valid_marker(marker)
        self.color = int(color)
        self.marker = int(marker)

    def clone(self) -> 'Cell':
        return self.__class__(
            color=self.color,
            marker=self.marker,
        )

    def __str__(self) -> str:
        return f'{COLORS[self.color]}{format_marker(self.marker)}'

    def __hash__(self) -> int:
        return self.color + HASH_PRIME * self.marker

    def format_as_rule_output(self) -> str:
        return f'{COLORS[self.color]}{format_marker(self.marker, True)}'

    def has_no_effect_as_rule_output(self) -> bool:
        return self.color == COLOR_NONE and self.marker == MARKER_NONE

    @classmethod
    def empty_grid_cell(cls):
        return Cell(COLOR_EMPTY, MARKER_NONE)

    @classmethod
    def unconstrained_rule_cell(cls):
        return Cell(COLOR_NONE, MARKER_NONE)

    @classmethod
    def from_uint16(cls, value: Union[int, np.uint16]) -> 'Cell':
        return cls(value & 0xff, value >> 8)

    def as_uint16(self) -> int:
        assert is_valid_color(self.color)
        assert is_valid_marker(self.marker)
        return self.color | (self.marker << 8)


class Flag(Enum):
    Invert = 1 << 0
    Wrap = 1 << 1
    Single = 1 << 2
    Pad = 1 << 3
    Crop = 1 << 4
    Repeat = 1 << 5
    RuleType = 1 << 6
    GroupType = 1 << 7
    RecordMatch = 1 << 8
    RecordChange = 1 << 9


FLAGS = {
    (1 << 0): 'Invert',
    (1 << 1): 'Wrap',
    (1 << 2): 'Single',
    (1 << 3): 'Pad',
    (1 << 4): 'Crop',
    (1 << 5): 'Repeat',
    (1 << 6): 'RuleType',
    (1 << 7): 'GroupType',
    (1 << 8): 'RecordMatch',
    (1 << 9): 'RecordChange',
}

HASHABLE_LOGIC_FLAGS_MASK = 0x003f


@dataclass(slots=True)
class Node:
    node_index: int = -1
    title: str = ''  # Purely informative, the engine does not process this
    enabled: bool = True  # We send only enabled nodes to the engine
    repeat: bool = False

    def __hash__(self) -> int:
        raise NotImplementedError()

    def get_flags(self) -> int:
        raise NotImplementedError()

    def to_json(self) -> JsonData:
        return dict(
            enabled=self.enabled,
            title=self.title,
        )

    def clone(self) -> 'Node':
        raise NotImplementedError()

    @classmethod
    def from_json(cls, d: JsonData) -> 'Node':
        type_ = d["type"]
        if type_ == 'Rule':
            return Rule.from_json(d)
        if type_ == 'Group':
            return Group.from_json(d)
        raise ValueError(f"Unknown object type: {type_}")

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        raise NotImplementedError()


@dataclass(slots=True)
class Rule(Node):
    invert: bool = False
    wrap: bool = False
    single: bool = False
    pad: bool = False
    crop: bool = False

    record_match: bool = False
    record_change: bool = False

    output: Cell = field(default_factory=Cell.unconstrained_rule_cell)
    neighborhood: Grid = None

    # This is returned by the engine as part of recordings for debugging/verification purposes only.
    # The conditions are important, because they are the actual cell matches performed.
    # The engine permutes only the conditions, not the whole neighborhood, which is much faster with sparse ones.
    conditions: Conditions = None

    def __eq__(self, other: 'Rule') -> bool:
        return (isinstance(other, self.__class__) and
                self.output == other.output and
                self.neighborhood.shape == other.neighborhood.shape and
                np.all(self.neighborhood == other.neighborhood))

    def __hash__(self) -> int:
        h = self.get_flags() & HASHABLE_LOGIC_FLAGS_MASK
        h = (h * HASH_PRIME + hash(self.output)) & HASH_MASK
        h = (h * HASH_PRIME + int(sha256(self.neighborhood.tobytes()).hexdigest(), 16)) & HASH_MASK
        return h

    def get_flags(self) -> int:
        flags = Flag.RuleType.value
        if self.invert: flags |= Flag.Invert.value
        if self.wrap: flags |= Flag.Wrap.value
        if self.single: flags |= Flag.Single.value
        if self.pad: flags |= Flag.Pad.value
        if self.crop: flags |= Flag.Crop.value
        if self.repeat: flags |= Flag.Repeat.value
        if self.record_match: flags |= Flag.RecordMatch.value
        if self.record_change: flags |= Flag.RecordChange.value
        return flags

    def clone(self) -> 'Rule':
        return self.__class__(
            node_index=self.node_index,
            title=self.title,
            enabled=self.enabled,
            repeat=self.repeat,
            invert=self.invert,
            wrap=self.wrap,
            single=self.single,
            pad=self.pad,
            crop=self.crop,
            record_match=self.record_match,
            record_change=self.record_change,
            output=self.output.clone(),
            neighborhood=self.neighborhood.copy(),
        )

    @classmethod
    def default(cls):
        neighborhood = np.full((3, 3, 2), COLOR_NONE, np.uint8)
        neighborhood[:, :, 1] = MARKER_NONE
        return cls(
            output=Cell.unconstrained_rule_cell(),
            neighborhood=neighborhood,
        )

    def to_json(self) -> JsonData:
        return dict(
            type="Rule",
            title=str(self.title),
            enabled=bool(self.enabled),
            output_color=self.output.color,
            output_marker=self.output.marker,
            neighborhood=grid_to_caped_hex_format(self.neighborhood),
            invert=bool(self.invert),
            wrap=bool(self.wrap),
            single=bool(self.single),
            resize=1 if self.pad else (2 if self.crop else 0),
            repeat=bool(self.repeat),
        )

    @classmethod
    def from_json(cls, d: JsonData) -> 'Rule':
        assert d["type"] == 'Rule'
        return Rule(
            invert=d["invert"],
            wrap=d["wrap"],
            single=d["single"],
            pad=d["resize"] == 1,
            crop=d["resize"] == 2,
            repeat=d["repeat"],
            output=Cell(int(d["output_color"]), int(d["output_marker"])),
            neighborhood=grid_from_caped_hex_format(d["neighborhood"]),
        )

    @classmethod
    def from_engine(cls, node_index: int, flags: int, output_color: int, output_marker: int, neighborhood: Grid, conditions: Conditions):
        return cls(
            node_index=node_index,
            invert=(flags & Flag.Invert.value) != 0,
            wrap=(flags & Flag.Wrap.value) != 0,
            single=(flags & Flag.Single.value) != 0,
            pad=(flags & Flag.Pad.value) != 0,
            crop=(flags & Flag.Crop.value) != 0,
            repeat=(flags & Flag.Repeat.value) != 0,
            output=Cell(output_color, output_marker),
            neighborhood=neighborhood,
            conditions=conditions,
        )

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        grid_offset = buffer.append_grid(self.neighborhood)
        assert 0 <= grid_offset < 0x100000000
        # This memory layout must match Rule::from_buffer in the Rust code
        flags = self.get_flags()
        return np.uint64(
            flags |
            (self.output.as_uint16() << 16) |
            (grid_offset << 32)
        )

    def __str__(self) -> str:
        size = self.neighborhood.shape[0]
        return f'''\
Flags: {self.format_flags()}
Output: {self.output.format_as_rule_output()}
Neighborhood of {size}x{size}:
{format_grid(self.neighborhood)}'''

    def format_flags(self) -> str:
        flags = self.get_flags()
        return ', '.join(
            name
            for value, name in FLAGS.items()
            if (flags & value) != 0
        )

    def is_effective(self) -> bool:
        if self.pad or self.crop:
            return True
        if self.invert and np.all(self.neighborhood[:, :] == [COLOR_NONE, MARKER_NONE]):
            return False
        return self.output.color != COLOR_NONE or self.output.marker != MARKER_NONE


@dataclass(slots=True)
class Permutation:
    a: Cell
    b: Cell
    orientation: Orientation

    def __hash__(self) -> int:
        return ((hash(self.a) * HASH_PRIME + hash(self.b)) * HASH_PRIME + self.orientation) & HASH_MASK

    def clone(self) -> 'Permutation':
        return self.__class__(
            a=self.a.clone(),
            b=self.b.clone(),
            orientation=self.orientation,
        )

    def is_identity(self) -> bool:
        return (
                (self.a.color == COLOR_NONE or self.b.color == COLOR_NONE or self.a.color == self.b.color) and
                (self.a.marker == MARKER_NONE or self.b.marker == MARKER_NONE or self.a.marker == self.b.marker) and
                not self.orientation
        )

    def to_json(self) -> JsonData:
        return dict(
            color1=self.a.color,
            color2=self.b.color,
            marker1=self.a.marker,
            marker2=self.b.marker,
            orientation=self.orientation,
        )

    @classmethod
    def from_json(cls, d: JsonData) -> 'Permutation':
        return Permutation(
            Cell(int(d["color1"]), int(d["marker1"])),
            Cell(int(d["color2"]), int(d["marker2"])),
            int(d["orientation"]) & 7,
        )

    @classmethod
    def from_engine(cls, color1: int, marker1: int, color2: int, marker2: int, orientation: int):
        return cls(
            a=Cell(color1, marker1),
            b=Cell(color2, marker2),
            orientation=orientation,
        )

    def to_engine(self) -> np.uint64:
        f = self.a
        t = self.b
        # This memory layout must match Permutation::from_buffer in the Rust code
        return np.uint64(
            f.color |
            (f.marker << 8) |
            (t.color << 16) |
            (t.marker << 24) |
            (self.orientation << 32)
        )

    def __str__(self) -> str:
        return f'{COLORS[self.a.color]}→{COLORS[self.b.color]} {format_marker_shape(self.a.marker)}→{format_marker_shape(self.b.marker)} R{self.orientation}'


@dataclass(slots=True)
class Group(Node):
    children: List[Node] = field(default_factory=list)
    permutations: List[Permutation] = field(default_factory=list)

    def clone(self) -> 'Group':
        return self.__class__(
            node_index=self.node_index,
            title=self.title,
            enabled=self.enabled,
            repeat=self.repeat,
            children=[child.clone() for child in self.children],
            permutations=[permutation.clone() for permutation in self.permutations],
        )

    def __hash__(self) -> int:
        h = self.get_flags() & HASHABLE_LOGIC_FLAGS_MASK
        for child in self.children:
            if child.enabled:
                h = (h * HASH_PRIME + hash(child)) & HASH_MASK
        for permutation in self.permutations:
            h = (h * HASH_PRIME + hash(permutation)) & HASH_MASK
        return h

    def get_flags(self) -> int:
        flags = Flag.GroupType.value
        if self.repeat: flags |= Flag.Repeat.value
        return flags

    def get_enabled_child_count(self) -> int:
        return sum(1 for child in self.children if child.enabled)

    def iter_enabled_children(self) -> Iterable[Node]:
        for child in self.children:
            if child.enabled:
                yield child

    def to_json(self) -> JsonData:
        return dict(
            type="Group",
            children=[child.to_json() for child in self.children],
            permutations=[permutation.to_json() for permutation in self.permutations],
            enabled=bool(self.enabled),
            title=str(self.title),
            repeat=bool(self.repeat),
        )

    @classmethod
    def from_json(cls, d: JsonData) -> 'Group':
        assert d["type"] == 'Group'
        group = Group(
            title=d["title"],
            enabled=d["enabled"],
            repeat=d["repeat"],
            children=[node for node in (Node.from_json(c) for c in d["children"]) if node is not None],
            permutations=[Permutation.from_json(p) for p in d["permutations"]],
        )
        return group

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        assert len(self.children) < 256, "The memory layout supports up to 255 children per group"
        assert len(self.permutations) < 256, "The memory layout supports up to 255 permutations per group"

        children = list(self.iter_enabled_children())
        if children:
            children_index = buffer.child_index
            buffer.append_child_indices(c.node_index for c in children)
        else:
            # This is an ad-hoc value to see this in the crash report if it would ever be used
            children_index = 64201

        permutations = self.permutations
        if permutations:
            permutations_index = buffer.permutation_index
            buffer.append_permutations(p.to_engine() for p in permutations)
        else:
            # This is an ad-hoc value to see this in the crash report if it would ever be used
            permutations_index = 64202

        # This memory layout must match Group::from_buffer in the Rust code
        flags = self.get_flags()
        return np.uint64(
            flags |
            (permutations_index << 16) |
            (children_index << 32) |
            (len(permutations) << 48) |
            (len(children) << 56)
        )

    def set_record_flags_recursively(self, record_match: Optional[bool] = None, record_change: Optional[bool] = None):
        for node in self.children:
            if isinstance(node, Group):
                node.set_record_flags_recursively(record_match, record_change)
            else:
                if record_match is not None:
                    node.record_match = bool(record_match)
                if record_change is not None:
                    node.record_change = bool(record_change)

    def iter_nodes(self) -> Iterable[Node]:
        stack: List[Node] = [self]
        while stack:
            node = stack.pop()
            yield node
            if isinstance(node, Group):
                stack.extend(node.children[::-1])

    def iter_enabled_nodes(self) -> Iterable[Node]:
        stack: List[Node] = [self]
        while stack:
            node = stack.pop()
            # Do NOT send disabled nodes to the engine, because the flags don't encode this
            if not node.enabled:
                continue
            yield node
            if isinstance(node, Group):
                stack.extend(node.children[::-1])

    def iter_enabled_non_empty_groups(self) -> Iterable['Group']:
        for node in self.iter_enabled_nodes():
            if isinstance(node, Group):
                # Do NOT send groups with no children to the engine, they are pointless
                if node.children:
                    yield node

    def iter_enabled_rules(self) -> Iterable[Rule]:
        for node in self.iter_enabled_nodes():
            assert isinstance(node, Node)
            if isinstance(node, Rule):
                assert isinstance(node, Rule)
                yield node

    def count_colors_and_markers(self, cc: ComplexityCalculation):
        for node in self.iter_enabled_nodes():
            if isinstance(node, Group):
                for p in node.permutations:
                    # NOTE: color2 and marker 2 are intentionally not counted
                    cc.used_colors.add(p.a.color)
                    cc.used_markers.add(p.a.marker)
            elif isinstance(node, Rule):
                if node.output.color != COLOR_NONE:
                    cc.used_colors.add(node.output.color)
                if node.output.marker != MARKER_NONE:
                    if node.output.marker == MARKER_DELETE:
                        cc.used_markers.add(MARKER_MISSING)
                    else:
                        cc.used_markers.add(node.output.marker)
                nb: np.ndarray = node.neighborhood
                # noinspection PyTypeChecker
                cc.used_colors.update(map(int, np.unique(nb[:, :, 0])))
                # noinspection PyTypeChecker
                cc.used_markers.update(map(int, np.unique(nb[:, :, 1])))


@dataclass
class Program:
    root: Group
    solved: bool
    complexity: int

    def __init__(self, root: Group = None, solved: bool = False, complexity: int = 0):
        super().__init__()
        self.root = Group() if root is None else root
        self.solved = solved
        self.complexity = complexity

    def __hash__(self) -> int:
        return hash(self.root)

    def clone(self) -> 'Program':
        return self.__class__(
            root=self.root.clone(),
            solved=self.solved,
            complexity=self.complexity,
        )

    def to_json(self) -> JsonData:
        return dict(
            type="Program",
            root=self.root.to_json(),
            solved=self.solved,
            complexity=self.complexity,
            **CAPED_JSON_HEADER
        )

    @classmethod
    def from_json(cls, d: JsonData) -> 'Program':
        assert d.get("application") == "CAPED", "Wrong application"
        assert d.get("format_version") == "caped-0.1", "Wrong format version"
        assert d.get("type") == "Program", "Wrong type"
        p = Program()
        p.root = Group.from_json(d["root"])
        p.solved = d["solved"]
        p.complexity = d["complexity"]
        return p

    @classmethod
    def from_group(cls, group: Group) -> 'Program':
        assert isinstance(group, Group)
        p = Program()
        p.root = group
        p.solved = False
        return p

    @classmethod
    def from_rule(cls, rule: Group) -> 'Program':
        assert isinstance(rule, Rule)
        p = Program()
        p.root = Group()
        p.root.children.append(rule)
        p.solved = False
        return p

    def calculate_complexity(self):
        cc = ComplexityCalculation()
        cc.count_colors_and_markers(self.root)

        complexity = 0.0
        for node in self.root.iter_enabled_nodes():

            if isinstance(node, Group):
                if node.repeat:
                    complexity += 1
                if node.permutations:
                    complexity += len(node.permutations) * cc.permutation_complexity

            elif isinstance(node, Rule):
                # Flags
                complexity += cc.rule_base_complexity
                # Output cell
                complexity += cc.cell_complexity
                # Neighborhood
                h, w, _ = node.neighborhood.shape
                complexity += h * w * cc.cell_complexity

        self.complexity = int(ceil(complexity))


class Result(Enum):
    Running = "Running"
    Halted = "Halted"
    MaxDepthExceeded = "MaxDepthExceeded"
    MaxStepsReached = "MaxStepsReached"
    MaxIterationsReached = "MaxIterationsReached"
    MaxRepetitionsReached = "MaxRepetitionsReached"


@dataclass(slots=True)
class Record:
    iteration_index: int
    match_index: int
    change_index: int
    rule_index: int
    original_rule: Rule
    permuted_rule: Rule
    permutations_applied: List[Permutation]
    input: Grid
    output: Grid
    matches: Matches
    matched: bool
    changed: bool
    resized: bool

    @property
    def padded(self) -> bool:
        return self.resized and self.permuted_rule.pad

    @property
    def cropped(self) -> bool:
        return self.resized and self.permuted_rule.crop

    @classmethod
    def from_engine(cls, node_map: NodeMap, input: Grid, output: Grid, matches: Matches, permuted_rule: JsonData, permutations_applied: List[Dict[str, any]], rule_index: int, iteration_index: int, match_index: int, change_index: int, matched: bool, changed: bool, resized: bool):
        rule = node_map[rule_index]
        assert isinstance(rule, Rule)
        return cls(
            iteration_index=iteration_index,
            match_index=match_index,
            change_index=change_index,
            rule_index=rule_index,
            original_rule=rule,
            permuted_rule=Rule.from_engine(**permuted_rule),
            permutations_applied=[Permutation.from_engine(**p) for p in permutations_applied],
            input=input,
            output=output,
            matches=matches,
            matched=matched,
            changed=changed,
            resized=resized,
        )

    def __str__(self) -> str:
        ih, iw = self.input.shape[:2]
        oh, ow = self.output.shape[:2]
        formatted_permutations = '\n'.join(str(p) for p in self.permutations_applied) if self.permutations_applied else '-'
        return f'''\
Iteration: {self.iteration_index}
Change: {self.change_index}
Match: {self.match_index}

Matched: {self.matched}
Changed: {self.changed}
Resized: {self.resized}

Original rule:
{self.original_rule}

Permutations applied:
{formatted_permutations}

Permuted rule:
{self.permuted_rule}

Input grid of {ih}x{iw}:
{format_grid(self.input)}

Matches on the input grid:
{format_matches(self.matches, self.input.shape)}

Padded: {self.padded}
Cropped: {self.cropped}

Output grid of {oh}x{ow}:
{format_grid(self.output)}'''


def format_marker(marker: int, show_color: bool = PRINT_MARKER_COLORS) -> str:
    if not show_color:
        return format_marker_shape(marker)

    if 0 <= marker < 250:
        color = marker // 25
        shape = marker % 25
        return f'{COLORS[color]}{MARKER_SHAPES[shape]}'

    if 250 <= marker < 256:
        return f'-{MARKER_SPECIALS[marker - 250]}'

    return f'-•'


def format_marker_shape(shape: int) -> str:
    return MARKER_SHAPES[shape] if 0 <= shape < 25 else '•'


def format_grid(grid: np.ndarray) -> str:
    return '\n'.join(
        ' '.join(str(Cell(c, m)) for c, m in row)
        for row in grid
    )


def format_matches(matches: Optional[np.ndarray], input_shape: Tuple[int, ...]) -> str:
    if matches is None:
        return '-'
    assert matches.shape == (32,)
    assert matches.dtype == np.uint32
    h, w = input_shape[:2]
    bits = 1 << np.arange(w)
    text = []
    for row in matches[:h]:
        text.append(MATCH_SPACING.join('•M'[bool(v)] for v in bits & row))
    return '\n'.join(text)


@dataclass
class Response:
    metadata: Any
    result: Result
    output: Optional[Grid]
    recording: Optional[List[Record]]
    iteration_count: int
    match_count: int
    change_count: int
    duration: float

    @classmethod
    def from_engine(cls, node_map: NodeMap, result: str, output: Grid, recording: List[Dict[str, any]], iteration_count: int, match_count: int, change_count: int, duration: float, metadata: Any):
        output = Response(
            metadata=metadata,
            result=Result(result),
            output=output,
            recording=[Record.from_engine(node_map, **s) for s in recording] if recording is not None else None,
            iteration_count=iteration_count,
            match_count=match_count,
            change_count=change_count,
            duration=duration,
        )
        return output


@dataclass
class Options:
    # Maximum number of rule evaluations, including the ones not matching, nor changing anything
    max_iterations: int = MAX_ITERATIONS

    # These are the iterations which modify the grid and can be recorded as steps
    max_steps: int = MAX_STEPS

    # Maximum for individual node and group repetition counts
    max_repetitions: int = MAX_REPETITIONS

    # Maximum nesting level of groups, counted from the root node
    max_depth: int = MAX_DEPTH

    # Maximum size of the grid, it only limits padding
    max_grid_size: Tuple[int, int] = (32, 32)

    # Enables recording information on rule matches and changes if the corresponding flags are also set on the rule
    allow_recording: bool = ALLOW_RECORDING

    @classmethod
    def validate(cls, options: Optional['Options']) -> 'Options':
        if options is None:
            options = Options()

        assert int(options.max_steps)
        assert int(options.max_repetitions)
        assert int(options.max_depth)

        return options


class Buffer:

    def __init__(self, program: Program, max_batch_size: int = 8):
        assert 1 <= max_batch_size <= 65536
        self.max_batch_size = max_batch_size

        # Calculate the memory needed
        node_count = 0
        child_count = 0
        permutation_count = 0
        total_grid_size = 0

        # Allocate node indices (skip disabled ones) and calculate the buffer sizes needed
        self.node_map: NodeMap = {}
        for node_index, node in enumerate(program.root.iter_enabled_nodes()):
            self.node_map[node_index] = node
            node.node_index = node_index
            node_count += 1
            if isinstance(node, Group):
                child_count += node.get_enabled_child_count()
                permutation_count += len(node.permutations)
            elif isinstance(node, Rule):
                total_grid_size += 2 + node.neighborhood.size
            else:
                raise ValueError(f"Unknown node type: {type(node)}")

        # Allocate maximum space for the input grid, because it may change with each re-run of the same program loaded once
        self.first_input_grid_offset = total_grid_size
        total_grid_size += LARGEST_GRID_MEMORY_USAGE * max_batch_size

        # Allocate buffers which will be read by the Rust code
        self.nodes: np.ndarray = np.zeros(node_count, np.uint64)
        self.permutations: np.ndarray = np.zeros(permutation_count, np.uint64)
        self.children: np.ndarray = np.zeros(child_count, np.uint16)
        self.grids: np.ndarray = np.zeros(total_grid_size, np.uint8)

        # Running indices for the serialization
        self.child_index = 0
        self.permutation_index = 0
        self.grid_offset = 0

    def append_child_indices(self, iter_node_indices: Iterable[int]):
        for child_node_index in iter_node_indices:
            assert 0 <= child_node_index < 65536, f'Invalid child node index: {child_node_index}'
            self.children[self.child_index] = child_node_index
            self.child_index += 1

    def append_permutations(self, iter_serialized_permutations: Iterable[np.uint64]):
        permutations = np.array(list(iter_serialized_permutations), np.uint64)
        self.permutations[self.permutation_index:self.permutation_index + permutations.size] = permutations
        self.permutation_index += permutations.size

    def append_grid(self, grid: np.ndarray) -> int:
        # This memory layout must match Grid::from_buffer in the Rust code
        grid_offset = self.grid_offset
        self.grid_offset = self.store_grid(grid_offset, grid)
        return grid_offset

    def store_grid(self, offset: int, grid: np.ndarray) -> int:
        assert is_valid_grid(grid)
        h, w, _ = grid.shape
        self.grids[offset] = w
        self.grids[offset + 1] = h
        self.grids[offset + 2:offset + 2 + grid.size] = grid.ravel('C')
        return offset + 2 + grid.size

    def save_binary_data(self, base_path: str, input: Optional[np.ndarray] = None, output: Optional[np.ndarray] = None):
        for a, suffix in [(self.nodes, 'nodes'), (self.children, 'children'), (self.permutations, 'permutations'), (self.grids, 'grids'), (input, 'input'), (output, 'output')]:
            if a is None:
                continue
            with open(f'{base_path}.{suffix}.bin', 'wb') as f:
                if suffix in ('input', 'output'):
                    no_markers = np.full_like(a, MARKER_NONE)
                    a = np.moveaxis(np.array([a, no_markers]), 0, 2)
                    h, w, _ = a.shape
                    data = np.concatenate([np.array([w, h], np.uint8), a.ravel('C')]).tobytes()
                else:
                    data = a.tobytes()
                f.write(data)


class Engine:

    def __init__(self, program: Program, max_batch_size: int = 1):
        assert isinstance(program, Program)
        self.program = program
        self.buffer = buffer = Buffer(program, max_batch_size)
        nodes = buffer.nodes
        for node_index, node in enumerate(self.program.root.iter_enabled_nodes()):
            nodes[node_index] = node.to_engine(buffer)

    def run(self, input: Grid, metadata: Any = None, options: Optional[Options] = None) -> Response:
        options = Options.validate(options)
        return self.__run_once(self.buffer, 0, input, options, metadata)

    def batch(self, executor: ThreadPoolExecutor, inputs: List[Grid], metadata: List[object] = None, options: Optional[Options] = None) -> Iterable[Future]:
        assert metadata is None or len(metadata) == len(inputs)
        options = Options.validate(options)
        if len(inputs) > self.buffer.max_batch_size:
            raise ValueError(f'Increase the max_batch_size passed to the {Engine.__name__} constructor to the maximum number of inputs ({len(inputs)}) you plan to submit as a batch. This is required to allocate the input grid buffers. The program will still be loaded only once, then evaluated in parallel for all input grids submitted.')
        for thread_index, input in enumerate(inputs):
            yield executor.submit(self.__run_once, self.buffer, thread_index, input, options, None if metadata is None else metadata[thread_index])

    def __run_once(self, buffer: Buffer, thread_index: int, input: Grid, options: Options, metadata: Any) -> Response:
        if len(input.shape) == 2:
            input = add_marker_layer(input)

        assert len(input.shape) == 3
        assert input.shape[2] == 2

        input_grid_offset = buffer.first_input_grid_offset + thread_index * LARGEST_GRID_MEMORY_USAGE
        buffer.store_grid(input_grid_offset, input)

        max_grid_height, max_grid_width = options.max_grid_size

        response_dict = cap_engine.run_cap(
            metadata,
            buffer.nodes,
            buffer.permutations,
            buffer.children,
            buffer.grids,
            input_grid_offset,
            int(options.max_iterations),
            int(options.max_steps),
            int(options.max_repetitions),
            int(options.max_depth),
            int(max_grid_width),
            int(max_grid_height),
            bool(options.allow_recording)
        )

        return Response.from_engine(self.buffer.node_map, **response_dict)


if 0:
    # Type only
    from src.model.data import Sample


@dataclass
class BatchOptions:
    batch_size: int = 1024
    max_grid_size: int = 32
    max_nb_size: int = 31


class Batch:

    def __init__(self, samples: List['Sample'], options: BatchOptions):
        super().__init__()
        self.samples = samples
        self.options = options
        self.batch_size = bs = options.batch_size
        self.max_grid_size = gs = options.max_grid_size
        self.max_nb_size = ns = options.max_nb_size

        sc = len(samples)

        self.grids = np.full((bs, sc, gs, gs), ARRAY_PADDING, np.uint16)
        self.expected = np.full((sc, gs, gs), ARRAY_PADDING, np.uint16)
        self.rules = np.zeros(bs, np.uint32)
        self.nbs = np.full((bs, ns, ns), ARRAY_PADDING, np.uint16)
        self.matches = np.zeros((bs, sc, 32), np.uint32)
        self.costs = np.zeros((bs, sc, 4), np.float32)

    def run(self, options: Optional[Options] = None):
        if options is None:
            options = Options()

        cap_engine.run_batch(
            self.grids,
            self.expected,
            self.rules,
            self.nbs,
            self.matches,
            self.costs,
            options.max_iterations,
            options.max_steps,
            options.max_repetitions,
        )
