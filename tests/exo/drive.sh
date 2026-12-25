#!/usr/bin/env bash
# Drives the exo through a course and saves pictures: bash tests/exo/drive.sh tour /tmp/out [--size=960x540] [--dry]
# --dry: no pictures, only what happened (seconds).
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
course=$1; out=$2; shift 2
size=960x540; dry=0
for a in "$@"; do [[ $a == --size=* ]] && size=${a#--size=}; [[ $a == --dry ]] && dry=1; done
if [[ $dry == 1 ]]; then
  timeout "${LIMIT:-110}" "$G" --headless --path . --fixed-fps 60 res://tests/exo/drive.tscn -- --course="$course" --out="$out" "$@" 2>&1
else
  export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
  timeout "${LIMIT:-100}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan --fixed-fps 60 \
    res://tests/exo/drive.tscn -- --course="$course" --out="$out" "$@" 2>&1
fi | grep -E "DRIVE|SCRIPT ERROR|Parse Error|^ +at:" 
