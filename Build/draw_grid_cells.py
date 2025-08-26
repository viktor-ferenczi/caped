import math
import os.path
import sys
from typing import Callable, Union, Iterable, List, Dict, Optional, Tuple

import numpy as np
import cv2

DRAW_GRID = False
COLUMNS = 27
RENDER_TILE_SIZE = 256
ATLAS_TILE_SIZE = 64
OUTLINE_WIDTH = 3.0
BUTTON_AZIMUTH = 0.25

if not os.path.exists('build.sh'):
    print('This script must be run from the Build directory.')
    sys.exit(1)

RAW_GFX_GRID_DIR = os.path.abspath(os.path.join('..', 'RawGfx', 'Grid'))
TEMP_DIR = os.path.abspath(os.path.join('..', 'Temp'))
GRID_ATLAS_DIR = os.path.abspath(os.path.join('..', 'App', 'Resources', 'Grid'))

assert os.path.isdir(RAW_GFX_GRID_DIR)

assert RENDER_TILE_SIZE >= ATLAS_TILE_SIZE

S = RENDER_TILE_SIZE
C = (S - 1) // 2
H = S // 2
Q = H // 2
O = Q // 2
U = O // 2
V = U // 2
W = V // 2
OW = OUTLINE_WIDTH * S / 64

SQRT2 = math.sqrt(2)

COLORS = cv2.imread(os.path.join(RAW_GFX_GRID_DIR, 'ArcColors.png'), cv2.IMREAD_UNCHANGED).reshape(10, 4)
BLACK, BLUE, RED, GREEN, YELLOW, GRAY, MAGENTA, ORANGE, CYAN, MAROON = COLORS
WHITE = np.array([255, 255, 255, 255], np.uint8)
TRANSPARENT = np.array([34, 34, 34, 0], np.uint8)
WINDOW_BACKGROUND = np.array([46, 46, 46, 255], np.uint8)
WINDOW_BACKGROUND_TRANSPARENT = np.array([46, 46, 46, 0], np.uint8)

TRenderFunction = Union[
    Callable[[int, int], int],
    Callable[[int, int, int], int],
    Callable[[int, int, int, int], int],
]


def resize(a: np.ndarray, sz: Tuple[int, int], background: np.ndarray) -> np.ndarray:
    # Fix "alpha border"
    a[a[:, :, 3] == 0] = background
    return cv2.resize(a, sz, interpolation=cv2.INTER_AREA)


DIGITS = cv2.imread(os.path.join(RAW_GFX_GRID_DIR, 'Digits.png'), cv2.IMREAD_UNCHANGED)
DIGITS = np.swapaxes(resize(DIGITS, (10 * S, S), WINDOW_BACKGROUND_TRANSPARENT).reshape((S, 10, S, 4)), 0, 1)

MARKER_COUNT = 25

MARKER_ORIENTATIONS = np.array([
    [0, 0],  # 0
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],
    [0, 0],  # 9

    [-1, 0],  # Straight arrows
    [1, 0],
    [0, 1],
    [0, -1],

    [-2, 2],  # Diagonal arrows
    [2, 2],
    [-2, -2],
    [2, -2],

    [3, 0],  # -
    [0, 3],  # |
    [0, 0],  # +
    [4, 4],  # /
    [4, -4],  # \
    [0, 0],  # X
    [0, 0],  # O
], dtype=np.int8)
assert MARKER_ORIENTATIONS.shape == (MARKER_COUNT, 2)

VECTOR_REORIENT_FUNCTIONS = [
    lambda x, y: (x, y),
    lambda x, y: (y, -x),
    lambda x, y: (-x, -y),
    lambda x, y: (-y, x),
    lambda x, y: (-x, y),
    lambda x, y: (y, x),
    lambda x, y: (x, -y),
    lambda x, y: (-y, -x),
]


def to_diag(v: float) -> float:
    return round(v * SQRT2)


def from_diag(v: float) -> float:
    return round(v / SQRT2)


def near_center(x: int, w: int) -> bool:
    return abs(x - C) < w


def near_center_2d(x, y, w) -> bool:
    return abs(x - C) < w and abs(y - C) < w


def near_edge(x, y, w) -> bool:
    return x < w or y < w or x >= S - w or y >= S - w


def near_diagonal(x, y, w) -> bool:
    return from_diag(abs(x - y)) < w


def near_antidiagonal(x, y, w) -> bool:
    return from_diag(abs(x + y - S)) < w


def in_circle(x, y, w) -> bool:
    return (x - C) ** 2 + (y - C) ** 2 <= w ** 2


