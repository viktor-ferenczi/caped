import itertools
from dataclasses import dataclass
from enum import Enum
from typing import Dict, Optional, List, Iterator, Tuple

import numpy as np

from src.common.utils import load_json, save_json, grid_to_json

Grid = np.ndarray


class SizeKind(Enum):
    Same = 1
    Fixed = 2
    Varying = 3


class ColorKind(Enum):
    Same = 1
    Fixed = 2
    Subset = 3
    Varying = 4


@dataclass
class Sample:
    input: Grid
    output: Optional[Grid]
    attempts: List[Grid]

    @classmethod
    def from_dict(cls, d: dict) -> "Sample":
        return cls(
            input=np.array(d["input"], np.uint8),
            output=np.array(d["output"], np.uint8) if "output" in d else None,
            attempts=[],
        )

    def clone(self) -> 'Sample':
        return self.__class__(
            input=self.input.copy(),
            output=None if self.output is None else self.output.copy(),
            attempts=[attempt.copy() for attempt in self.attempts],
        )


@dataclass
class Task:
    tid: str
    train: List[Sample]
    test: List[Sample]

    @classmethod
    def from_dict(cls, tid: str, d: dict) -> "Task":
        return cls(
            tid=tid,
            train=list(map(Sample.from_dict, d["train"])),
            test=list(map(Sample.from_dict, d["test"])),
        )

    @property
    def playground_url(self):
        return f'https://arcprize.org/play?task={self.tid}'

    __cache_color_kind: Optional[ColorKind] = None
    __cache_size_kind: Optional[SizeKind] = None

    @property
    def color_kind(self) -> ColorKind:
        if self.__cache_color_kind is None:
            self.__cache_color_kind = self.__detect_color_kind()
        return self.__cache_color_kind

    @property
    def size_kind(self) -> SizeKind:
        if self.__cache_size_kind is None:
            self.__cache_size_kind = self.__detect_size_kind()
        return self.__cache_size_kind

    def __detect_size_kind(self) -> SizeKind:
        input_sizes: List[Tuple[int, ...]] = []
        output_sizes: List[Tuple[int, ...]] = []
        for sample in self.train + self.test:
            input_sizes.append(sample.input.shape)
            output_sizes.append(sample.output.shape)

        if all(i == o for i, o in zip(input_sizes, output_sizes)):
            return SizeKind.Same

        if len(set(input_sizes)) == 1 and len(set(output_sizes)) == 1:
            return SizeKind.Fixed

        return SizeKind.Varying

    def __detect_color_kind(self) -> ColorKind:
        input_colors: List[Tuple[int, ...]] = []
        output_colors: List[Tuple[int, ...]] = []
        for sample in itertools.chain(self.train, self.test):
            input_colors.append(tuple(sorted(np.unique(sample.input))))
            output_colors.append(tuple(sorted(np.unique(sample.output))))

        if all(i == o for i, o in zip(input_colors, output_colors)):
            return ColorKind.Same

        if all(not (set(o) - set(i)) for i, o in zip(input_colors, output_colors)):
            return ColorKind.Subset

        if len(set(input_colors)) == 1 and len(set(output_colors)) == 1:
            return ColorKind.Fixed

        return ColorKind.Varying


class TaskSet:
    def __init__(self):
        self.tasks: Dict[str, Task] = {}

    def __iter__(self) -> Iterator[Task]:
        return iter(self.tasks.values())

    def __len__(self) -> int:
        return len(self.tasks)

    def __getitem__(self, tid: str) -> Task:
        return self.tasks[tid]

    def get(self, tid: str) -> Optional[Task]:
        return self.tasks.get(tid)

    def load_github_tasks(self, path: str):
        with open(f'{path}.txt', 'rt', encoding='ascii') as f:
            for tid in f:
                tid = tid.strip()
                if not tid:
                    continue
                data = load_json(f'{path}/{tid}.json')
                self.tasks[tid] = Task.from_dict(tid, data)

    def load_kaggle_challenges(self, path: str):
        data = load_json(path)
        self.tasks.update(
            (tid, Task.from_dict(tid, task))
            for tid, task in data.items()
        )

    def load_kaggle_solutions(self, path: str):
        data = load_json(path)
        for tid, outputs in data.items():
            assert tid in self.tasks, "Call load_kaggle_challenges() before load_kaggle_solutions()"
            for sample, output in zip(self.tasks[tid].test, outputs):
                sample.output = np.array(output, np.uint8)

    def save_attempts(self, path: str):
        if not self.__verify_attempts_present():
            raise ValueError('Each sample must have two attempts')
        data = {
            tid: [
                dict(
                    attempt_1=grid_to_json(sample.attempts[0]),
                    attempt_2=grid_to_json(sample.attempts[1]),
                )
                for sample in task.test
            ]
            for tid, task in self.tasks.items()
        }
        save_json(path, data)

    def __verify_attempts_present(self) -> bool:
        for task in self.tasks.values():
            for sample in task.test:
                if len(sample.attempts) != 2:
                    return False
        return True

    def iter_sorted_tasks(self) -> Iterator[Task]:
        yield from sorted(self.tasks.values(), key=lambda task: task.tid)
