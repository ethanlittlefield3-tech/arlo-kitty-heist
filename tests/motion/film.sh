#!/usr/bin/env bash
# A sheet of pictures of one move, seen from inside the suit (drawn in software).
#   bash tests/motion/film.sh jab /tmp/jab.png --from=0 --every=2 --count=12
# The moves are in tests/motion/takes.gd. With --bot first it films a robot from outside
# (tests/motion/film_bot.gd, its takes in bot_takes.gd).
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
scene=film; [[ ${1:-} == --bot ]] && { scene=film_bot; shift; }
take=$1; out=$(realpath -m "$2"); shift 2
size=640x360
for a in "$@"; do [[ $a == --size=* ]] && size=${a#--size=}; done
mkdir -p "$(dirname "$out")"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout -k 5 100 xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --fixed-fps 60 --audio-driver Dummy --rendering-driver vulkan \
  res://tests/motion/$scene.tscn -- --take="$take" --out="$out" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
ls -la "$out"