def in_dash_head(x, y) -> bool:
    x -= H - O
    return O <= x < y < S and x < S - y


def in_diag_head(x, y) -> bool:
    x -= O
    y -= O
    x *= 2
    y *= 2
    return 0 <= x and 0 <= y and x + y < S


def dot(x, y) -> bool:
    return in_circle(x, y, Q)


def circle(x, y) -> bool:
    return in_circle(x, y, C - O) and not in_circle(x, y, O + U)


def dash(x, y) -> bool:
    return abs(y - C) < O and not near_edge(x, y, O)


def plus(x, y) -> bool:
    return dash(x, y) or dash(y, x)


def diagonal(x, y) -> bool:
    return near_diagonal(x, y, O) and near_antidiagonal(x, y, C - O)


def cross(x, y) -> bool:
    return diagonal(x, y) or diagonal(S - 1 - x, y)


def remove_output(x, y) -> bool:
    return (near_diagonal(x, y, U) or near_antidiagonal(x, y, U)) and not near_edge(x, y, U)


def target(x, y) -> bool:
    return (near_center(x, V) or near_center(y, V)) and not near_edge(x, y, V) and not near_center_2d(x, y, Q - V)


def dash_arrow(x, y) -> bool:
    return in_dash_head(x, y) or (dash(x, y) and x < C + O)


def diagonal_arrow(x, y) -> bool:
    return in_diag_head(x, y) or diagonal(x, y) and x + y < S + C


DOMINO_CELL_SIZE = S // 7

DOMINOS = (
    '... ... ...',
    '... .x. ...',
    'x.. ... ..x',
    'x.. .x. ..x',
    'x.x ... x.x',
    'x.x .x. x.x',
    'x.x x.x x.x',
    'x.x xxx x.x',
    'xxx x.x xxx',
    'xxx xxx xxx',
)


