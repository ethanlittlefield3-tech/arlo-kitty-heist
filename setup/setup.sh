#!/usr/bin/env bash
# Linux: downloads the pinned Godot into tools/godot/ and imports the project once.
# The download is checked against its sha256 in setup/pins.txt.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .cache tools/godot
IFS='|' read -r _ url sha < <(grep '^godot-linux|' setup/pins.txt)
file=".cache/$(basename "$url")"
if [[ ! -f "$file" ]] || ! echo "$sha  $file" | sha256sum -c --status; then
  curl -fsSL --retry 3 -o "$file" "$url"
fi
echo "$sha  $file" | sha256sum -c --status || { echo "Checksum mismatch"; exit 1; }
unzip -qo "$file" -d tools/godot
chmod +x tools/godot/Godot_v*
ln -sf "$(basename tools/godot/Godot_v*linux*)" tools/godot/godot
tools/godot/godot --headless --path . --import >/dev/null 2>&1 || true
echo "Done: tools/godot/godot"
