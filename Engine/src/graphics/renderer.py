import itertools
from typing import List, Optional, Dict

import cv2
import numpy as np

from src.common.constants import C
from src.common.utils import blend
from src.engine.api import Batch
from src.model.data import Task, Grid
from src.graphics.helpers import show_img_with_panning


class Renderer:
    atlas_cache: Dict[int, np.ndarray] = {}
    original_atlas: Optional[np.ndarray] = None

    def __init__(self, cell_size: int = 8, background_gray: int = 46):
        super().__init__()
        self.cell_size: int = cell_size
        self.spacing: int = cell_size
        self.width: int = 0
        self.atlas: np.ndarray = self.get_atlas(cell_size)
        self.background_gray: int = background_gray
        self.rows: List[List[np.ndarray]] = [[]]

    @classmethod
    def get_atlas(cls, cell_size: int) -> np.ndarray:
        assert 1 <= cell_size <= 64, 'Valid cell sizes: [2..64]'

        if cls.original_atlas is None:
            cls.original_atlas = cv2.imread(C.GRID_ATLAS_PATH, cv2.IMREAD_UNCHANGED)

        atlas = cls.atlas_cache.get(cell_size)
        if atlas is None:

            if cell_size == 64:
                atlas = cls.original_atlas

            else:
                ch, cw = C.GRID_ATLAS_SHAPE_IN_CELLS
                h, w = ch * cell_size, cw * cell_size
                atlas = cv2.resize(cls.original_atlas, (w, h), interpolation=C.GRID_ATLAS_INTERPOLATION)
                cls.atlas_cache[cell_size] = atlas

        ah, aw = C.GRID_ATLAS_SHAPE_IN_CELLS
        atlas = atlas.reshape((ah, cell_size, aw, cell_size, 4))
        atlas = np.swapaxes(atlas, 1, 2)
        return atlas

    def clear(self):
        self.rows.clear()
        self.rows.append([])
        self.width = 0

    def pop(self):
        self.rows[-1].pop()

    def next_row(self):
        self.rows.append([])
        self.width = 0

    def array(self, array: np.ndarray):
        assert array.ndim == 3
        assert array.dtype == np.uint8
        self.rows[-1].append(array)
        self.width += array.shape[1] + self.spacing

    def dummy(self):
        self.array(self.draw_dummy())

    def separator(self, height: int = 32):
        self.array(self.draw_separator_nx1(height))

    def gray(self, gray: np.ndarray):
        self.array(self.draw_gray(gray))

    def mask(self, mask: np.ndarray):
        self.array(self.draw_gray(mask.astype(np.uint8) * 255))

    def grid(self, grid: Grid):
        self.array(self.draw_grid(grid))

    def grid32(self, grid: Grid):
        self.array(self.draw_grid_32x32(grid))

    def batch(self, batch: Batch):
        grids = batch.grids
        expected = batch.expected
        nbs = batch.nbs

        bs, sc, gs, gs = grids.shape
        bs, ns, ns = nbs.shape

        grids = grids.view(np.uint8).reshape((bs, sc, gs, gs, 2))
        expected = expected.view(np.uint8).reshape((sc, gs, gs, 2))
        nbs = nbs.view(np.uint8).reshape((bs, ns, ns, 2))

        self.grid(np.moveaxis(expected, 1, 0).reshape((gs, sc * gs, 2)))
        self.next_row()
        self.grid(np.moveaxis(grids, 2, 1).reshape((bs * gs, sc * gs, 2)))
        self.next_row()
        bytes_view = batch.matches.view(np.uint8).reshape(bs, sc, 32, 4)
        mask = np.unpackbits(bytes_view, axis=-1, bitorder='little').astype(bool)
        mask = mask[:, :, :gs, :gs]
        self.mask(np.moveaxis(mask, 2, 1).reshape((bs * gs, sc * gs)))
        self.next_row()
        self.grid(np.moveaxis(nbs, 1, 0).reshape((ns, bs * ns, 2)))

    def task(self, task: Task):
        for sample in task.train:
            self.grid32(sample.input)

        self.separator()

        for sample in task.test:
            self.grid32(sample.input)

        self.next_row()

        for sample in task.train:
            self.grid32(sample.output)

        self.separator()

        for sample in task.test:
            self.grid32(sample.output)

        self.next_row()
        self.next_row()
        self.next_row()

        def attempt(i: int):
            for sample in itertools.chain(task.train, task.test):
                if len(sample.attempts) > i:
                    break
            else:
                return

            for sample in task.train:
                if i < len(sample.attempts):
                    self.grid32(sample.attempts[i])
                else:
                    self.dummy()

            self.separator()

            for sample in task.test:
                if i < len(sample.attempts):
                    self.grid32(sample.attempts[i])
                else:
                    self.dummy()

            self.next_row()

        attempt(0)
        attempt(1)

    def render(self) -> np.ndarray:
        spacing = self.spacing
        rows = self.rows
        row_heights = [max(img.shape[0] for img in row) if row else 0 for row in rows]

        canvas_height = sum(row_heights) + spacing * (len(rows) + 1)
        canvas_width = max(sum(img.shape[1] for img in row) + spacing * (len(row) + 1) if row else 0 for row in rows)
        if canvas_height < 1 or canvas_width < 1:
            canvas_height = canvas_width = 1

        canvas = np.full((canvas_height, canvas_width, 3), self.background_gray, np.uint8)

        y = spacing
        for row, rh in zip(rows, row_heights):
            x = spacing
            for img in row:
                ih, iw = img.shape[:2]
                canvas[y:y + ih, x:x + iw] = img[:, :, :3]
                x += iw + spacing
            y += rh + spacing

        return canvas

    def save(self, path: str):
        canvas = self.render()
        cv2.imwrite(path, canvas)

    def show(self, title: str = 'Title'):
        canvas = self.render()
        show_img_with_panning(canvas, title)

    def draw_dummy(self, gray: Optional[int] = None) -> np.ndarray:
        if gray is None:
            gray = self.background_gray
        scale = self.cell_size
        return np.full((32 * scale, 32 * scale, 3), gray, np.uint8)

    def draw_separator_nx1(self, height: int, gray: Optional[int] = None) -> np.ndarray:
        if gray is None:
            gray = self.background_gray ^ 0xaa
        scale = self.cell_size
        return np.full((height * scale, scale, 3), gray, np.uint8)

    def draw_gray(self, gray: np.ndarray) -> np.ndarray:
        s = self.cell_size
        h, w = gray.shape
        a = gray * (255 // max(h, w))
        a = a.reshape((h, 1, w, 1)).repeat(s, axis=1).repeat(s, axis=3)
        a = a.reshape((h * s, w * s, 1)).repeat(3, 2)
        h, w, _ = a.shape
        e = s - 1
        a[e:h:s, :] = 63
        a[:, e:w:s] = 63
        return a

    def draw_grid(self, grid: np.ndarray) -> np.ndarray:
        cell_size = self.cell_size
        gh, gw = grid.shape[:2]
        ah, aw = C.GRID_ATLAS_SHAPE_IN_CELLS

        has_markers = len(grid.shape) == 3
        if not has_markers:
            grid = grid.reshape((gh, gw, 1))

        canvas = np.zeros((gh, gw, cell_size, cell_size, 4), np.uint8)

        atlas = self.atlas
        empty = atlas[ah - 1, aw - 1]

        for y in range(gh):
            for x in range(gw):

                c = int(grid[y, x, 0])
                m = int(grid[y, x, 1]) if has_markers else 0

                color = empty
                if c < 10:
                    color = atlas[c, 0]
                elif c == 0xb:
                    color = np.full_like(empty, C.ARRAY_PADDING_COLOR)
                elif c == 0xe:
                    color = atlas[10, 1]

                marker = empty
                if has_markers:
                    if m < 250:
                        ms = m % 25
                        mc = m // 25
                        marker = atlas[mc, 2 + ms]
                    elif m == 0xfd:
                        marker = atlas[10, 5]
                    elif m == 0xfe:
                        marker = atlas[10, 6]

                if color is empty:
                    if marker is empty:
                        continue
                    tile = marker
                else:
                    if marker is empty:
                        tile = color
                    else:
                        tile = blend(color, marker)

                canvas[y, x] = tile

        canvas = np.swapaxes(canvas, 1, 2)
        return canvas.reshape((gh * cell_size, gw * cell_size, 4))

    def draw_grid_32x32(self, grid: np.ndarray) -> np.ndarray:
        grid_image = self.draw_grid(grid)
        s = 32 * self.cell_size
        gh, gw = grid_image.shape[:2]
        oy, ox = (s - gh) // 2, (s - gw) // 2
        image = np.full((s, s, 4), self.background_gray, np.uint8)
        image[:, :, 3] = 255
        image[oy:oy + gh, ox:ox + gw] = blend(image[oy:oy + gh, ox:ox + gw], grid_image)
        return image


def test():
    grid = np.full((32, 32, 2), 0xf, np.uint8)
    grid[:, :, 1] = 0xff

    for x in range(32):
        for y in range(30, 32):
            grid[y, x, 0] = x // 2

    for m in range(250):
        grid[m // 25, m % 25, 1] = m

    grid[28, 26] = 0xfd
    grid[28, 28] = 0xfe
    grid[28, 30] = 0xff

    renderer = Renderer()
    renderer.grid32(grid)
    renderer.show("Test")


if __name__ == '__main__':
    test()
