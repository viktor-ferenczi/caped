#!/bin/bash
set -euo pipefail

# true: Release build, maximum performance
# false: Debug build, meaningful backtraces from Rust
RELEASE=true

if ! which rustc; then
    echo "You need Rust installed to build this module: https://rustup.rs/"
    exit 1
fi

if ! [ -d .venv ]; then
    echo "Run create_venv.sh first"
    exit 1
fi

. .venv/bin/activate
cd cpu

# Extra cleanup, should it be needed
#pip uninstall -y cap_engine
#cargo clean

if $RELEASE; then
  export RUSTFLAGS="-C target-cpu=native"
  maturin build --release -o target/wheels
  pip install --force-reinstall target/wheels/cap_engine-*.whl
else
  maturin develop
  #maturin develop --features "debug-print"
  #maturin develop --features "debug-print,trace-print"
fi
