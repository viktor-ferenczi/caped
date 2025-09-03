import math
import os
import time
from concurrent.futures import Future, as_completed
from concurrent.futures.thread import ThreadPoolExecutor
from dataclasses import dataclass
from enum import Enum
from random import Random
from typing import Iterable, Tuple, Optional, List, Set

import numpy as np
from scipy.spatial.distance import cdist

from src.engine.api import Program, Response, Group, Rule, Cell, COLOR_EMPTY, MARKER_DELETE, MARKER_NONE, COLOR_NONE, Engine, Options, add_marker_layer, MARKER_MISSING
from src.engine.run_programs import show_response
from src.model.data import Sample


@dataclass
class HyperParameters:
    # Reproducibility
    random_seed: int = 42

    # Limits
    max_child_per_group: int = 5
    max_group_depth: int = 2
    max_genome_size: int = 12

    # Population
    population_size: int = 10000

    # Population reduction
    kill_weakest: float = 0.05

    # Crossover
    crossover_probability: float = 0.05

    # Mutation
    mutate_probability: float = 0.2
    descent_probability: float = 0.1

    # Random node generation
    add_group_probability: float = 0.2
    group_repetition_probability: float = 0.05
    rule_flag_invert: float = 0.01
    rule_flag_wrap: float = 0.01
    rule_flag_single: float = 0.01
    rule_flag_pad: float = 0.01
    rule_flag_crop: float = 0.01
    rule_flag_repeat_probability: float = 0.03
    rule_nb_size_probabilities: List[float] = (0.1, 0.6, 0.2, 0.1)
    rule_nb_cell_probabilities: List[float] = (0.1, 0.2, 0.2, 0.15, 0.1, 0.05)

    # Cost
    cost_wrong_size: float = 10.0
    cost_wrong_color: float = 1.0
    cost_marker_usage: float = 0.0
    cost_marker_distance: float = 0.1
    cost_no_markers: float = 10.0
    cost_genome_size: float = 0.0
    cost_complexity: float = 0.0


@dataclass
class GeneticRecord:
    generation_index: int
    solution_count: int
    total_diversity: float
    total_cost: float
    diversities: List[float]
    costs: List[float]
    generation: 'Generation'
    min_genome_size: int
    max_genome_size: int
    best_cost: float
    worst_cost: float


@dataclass
class StopCondition:
    min_solutions: int = 1
    max_steps: int = 1000000000
    max_duration: float = math.inf


class StopReason(Enum):
    MinSolutions = 'FoundSolutions'
    MaxDuration = 'MaxDuration'
    MaxSteps = 'MaxSteps'


