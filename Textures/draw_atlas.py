import math
from typing import Callable, Union, Iterable, List

import numpy as np
import cv2

DRAW_GRID = False

BUTTON_AZIMUTH = 0.25

S = 64
C = (S - 1) / 2
H = S // 2
Q = H // 2
O = Q // 2
U = O // 2
V = U // 2

OUTLINE_WIDTH = U

ARC_COLORS_BGR = cv2.imread('ArcColors.png').reshape(10, 3)

TRANSPARENT_BGRA = np.zeros(4, np.uint8)
BLACK_BGRA = np.array([0, 0, 0, 255], np.uint8)
WINDOW_BACKGROUND_BGRA = np.array([46, 46, 46, 255], np.uint8)

# Indexed by draw(), do not remove the transparent item
ARC_COLORS_BGRA = np.hstack([ARC_COLORS_BGR, np.full((10, 1), 255, np.uint8)])
PALETTE_BGRA = np.vstack([TRANSPARENT_BGRA, ARC_COLORS_BGRA])

SQRT2 = math.sqrt(2)

TRenderFunction = Union[
    Callable[[int, int], int],
    Callable[[int, int, int], int],
    Callable[[int, int, int, int], int],
]


def to_diag(v: int) -> int:
    return int(round(v * SQRT2))


def from_diag(v: int) -> int:
    return int(round(v / SQRT2))


def near_edge(x, y, w) -> bool:
    return x < w or y < w or x >= S - w or y >= S - w


def near_center_1d(x, w) -> bool:
    return abs(x - H) < w


def near_center_2d(x, y, w) -> bool:
    return abs(x - H) < w and abs(y - H) < w


def near_diagonal(x, y, w) -> bool:
    return from_diag(abs(x - y)) < w


def near_antidiagonal(x, y, w) -> bool:
    return from_diag(abs(x + y - S)) < w


def in_circle(x, y, w) -> bool:
    return (x - C) ** 2 + (y - C) ** 2 <= w ** 2


def in_hhead(x, y) -> bool:
    x -= H - O
    return O <= x < y < S and x < S - y


def in_vhead(x, y) -> bool:
    x -= O
    y -= O
    x *= 2
    y *= 2
    return 0 <= x and 0 <= y and x + y < S


def empty(x, y) -> int:
    return 0


def dot(x, y, a: int) -> int:
    return a if in_circle(x, y, Q) else 0


def circle(x, y, a: int) -> int:
    return a if in_circle(x, y, H - O) and not in_circle(x, y, O + U) else 0


def dash(x, y, a: int) -> int:
    return a if abs(y - C) < O and not near_edge(x, y, O) else 0


def plus(x, y, a: int) -> int:
    return a if dash(x, y, 1) or dash(y, x, 1) else 0


def diagonal(x, y, a: int) -> int:
    return a if near_diagonal(x, y, O) and near_antidiagonal(x, y, H - O) else 0


def cross(x, y, a: int) -> int:
    return a if diagonal(x, y, 1) or diagonal(S - 1 - x, y, 1) else 0


def remove_output(x, y, a: int) -> int:
    return a if (near_diagonal(x, y, U) or near_antidiagonal(x, y, U)) and not near_edge(x, y, U) else 0


def dash_arrow(x, y, a: int) -> int:
    return a if in_hhead(x, y) or (dash(x, y, 1) and x < H + O) else 0


def diagonal_arrow(x, y, a: int) -> int:
    return a if in_vhead(x, y) or diagonal(x, y, 1) and x + y < S + H else 0


def flag(x, y, a: int, b: int) -> int:
    if near_edge(x, y, O):
        return 0
    m = int(round(math.sin(x / S * 2 * math.pi) * O)) - Q
    w = from_diag(Q) + 1
    if near_antidiagonal(x, 2 * y + m, w):
        return a
    if near_antidiagonal(x, 2 * y + m - H + 1, w):
        return b
    return 0


def add_outline(img: np.ndarray, width: int):
    f = width
    r = S - f
    mask = img[f:r, f:r, 3] != 0
    for y in range(-width, width + 1):
        for x in range(-width, width + 1):
            img[f+y:r+y, f+x:r+x, 3][mask] = 255


