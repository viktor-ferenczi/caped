# This is a single Python file API wrapper for the CAP Engine.
# It is designed to have minimal dependencies and a drop-in solution.
# That's why it has not been split up nicely into multiple source files.

from dataclasses import dataclass
from enum import Enum
from typing import Tuple, List, Union, Iterable, Optional, Dict

import cap_engine
import numpy as np

# These serve only as defaults
MAX_STEPS = 1024
MAX_REPETITIONS = 1024
MAX_DEPTH = 15
MAX_ITERATIONS = 1000000000
ALLOW_RECORDING = False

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

# Constants

COLOR_EMPTY = 0xe
COLOR_NONE = 0xf

MARKER_DELETE = 0xfd
MARKER_MISSING = 0xfe
MARKER_NONE = 0xff

COLORS = r"0123456789abcde•"  # 0..0xf
MARKER_SHAPES = r"0123456789←→↑↓↖↗↙↘-|+/\XO"  # 0..24
MARKER_SPECIALS = r"ABCDM•"  # 250..255

assert len(COLORS) == 16
assert len(MARKER_SHAPES) == 25
assert len(MARKER_SPECIALS) == 6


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


@dataclass
class Cell:
    color: Color = COLOR_NONE
    marker: Marker = MARKER_NONE

    def __init__(self, color: Union[int, np.uint8], marker: Union[int, np.uint8]):
        assert is_valid_color(color)
        assert is_valid_marker(marker)
        self.color = int(color)
        self.marker = int(marker)

    def __str__(self) -> str:
        return f"[{self.color:x} {MARKER_SHAPES[self.marker % 25] if self.marker < 250 else MARKER_SPECIALS[self.marker - 250]}]"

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


@dataclass
class Node:
    node_index: int = -1
    flags: int = 0  # Binary OR combination of values from the Flag enum

    @classmethod
    def from_json(cls, d: Dict[str, any], options: 'ProgramLoadOptions') -> Optional['Node']:
        type_ = d["type"]
        if type_ == 'Rule':
            return Rule.from_json(d, options)
        if type_ == 'Group':
            return Group.from_json(d, options)
        raise ValueError(f"Unknown object type: {type_}")

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        raise NotImplementedError()

    def has_flag(self, flag: Flag) -> bool:
        return (self.flags & flag.value) != 0

    def set_flag(self, flag: Flag):
        self.flags |= flag.value

    def clear_flag(self, flag: Flag):
        self.flags &= ~flag.value


@dataclass
class Rule(Node):
    output: Cell = lambda: Cell.unconstrained_rule_cell()
    neighborhood: Grid = None
    conditions: Conditions = None

    @classmethod
    def default(cls):
        neighborhood = np.full((3, 3, 2), COLOR_NONE, np.uint8)
        neighborhood[:, :, 1] = MARKER_NONE
        return cls(
            output=Cell.unconstrained_rule_cell(),
            neighborhood=neighborhood,
        )

    @classmethod
    def from_json(cls, d: Dict[str, any], options: 'ProgramLoadOptions') -> Optional['Rule']:
        assert d["type"] == 'Rule'
        if not d["enabled"]:
            return None

        return Rule(
            flags=(
                    Flag.RuleType.value |
                    (Flag.Invert.value if d["invert"] else 0) |
                    (Flag.Wrap.value if d["wrap"] else 0) |
                    (Flag.Single.value if d["single"] else 0) |
                    (Flag.Pad.value if d["resize"] == 1 else 0) |
                    (Flag.Crop.value if d["resize"] == 2 else 0) |
                    (Flag.Repeat.value if d["repeat"] else 0) |
                    (Flag.RecordMatch.value if options.record_match else 0) |
                    (Flag.RecordChange.value if options.record_change else 0)
            ),
            output=Cell(int(d["output_color"]), int(d["output_marker"])),
            neighborhood=grid_from_caped_hex_format(d["neighborhood"]),
        )

    @classmethod
    def from_engine(cls, node_index: int, flags: int, output_color: int, output_marker: int, neighborhood: Grid, conditions: Conditions):
        return cls(
            node_index=node_index,
            flags=flags,
            output=Cell(output_color, output_marker),
            neighborhood=neighborhood,
            conditions=conditions,
        )

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        assert (self.flags & Flag.RuleType.value)
        assert not (self.flags & Flag.GroupType.value)
        grid_index = buffer.append_grid(self.neighborhood)
        # This memory layout must match Rule::from_buffer in the Rust code
        return np.uint64(
            self.flags |
            (self.output.as_uint16() << 16) |
            (grid_index << 32)
        )


def grid_from_caped_hex_format(d) -> np.ndarray:
    s = d["size"]
    h = s["y"]
    w = s["x"]
    return np.frombuffer(bytes.fromhex(d["cells"]), dtype=np.uint8).reshape((h, w, 4))[:, :, :2]


