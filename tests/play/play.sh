#!/usr/bin/env bash
# Plays the game by itself and says what went wrong. Runs are cut in parts and played side by side.
#   bash tests/play/play.sh                       walk, fight, soak, story, storm
#   bash tests/play/play.sh fight --kinds=bulwark --ways=close
#   bash tests/play/play.sh tour                  pictures and draw calls (software drawing, slow)
#   WINDOW=1 bash tests/play/play.sh storm --only=tower     any run with pictures
#   JOBS=1 bash tests/play/play.sh storm          alone, for times worth comparing
# Each call writes to a new folder under tests/out/play/ (or OUT=folder); the summary is printed.
set -uo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
OUT=$(realpath -m "${OUT:-tests/out/play/$(date +%m%d-%H%M%S)-$$}")
JOBS=${JOBS:-3}
LIMIT=${LIMIT:-600}
runs=(); rest=()
for a in "$@"; do [[ $a == --* ]] && rest+=("$a") || runs+=("$a"); done
[[ ${#runs[@]} == 0 ]] && runs=(walk fight soak story storm)
mkdir -p "$OUT"
"$G" --headless --path . --import >/dev/null 2>&1
one() { # name of the log, the run, then the words for the game
  local log=$1 run=$2; shift 2
  if [[ $run == tour || $run == watch || $run == freeze || $run == firsts || -n "${WINDOW:-}" ]]; then
    export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
    timeout -k 5 "$LIMIT" xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path . --windowed --resolution 1280x720 --rendering-driver vulkan \
      --audio-driver Dummy --fixed-fps 60 res://tests/play/play.tscn -- --do="$run" --out="$OUT" "$@" >"$OUT/$log.log" 2>&1
  else
    timeout -k 5 "$LIMIT" "$G" --headless --path . --fixed-fps 60 res://tests/play/play.tscn -- --do="$run" --out="$OUT" "$@" >"$OUT/$log.log" 2>&1
  fi
  local code=$?
  grep -q '^REPORT' "$OUT/$log.log" || echo "NO REPORT from $log (exit $code)" >"$OUT/$log.dead"
}
export -f one; export G OUT LIMIT
job() { printf '%s\0' "$* ${rest[*]:-}"; }
{
  for r in "${runs[@]}"; do
    case $r in
      walk) n=${PARTS:-3}; for p in $(seq "$n"); do job "walk-$p walk --part=$p/$n --secs=1500"; done;;
      fight) n=${PARTS:-4}; for p in $(seq "$n"); do job "fight-$p fight --part=$p/$n"; done;;
      soak) for s in ${SEEDS:-1 2 3}; do job "soak-$s soak --seed=$s --secs=120"; done;;
      storm) n=${PARTS:-4}; for p in $(seq "$n"); do job "storm-$p storm --part=$p/$n"; done;;
      story) job "story-1 story --laps=2";;
      tour) n=${PARTS:-3}; for p in $(seq "$n"); do job "tour-$p tour --part=$p/$n"; done;;
      *) job "$r-1 $r";;
    esac
  done
} | xargs -0 -P "$JOBS" -I{} bash -c 'one {}'
python3 tests/play/summary.py "$OUT"