def domino(x, y, n: int) -> bool:
    assert 1 <= n <= 9
    x //= DOMINO_CELL_SIZE
    y //= DOMINO_CELL_SIZE
    if x > 6 or y > 6:
        return False
    return x % 2 and y % 2 and DOMINOS[n][y // 2 * 4 + x // 2] != '.'


def flag(x, y) -> bool:
    m = math.sin(x / S * 2 * math.pi) * O - C
    return near_antidiagonal(x, 2 * y + m, C - O) and not near_edge(x, y, O)


def orientation(x, y, i) -> bool:
    i = (0, 5, 3, 6, 1, 7, 2, 4)[i]
    if i & 1:
        x = S - 1 - x
    if i & 2:
        y = S - 1 - y
    if i & 4:
        x, y = y, x
    f = flag(2 * x - H - O, 2 * y - O)
    p = near_center(x + Q - V, U) and not near_edge(x, y, O + V)
    return p or f


def draw_outline(img: np.ndarray, width: float, color: np.ndarray) -> np.ndarray:
    u = int(math.ceil(width))
    d = 2 * u
    s = S + d
    w2 = width * width
    shadow = np.full((s, s), 0, np.uint8)
    for dy in range(-u, u + 1):
        y = u + dy
        for dx in range(-u, u + 1):
            if dx * dx + dy * dy > w2:
                continue
            x = u + dx
            shadow[y:y + S, x:x + S] = np.maximum(shadow[y:y + S, x:x + S], img[:, :, 3])

    outline = np.full((S, S, 4), color, np.uint8)
    outline[:, :, 3] = shadow[u:u + S, u:u + S]

    return blend(outline, img)


def blend(base: np.ndarray, overlay: np.ndarray, alpha: Optional[np.ndarray] = None) -> np.ndarray:
    if alpha is None:
        alpha = overlay[:, :, 3]
    alpha = alpha.reshape((S, S, 1))
    return multiply(base, 255 - alpha) + multiply(overlay, alpha)


draw_cache: Dict[Tuple, np.ndarray] = {}


def draw_shader(color: np.ndarray, fn: TRenderFunction, *va: int) -> np.ndarray:
    key = (fn.__name__,) + tuple(color) + va
    mask = draw_cache.get(key)
    if mask is None:
        mask = np.array([[fn(x, y, *va) for x in range(S)] for y in range(S)], np.bool)
        assert mask.shape == (S, S)
        draw_cache[key] = mask
    palette = np.array([TRANSPARENT, color], np.uint8)
    img = palette[mask.astype(np.uint8)]
    return img


def draw_with_outline(outline_color, color: np.ndarray, fn: TRenderFunction, *va: int) -> np.ndarray:
    img = draw_shader(color, fn, *va)
    return draw_outline(img, OW, outline_color)


def draw_grayscale_button(color: np.ndarray, pressed: bool, azimuth: float = BUTTON_AZIMUTH) -> np.ndarray:
    g = np.linspace(azimuth, -azimuth, 5)

    if pressed:
        g = g[::-1]

    a, b, _, d, e = g

    shape = np.zeros((S, S), np.float32)
    for f in range(O):
        r = S - 1 - f
        shape[f, f:r] = b
        shape[r, f:r] = d
        shape[f:r, f] = b
        shape[f:r, r] = d
        shape[f, f] = a
        shape[r, r] = e

    shape = shape.reshape((S, S, 1))
    color = color.reshape((1, 1, 4)).astype(np.float32)

    diffuse = (1.0 - np.abs(shape)) * color
    phong = np.clip(shape, 0, 1) * np.full((1, 1, 4), 255, np.float32)

    img = diffuse + phong
    img = np.clip(img, 0, 255)
    img[:, :, 3] = 255

    return np.round(img).astype(np.uint8)


def draw_digit(outline_color: np.ndarray, color: np.ndarray, n: int, outline_width: float = OW) -> np.ndarray:
    digit = DIGITS[n]
    img = multiply(digit, color)
    if outline_width:
        img = draw_outline(img, outline_width, outline_color)
    return img


def draw_delete_marker() -> np.ndarray:
    return draw_with_outline(BLACK, RED, remove_output)


def draw_missing_marker() -> np.ndarray:
    return draw_with_outline(BLACK, GRAY, remove_output)


def draw_target_marker() -> np.ndarray:
    img = draw_with_outline(BLACK, GREEN, target)
    img[:, :, :3] -= img[:, :, :3] // 4
    return img


def draw_empty_cell(inset: bool) -> np.ndarray:
    return draw_grayscale_button(WINDOW_BACKGROUND, not inset)


def draw_free_rule(inset: bool) -> np.ndarray:
    return draw_grayscale_button(WINDOW_BACKGROUND, inset)


def draw_orientation(i: int) -> np.ndarray:
    return draw_with_outline(BLACK, WHITE, orientation, i)


def tr(img: np.ndarray) -> np.ndarray:
    return np.swapaxes(img, 0, 1)


def multiply(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return (((a.astype(np.uint16) * b.astype(np.uint16)) + 128) // 255).astype(np.uint8)


def iter_textures(tiles: List[np.ndarray]) -> Iterable[np.ndarray]:
    padding = np.zeros((S, S, 4), np.uint8)

    for c in range(10):
        color = COLORS[c]
        outline_color = BLACK if c else GRAY

        yield draw_grayscale_button(color, False)
        yield draw_grayscale_button(color, True)

        for n in range(10):
            yield draw_digit(outline_color, color, n)

        yield draw_with_outline(outline_color, color, dash_arrow)[:, ::-1]
        yield draw_with_outline(outline_color, color, dash_arrow)
        yield tr(draw_with_outline(outline_color, color, dash_arrow))[::-1]
        yield tr(draw_with_outline(outline_color, color, dash_arrow))

        yield draw_with_outline(outline_color, color, diagonal_arrow)
        yield draw_with_outline(outline_color, color, diagonal_arrow)[:, ::-1]
        yield draw_with_outline(outline_color, color, diagonal_arrow)[::-1]
        yield draw_with_outline(outline_color, color, diagonal_arrow)[::-1, ::-1]

        yield draw_with_outline(outline_color, color, dash)
        yield tr(draw_with_outline(outline_color, color, dash))
        yield draw_with_outline(outline_color, color, plus)
        yield draw_with_outline(outline_color, color, diagonal)[::-1]
        yield draw_with_outline(outline_color, color, diagonal)
        yield draw_with_outline(outline_color, color, cross)
        yield draw_with_outline(outline_color, color, circle)

        # yield draw_with_outline(outline_color, color, domino, 5)
        # yield draw_with_outline(outline_color, color, flag)

        while len(tiles) % COLUMNS:
            yield padding

    print(f'const ATLAS_COLUMNS := {COLUMNS}')
    print(f'const ATLAS_TILE_SIZE := Vector2i({ATLAS_TILE_SIZE}, {ATLAS_TILE_SIZE})')
    print(f'const ATLAS_MARKER_COUNT := {COLUMNS - 2}')
    assert COLUMNS - 2 == MARKER_COUNT

    print(f'const ATLAS_FREE_RULE := {len(tiles)}')
    yield draw_free_rule(False)
    yield draw_free_rule(True)

    print(f'const ATLAS_EMPTY_CELL := {len(tiles)}')
    yield draw_empty_cell(False)
    yield draw_empty_cell(True)

    print(f'const ATLAS_TARGET_MARKER := {len(tiles)}')
    yield draw_target_marker()

    print(f'const ATLAS_DELETE_MARKER := {len(tiles)}')
    yield draw_delete_marker()

    print(f'const ATLAS_MISSING_MARKER := {len(tiles)}')
    yield draw_missing_marker()

    print(f'const ATLAS_PADDING := {len(tiles)}')
    yield padding

    # print(f'const ATLAS_ORIENTATIONS = {len(tiles)}')
    # for i in range(8):
    #     yield draw_orientation(i)

    while len(tiles) % COLUMNS:
        yield padding

    print()


def generate_marker_rotations() -> np.ndarray:
    mo = np.ndarray((8, MARKER_COUNT), np.uint)
    for o in range(8):
        fn = VECTOR_REORIENT_FUNCTIONS[o]
        for m in range(MARKER_COUNT):
            x, y = MARKER_ORIENTATIONS[m]
            if not (x or y):
                mo[o, m] = m
                continue

            ox, oy = fn(x, y)

            f: np.ndarray = MARKER_ORIENTATIONS == np.array([ox, oy], np.int8)
            f = np.logical_and(f[:, 0], f[:, 1])
            c1 = np.nonzero(f)[0]

            f: np.ndarray = MARKER_ORIENTATIONS == np.array([-ox, -oy], np.int8)
            f = np.logical_and(f[:, 0], f[:, 1])
            c2 = np.nonzero(f)[0]

            if c1.size == 1:
                mo[o, m] = c1[0]
                continue

            if c2.size == 1:
                mo[o, m] = c2[0]
                continue

            raise ValueError('Something is wrong')

    return mo


def render_marker_rotations(atlas: np.ndarray, marker_rotations: np.ndarray):
    ts = ATLAS_TILE_SIZE
    atlas = np.swapaxes(atlas.reshape((-1, ts, COLUMNS, ts, 4)), 1, 2)
    result = np.zeros((8, MARKER_COUNT, ts, ts, 4), np.uint8)
    for o in range(8):
        for m in range(MARKER_COUNT):
            rm = marker_rotations[o, m]
            result[o, m] = atlas[5, 2 + rm]
    return np.swapaxes(result, 1, 2).reshape((8 * ts, MARKER_COUNT * ts, 4))


def print_marker_rotations(marker_rotations):
    print('static var MARKER_ROTATIONS: Array[int] = [')
    for o in range(8):
        print('\t' + ' '.join('%d,' % v for v in marker_rotations[o]))
    print(']')


def main():
    os.makedirs(GRID_ATLAS_DIR, exist_ok=True)

    tiles: List[np.ndarray] = []
    for m in iter_textures(tiles):
        assert m.dtype == np.uint8
        assert m.shape == (S, S, 4)
        tiles.append(m)

    textures = np.array(tiles, np.uint8)
    textures = np.swapaxes(textures, 0, 1)
    textures = np.swapaxes(textures.reshape((S, -1, COLUMNS, S, 4)), 0, 1)
    atlas = textures.reshape((-1, COLUMNS * S, 4))

    if ATLAS_TILE_SIZE != RENDER_TILE_SIZE:
        h, w, _ = atlas.shape
        atlas = resize(atlas, (w * ATLAS_TILE_SIZE // RENDER_TILE_SIZE, h * ATLAS_TILE_SIZE // RENDER_TILE_SIZE), WINDOW_BACKGROUND_TRANSPARENT)

    if DRAW_GRID:
        grid = np.zeros_like(atlas)
        grid[:, ::8, :3] = 64
        grid[::8, :, :3] = 64
        grid[:, ::64, :3] = 128
        grid[::64, :, :3] = 128
        grid[:, :, 3] = 255
        mask = atlas[:, :, 3] == 0
        atlas[mask] = grid[mask]

    cv2.imwrite(os.path.join(GRID_ATLAS_DIR, 'Atlas.png'), atlas)

    marker_rotations = generate_marker_rotations()
    mrv = render_marker_rotations(atlas, marker_rotations)
    cv2.imwrite(os.path.join(TEMP_DIR, 'MarkerRotationVerification.png'), mrv)
    print_marker_rotations(marker_rotations)


if __name__ == '__main__':
    main()
