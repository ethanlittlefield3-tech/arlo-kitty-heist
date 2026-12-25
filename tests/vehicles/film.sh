#!/usr/bin/env bash
# A sheet of pictures of the Paver or the Hive Truck (drawn in software). See film.gd for the words.
#   bash tests/vehicles/film.sh out.png --kind=paver --do=charge --cam=side --every=6 --count=12
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
out=$(realpath -m "$1"); shift
size=640x360
for a in "$@"; do [[ $a == --size=* ]] && size=${a#--size=}; done
mkdir -p "$(dirname "$out")"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout -k 5 "${LIMIT:-160}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --fixed-fps 60 --audio-driver Dummy --rendering-driver vulkan \
  res://tests/vehicles/film.tscn -- --out="$out" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
ls -la "$out"
