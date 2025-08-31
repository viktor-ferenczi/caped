#!/bin/bash
set -euo pipefail

PYTHON=/home/viktor/.pyenv/versions/3.11.11/bin/python
EXPECTED_PYTHON_VERSION="Python 3.11.11"

if [ -d .venv ]; then
  echo "The python virtual virtual environment has already been created"
  exit 0
fi

# Kaggle notebook compatible Python version
if ! [ -e "$PYTHON" ] || [ "$($PYTHON --version)" != "$EXPECTED_PYTHON_VERSION" ]; then
  echo "Missing Python 3.11.11. Update the PYTHON variable in this script: $0"
  echo "Attempted path: $PYTHON"
fi

$PYTHON -m venv .venv
. .venv/bin/activate
pip3 install --upgrade pip
pip3 install -r requirements.txt

echo 'DONE'
