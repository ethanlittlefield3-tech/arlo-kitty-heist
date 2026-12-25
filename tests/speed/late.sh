#!/usr/bin/env bash
# Is any shader still made while somebody plays? (tests/speed/late.gd, drawn in software)
#   bash tests/speed/late.sh [--cold] [--only=landlord]
# Needs Xvfb and a software Vulkan driver: apt-get install -y xvfb mesa-vulkan-drivers
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
size=${SIZE:-192x108}
timeout "${LIMIT:-280}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan \
  --audio-driver Dummy --fixed-fps 60 res://tests/speed/late.tscn -- --quality=low --noscenes "$@" 2>&1 | grep --line-buffered -vE '^(Godot Engine|Vulkan|$)'
