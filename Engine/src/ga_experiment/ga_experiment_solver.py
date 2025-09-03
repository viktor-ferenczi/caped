from typing import List

from src.framework.generic_solver import GenericSolver
from src.model.data import Sample, Task
from src.ga_experiment.genetic_algorithm import GeneticAlgorithm, StopCondition, HyperParameters


class GeneticAlgorithmExperimentSolver(GenericSolver):
    skip_already_done = False

    def is_task_enabled(self, task: Task) -> bool:
        return task.tid == '00d62c1b'

    def train(self, samples: List[Sample]):
        hyper = HyperParameters()
        ga = GeneticAlgorithm(hyper, record=True)
        ga.run(samples, StopCondition())

    def predict(self, samples: List[Sample]):
        for sample in samples:
            sample.attempts.append(sample.output)
