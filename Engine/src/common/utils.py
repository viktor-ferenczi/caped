import hashlib
import json
import sys
from itertools import chain, combinations
from typing import Iterable, TypeVar, Callable, List, Optional, Tuple, Set

import numpy as np

from src.engine.api import COLOR_EMPTY, MARKER_DELETE, MARKER_MISSING, MARKER_NONE

T = TypeVar('T')


def is_debugger_connected():
    return sys.gettrace() is not None


def is_debugger_active():
    trace = sys.gettrace()
    if trace is None:
        return False
    module_name = trace.__class__.__module__
    if module_name.startswith("pydevd"):
        # For pydevd, check if debugger is actually tracing lines (debugging)
        # The debugger trace function has an attribute 'tracing' that is True when debugging
        return getattr(trace, "tracing", False)
    # For other debuggers just presence of trace is considered debugging
    return True


def first(iter_objects: Iterable[T]) -> T:
    for obj in iter_objects:
        return obj
    raise ValueError("Empty iteration, no first item")


def load_json(path: str) -> any:
    with open(path, 'rt', encoding='ascii') as f:
        return json.load(f)


def save_json(path: str, data: any) -> None:
    with open(path, 'wt', encoding='ascii') as f:
        json.dump(data, f)


def hash_array(array: np.ndarray) -> object:
    hasher = hashlib.sha256()
    hasher.update(repr(array.shape).encode('ascii'))
    hasher.update(repr(array.dtype.name).encode('ascii'))
    hasher.update(array.tobytes())
    return hasher


def hash_array_bytes(array: np.ndarray) -> bytes:
    return hash_array(array).digest()


def hash_array_hex(array: np.ndarray) -> str:
    return hash_array(array).hexdigest()


def hash_array_int(array: np.ndarray) -> int:
    return int.from_bytes(hash_array_bytes(array))


def all_subsets(lst):
    return chain.from_iterable(combinations(lst, r) for r in range(len(lst) + 1))


def zoom(img: np.ndarray, scale: int) -> np.ndarray:
    if scale < 2:
        return img
    h, w, c = img.shape
    img = img.reshape((h, 1, w, 1, c))
    img = np.repeat(img, scale, axis=1)
    img = np.repeat(img, scale, axis=3)
    return img.reshape((h * scale, w * scale, c))


def iter_all_possible_bool_arrays(n: int) -> Iterable[np.ndarray]:
    arr = np.empty(n, dtype=bool)
    for i in range(1 << n):
        for j in range(n):
            arr[j] = (i >> j) & 1
        yield arr


def iter_deduplicate(iterable: Iterable[T]) -> Iterable[T]:
    seen = set()
    for obj in iterable:
        if obj not in seen:
            seen.add(obj)
            yield obj


def iter_deduplicate_by_hash(iterable: Iterable[T], hash_function: Callable[[T], int]) -> Iterable[T]:
    seen = set()
    for obj in iterable:
        key = hash_function(obj)
        if key not in seen:
            seen.add(key)
            yield obj


def grid_to_json(grid: np.ndarray) -> List[List[int]]:
    rows: List[List[int]] = []
    for row in grid:
        rows.append(row.tolist())
    return rows


def blend(base: np.ndarray, overlay: np.ndarray, alpha: Optional[np.ndarray] = None) -> np.ndarray:
    bh, bw, _ = base.shape
    oh, ow, _ = overlay.shape
    assert (bh, bw) == (oh, ow)

    if alpha is None:
        alpha = overlay[:, :, 3].reshape(bh, bw, 1)

    ah, aw, _ = alpha.shape
    assert (bh, bw) == (ah, aw)

    return multiply(base, 255 - alpha) + multiply(overlay, alpha)


def multiply(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return (((a.astype(np.uint16) * b.astype(np.uint16)) + 128) // 255).astype(np.uint8)


def is_valid_grid(grid: np.ndarray) -> bool:
    if grid.dtype != np.uint8 or len(grid.shape) != 3:
        return False
    h, w, c = grid.shape
    return 1 <= h <= 32 and 1 <= w <= 32 and c in (1, 2)


def pad(grid: np.ndarray, target_shape: Tuple[int, int, int] = (32, 32, 2), offset: Tuple[int, int] = (0, 0), fill: Tuple[int, ...] = ()) -> np.ndarray:
    from src.engine.api import COLOR_EMPTY, MARKER_NONE
    if not fill:
        fill = (COLOR_EMPTY, MARKER_NONE)

    assert is_valid_grid(grid)
    gh, gw, gc = grid.shape
    th, tx, tc = target_shape
    oy, ox = offset

    if gc == 2 and tc == 1:
        grid = grid[:, :, 0]

    if gc == 1 and tc == 2:
        grid = np.concatenate([grid, np.full_like(grid, MARKER_NONE)], axis=2)

    padded = np.full(target_shape, list(fill), np.uint8)
    padded[oy:oy + gh, ox:ox + gw] = grid

    return padded


def collect_colors(grids: Iterable[np.ndarray]) -> Set[int]:
    """Returns the set of colors which are meaningful choices for a rule, based on the current grids

    It always returns COLOR_EMPTY.

    """
    colors: Set[int] = set()
    colors.add(COLOR_EMPTY)
    for grid in grids:
        if len(grid.shape) == 3:
            grid = grid[:, :, 0]
        colors.update(map(int, np.unique(grid)))
    return colors


def collect_markers(grids: Iterable[np.ndarray]) -> Set[int]:
    """Returns the set of markers which are meaningful choices for a rule, based on the current grids

    It never returns MARKER_DELETE or MARKER_MISSING, add them based on the use case (output or neighborhood).

    """
    markers: Set[int] = set()
    for grid in grids:
        markers.update(map(int, np.unique(grid[:, :, 1])))
    markers.discard(MARKER_NONE)
    return markers
