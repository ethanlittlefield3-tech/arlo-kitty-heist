#!/usr/bin/env bash
# Records what the player hears in one moment of the real game, without a sound card, exactly in time.
#   bash tests/audio/hear.sh pile /tmp/pile.wav            the moments are in tests/audio/moments.gd
#   bash tests/audio/hear.sh fight /tmp/fight.wav --music  with the music
# Then: python3 audio/studio/look.py /tmp/pile.png /tmp/pile.wav
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
what=$1; out=$(realpath -m "$2"); shift 2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
timeout -k 5 "${LIMIT:-280}" xvfb-run -a -s "-screen 0 64x64x24" "$G" --path . --windowed --resolution 64x36 --rendering-driver opengl3 \
  --write-movie "$tmp/m.avi" --fixed-fps 60 res://tests/audio/hear.tscn -- --moment="$what" --out="$tmp" --sound --noscenes "$@" >"$tmp/log" 2>&1 || true
grep -E "SCRIPT ERROR|ERROR:|^HEARD|^wall|^collapse|at: " "$tmp/log" | head -${LINES_:-20} || true
read -r _ _ from to < <(grep '^HEARD' "$tmp/log") || { tail -30 "$tmp/log"; exit 1; }
ffmpeg -v error -y -i "$tmp/m.avi" -vn -ss "$from" -to "$to" -c:a pcm_s16le "$out"
ls -la "$out"
