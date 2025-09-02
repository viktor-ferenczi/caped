from typing import List

from src.framework.generic_main import main, GenericMain
from src.framework.generic_solver import GenericSolver
from src.model.data import Sample


class ExampleSolver(GenericSolver):

    def train(self, samples: List[Sample]):
        pass

    def predict(self, samples: List[Sample]):
        for sample in samples:
            sample.attempts.append(sample.output)


if __name__ == '__main__':
    main(GenericMain, ExampleSolver)
