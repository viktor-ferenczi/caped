- CAP (Cellular Automata Program) Engine written in Rust
- Test suite and benchmarks based on the tasks I already solved in [CAPED](https://github.com/viktor-ferenczi/caped)
- Uses its own Python virtual environment:
  - Python 3.11.11
  - Same package versions as the Kaggle notebooks at the time of writing

Requires Rust to be installed: https://rustup.rs/

Run these scripts in the `cap` folder:
- `create_venv.sh`: Creates a Python virtual environment in this same folder.
- `build_cap_engine.sh`: Builds the CAP Engine Python extension module and installs it into the Python venv.
- `run_programs.sh`: Runs CA programs solving a few ARC AGI 2 tasks. (These were produced in CAPED.)
- `run_benchmark.sh`: Runs the test suite and the same programs without Python, prints performance benchmarks.

The `run_programs.sh` script runs the Python test suite, which exports raw task and program data. This data is then loaded by the Rust test case and benchmark. Therefore, the Python script has to be run first.

The CAP Engine releases the GIL during the whole program evaluation. Recording per-step information lowers performance, therefore do this only during development, debugging or you need to log/display that information. The recording needs to be enabled both in the run options and at a per-rule level. This allows for capturing specific nodes and having only very minimal performance impact on the rest of the program. This mode is especially useful for the UI use case.

The Python API currently consists of nested Python objects which can be created programmatically (self explanatory) or by loading from JSON saved or copied from CAPED. The objects can also save back into JSON accepted by CAPED.
