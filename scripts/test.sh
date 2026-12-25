#!/usr/bin/env bash
# Runs the tests without a window, every test file as its own process, a few at a time.
#   bash scripts/test.sh                     all of them
#   bash scripts/test.sh exo gadgets         only those folders
#   bash scripts/test.sh exo/test_grapple    only that file
# The clock runs as fast as the machine can go (--fixed-fps 60). JOBS=2 runs fewer at a time.
# LIMIT=300 is the most seconds one file may take.
set -uo pipefail
cd "$(dirname "$0")/.."
G=${GODOT:-tools/godot/godot}
files=()
for f in tests/*/test_*.gd; do
  name=${f#tests/}; name=${name%.gd}
  if [[ $# -eq 0 ]]; then files+=("$name"); else
    for w in "$@"; do [[ $name == "$w" || $name == "$w"/* ]] && files+=("$name"); done
  fi
done
[[ ${#files[@]} -eq 0 ]] && { echo "TESTS FAILED: no test file for: $*"; exit 1; }
"$G" --headless --path . --import >/dev/null 2>&1
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
export G out LIMIT=${LIMIT:-300}
printf '%s\n' "${files[@]}" | xargs -P "${JOBS:-$(nproc)}" -I{} bash -c '
  f="{}"; log="$out/${f//\//__}"
  timeout "$LIMIT" "$G" --headless --path . --fixed-fps 60 res://tests/run.tscn -- --only="$f" > "$log" 2>&1
  echo $? > "$log.code"'
good=0; bad=0
for f in "${files[@]}"; do
  log="$out/${f//\//__}"
  grep -vE '^(Godot Engine|TESTS (OK|FAILED)|$)' "$log"
  g=$(grep -c '^PASS' "$log"); b=$(grep -c '^FAIL' "$log")
  if [[ $(cat "$log.code") -ne 0 && $b -eq 0 ]]; then echo "FAIL  $f ended early (exit $(cat "$log.code"))"; b=1; fi
  if grep -q "SCRIPT ERROR" "$log"; then echo "FAIL  $f printed a script error"; b=$((b + 1)); fi
  good=$((good + g)); bad=$((bad + b))
done
if [[ $bad -eq 0 ]]; then echo "TESTS OK: $good passed, 0 failed"; else echo "TESTS FAILED: $good passed, $bad failed"; exit 1; fi
