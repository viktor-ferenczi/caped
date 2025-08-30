import itertools
import json
import os.path
from typing import Dict, List

import numpy as np

from src.caped.engine import Program, Engine, Result, Grid, Step, Options
from src.common.constants import C
from src.model.data import TaskSet, Sample
from src.graphics.renderer import Renderer


def main():
    # List of programs by Task ID
    programs = load_programs()

    taskset = TaskSet()
    taskset.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    taskset.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)

    for tid in taskset.tasks:
        solutions = programs.get(tid)
        if not solutions:
            continue

        task = taskset[tid]
        print(f'Task {tid}:')

        options = Options(
            record_steps=True
        )

        for program_index, program in enumerate(solutions):
            engine = Engine(program)
            for sample_index, sample in enumerate(itertools.chain(task.train, task.test)):
                if C.DUMP_TEST_DATA_FOR_RUST:
                    dump_test_data(engine, tid, program_index, sample_index, sample)

                response = engine.run(sample.input, options)

                passed = False
                if response.output.shape != sample.output.shape:
                    print(f'  [{sample_index}] FAIL: Wrong output shape: actual={response.output.shape!r}, expected={sample.output.shape!r}')
                elif np.any(response.output != sample.output):
                    print(f'  [{sample_index}] FAIL: Wrong output cell values')
                else:
                    if response.result == Result.Halted:
                        print(f'  [{sample_index}] PASS')
                        passed = True
                    else:
                        print(f'  [{sample_index}] FAIL: Wrong evaluation result: {response.result}')

                if not passed:
                    show_response(tid, sample_index, sample.input, sample.output, response.output, response.steps)


def show_response(tid: str, sample_index: int, sample_input: Grid, sample_output: Grid, actual_output: Grid, steps: List[Step]):
    print(f'Recorded steps: {len(steps) if steps else 0}')
    print()

    def print_step(s: Step):
        print(f'[{s.node_index}]')
        print(f'  Permutations applied: {s.permutations_applied}')
        print(f'  Rule: {s.permuted_rule}')
        print()

    for step_index, step in enumerate(steps):
        if step.input.shape == step.output.shape and np.all(step.input == step.output):
            continue
        print(f'ERROR: Step [{step_index}] makes no change to the grid, but was still recorded as a step. This should not happen:')
        print_step(step)
        break

    print('Last 3 steps:')
    for step in steps[-3:]:
        print_step(step)

    renderer = Renderer(8, 0)

    renderer.grid32(sample_input)
    renderer.grid32(sample_output)
    renderer.grid32(actual_output)

    def render_steps(s: List[Step]):
        renderer.next_row()
        renderer.next_row()
        renderer.next_row()

        for step in steps[:50]:
            renderer.grid(step.input)
            renderer.grid(step.output)
            renderer.separator(max(step.input.shape[0], step.output.shape[0]))
            if renderer.width > 1900:
                renderer.next_row()

    print('First up to 50 steps shown')
    render_steps(steps[:50])

    if len(steps) > 50:
        print('Last up to 50 steps are also shown')
        render_steps(steps[max(50, len(steps) - 50):])

    renderer.show(f'{tid} [{sample_index}]')


def load_programs() -> Dict[str, List[Program]]:
    programs = {}
    for fn in os.listdir(C.TEST_PROGRAMS_DIR):
        if not fn.endswith('.json'):
            continue
        fp = os.path.join(C.TEST_PROGRAMS_DIR, fn)
        tid = fn.split('.', 1)[0]
        with open(fp, 'rt', encoding='ascii') as f:
            json_data = json.load(f)
        program = Program.from_json(json_data)
        programs.setdefault(tid, []).append(program)
    return programs


def dump_test_data(engine: Engine, tid: str, program_index: int, sample_index: int, sample: Sample):
    os.makedirs(C.RUST_TEST_DATA_DIR, exist_ok=True)
    base_path = os.path.join(C.RUST_TEST_DATA_DIR, f'{tid}-{program_index}-{sample_index}')
    engine.buffer.save_binary_data(base_path, sample.input, sample.output)


if __name__ == '__main__':
    main()
