#!/usr/bin/env bash
# Pictures of the display and the menus, drawn in software: bash tests/ui/look.sh /tmp/out hud title pause
# More words for the game: --back=picture.png --pad --size=1920x1080
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
out=$1; shift
size=1920x1080; what=(); rest=()
for a in "$@"; do
  if [[ $a == --size=* ]]; then size=${a#--size=}; elif [[ $a == --* ]]; then rest+=("$a"); else what+=("$a"); fi
done
[[ ${#what[@]} -eq 0 ]] && what=(hud hurt title pause settings challenges end medal panel)
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout "${LIMIT:-280}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan \
  --audio-driver Dummy --fixed-fps 60 res://tests/ui/look.tscn -- --out="$out" --what="$(IFS=,; echo "${what[*]}")" "${rest[@]}" 2>&1 \
  | grep -E "LOOK|ERROR|error|WARNING|^ +at:|GDScript backtrace|^ +\[[0-9]" | head -60
