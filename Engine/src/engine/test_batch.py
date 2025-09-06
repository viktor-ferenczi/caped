import time

import numpy as np

from src.common.constants import C
from src.common.utils import pad
from src.engine.api import add_marker_layer, Rule, COLOR_NONE, MARKER_NONE, Batch, ARRAY_PADDING, Options
from src.graphics.renderer import Renderer
from src.model.data import TaskSet, Sample, Task

SHOW = True


def test_batch():
    task = load_task()
    batch = Batch(task.train, 2, 2, 16, 5)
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
    batch = Batch(task.train, 1024, 2, 16, 5)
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

    print()
    print(f'{duration / count * 1e3 :.3f}ms / iteration')
    print(f'{int(count * batch.batch_size / duration)} programs/s')
    print()
    print('Array shapes and sizes:')
    print()
    print(f'grids.shape: {batch.grids.shape}, size: {batch.grids.size}')
    print(f'expected.shape: {batch.expected.shape}, size: {batch.expected.size}')
    print(f'rules.shape: {batch.rules.shape}, size: {batch.rules.size}')
    print(f'nbs.shape: {batch.nbs.shape}, size: {batch.nbs.size}')
    print(f'matches.shape: {batch.matches.shape}, size: {batch.matches.size}')
    print(f'costs.shape: {batch.costs.shape}, size: {batch.costs.size}')


def load_task() -> Task:
    taskset = TaskSet()
    taskset.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    taskset.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)
    # '0520fde7'
    return taskset['55059096']


def populate_test_batch(batch: Batch, samples: list[Sample]):
    gs = batch.max_grid_size
    ns = batch.max_nb_size

    for si, sample in enumerate(samples):
        inp = add_marker_layer(sample.input)
        exp = add_marker_layer(sample.output)

        batch.expected[si] = pad(exp, (gs, gs, 2), (0, 0), ARRAY_PADDING)

        for bi in range(batch.batch_size):
            batch.grids[bi, si] = pad(inp, (gs, gs, 2), (0, 0), ARRAY_PADDING)

    for bi in range(batch.batch_size):
        for ri in range(batch.rule_count):
            nh, nw = 3, 3
            nb = np.full((nh, nw, 2), (COLOR_NONE, MARKER_NONE), np.uint8)
            nb[1, 1, 0] = 0
            nb[1, 0, 0] = 3
            rule = Rule()
            rule.output.marker = (5 * 25 + 24 - bi) % 250
            rule.neighborhood = nb
            batch.rules[bi, ri] = (rule.get_flags() << 16) | rule.output.as_uint16()
            batch.nbs[bi, ri] = pad(rule.neighborhood, (ns, ns, 2), ((ns - nh) // 2, (ns - nw) // 2), ARRAY_PADDING)


if __name__ == "__main__":
    test_batch()
    print("ALL PASSED")
