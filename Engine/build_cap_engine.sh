#!/bin/bash
set -euo pipefail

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

maturin develop
#maturin develop --features "debug-print"
#maturin develop --features "debug-print,trace-print"
