#!/bin/bash
set -euo pipefail

BUILD_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$BUILD_DIR/.."

cd "$PROJECT_DIR/App/Export"

# Provide pre-compressed files for Apache2 to serve directly
echo "Compressing"
cd Web
for EXT in wasm pck js; do
  rm -f CAPED.$EXT.gz 2>/dev/null || true
  rm -f CAPED.$EXT.br 2>/dev/null || true
  gzip -k -9 CAPED.$EXT
  brotli -q 11 CAPED.$EXT
done
cd ..

# Sync to server
echo "Uploading"
rsync -av Web/* fviktor@www.ferenczi.eu:~/caped.ferenczi.eu/

# Downloadable binaries
# The https://ferenczi.itch.io/caped page refers to them directly!
for PN in Windows Linux Mac; do
  if [ -d $PN ]; then
    rsync -av $PN/* fviktor@www.ferenczi.eu:~/caped.ferenczi.eu/download/$PN/
  fi
done

echo 'DONE'
