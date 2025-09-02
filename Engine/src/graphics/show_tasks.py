import itertools
from typing import Iterable, Callable, List

import numpy as np

from src.common.constants import C
from src.model.data import TaskSet, Task, Sample
from src.graphics.renderer import Renderer


def show_tasks(prefix: str, tasks: TaskSet, *, single: bool = False) -> None:
    print(f'{prefix}, train sample counts:\n{count_samples_per_task(tasks, lambda t: len(t.train))}\n')
    print(f'{prefix}, test sample counts:\n{count_samples_per_task(tasks, lambda t: len(t.test))}\n')
    print()

    print(f'{prefix}, samples fitting 14x14: {count_samples_fitting_specific_size(tasks, 14)}\n')
    print()

    for task in tasks:
        print(task.tid)
        renderer = Renderer()
        renderer.task(task)
        renderer.show(f'{prefix} {task.tid}')
        if single:
            break


def count_samples_per_task(tasks: Iterable[Task], counter: Callable[[Task], int]) -> np.ndarray:
    counts = np.bincount(np.array(list(map(counter, tasks)), np.uint8))
    lengths = np.arange(counts.size, dtype=np.uint8)
    return np.array([lengths, counts]).T


def count_samples_fitting_specific_size(tasks: Iterable[Task], max_size=14):
    def is_sample_fit(s: Sample) -> bool:
        ih, iw = s.input.shape
        oh, ow = s.output.shape
        return iw <= max_size and ih <= max_size and ow <= max_size and oh <= max_size

    return sum((1 if all(is_sample_fit(sample) for sample in itertools.chain(task.train, task.test)) else 0) for task in tasks)


def main(*, single: bool = False) -> None:
    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    tasks.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)
    show_tasks('Kaggle Training set', tasks, single=single)

    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_EVALUATION_CHALLENGES_PATH)
    tasks.load_kaggle_solutions(C.KAGGLE_EVALUATION_SOLUTIONS_PATH)
    show_tasks('Kaggle Evaluation set', tasks, single=single)


if __name__ == '__main__':
    main(single=True)
