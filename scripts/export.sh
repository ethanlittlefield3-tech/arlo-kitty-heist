#!/usr/bin/env bash
# Builds the Windows game: build/BREACH/BREACH.exe and build/BREACH-windows.zip.
# Needs the Godot 4.8 export templates in ~/.local/share/godot/export_templates/4.8.stable
set -euo pipefail
cd "$(dirname "$0")/.."
G=${GODOT:-tools/godot/godot}
rm -rf build/BREACH; mkdir -p build/BREACH
"$G" --headless --path . --import >/dev/null 2>&1 || true
"$G" --headless --path . --export-release "Windows" build/BREACH/BREACH.exe 2>&1 | grep -E "ERROR|WARNING|error" || true
[[ -f build/BREACH/BREACH.exe ]] || { echo "EXPORT FAILED"; exit 1; }
cat > build/BREACH/README.txt <<'TXT'
BREACH, a sample

Double-click BREACH.exe. If Windows shows a blue "protected your PC" box, press More info, then Run anyway: it shows for every game that is not signed.
Keyboard and mouse or an Xbox controller. The first start takes a little longer.
TXT
(cd build && rm -f BREACH-windows.zip && zip -qr BREACH-windows.zip BREACH)
ls -la build/BREACH build/BREACH-windows.zip
