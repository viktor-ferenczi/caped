import math
import os
from typing import Tuple, Callable, Optional

import numpy as np
import cv2

from draw_grid_cells import draw_shader, orientation

SCRIPT_DIR = os.path.dirname(__file__)
ORIGINALS_DIR = os.path.join(SCRIPT_DIR, 'Icons', 'Originals')
GENERATED_DIR = os.path.join(SCRIPT_DIR, 'Icons', 'Generated')
GRID_DIR = os.path.join(SCRIPT_DIR, 'Grid')

# Target size
TS = 32


def scale_color(a: np.ndarray, n: int, d: int) -> np.ndarray:
    return np.clip((a.astype(np.uint16) * n + n // 2) // d, 0, 255).astype(np.uint8)


def mix_colors(a: np.ndarray, b: np.ndarray, aw: int = 1, bw: int = 1) -> np.ndarray:
    return (((a.astype(np.uint16) * aw + b.astype(np.uint16)) * bw + (aw + bw) // 2) // (aw + bw)).astype(np.uint8)


BLACK = np.array([0, 0, 0, 255], np.uint8)
LIGHT_GRAY = np.array([192, 192, 192, 255], np.uint8)
GRAY = np.array([128, 128, 128, 255], np.uint8)
MEDIUM_GRAY = np.array([96, 96, 96, 255], np.uint8)
DARK_GRAY = np.array([64, 64, 64, 255], np.uint8)
WHITE = np.array([255, 255, 255, 255], np.uint8)

BLACK_BACKGROUND_TRANSPARENT = np.array([0, 0, 0, 0], np.uint8)

WINDOW_BACKGROUND = np.array([46, 46, 46, 255], np.uint8)
WINDOW_BACKGROUND_TRANSPARENT = np.array([46, 46, 46, 0], np.uint8)

OPTION_BACKGROUND = np.array([34, 34, 34, 255], np.uint8)
OPTION_BACKGROUND_TRANSPARENT = np.array([34, 34, 34, 0], np.uint8)

DISABLED = np.array([153, 153, 153, 255], np.uint8).reshape((1, 1, 4))
ENABLED = np.array([124, 210, 132, 255], np.uint8).reshape((1, 1, 4))

TREE_NODE = np.array([192, 192, 192, 255], np.uint8).reshape((1, 1, 4))

OPTION_ICON = np.array([224, 224, 224, 255], np.uint8)

HIDDEN = scale_color(OPTION_BACKGROUND, 255, 224)
SHOWN = np.array([242, 242, 242, 255], np.uint8).reshape((1, 1, 4))
HIDDEN_DISABLED = HIDDEN
SHOWN_DISABLED = mix_colors(SHOWN, OPTION_BACKGROUND * 255 // 224, 1, 2)

M = 255
PALETTE_BGRA = np.array([
    [0, 0, 0, 0],
    [0, 0, 0, M],
    [M, 0, 0, M],
    [0, 0, M, M],
    [M, 0, M, M],
    [0, M, 0, M],
    [M, M, 0, M],
    [0, M, M, M],
    [M, M, M, M],
], np.uint8)

# Rendering resolution
S = 64
H = S // 2
Q = H // 2
O = Q // 2
U = O // 2
V = U // 2

SQRT2 = math.sqrt(2)

TRenderFunction = Callable[[int, int], int]

INTERPOLATION = cv2.INTER_AREA

EMPTY = np.zeros((TS, TS, 4), np.uint8)
CONTROL = np.full((TS, TS, 4), OPTION_BACKGROUND, np.uint8)


def draw(fn: TRenderFunction) -> np.ndarray:
    indexed = np.array([[fn(x, y) for x in range(S)] for y in range(S)], np.uint8)
    return PALETTE_BGRA[indexed]


def multiply(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return (((a.astype(np.uint16) * b.astype(np.uint16)) + 128) // 255).astype(np.uint8)


def merge(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    m = b[:, :, 3].reshape(S, S, 1)
    return multiply(a, 255 - m) + multiply(b, m)


def rotate(img: np.ndarray, count: int = 1) -> np.ndarray:
    img = np.swapaxes(img, 0, 1)[::-1]
    if count > 1:
        return rotate(img, count - 1)
    return img


def outline(img: np.ndarray, width: int) -> np.ndarray:
    f = width
    r = S - f
    mask = img[f:r, f:r, 3] != 0
    for y in range(-width, width + 1):
        for x in range(-width, width + 1):
            img[f + y:r + y, f + x:r + x, 3][mask] = 255
    return img


def resize(a: np.ndarray, sz: Tuple[int, int], background: np.ndarray) -> np.ndarray:
    # Fix "alpha border"
    a[a[:, :, 3] == 0] = background
    return cv2.resize(a, sz, interpolation=cv2.INTER_AREA)


def to_diag(v: int) -> int:
    return int(round(v * SQRT2))


def from_diag(v: int) -> int:
    return int(round(v / SQRT2))


def is_valid(x: int, y: int) -> bool:
    return 0 <= x < S and 0 <= y < S


def in_frame(x: int, y: int, b: int) -> bool:
    r = S - b
    return b <= x < r and b <= y < r


def near_hcenter(x: int, y: int, w: int) -> bool:
    return H - w <= y < H + w


def near_vcenter(x: int, y: int, w: int) -> bool:
    return H - w <= x < H + w


def near_diagonal(x, y, w) -> bool:
    return is_valid(x, y) and from_diag(abs(x - y)) < w


def near_antidiagonal(x, y, w) -> bool:
    return is_valid(x, y) and from_diag(abs(x + y - S)) < w


def plus(x: int, y: int, w: int, b: int) -> bool:
    return in_frame(x, y, b) and (near_hcenter(x, y, w) or near_vcenter(x, y, w))


def dash(x: int, y: int, w: int, b: int) -> bool:
    return in_frame(x, y, b) and near_hcenter(x, y, w)


def diagonal(x, y, w: int, b: int) -> bool:
    return near_diagonal(x, y, w) and near_antidiagonal(x, y, H - b)


def antidiagonal(x, y, w: int, b: int) -> bool:
    return near_antidiagonal(x, y, w) and near_diagonal(x, y, H - b)


def cross(x, y, w: int, b: int) -> bool:
    return diagonal(x, y, w, b) or antidiagonal(x, y, w, b)


S_PLUS = draw(lambda x, y: plus(2 * x - S, 2 * y, O, O) * 8)
S_DASH = draw(lambda x, y: dash(2 * x - S, 2 * y, O, O) * 3)
S_CROSS = draw(lambda x, y: cross(2 * x - S, 2 * y, O, U) * 3)


def make_icon(name: str, suffix: str, fn: Callable[[np.ndarray], np.ndarray]):
    original = read(name)
    img = render(original, fn)
    write(name, suffix, img)


def read(name):
    original_path = os.path.join(f'{ORIGINALS_DIR}', f'{name}.png')
    original = cv2.imread(original_path, cv2.IMREAD_UNCHANGED)
    return original


def write(name, suffix, img):
    cv2.imwrite(os.path.join(GENERATED_DIR, f'{name}{suffix}.png'), img)


def render(original: Optional[np.ndarray], fn: Callable[[np.ndarray], np.ndarray]) -> np.ndarray:
    img = fn(original)
    h, w, c = img.shape
    assert c == 4
    if (w, h) != (TS, TS):
        img = resize(img, (TS, TS), OPTION_BACKGROUND_TRANSPARENT)
    assert img.shape == (TS, TS, 4), img.shape
    return img


class Atlas:

    def __init__(self, name: str, const: str):
        self.name = name
        self.const = const
        self.tiles = []

    def write(self, row: int, col: int, name: str, fn: Callable[[np.ndarray], np.ndarray]):
        original = read(name)
        self.render(row, col, original, fn)

    def render(self, row: int, col: int, original: np.ndarray, fn: Callable[[np.ndarray], np.ndarray]):
        self.tiles.append((row, col, render(original, fn)))

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        if not self.tiles:
            print('ERROR: No tiles added')
            return
        rows = 1 + max(row for row, _, _ in self.tiles)
        cols = 1 + max(col for _, col, _ in self.tiles)
        atlas = np.zeros((TS * rows, TS * cols, 4), np.uint8)
        for row, col, tile in self.tiles:
            y = row * TS
            x = col * TS
            atlas[y:y + TS, x:x + TS] = tile
        cv2.imwrite(os.path.join(GENERATED_DIR, f'{self.name}.png'), atlas)
        print(f'const {self.const}_COLUMNS = {cols}')


def clean_generated_dir():
    for fn in os.listdir(GENERATED_DIR):
        if fn.endswith('.png'):
            os.remove(os.path.join(GENERATED_DIR, fn))


def main():
    clean_generated_dir()

    write('Empty', '', EMPTY)

    make_icon('CloseTab', '', lambda original: multiply(original, LIGHT_GRAY))
    make_icon('Arrow', '', lambda original: multiply(original, LIGHT_GRAY))
    make_icon('SwapArrow', '', lambda original: multiply(original, LIGHT_GRAY))

    make_icon('RotateColors', '', lambda original: original)
    for name in ('AddDirectionPermutations', 'AddColorPermutations'):
        make_icon(name, '', lambda original: merge(multiply(original, ENABLED), outline(S_PLUS, V)))

    for name in ('Collapse', 'Duplicate', 'Expand', 'Redo', 'Undo', 'Copy', 'Cut', 'Paste', 'Load', 'Save', 'Info', 'Play', 'Pause', 'EditTitles'):
        make_icon(name, '', lambda original: multiply(original, ENABLED))

    make_icon('Node', '', lambda original: multiply(original, TREE_NODE))
    make_icon('Node', 'Collapsed', lambda original: rotate(multiply(original, TREE_NODE)))
    make_icon('Node', 'CollapsedMirrored', lambda original: rotate(multiply(original, TREE_NODE))[:, ::-1])

    for name in ('Group', 'Rule', 'Permutation'):
        make_icon(name, 'Enabled', lambda original: multiply(original, ENABLED))
        make_icon(name, 'Disabled', lambda original: multiply(original, DISABLED))
        make_icon(name, 'Add', lambda original: merge(multiply(original, ENABLED), outline(S_PLUS, V)))
        make_icon(name, 'Del', lambda original: merge(multiply(original, ENABLED), outline(S_CROSS, V)))

    with Atlas('IconAtlas', 'ICON_ATLAS') as atlas:
        col = 0

        for name in ('CheckButtonOff', 'CheckButtonOn', 'Repeat', 'Invert', 'Single', 'Wrap', 'SameSize', 'Pad', 'Crop', 'Permutation'):
            atlas.write(0, col, name, lambda original: multiply(original, HIDDEN))
            atlas.write(1, col, name, lambda original: multiply(original, SHOWN))
            atlas.write(2, col, name, lambda original: multiply(original, HIDDEN_DISABLED))
            atlas.write(3, col, name, lambda original: multiply(original, SHOWN_DISABLED))
            col += 1

        for i in range(8):
            icon = draw_shader(OPTION_ICON, orientation, i)
            s, _, _ = icon.shape
            u = s >> 4
            icon = icon[u:-u, u:-u]
            atlas.render(0, col, icon, lambda original: multiply(original, MEDIUM_GRAY))
            atlas.render(1, col, icon, lambda original: multiply(original, SHOWN))
            atlas.render(2, col, icon, lambda original: multiply(original, HIDDEN_DISABLED))
            atlas.render(3, col, icon, lambda original: multiply(original, SHOWN_DISABLED))
            col += 1


if __name__ == '__main__':
    main()
