#!/bin/bash

BUILD_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$BUILD_DIR/.."

cd "$PROJECT_DIR" || exit 2
test -e .git
test -e .gitignore
test -d App

if [ -d .venv ]; then
  source .venv/bin/activate
else
  test -e "requirements.txt"
  python -m venv .venv
  source .venv/bin/activate
  pip install -r requirements.txt
fi

# TBD: Download the magick binary or provide it via the Docker image
# TBD: Download Godot or provide it via the Docker image

cd "$BUILD_DIR" || exit 2

# Resources
bash resize_icons.sh
python -OO -u draw_icons.py
python -OO -u draw_grid_cells.py

# TBD: Pipeline build and export with Godot
# TBD: Upload the exported binaries to the server