class Genome(Program):

    def __init__(self, root: Group = None, solved: bool = False, complexity: int = 0):
        super().__init__(root, solved, complexity)
        self.cost: float = 0.0
        self.solved: bool = False
        self.responses: List[Response] = []

    def __hash__(self) -> int:
        return super().__hash__()

    def crossover(self, rng: Random, other: 'Genome', hyper: HyperParameters) -> 'Genome':
        # FIXME: Simplistic approach of crossing over only the direct children of the root group.
        # It may be meaningful to do cross-over inside groups deeper in the tree, but then how to match them semantically?

        sl = len(self.root.children)
        ol = len(other.root.children)

        if not sl:
            return other
        if not ol:
            return self

        sc = rng.randrange(sl)
        oc = rng.randrange(ol)

        cr = Genome()
        ch = cr.root.children
        ch.extend(self.root.children[:sc])
        ch.extend(other.root.children[oc:])

        while len(ch) > hyper.max_child_per_group:
            del ch[rng.randrange(len(ch))]

        while ch and cr.get_size() > hyper.max_genome_size:
            del ch[rng.randrange(len(ch))]

        return cr

    def mutate(self, rng: Random, hyper: HyperParameters, samples: List[Sample]):
        """ We only append to the program to mutate, then cross-over must take care of any changes to ordering,
        but that's rarely needed in practice. Most likely the program will be selected out before it got corrected
        by reordering anything.

        TODO: Here we need to use the vision model to suggest appends to the program. This is a random placeholder.

        """
        if self.get_size() >= hyper.max_genome_size:
            return

        group = self.pick_random_group_at_tail(rng, hyper)
        if len(group.children) >= hyper.max_child_per_group:
            return

        if rng.random() < hyper.add_group_probability:
            new_group = Group(children=[], permutations=[], repeat=rng.random() < hyper.group_repetition_probability)
            group.children.append(new_group)
            return

        # Colors and input_markers present on the input grid (meaningful choices)
        input_colors_set: Set[int] = set()
        input_markers_set: Set[int] = set()
        input_markers_set.add(MARKER_MISSING)
        for sample in samples:
            input = sample.input
            # noinspection PyArgumentList
            input_colors_set.update(map(int, np.unique(input[:, :, 0])))
            # noinspection PyArgumentList
            input_markers_set.update(map(int, np.unique(input[:, :, 1])))
        input_colors: List[int] = list(input_colors_set)
        input_markers: List[int] = list(input_markers_set)

        # Restricted set of output markers to choose, based on heuristics from human CAPED gameplay
        output_markers_set: Set[int] = set()
        output_markers_set.update(input_markers)
        output_markers_set.remove(MARKER_MISSING)
        output_markers_set.add(MARKER_DELETE)
        for c in input_colors_set:
            m = c * 25
            output_markers_set.update([m, m + 10, m + 14, m + 18, m + 20, m + 23, m + 24])
        output_markers_set: List[int] = list(output_markers_set)

        output_color = COLOR_NONE
        if rng.random() < 0.5:
            output_color = rng.randint(0, 10)
            if output_color == 10:
                output_color = COLOR_EMPTY

        output_marker = MARKER_NONE
        if rng.random() < 0.5:
            output_marker = rng.choice(output_markers_set)

        sizes = [1 + 2 * i for i in range(len(hyper.rule_nb_size_probabilities))]
        s: int = rng.choices(sizes, weights=hyper.rule_nb_size_probabilities, k=1)[0]

        counts = [1 + i for i in range(len(hyper.rule_nb_cell_probabilities))]
        n: int = rng.choices(counts, weights=hyper.rule_nb_cell_probabilities, k=1)[0]

        nb = np.full((s, s, 2), [COLOR_NONE, MARKER_NONE], np.uint8)
        for _ in range(n):
            nb[rng.randrange(s), rng.randrange(s), :] = [rng.choice(input_colors), rng.choice(input_markers)]

        new_rule = Rule(
            invert=rng.random() < hyper.rule_flag_invert,
            wrap=rng.random() < hyper.rule_flag_wrap,
            single=rng.random() < hyper.rule_flag_single,
            pad=rng.random() < hyper.rule_flag_pad,
            crop=rng.random() < hyper.rule_flag_crop,
            repeat=rng.random() < hyper.rule_flag_repeat_probability,
            output=Cell(color=output_color, marker=output_marker),
            neighborhood=nb,
        )
        group.children.append(new_rule)

    def pick_random_group_at_tail(self, rng: Random, hyper: HyperParameters):
        # Random descent into tail groups
        probability = hyper.descent_probability
        group = self.root
        depth = 0
        while depth < hyper.max_group_depth and group.children and isinstance(group.children[-1], Group) and rng.random() < probability:
            group = group.children[-1]
            depth += 1
        return group

    def get_size(self):
        return sum(1 for _ in self.root.iter_enabled_nodes())


