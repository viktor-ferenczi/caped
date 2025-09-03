from typing import List

from src.model.data import Task, Sample


class GenericSolver:
    skip_already_done: bool = True

    def __init__(self, task: Task, path: str):
        self.task = task
        self.path = path

    def is_task_enabled(self, task: Task) -> bool:
        return True

    def solve(self):
        self.train(self.task.train)
        self.predict(self.task.train)
        self.predict(self.task.test)

    def train(self, samples: List[Sample]):
        raise NotImplementedError()

    def predict(self, samples: List[Sample]):
        raise NotImplementedError()
