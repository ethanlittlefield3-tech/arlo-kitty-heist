#!/usr/bin/env bash
# Sheets of pictures of robots in the real city, as the player sees them (drawn in software).
#   bash tests/air/film.sh /tmp/a "hornet act=1 every=10 count=12" "kites view=bare fov=30" --size=960x540
# makes /tmp/a_1.jpg and /tmp/a_2.jpg. What a take can say is in the first lines of film.gd.
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
sheet=$(realpath -m "$1"); shift
size=640x360; takes=(); rest=()
for a in "$@"; do
  case $a in --size=*) size=${a#--size=};; --*) rest+=("$a");; *) takes+=("${a// /;}");; esac
done
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout -k 5 "${LIMIT:-570}" xvfb-run -a -n $((RANDOM % 900 + 100)) -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --fixed-fps 60 \
  --audio-driver Dummy --rendering-driver vulkan res://tests/air/film.tscn -- --takes="$(IFS='|'; echo "${takes[*]}")" --sheet="$sheet" "${rest[@]}" 2>&1 \
  | grep -E '^saved|^stands|SCRIPT|res://' || true
