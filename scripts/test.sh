#!/usr/bin/env bash
# Runs the tests without a window. `bash scripts/test.sh exo gadgets` runs only those folders.
set -uo pipefail
cd "$(dirname "$0")/.."
G=${GODOT:-tools/godot/godot}
only=$(IFS=,; echo "$*")
"$G" --headless --path . --import >/dev/null 2>&1
out=$("$G" --headless --path . res://tests/run.tscn -- ${only:+--only=$only} 2>&1); code=$?
echo "$out" | grep -vE '^(Godot Engine|$)'
echo "$out" | grep -q "SCRIPT ERROR" && { echo "SCRIPT ERRORS above"; code=1; }
exit $code
