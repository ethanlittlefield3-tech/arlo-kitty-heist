#!/usr/bin/env bash
# Pictures of the suit's body, outside and through its own eye: bash tests/exo/body_look.sh /tmp/out run
# takes: stand run back strafe jump dash slam swing fall dead, or all
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
out=$1; take=${2:-all}; size=${3:-640x400}
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout "${LIMIT:-100}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan --fixed-fps 60 \
  res://tests/exo/body_look.tscn -- --out="$out" --take="$take" 2>&1 | grep -E "LOOK|SCRIPT ERROR|Parse Error|^ +at: .*gd"
