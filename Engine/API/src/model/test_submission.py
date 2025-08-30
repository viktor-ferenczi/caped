import itertools
import os

from src.common.constants import C
from src.model.data import TaskSet


def main():
    tasks = TaskSet()
    tasks.load_kaggle_challenges(C.KAGGLE_TEST_CHALLENGES_PATH)

    for task in tasks.iter_sorted_tasks():
        for sample in itertools.chain(task.train, task.test):
            sample.attempts.append(sample.input)
            sample.attempts.append(sample.input * 0)

    os.makedirs(C.OUTPUT_DIR, exist_ok=True)
    tasks.save_attempts(C.KAGGLE_TEST_SUBMISSION_PATH)


if __name__ == '__main__':
    main()
