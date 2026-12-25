#!/usr/bin/env bash
# A picture of a scene, drawn in software (slow: 1 to 20 seconds a frame on a machine with no GPU).
#   bash scripts/shot.sh res://city/city.tscn out.png --at=0,30,60 --look=0,10,0 --frames=20 --size=1280x720
# Needs Xvfb and a software Vulkan driver: apt-get install -y xvfb mesa-vulkan-drivers
set -euo pipefail
cd "$(dirname "$0")/.."
G=${GODOT:-tools/godot/godot}
scene=$1; out=$(realpath -m "$2"); shift 2
size=1280x720
for a in "$@"; do [[ $a == --size=* ]] && size=${a#--size=}; done
mkdir -p "$(dirname "$out")"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan \
  res://core/shot.tscn -- --scene="$scene" --out="$out" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
ls -la "$out"
