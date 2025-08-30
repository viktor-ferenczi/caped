import sys
from typing import List, Tuple

import numpy as np

from src.common.utils import zoom


def show_mask(mask: np.ndarray, title='Mask'):
    show_img(mask.astype(np.uint8) * 255, title)


def show_img(image: np.ndarray, title: str = 'Grid'):
    import cv2
    try:
        cv2.imshow(title, image)
        while 1:
            key = cv2.waitKey(0)
            if key == 27:
                sys.exit(1)
            if key in (32, 13):
                break
    finally:
        cv2.destroyAllWindows()


def show_img_with_panning(image: np.ndarray, title: str = 'Grid'):
    import cv2

    view_offset = [0, 0]
    dragging = [False]
    start_pos = [0, 0]

    h, w, _ = image.shape
    win_size = (min(1920, w), min(1080, h))
    screen_size = (1920, 1080)

    def clamp_offset():
        view_offset[0] = max(0, min(view_offset[0], image.shape[1] - win_size[0]))
        view_offset[1] = max(0, min(view_offset[1], image.shape[0] - win_size[1]))

    def on_mouse(event, x, y, flags, param):
        if event == cv2.EVENT_LBUTTONDOWN:
            dragging[0] = True
            start_pos[0], start_pos[1] = x, y
        elif event == cv2.EVENT_MOUSEMOVE and dragging[0]:
            dx, dy = x - start_pos[0], y - start_pos[1]
            view_offset[0] -= dx
            view_offset[1] -= dy
            clamp_offset()
            start_pos[0], start_pos[1] = x, y
        elif event == cv2.EVENT_LBUTTONUP:
            dragging[0] = False

    cv2.namedWindow(title, cv2.WINDOW_NORMAL)
    cv2.resizeWindow(title, win_size[0], win_size[1] + 60)
    cv2.moveWindow(title, (screen_size[0] - win_size[0]) // 2, (screen_size[1] - win_size[1]) // 2)
    cv2.setMouseCallback(title, on_mouse)

    try:
        while True:
            x, y = view_offset
            display = image[y:y + win_size[1], x:x + win_size[0]]
            cv2.imshow(title, display)
            key = cv2.waitKey(20)
            if key == 27:
                sys.exit(1)
            if key in (32, 13):
                break
    finally:
        cv2.destroyAllWindows()


def vstack_images(images: List[np.ndarray]) -> np.ndarray:
    w = max(image.shape[1] for image in images)
    return np.vstack([
        np.hstack([
            image,
            np.zeros((image.shape[0], w - image.shape[1], image.shape[2]), dtype=image.dtype)
        ])
        for image in images
    ])


class DebugShow:

    def __init__(self, scale: int = 5):
        super().__init__()
        self.scale = scale
        self.images: List[np.ndarray] = []

    def image(self, image: np.ndarray, scale: int = 0):
        self.images.append(zoom(image, scale or self.scale))

    def mask(self, mask: np.ndarray, *, scale: int = 0, color: Tuple[int, int, int] = (192, 192, 192)):
        assert mask.dtype == np.bool_
        assert mask.ndim == 2
        h, w = mask.shape
        self.image(zoom(np.repeat(mask.astype(np.uint8).reshape((h, w, 1)), 3, 2) * np.array(color, np.uint8), scale or self.scale))

    def grid(self, grid, scale: int = 0):
        from src.graphics.renderer import Renderer
        renderer = Renderer(scale or self.scale)
        self.image(renderer.draw_grid_32x32(grid))

    def show(self, title='Debug'):
        if not self.images:
            return

        s = 10

        h = max(i.shape[0] for i in self.images) + s * (len(self.images) - 1)
        w = sum(i.shape[1] for i in self.images) + s * (len(self.images) - 1)

        img = np.full((h, w, 3), 64, np.uint8)

        y = 0
        x = 0
        for i in self.images:
            ih, iw = i.shape[:2]
            img[y:y + ih, x:x + iw] = i
            x += i.shape[1] + s

        show_img_with_panning(img, title)
