#!/bin/bash
set -euo pipefail

SCRIPT_DIR=$(dirname "$0")
cd "$SCRIPT_DIR"
SCRIPT_DIR=$(pwd)

cd cpu

echo "Running tests:"
cargo test -- --skip test_benchmark_programs

echo "Running benchmark:"
cargo test test_benchmark_programs -- --nocapture

echo 'DONE'
