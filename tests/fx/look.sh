#!/usr/bin/env bash
# Pictures of effects in the city's light, drawn in software. Each name gets its own strip of moments.
#   bash tests/fx/look.sh /tmp/fx hit,thud,collapse [--power=2 --times=0.1,1,3 --at=x,y,z --look=x,y,z]
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
out=$1; names=$2; shift 2
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
one() {
  xvfb-run -a -s "-screen 0 960x540x24" "$G" --path . --windowed --resolution 960x540 --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 \
    res://tests/fx/look.tscn -- --shots="$out" --show="$1" "${@:2}" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
}
for n in ${names//,/ }; do
  while [ "$(jobs -r | wc -l)" -ge "${JOBS:-3}" ]; do sleep 0.2; done
  one "$n" "$@" &
done
wait