class Generation:

    def __init__(self, rng: Random, hyper: HyperParameters, genomes: Iterable[Genome] = ()):
        super().__init__()
        self.rng = rng
        self.hyper = hyper

        if self.hyper.population_size != 0:
            self.population = [Genome() for _ in range(self.hyper.population_size)]
        else:
            self.population = list(genomes)

    def clone(self) -> 'Generation':
        return Generation(
            rng=self.rng,
            hyper=self.hyper,
            genomes=(genome.clone() for genome in self.population)
        )

    def eliminate_weak_genomes(self):
        self.population.sort(key=(lambda genome: genome.cost))
        kill_count = 1 + int(len(self.population) * self.hyper.kill_weakest)
        del self.population[-kill_count:]

    def split(self, at: float) -> Tuple['Generation', 'Generation']:
        self.rng.shuffle(self.population)
        cut = int(round(len(self.population) * at))
        g1 = Generation(self.rng, self.hyper, self.population[:cut])
        g2 = Generation(self.rng, self.hyper, self.population[cut:])
        return g1, g2

    def crossover(self):
        while len(self.population) < self.hyper.population_size:
            a = self.rng.choice(self.population)
            b = self.rng.choice(self.population)
            c = a.crossover(self.rng, b, self.hyper)
            if c.get_size() <= self.hyper.max_genome_size:
                self.population.append(c)
            else:
                self.population.append(Genome())

    def mutate(self, samples: List[Sample]):
        probability = self.hyper.mutate_probability
        for genome in self.population:
            if self.rng.random() < probability:
                genome.mutate(self.rng, self.hyper, samples)

    def evaluate_sequentially(self, cost_function: 'CostFunction', samples: List[Sample]) -> Set[Genome]:
        solutions: Set[Genome] = set()

        options = Options(max_iterations=4096, max_steps=1024, max_repetitions=1024, allow_recording=True)

        started = time.perf_counter()
        for genome_index, genome in enumerate(self.population):
            genome.cost = 0
            genome.solved = True
            genome.root.set_record_flags_recursively(record_change=True)
            genome.responses.clear()
            engine = Engine(genome)
            for sample_index, sample in enumerate(samples):
                response = engine.run(sample.input, options=options)
                cost = cost_function.get_cost(genome, sample, response, not genome_index and not sample_index)
                if cost is not None:
                    genome.cost += cost
                    genome.solved = False
                genome.responses.append(response)
            if genome.solved:
                solutions.add(genome)

        duration = time.perf_counter() - started
        print(f'Eval: {duration * 1e3:.3f}ms for {len(self.population)} programs')

        return solutions

    def evaluate_in_parallel(self, cost_function: 'CostFunction', samples: List[Sample], executor: ThreadPoolExecutor) -> Set[Genome]:
        solutions: Set[Genome] = set()

        options = Options(max_iterations=4096, max_steps=1024, max_repetitions=1024, allow_recording=True)

        futures: List[Future] = []
        for genome_index, genome in enumerate(self.population):
            genome.cost = 0
            genome.solved = True
            genome.root.set_record_flags_recursively(record_change=True)
            genome.responses.clear()
            engine = Engine(genome, max_batch_size=len(samples))
            metadata = [(genome_index, sample_index) for sample_index in range(len(samples))]
            futures.extend(engine.batch(executor, [sample.input for sample in samples], options=options, metadata=metadata))

        for future in as_completed(futures):
            response: Response = future.result()
            assert isinstance(response, Response)
            genome_index, sample_index = response.metadata
            genome = self.population[genome_index]
            sample = samples[sample_index]
            cost = cost_function.get_cost(genome, sample, response, not genome_index and not sample_index)
            if cost is not None:
                genome.cost += cost
                genome.solved = False
            genome.responses.append(response)

        for genome in self.population:
            if genome.solved:
                solutions.add(genome)

        return solutions