@dataclass
class Permutation:
    a: Cell
    b: Cell
    orientation: Orientation

    def has_no_effect(self) -> bool:
        return (
                (self.a.color == COLOR_NONE or self.b.color == COLOR_NONE or self.a.color == self.b.color) and
                (self.a.marker == MARKER_NONE or self.b.marker == MARKER_NONE or self.a.marker == self.b.marker) and
                not self.orientation
        )

    @classmethod
    def from_json(cls, d) -> 'Permutation':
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


@dataclass
class Group(Node):
    children: List[Node] = lambda: []
    permutations: List[Permutation] = lambda: []

    @classmethod
    def from_json(cls, d, options: 'ProgramLoadOptions') -> Optional['Group']:
        assert d["type"] == 'Group'
        if not d["enabled"] or not d["children"]:
            return None

        group = Group(
            flags=Flag.GroupType.value | (Flag.Repeat.value if d["repeat"] else 0),
            children=[node for node in (Node.from_json(c, options) for c in d["children"]) if node is not None],
            permutations=[Permutation.from_json(p) for p in d["permutations"]],
        )

        # Do not burn the rule permutation logic with a single identity permutation.
        # Multiple ones can be used as a fixed repetition count loop, therefore they are allowed.
        if len(group.permutations) == 1 and group.permutations[0].has_no_effect():
            group.permutations.clear()

        return group

    def to_engine(self, buffer: 'Buffer') -> np.uint64:
        assert (self.flags & Flag.GroupType.value)
        assert not (self.flags & Flag.RuleType.value)
        assert len(self.children) < 256, "The memory layout supports up to 255 child per group"
        assert len(self.permutations) < 256, "The memory layout supports up to 255 permutations per group"

        if self.children:
            children_index = buffer.child_index
            buffer.append_child_indices(c.node_index for c in self.children)
        else:
            children_index = 65001

        if self.permutations:
            permutations_index = buffer.permutation_index
            buffer.append_permutations(p.to_engine() for p in self.permutations)
        else:
            permutations_index = 65002

        # This memory layout must match Group::from_buffer in the Rust code
        return np.uint64(
            self.flags |
            (permutations_index << 16) |
            (children_index << 32) |
            (len(self.permutations) << 48) |
            (len(self.children) << 56)
        )

    def iter_nodes(self) -> Iterable[Node]:
        stack: List[Node] = [self]
        while stack:
            node = stack.pop()
            assert isinstance(node, Node)
            yield node
            if isinstance(node, Group):
                assert isinstance(node, Group)
                stack.extend(node.children[::-1])

    def iter_groups(self) -> Iterable['Group']:
        for node in self.iter_nodes():
            assert isinstance(node, Node)
            if isinstance(node, Group):
                assert isinstance(node, Group)
                yield node

    def iter_rules(self) -> Iterable[Rule]:
        for node in self.iter_nodes():
            assert isinstance(node, Node)
            if isinstance(node, Rule):
                assert isinstance(node, Rule)
                yield node


@dataclass
class ProgramLoadOptions:
    record_match: bool = False
    record_change: bool = False


@dataclass
class Program:
    root: Group
    solved: bool

    def __init__(self):
        super().__init__()
        self.root = Group()
        self.solved = False

    @classmethod
    def from_json(cls, d: Dict[str, any], options: Optional[ProgramLoadOptions] = None) -> 'Program':
        assert d.get("application") == "CAPED", "Wrong application"
        assert d.get("format_version") == "caped-0.1", "Wrong format version"
        assert d.get("type") == "Program", "Wrong type"

        if options is None:
            options = ProgramLoadOptions()

        p = Program()
        p.root = Group.from_json(d["root"], options)
        p.solved = d["solved"]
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


class Result(Enum):
    Running = "Running"
    Halted = "Halted"
    MaxDepthExceeded = "MaxDepthExceeded"
    MaxStepsReached = "MaxStepsReached"
    MaxIterationsReached = "MaxIterationsReached"
    MaxRepetitionsReached = "MaxRepetitionsReached"


@dataclass
class RecordedIteration:
    iteration_index: int
    match_index: int
    change_index: int
    node_index: int
    matched: bool
    changed: bool
    node: Node
    input: Grid
    output: Grid
    matches: Matches
    permuted_rule: Rule
    permutations_applied: List[Permutation]

    @classmethod
    def from_engine(cls, node_map: NodeMap, input: Grid, output: Grid, matches: Matches, permuted_rule: Dict[str, any], permutations_applied: List[Dict[str, any]], node_index: int, iteration_index: int, match_index: int, change_index: int, matched: bool, changed: bool):
        return cls(
            iteration_index=iteration_index,
            change_index=change_index,
            match_index=match_index,
            node_index=node_index,
            matched=matched,
            changed=changed,
            node=node_map[node_index],
            input=input,
            output=output,
            matches=matches,
            permuted_rule=Rule.from_engine(**permuted_rule),
            permutations_applied=[Permutation.from_engine(**p) for p in permutations_applied],
        )


