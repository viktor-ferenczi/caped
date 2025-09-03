import itertools
import json
import os.path
import time
from concurrent.futures import as_completed
from concurrent.futures.thread import ThreadPoolExecutor
from typing import Dict, List, Optional

import numpy as np

from src.engine.api import Program, Engine, Result, Grid, Record, Options, Response, Flag, add_marker_layer
from src.common.constants import C
from src.model.data import TaskSet, Sample, Task
from src.graphics.renderer import Renderer

MAX_ITERATIONS_TO_SHOW = 20


def main():
    # List of programs by Task ID
    programs = load_programs()

    taskset = TaskSet()
    taskset.load_kaggle_challenges(C.KAGGLE_TRAINING_CHALLENGES_PATH)
    taskset.load_kaggle_solutions(C.KAGGLE_TRAINING_SOLUTIONS_PATH)

    executor = ThreadPoolExecutor(os.cpu_count())

    for tid in taskset.tasks:
        solutions = programs.get(tid)
        if not solutions:
            continue

        task = taskset[tid]
        print(f'Task {tid}:')
        print()
        for program_index, program in enumerate(solutions):

            test_json_serialization(program)
            test_complexity_calculation(program)

            program.root.set_record_flags_recursively(record_change=True)

            if C.DUMP_TEST_DATA_FOR_RUST:
                for sample_index, sample in enumerate(itertools.chain(task.train, task.test)):
                    engine = Engine(program)
                    dump_test_data(engine, tid, program_index, sample_index, sample)

            # Warmup
            Engine(program)
            started = time.perf_counter()
            engine = Engine(program)
            duration = time.perf_counter() - started
            print(f'Program loading: {duration * 1e3:.3f}ms')
            print()
            del engine

            print('Sequential:')
            if run_program(program, task, True):
                run_program(program, task, False)
                print()
                print('Parallel:')
                run_program_in_parallel(program, task, executor, True)
                run_program_in_parallel(program, task, executor, False)
        print()
        print('======')
        print()


def test_json_serialization(program: Program):
    program_json = program.to_json()
    restored = Program.from_json(program_json)
    assert program == restored
    assert restored.to_json() == program_json


def test_complexity_calculation(program: Program):
    caped_complexity = program.complexity
    program.calculate_complexity()
    assert caped_complexity == program.complexity, f"Wrong complexity calculation: CAPED {caped_complexity} != {program.complexity} Python"


def run_program(program: Program, task: Task, record: bool):
    good = True
    engine = Engine(program)
    for sample_index, sample in enumerate(itertools.chain(task.train, task.test)):
        options = Options(allow_recording=record)
        response = engine.run(sample.input, options=options, metadata=sample_index)
        assert response.metadata == sample_index

        output_is_good = False
        if response.output.shape[:2] != sample.output.shape:
            print(f'  [{sample_index}] FAILED: Wrong output shape: actual={response.output.shape[:2]!r}, expected={sample.output.shape!r}')
        elif np.any(response.output[:, :, 0] != sample.output):
            print(f'  [{sample_index}] FAILED: Wrong output cell values')
        else:
            output_is_good = True
            if response.result == Result.Halted:
                if record:
                    print(f'  [{sample_index}] PASSED with recording in {response.duration * 1e3:.3f}ms')
                else:
                    print(f'  [{sample_index}] PASSED without recording in {response.duration * 1e3:.3f}ms')
            else:
                print(f'  [{sample_index}] FAILED: Wrong evaluation result: {response.result}')

        if record and not output_is_good:
            show_response(response, f'{task.tid} [{sample_index}]:', sample)

        good = good and output_is_good

    return good


def run_program_in_parallel(program: Program, task: Task, executor: ThreadPoolExecutor, record: bool):
    options = Options(allow_recording=record)
    inputs = [sample.input for sample in itertools.chain(task.train, task.test)]
    outputs = [sample.output for sample in itertools.chain(task.train, task.test)]
    engine = Engine(program, len(inputs))

    started = time.perf_counter()
    iter_futures = engine.batch(executor, inputs, options=options, metadata=outputs)
    responses = [future.result() for future in as_completed(iter_futures)]
    duration = time.perf_counter() - started
    print(f'  Processed {len(inputs)} samples in {duration * 1e3:.3f}ms: {duration * 1e3 / len(inputs):.3f}ms/sample')

    for response in responses:
        assert isinstance(response, Response)
        assert isinstance(response.metadata, np.ndarray)
        output = response.metadata
        if response.output.shape != output.shape:
            print(f'  - FAILED: Wrong output shape: actual={response.output.shape!r}, expected={output.shape!r}')
        elif np.any(response.output != output):
            print(f'  - FAILED: Wrong output cell values')
        else:
            if response.result == Result.Halted:
                if record:
                    print(f'  - PASSED with recording in {response.duration * 1e3:.3f}ms')
                else:
                    print(f'  - PASSED without recording in {response.duration * 1e3:.3f}ms')
            else:
                print(f'  - FAILED: Wrong evaluation result: {response.result}')


def show_response(response: Response, title: str = 'CAP Engine Response', sample: Optional[Sample] = None):
    print(f'Duration: {response.duration * 1e3:.3f}ms')
    print(f'Performance: {response.duration * 1e6 / max(1, response.iteration_count):.3f}µs / iteration')
    print(f'Iterations: {response.iteration_count}')
    print(f'Changes: {response.change_count}')

    recording = response.recording or ()
    print(f'Recorded: {len(recording)} iterations')

    for record in recording:
        if not record.resized:
            if record.input.shape != record.output.shape:
                print(f"ERROR [{record.iteration_index}]: The size of the input and output grids must be the same if there has been no padding, nor cropping done; input: {record.input.shape}, output: {record.output.shape}")
            elif record.changed and np.all(record.input == record.output):
                print(f"ERROR [{record.iteration_index}]: The change was recorded, but the input and output grids have the same contents")
            elif not record.changed and np.any(record.input != record.output):
                print(f"ERROR [{record.iteration_index}]: The change was NOT recorded, but the input and output grids differ in contents")

    if recording:
        print('Last recorded iteration:')
        print()
        print(recording[-1])

    renderer = Renderer(8, 0)

    renderer.grid32(add_marker_layer(sample.input))
    renderer.grid32(add_marker_layer(sample.output))
    renderer.grid32(response.output)

    def render_iterations(record_list: List[Record]):
        renderer.next_row()
        renderer.next_row()
        renderer.next_row()

        for r in record_list:
            renderer.grid(r.input)
            renderer.grid(r.output)
            if renderer.width > 1900:
                renderer.pop()
                renderer.pop()
                renderer.next_row()
                renderer.grid(r.input)
                renderer.grid(r.output)
            else:
                renderer.separator(max(r.input.shape[0], r.output.shape[0]))

    limit = MAX_ITERATIONS_TO_SHOW
    print(f'First up to {limit} steps shown')
    render_iterations(recording[:limit])
    if len(recording) > limit:
        print(f'Last up to {limit} steps are also shown')
        render_iterations(recording[max(limit, len(recording) - limit):])

    renderer.show(title)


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
