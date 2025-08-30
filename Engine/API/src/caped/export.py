import json
import os
from enum import Enum
from typing import List, Dict

from src.common.constants import C
from src.common.utils import pretty_format_grid
from src.model.data import TaskSet, Sample


class ProgramKind(Enum):
    Missing = 1
    Failed = 2
    Worked = 3


def main() -> None:
    os.makedirs(C.CAPED_DATA_DIR, exist_ok=True)

    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    tasks.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)
    export(tasks, os.path.join(C.CAPED_DATA_DIR, 'kaggle_training.caped.json'), 'Kaggle Training')

    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_EVALUATION_CHALLENGES_PATH)
    tasks.load_kaggle_solutions(C.KAGGLE_EVALUATION_SOLUTIONS_PATH)
    export(tasks, os.path.join(C.CAPED_DATA_DIR, 'kaggle_evaluation.caped.json'), 'Kaggle Evaluation')


def export(tasks: TaskSet, path: str, title: str):
    with open(path, 'w') as f:
        data = dict(
            title=title,
            tasks=[
                dict(
                    application="CAPED",
                    format_version='caped-0.1',
                    type="Task",
                    tid=task.tid,
                    size_kind=task.size_kind.value,
                    color_kind=task.color_kind.value,
                    program_kind=ProgramKind.Missing.value,
                    train_samples=pretty_format_samples(task.train),
                    test_samples=pretty_format_samples(task.test),
                    program=None,
                )
                for task in tasks.iter_sorted_tasks()
            ],
        )
        json.dump(data, f, indent=2)


def pretty_format_samples(samples: List[Sample]) -> List[Dict]:
    return [
        dict(
            input=pretty_format_grid(sample.input),
            output=pretty_format_grid(sample.output),
        )
        for sample in samples
    ]


if __name__ == '__main__':
    main()
