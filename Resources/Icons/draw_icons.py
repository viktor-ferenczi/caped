import math
import os
from typing import Tuple, Callable

import numpy as np
import cv2

ORIGINALS_DIR = 'Originals'

TARGET_SIZE = (32, 32)

BLACK = np.array([0, 0, 0, 255], np.uint8)
LIGHT_GRAY = np.array([192, 192, 192, 255], np.uint8)
GRAY = np.array([128, 128, 128, 255], np.uint8)
DARK_GRAY = np.array([64, 64, 64, 255], np.uint8)
WHITE = np.array([255, 255, 255, 255], np.uint8)

ENABLED = np.array([124, 210, 132, 255], np.uint8).reshape((1, 1, 4))
DISABLED = np.array([153, 153, 153, 255], np.uint8).reshape((1, 1, 4))
TREE_NODE = np.array([192, 192, 192, 255], np.uint8).reshape((1, 1, 4))
NODE_FLAG = np.array([242, 242, 242, 255], np.uint8).reshape((1, 1, 4))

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

S = 64
H = S // 2
Q = H // 2
O = Q // 2
U = O // 2
V = U // 2

SQRT2 = math.sqrt(2)

TRenderFunction = Callable[[int, int], int]


def draw(fn: TRenderFunction) -> np.ndarray:
    indexed = np.array([[fn(x, y) for x in range(S)] for y in range(S)], np.uint8)
    return PALETTE_BGRA[indexed]


def multiply(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return ((a.astype(np.uint16) * b.astype(np.uint16)) // 255).astype(np.uint8)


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


def resize(a: np.ndarray, sz: Tuple[int, int]) -> np.ndarray:
    return cv2.resize(a, sz, interpolation=cv2.INTER_LINEAR_EXACT)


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


def write(name: str, suffix: str, fn: Callable[[np.ndarray], np.ndarray]):
    original_path = os.path.join(ORIGINALS_DIR, f'{name}.png')
    original = cv2.imread(original_path, cv2.IMREAD_UNCHANGED)
    tx, ty = TARGET_SIZE
    img = fn(original)
    img = resize(img, (tx, ty))
    assert img.shape == (ty, tx, 4), img.shape
    cv2.imwrite(f'{name}{suffix}.png', img)


def main():
    write('Arrow', '', lambda original: multiply(original, NODE_FLAG))
    write('CloseTab', '', lambda original: multiply(original, LIGHT_GRAY))

    for i in range(8):
        write(f'Orientation{i}', '', lambda original: original)

    for name in ( 'Collapse', 'Duplicate', 'Expand', 'Redo', 'Undo', 'Copy', 'Cut', 'Paste'):
        write(name, '', lambda original: multiply(original, ENABLED))

    write('Node', '', lambda original: multiply(original, TREE_NODE))
    write('Node', 'Collapsed', lambda original: rotate(multiply(original, TREE_NODE)))
    write('Node', 'CollapsedMirrored', lambda original: rotate(multiply(original, TREE_NODE))[:, ::-1])

    for name in ('Crop', 'Invert', 'Pad', 'Repeat', 'Single', 'Wrap'):
        write(name, 'Enabled', lambda original: multiply(original, NODE_FLAG))
        write(name, 'Disabled', lambda original: multiply(original, DISABLED))

    for name in ('Group', 'Rule', 'Permutation'):
        write(name, 'Enabled', lambda original: multiply(original, ENABLED))
        write(name, 'Disabled', lambda original: multiply(original, DISABLED))
        write(name, 'Add', lambda original: merge(multiply(original, ENABLED), outline(S_PLUS, V)))
        write(name, 'Del', lambda original: merge(multiply(original, ENABLED), outline(S_CROSS, V)))


if __name__ == '__main__':
    main()
