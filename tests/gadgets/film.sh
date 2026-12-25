#!/usr/bin/env bash
# Pictures of the gadgets in the real game, drawn in software (slow). Each act in its own Godot.
#   bash tests/gadgets/film.sh palm puck tether      OUT=folder  JOBS=2  SIZE=1280x720
#   MORE=--studio bash tests/gadgets/film.sh cables  close up, in a small place that loads at once
set -uo pipefail
cd "$(dirname "$0")/../.."
export G=${GODOT:-tools/godot/godot} OUT=$(realpath -m "${OUT:-tests/out/film}") SIZE=${SIZE:-1280x720}
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
mkdir -p "$OUT"
one() {
  timeout -k 5 "${LIMIT:-600}" xvfb-run -a -s "-screen 0 ${SIZE}x24" "$G" --path . --windowed --resolution "$SIZE" --rendering-driver vulkan \
    --audio-driver Dummy --fixed-fps 60 res://tests/gadgets/film.tscn -- --act="$1" --tag="$1" --out="$OUT" ${MORE:-} >"$OUT/$1.log" 2>&1
  grep -hE "SCRIPT ERROR|ERROR:|REPORT|at: .*gd:" "$OUT/$1.log" | sort | uniq -c | head -12
}
export -f one
printf '%s\n' "$@" | xargs -P "${JOBS:-2}" -I{} bash -c 'one {}'
ls "$OUT"