@dataclass
class Response:
    result: Result
    output: Optional[Grid]
    recording: Optional[List[RecordedIteration]]
    iteration_count: int
    change_count: int

    @classmethod
    def from_engine(cls, node_map: NodeMap, result: str, output: Grid, recording: List[Dict[str, any]], iteration_count: int, change_count: int):
        output = Response(
            result=Result(result),
            output=output[:, :, 0],
            recording=[RecordedIteration.from_engine(node_map, **s) for s in recording] if recording is not None else None,
            iteration_count=iteration_count,
            change_count=change_count,
        )
        return output


@dataclass
class EvaluationOptions:
    # These are the iterations which modify the grid and can be recorded as steps
    max_steps: int = MAX_STEPS

    # Maximum for individual node and group repetition counts
    max_repetitions: int = MAX_REPETITIONS

    # Maximum nesting level of groups, counted from the root node
    max_depth: int = MAX_DEPTH

    # Maximum number of rule evaluations, including the ones not matching, nor changing anything
    max_iterations: int = MAX_ITERATIONS

    # Enables recording information on rule matches and changes if the corresponding flags are also set on the rule
    allow_recording: bool = ALLOW_RECORDING


class Buffer:

    def __init__(self, program: Program):
        # Calculate the memory needed
        node_count = 0
        child_count = 0
        permutation_count = 0
        total_grid_size = 0
        self.node_map: NodeMap = {}
        for node_index, node in enumerate(program.root.iter_nodes()):
            self.node_map[node_index] = node
            node.node_index = node_index
            node_count += 1
            if isinstance(node, Group):
                assert isinstance(node, Group)
                child_count += len(node.children)
                permutation_count += len(node.permutations)
            elif isinstance(node, Rule):
                assert isinstance(node, Rule)
                total_grid_size += 2 + node.neighborhood.size
            else:
                raise ValueError(f"Unknown node type: {type(node)}")

        # Allocate space for the input grid, which will change for each run and can be of a varying size
        self.input_grid_offset = total_grid_size
        total_grid_size += 2050

        # Allocate buffers which will be read by the Rust code
        self.nodes: np.ndarray = np.zeros(node_count, np.uint64)
        self.permutations: np.ndarray = np.zeros(permutation_count, np.uint64)
        self.children: np.ndarray = np.zeros(child_count, np.uint16)
        self.grids: np.ndarray = np.zeros(total_grid_size, np.uint8)

        # Running indices for the serialization
        self.child_index = 0
        self.permutation_index = 0
        self.grid_index = 0

    def append_child_indices(self, iter_node_indices: Iterable[int]):
        for child_node_index in iter_node_indices:
            self.children[self.child_index] = child_node_index
            self.child_index += 1

    def append_permutations(self, iter_serialized_permutations: Iterable[np.uint64]):
        permutations = np.array(list(iter_serialized_permutations), np.uint64)
        self.permutations[self.permutation_index:self.permutation_index + permutations.size] = permutations
        self.permutation_index += permutations.size

    def append_grid(self, grid: np.ndarray) -> int:
        # This memory layout must match Grid::from_buffer in the Rust code
        grid_index = self.grid_index
        self.grid_index += self.store_grid(grid)
        return grid_index

    def store_grid(self, grid) -> int:
        assert is_valid_grid(grid)
        h, w, _ = grid.shape
        grid_index = self.grid_index
        self.grids[grid_index] = w
        self.grids[grid_index + 1] = h
        self.grids[grid_index + 2:grid_index + 2 + grid.size] = grid.ravel('C')
        return 2 + grid.size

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

    def __init__(self, program: Program):
        assert isinstance(program, Program)
        self.program = program
        self.buffer = buffer = Buffer(program)
        nodes = buffer.nodes
        for node_index, node in enumerate(self.program.root.iter_nodes()):
            nodes[node_index] = node.to_engine(buffer)

    def batch(self, inputs: List[Grid], options: Optional[EvaluationOptions] = None) -> List[Response]:
        # FIXME: Introduce opaque state in the Rust module, so the program does not have to be loaded every time.
        # Alternatively introduce parallel processing of multiple samples.
        # For now it is just a simple single-threaded loop with reloading the program for each image.
        # Batch processing will need preloading all input grids into the `grids` buffer. Then
        # creating a separate `EvaluationState` for each thread and run them in parallel.
        # Collect the `EvaluationOutput` from each of them once the threads completed and the GIL is locked again.
        return [self.run(input, options) for input in inputs]

    def run(self, input: Grid, options: Optional[EvaluationOptions] = None) -> Response:
        if options is None:
            options = EvaluationOptions()

        assert int(options.max_steps)
        assert int(options.max_repetitions)
        assert int(options.max_depth)

        # Add a marker layer to the input grid if not present
        if len(input.shape) == 2:
            input = np.moveaxis(np.array([input, input]), 0, 2)
            input[:, :, 1] = MARKER_NONE

        b = self.buffer
        b.store_grid(input)

        d = cap_engine.run_cap(b.nodes, b.permutations, b.children, b.grids, b.input_grid_offset, int(options.max_steps), int(options.max_repetitions), int(options.max_depth), int(options.max_iterations), bool(options.allow_recording))
        return Response.from_engine(self.buffer.node_map, **d)