class CostFunction:

    def __init__(self, hyper: HyperParameters):
        self.hyper = hyper

    def get_cost(self, genome: Genome, sample: Sample, response: Response, show: bool = False) -> Optional[float]:
        genome.calculate_complexity()
        complexity_cost = genome.complexity * self.hyper.cost_complexity
        size_cost = genome.get_size() * self.hyper.cost_genome_size

        output = response.output
        expected = sample.output

        markers = output[:, :, 1] != MARKER_NONE

        if output.shape == expected.shape:
            wrong_colors = output[:, :, 0] != expected[:, :, 0]
            wrong_cells_cost = self.hyper.cost_wrong_color * np.count_nonzero(wrong_colors)

            if not np.any(wrong_colors):
                return None

            if np.any(markers):
                marker_positions = np.argwhere(markers)
                wrong_color_positions = np.argwhere(wrong_colors)
                distance_matrix = cdist(marker_positions, wrong_color_positions)
                avg_distance = distance_matrix.min(axis=1).mean()
            else:
                avg_distance = self.hyper.cost_no_markers

            marker_distance_cost = self.hyper.cost_marker_distance * avg_distance
        else:
            wrong_cells_cost = self.hyper.cost_wrong_size * (abs(expected.size - output.size) // 2)
            marker_distance_cost = self.hyper.cost_no_markers

        marker_usage_cost = np.sum(markers) * self.hyper.cost_marker_usage

        cost = complexity_cost + size_cost + wrong_cells_cost + marker_distance_cost + marker_usage_cost

        if show:
            print(f'cost={cost:.3f}, complexity_cost={complexity_cost:.3f}, size_cost={size_cost:.3f}, wrong_cells_cost={wrong_cells_cost:.3f}, marker_distance_cost={marker_distance_cost:.3f}, marker_usage_cost={marker_usage_cost:.3f}')

        return cost


class GeneticAlgorithm:

    def __init__(self, hyper: HyperParameters, *, record: bool = False, checkpoint: Optional[Generation] = None):
        super().__init__()
        self.hyper = hyper
        self.record = record
        self.rng = Random(hyper.random_seed)
        self.generation = Generation(self.rng, hyper) if checkpoint is None else checkpoint
        self.cost_function = CostFunction(hyper)
        self.solutions: Set[Genome] = set()
        self.records: List[GeneticRecord] = []
        self.executor = ThreadPoolExecutor(max(1, os.cpu_count() - 1))

    def run(self, samples: List[Sample], stop_condition: StopCondition = StopCondition()) -> StopReason:
        # We use the first attempt to store the output of the previous program evaluation
        samples = [
            Sample(
                # No copy() is needed, because adding the marker layer uses concatenate, which has to copy anyway
                input=add_marker_layer(sample.input),
                output=add_marker_layer(sample.output),
                attempts=[],
            )
            for sample in samples
        ]
        for sample in samples:
            sample.attempts.append(sample.input)

        deadline = time.time() + stop_condition.max_duration
        for generation_index in range(stop_condition.max_steps):
            print(f'Generation {generation_index}')
            if time.time() > deadline:
                return StopReason.MaxDuration
            self.step(samples)
            if self.record:
                genome_sizes = [g.get_size() for g in self.generation.population]
                best_cost = min(genome.cost for genome in self.generation.population)
                worst_cost = max(genome.cost for genome in self.generation.population)
                record = GeneticRecord(
                    generation_index=generation_index,
                    solution_count=len(self.solutions),
                    total_diversity=0.0,
                    total_cost=0.0,
                    diversities=[],
                    costs=[],
                    generation=self.generation.clone(),
                    min_genome_size=min(genome_sizes),
                    max_genome_size=max(genome_sizes),
                    best_cost=best_cost,
                    worst_cost=worst_cost,
                )
                self.records.append(record)
                print(record)

            if len(self.solutions) >= stop_condition.min_solutions:

                for solution in self.solutions:
                    show_response(solution.responses[0], 'SOLUTION', samples[0])

                return StopReason.MinSolutions

        return StopReason.MaxSteps

    def step(self, samples: List[Sample]):
        self.generation.eliminate_weak_genomes()
        self.generation.crossover()
        self.generation.mutate(samples)
        # solutions = self.generation.evaluate_sequentially(self.cost_function, samples)
        solutions = self.generation.evaluate_in_parallel(self.cost_function, samples, self.executor)
        self.solutions.update(solutions)
