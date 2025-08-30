#!/bin/bash

set -euo pipefail
. .venv/bin/activate
cd CPU

#maturin develop
#maturin develop --features "debug-print"
maturin develop --features "debug-print,trace-print"
