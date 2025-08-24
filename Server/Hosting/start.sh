#!/bin/bash
set -euo pipefail

cd ~/
source .venv/bin/activate

. "$HOME/bin/env.sh"

TODAY=$(date -I)

cd "$CAPED_SERVER_DIR"
python3.12 -OO -u caped_server.py >>"${CAPED_LOG_DIR}/${TODAY}.jsonl" 2>&1 &
