#!/bin/bash
set -euo pipefail

SCRIPT_DIR=$(dirname "$0")
cd "$SCRIPT_DIR"
SCRIPT_DIR=$(pwd)

if ! [ -d .venv ]; then
  echo "Run create_venv.sh and build_cap_engine.sh first!"
  exit 1
fi

. .venv/bin/activate

API_ROOT="$SCRIPT_DIR/api"
cd "$API_ROOT"

export PYTHONPATH="$API_ROOT"
echo $PYTHONPATH
python -OO -u src/engine/run_programs.py
