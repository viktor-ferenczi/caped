import os.path
import time

import numpy as np

from src.common.constants import C
from src.engine.api import Rule, COLOR_NONE, MARKER_NONE, Batch, center_in_array, BatchOptions, prepare_for_array
from src.graphics.renderer import Renderer
from src.model.data import TaskSet, Sample, Task

SHOW = True


def test_batch():
    task = load_task()
    options = BatchOptions(batch_size=2, max_grid_size=16, max_nb_size=5)
    batch = Batch(task.train, options)
    populate_test_batch(batch, task.train)
    batch.run()

    if SHOW:
        renderer = Renderer()
        renderer.batch(batch)
        renderer.show('Expected, grids, matches, neighborhoods')
        print('Costs:')
        print(batch.costs)


def test_batch_benchmark():
    task = load_task()
    options = BatchOptions(batch_size=1024, max_grid_size=16, max_nb_size=5)
    batch = Batch(task.train, options)
    populate_test_batch(batch, task.train)

    # Warmup
    batch.run()

    count = 0
    started = time.perf_counter()
    while 1:
        duration = time.perf_counter() - started
        if duration > 5.0:
            break
        batch.run()
        count += 1

    text = f"""
Task: {task.tid}

Benchmark:
- {duration / count * 1e3 :.3f}ms/iteration
- {int(count * batch.batch_size / duration)} rules/s

Array shapes and sizes:
- grids: {batch.grids.shape} [{batch.grids.size}] of {batch.grids.dtype}
- expected: {batch.expected.shape} [{batch.expected.size}] of {batch.expected.dtype}
- rules: {batch.rules.shape} [{batch.rules.size}] of {batch.rules.dtype}
- nbs: {batch.nbs.shape} [{batch.nbs.size}] of {batch.nbs.dtype}
- matches: {batch.matches.shape} [{batch.matches.size}] of {batch.matches.dtype}
- costs: {batch.costs.shape} [{batch.costs.size}] of {batch.costs.dtype}
"""

    print(text)

    with open(os.path.join(C.BASE_DIR, 'cpu', 'batch_benchmark.txt'), 'wt') as f:
        f.write(text)


def load_task() -> Task:
    taskset = TaskSet()
    taskset.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    taskset.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)
    # '0520fde7'
    return taskset['55059096']


def populate_test_batch(batch: Batch, samples: list[Sample]):
    for si, sample in enumerate(samples):
        sample_input = prepare_for_array(sample.input)
        sample_output = prepare_for_array(sample.output)
        center_in_array(batch.expected[si], sample_output)
        for bi in range(batch.batch_size):
            center_in_array(batch.grids[bi, si], sample_input)

    for bi in range(batch.batch_size):
        nh, nw = 3, 3
        nb = np.full((nh, nw, 2), (COLOR_NONE, MARKER_NONE), np.uint8)
        nb[1, 1, 0] = 0
        nb[1, 0, 0] = 3
        rule = Rule()
        rule.output.marker = (5 * 25 + 24 - bi) % 250
        rule.neighborhood = nb
        batch.rules[bi] = (rule.get_flags() << 16) | rule.output.as_uint16()
        center_in_array(batch.nbs[bi], prepare_for_array(rule.neighborhood))


if __name__ == "__main__":
    test_batch()
    print("ALL PASSED")
