#!/bin/bash

# Standard sizes
magick CAPED.png -define icon:auto-resize=256,128,64,48,32,16 CAPED.ico

# Sizes for the Web export
for SS in 144 180 512; do
  magick CAPED.png -define icon:auto-resize=$SS "CAPED-${SS}x${SS}.png"
done
