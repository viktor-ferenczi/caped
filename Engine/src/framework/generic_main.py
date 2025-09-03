import os.path
import sys
import traceback
from typing import Optional, Iterable, Type

import numpy as np

from src.common.constants import C
from src.common.utils import is_debugger_active
from src.framework.generic_solver import GenericSolver
from src.model.data import TaskSet
from src.graphics.renderer import Renderer


class GenericMain:

    def __init__(self, solver_cls: Type, tasks: TaskSet):
        assert issubclass(solver_cls, GenericSolver)
        assert isinstance(tasks, TaskSet)
        self.solver_cls = solver_cls
        self.tasks = tasks
        self.solved = 0
        self.failed = 0

    @property
    def total(self) -> int:
        return self.solved + self.failed

    def solve_all(self, iter_task_ids: Optional[Iterable[str]] = None):
        os.makedirs(C.IMAGE_DIR, exist_ok=True)

        if iter_task_ids is None:
            iter_task_ids = self.tasks.tasks

        exceptions_to_catch = () if is_debugger_active() else (Exception,)

        for tid in iter_task_ids:
            task = self.tasks[tid]

            path = os.path.join(C.IMAGE_DIR, f'{tid}')
            if self.solver_cls.skip_already_done and os.path.exists(f'{path}.1'):
                print(f'Task {tid}: SKIP (already done)')
                continue

            for suffix in ('0', '1', 'train.png', 'test.png', 'final.png'):
                if os.path.exists(f'{path}.{suffix}'):
                    os.remove(f'{path}.{suffix}')

            solver = self.solver_cls(task, path)
            if not solver.is_task_enabled(task):
                continue

            print(f'Task {tid}:')
            try:
                solver.solve()
            except exceptions_to_catch:
                self.failed += 1
                print(f'Task {tid}: ERROR')
                print('-' * 50)
                traceback.print_exc(file=sys.stdout)
                with open(f'{path}.0', 'w') as f:
                    traceback.print_exc(file=f)
                continue
            else:
                self.solved += 1

                samples = task.train + task.test
                total = len(samples)
                good = sum(bool(any(np.all(attempt == sample.output) for attempt in sample.attempts)) for sample in samples)
                ok = good == total
                result = f'OK {good}/{total}' if ok else f'FAIL {good}/{total}'
                print(f'Task {tid}: {result}')
                with open(f'{path}.{1 if ok else 0}', 'w') as f:
                    print(result, file=f)

                renderer = Renderer(5, 0)
                renderer.task(task)
                renderer.show(tid)
                renderer.save(f'{path}.final.png')

            print('=' * 50)
            print()


def main(main_cls: Type = GenericMain, solver_cls: Type = GenericSolver, iter_task_ids: Optional[Iterable[str]] = None):
    assert issubclass(main_cls, GenericMain)
    assert issubclass(solver_cls, GenericSolver)
    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    tasks.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)
    gm = main_cls(solver_cls, tasks)
    gm.solve_all(iter_task_ids)
    print(f'Solved: {gm.solved}')
    print(f'Failed: {gm.failed}')
    print(f'Total: {gm.total}')


if __name__ == '__main__':
    main()
