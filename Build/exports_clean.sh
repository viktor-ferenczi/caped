#!/bin/bash
set -euo pipefail

BUILD_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$BUILD_DIR/.."

cd "$PROJECT_DIR/App/Export"

for PN in Linux Mac Web Windows; do
  if [ -d $PN ]; then
    rm -f $PN/*
  fi
done

echo 'DONE'
