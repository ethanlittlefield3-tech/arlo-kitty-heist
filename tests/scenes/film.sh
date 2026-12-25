#!/usr/bin/env bash
# A strip of pictures of a scene, drawn in software (no GPU needed).
#   bash tests/scenes/film.sh opening /tmp/film --at=0,0.5,1,2,3 --size=960x540
#   bash tests/scenes/film.sh title /tmp/film --at=4,18 [--bare: without the menu's wall]
#   bash tests/scenes/film.sh landlord_arrives /tmp/film --at=1,2,3
# Writes one picture a moment and all of them on one sheet: <scene>.jpg.
set -euo pipefail
cd "$(dirname "$0")/../.."
G=${GODOT:-tools/godot/godot}
which=$1; out=$(realpath -m "$2"); shift 2
size=960x540
for a in "$@"; do [[ $a == --size=* ]] && size=${a#--size=}; done
mkdir -p "$out"; rm -f "$out/$which"_*.jpg
mode=(--story)
[[ $which == title ]] && mode=()
[[ $which == landlord* || $which == ending ]] && mode=(--from=landlord)
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
timeout "${LIMIT:-600}" xvfb-run -a -s "-screen 0 ${size}x24" "$G" --path . --windowed --resolution "$size" --rendering-driver vulkan --fixed-fps 30 \
  res://tests/scenes/film.tscn -- --which="$which" --out="$out" "${mode[@]}" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
python3 - "$out" "$which" <<'PY'
import sys, glob
from PIL import Image
out, which = sys.argv[1:3]
fs = sorted(glob.glob(f"{out}/{which}_*.jpg"))
if fs:
    ims = [Image.open(f) for f in fs]
    w = 640; h = round(ims[0].height * w / ims[0].width); n = 3
    sheet = Image.new("RGB", (w * n, h * -(-len(ims) // n)))
    for i, im in enumerate(ims):
        sheet.paste(im.resize((w, h)), (i % n * w, i // n * h))
    sheet.save(f"{out}/{which}.jpg", quality=88)
    print(f"{out}/{which}.jpg", sheet.size)
PY
