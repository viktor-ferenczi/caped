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

export PYTHONPATH="$SCRIPT_DIR"
echo $PYTHONPATH
python -OO -u src/engine/run_programs.py
