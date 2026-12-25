#!/usr/bin/env bash
# The effects in the real game, through the player's eye (software drawing, so it runs anywhere).
#   bash tests/fx/film.sh ram,land,car                       pictures in tests/out/fx/
#   OUT=/tmp/x SIZE=1280x720 bash tests/fx/film.sh wall --times=0.1,0.5,2 --spot=-6,20 --to=-6,-60
# For tuning: start it once with --stay, then every change to fx/ is seen in seconds:
#   bash tests/fx/film.sh ram --stay &       echo "ram,land --times=0.1,0.5" > tests/out/fx/do
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
OUT=$(realpath -m "${OUT:-tests/out/fx}")
SIZE=${SIZE:-960x540}
JOBS=${JOBS:-2}
acts=$1; shift
mkdir -p "$OUT"
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
one() {
  local act=$1; shift
  timeout -k 5 "${LIMIT:-240}" xvfb-run -a -s "-screen 0 ${SIZE}x24" "$G" --path . --windowed --resolution "$SIZE" --rendering-driver vulkan \
    --audio-driver Dummy --fixed-fps 60 ${GODOT_MORE:-} res://tests/play/play.tscn -- --do=../../fx/film --only="$act" --out="$OUT" --tag="$act" "$@" >"$OUT/$act.log" 2>&1
  grep -E "SCRIPT ERROR|FAIL|ERROR:" "$OUT/$act.log" | sort | uniq -c | head -8
  echo "$act: $(ls "$OUT" | grep -c "^$act-[0-9]*.jpg") pictures"
}
export -f one; export G OUT SIZE
[[ " $* " == *" --stay "* ]] && { one "$acts" "$@"; exit; }      # one game plays them all
tr ',' '\n' <<<"$acts" | xargs -P "$JOBS" -I{} bash -c 'one "$@"' _ {} "$@"
