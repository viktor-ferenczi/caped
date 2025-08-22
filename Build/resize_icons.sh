#!/bin/bash
set -euo pipefail

if ! [ -e .gitignore ]; then
  echo "This script must be run from the Git working directory"
  exit 1
fi

cd "App/Resources/Icons"

# Standard sizes
magick CAPED.png -define icon:auto-resize=256,128,64,48,32,16 CAPED.ico

# Sizes for the Web export
for SZ in 144 180 512; do
  magick CAPED.png -resize $SZ -quality 10 "CAPED-${SZ}x${SZ}.png"
done
