#!/bin/bash
set -euo pipefail

. "$HOME/bin/env.sh"

TODAY=$(date -I)

cd "$CAPED_SERVER_DIR"
python -OO -u caped_server.py >>"${CAPED_LOG_DIR}/${TODAY}.jsonl" 2>&1 &
