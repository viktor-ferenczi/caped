#!/bin/bash
set -euo pipefail

if ! [ -e build.sh ]; then
  echo "This script must be run from the Build directory"
  exit 1
fi

RAW_GFX_DIR="../RawGfx"
ICONS_DIR="../App/Resources/Icons"
RAW_ICON="$RAW_GFX_DIR/CAPED-1024x1024.png"

# Standard sizes
magick "$RAW_ICON" -define icon:auto-resize=256,128,64,48,32,16 "$ICONS_DIR/CAPED.ico"

# Sizes for the Web export
for SZ in 144 180 256 512; do
  magick "$RAW_ICON" -resize $SZ -quality 10 -sharpen 0x1.0 "$ICONS_DIR/CAPED-${SZ}x${SZ}.png"
done
