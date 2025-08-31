#  CAP Engine for CPU with Python API

- CAP (Cellular Automata Program) Engine written in Rust (unoptimized)
- Test suite and benchmarks based on the tasks I already solved in [CAPED](https://github.com/viktor-ferenczi/caped)
- Uses its own Python virtual environment:
  - Python 3.11.11
  - Same package versions as the Kaggle notebooks at the time of writing

Requires Rust to be installed: https://rustup.rs/

Run these scripts in the `cap` folder:
- `create_venv.sh`: Creates a Python virtual environment in this same folder.
- `build_cap_engine.sh`: Builds the CAP Engine Python extension module and installs it into the Python venv.
- `run_programs.sh`: Runs CA programs solving a few ARC AGI 2 tasks. (These were produced in CAPED.)
- `run_benchmark.sh`: Runs the same CA programs without Python, prints some performance benchmarks.

**NOTE**: The code has not been optimized yet. It has a fully naive approach to rule matching, like full convolution.

The CAP Engine releases the GIL during the whole program evaluation. Capturing per-step information is optimal and lowers performance, therefore do this only during development and debugging.

The Python API currently consists of nested Python objects which can be created programmatically (self explanatory) or by loading from JSON saved or copied from CAPED. 

Currently, there is no way to edit the program directly in the memory owned by Rust. At the beginning of each program execution the whole program and the input grid is serialized and copied. If this becomes a performance issue an incremental API and opaque state in Rust code may be implemented.
