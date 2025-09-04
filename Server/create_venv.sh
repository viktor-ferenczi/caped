#!/bin/bash
set -euo pipefail

PYTHON=/usr/bin/python

if [ -d .venv ]; then
  echo "The python virtual virtual environment has already been created"
  exit 0
fi

$PYTHON -m venv .venv
. .venv/bin/activate
pip3 install --upgrade pip
pip3 install -r requirements.txt

echo 'DONE'
