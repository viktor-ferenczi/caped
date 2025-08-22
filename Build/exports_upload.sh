#!/bin/bash
set -euo pipefail

BUILD_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$BUILD_DIR/.."

cd "$PROJECT_DIR/App/Export"

rsync -av Web/* fviktor@www.ferenczi.eu:~/caped.ferenczi.eu/

for PN in Windows Linux Mac; do
  if [ -d $PN ]; then
    rsync -av $PN/* fviktor@www.ferenczi.eu:~/caped.ferenczi.eu/download/$PN/
  fi
done

echo 'DONE'