def draw_with_outline(fn: TRenderFunction, *va: int) -> np.ndarray:
    indexed = np.array([[fn(x, y, *va) for x in range(S)] for y in range(S)], np.uint8)
    img = PALETTE_BGRA[indexed]
    add_outline(img, max(1, OUTLINE_WIDTH))
    return img


def draw_without_outline(fn: TRenderFunction, *va: int) -> np.ndarray:
    indexed = np.array([[fn(x, y, *va) for x in range(S)] for y in range(S)], np.uint8)
    return PALETTE_BGRA[indexed]


def draw_grayscale_button(color: np.ndarray, inset: bool, azimuth: float = BUTTON_AZIMUTH) -> np.ndarray:
    g = np.linspace(azimuth, -azimuth, 5)

    if inset:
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

    shape = shape.reshape((64, 64, 1))
    color = color.reshape((1, 1, 4)).astype(np.float32)

    diffuse = (1.0 - np.abs(shape)) * color
    phong = np.clip(shape, 0, 1) * np.full((1, 1, 4), 255, np.float32)

    img = diffuse + phong

    return np.round(img).astype(np.uint8)


def draw_delete_marker():
    return draw_without_outline(remove_output, 3)


def draw_empty_cell(inset: bool):
    return draw_grayscale_button(WINDOW_BACKGROUND_BGRA, not inset)


def draw_free_rule(inset: bool):
    return draw_grayscale_button(WINDOW_BACKGROUND_BGRA, inset)


def tr(img: np.ndarray) -> np.ndarray:
    return np.swapaxes(img, 0, 1)


def iter_textures(textures: List[np.ndarray]) -> Iterable[np.ndarray]:
    padding = draw_with_outline(empty)

    for inset in (False, True):
        for color in ARC_COLORS_BGRA:
            yield draw_grayscale_button(color, inset)

        yield padding
        yield draw_free_rule(inset)
        yield padding
        yield padding
        yield draw_empty_cell(inset)
        yield draw_free_rule(inset)

    markers_start = len(textures)
    marker_color_indices = range(2, 11)
    for a in marker_color_indices:
        yield draw_with_outline(cross, a)
        yield draw_with_outline(circle, a)
        yield draw_with_outline(plus, a)
        yield draw_with_outline(dash, a)
        yield draw_with_outline(diagonal, a)[::-1]
        yield tr(draw_with_outline(dash, a))
        yield draw_with_outline(diagonal, a)
        yield draw_with_outline(dash_arrow, a)
        yield tr(draw_with_outline(dash_arrow, a))[::-1]
        yield draw_with_outline(dash_arrow, a)[:, ::-1]
        yield tr(draw_with_outline(dash_arrow, a))
        yield draw_with_outline(diagonal_arrow, a)
        yield draw_with_outline(diagonal_arrow, a)[::-1]
        yield draw_with_outline(diagonal_arrow, a)[::-1, ::-1]
        yield draw_with_outline(diagonal_arrow, a)[:, ::-1]
        yield draw_with_outline(flag, a, a)

    for a in marker_color_indices:
        for b in marker_color_indices:
            if a == b:
                continue
            yield draw_with_outline(flag, a, b)

    marker_count = len(textures) - markers_start
    print(f'There are {marker_count} markers')

    while len(textures) < 256:
        if len(textures) == 0xfd:
            yield draw_delete_marker()
        else:
            yield padding


def main():
    textures: List[np.ndarray] = []
    for m in iter_textures(textures):
        assert m.dtype == np.uint8
        assert m.shape == (64, 64, 4)
        textures.append(m)

    textures = np.array(textures, np.uint8)
    print(textures.shape)

    textures = np.swapaxes(textures, 0, 1)
    print(textures.shape)

    textures = np.swapaxes(textures.reshape((S, 16, 16, S, 4)), 0, 1)
    print(textures.shape)

    img = textures.reshape(16 * S, 16 * S, 4)
    print(img.shape)

    if DRAW_GRID:
        grid = np.zeros_like(img)
        grid[:, ::8, :3] = 64
        grid[::8, :, :3] = 64
        grid[:, ::64, :3] = 128
        grid[::64, :, :3] = 128
        grid[:, :, 3] = 255
        mask = img[:, :, 3] == 0
        img[mask] = grid[mask]

    cv2.imwrite('Atlas.png', img)


if __name__ == '__main__':
    main()
