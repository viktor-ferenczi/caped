import itertools
import os.path

import cv2
import numpy as np

from src.common.constants import C
from src.graphics.renderer import Renderer
from src.model.data import TaskSet


def scale(a: np.ndarray, n: int) -> np.ndarray:
    h, w = a.shape
    repeated = np.repeat(np.repeat(a.reshape((h, w, 1, 1)), n, axis=2), n, axis=3)
    return np.moveaxis(repeated, 2, 1).reshape((h * n, w * n))


def main():
    os.makedirs(C.DATA_DIR, exist_ok=True)

    taskset = TaskSet()
    taskset.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    taskset.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)

    tid = '009d5c81'
    task = taskset.get(tid)

    renderer = Renderer(cell_size=1)

    for i, sample in enumerate(itertools.chain(task.train, task.test)):

        input = scale(sample.input, 16)
        output = scale(sample.output, 16)

        cv2.imwrite(os.path.join(C.DATA_DIR, f'{tid}.{i}.input.x16.png'), renderer.draw_grid(input))
        cv2.imwrite(os.path.join(C.DATA_DIR, f'{tid}.{i}.output.x16.png'), renderer.draw_grid(output))

    renderer.grid(input)
    renderer.grid(output)
    renderer.show('Upscaled by 16')


if __name__ == '__main__':
    main()
