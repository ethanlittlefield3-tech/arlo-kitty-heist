#!/usr/bin/env python3
"""Breaks the word BREACH for the title: where the spike goes in, how the crack runs, which bits fall.

Writes ui/menu/word_pieces.gd: every piece as triangles and its edge, in letters of 1000 units
(x to the right, y down, 0 is the base line).

  python3 ui/type/make_word.py            writes the file
  python3 ui/type/make_word.py out.png    and a picture of the pieces
"""
import random
import sys
from pathlib import Path

import shapely
from shapely import affinity
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import split

sys.path.insert(0, str(Path(__file__).parent))
import make_type as mt

SEED = 11
IN = (96.0, 262.0)               # where the spike's point comes to rest: in the B's stem, y up
random.seed(SEED)


def word():
    glyphs = mt.build(mt.HEAVY)
    x, out = 0.0, []
    for ch in "BREACH":
        g, adv = glyphs[ch]
        out.append(affinity.translate(g, x, 0))
        x += adv
    return out, x


def jag(a, b, steps, amp, start=0.0):
    """A broken line from a to b: steel tears in straight bits with sudden turns."""
    ax, ay, bx, by = *a, *b
    dx, dy = bx - ax, by - ay
    long = (dx * dx + dy * dy) ** 0.5
    nx, ny = -dy / long, dx / long
    pts, side = [a], 1
    for i in range(1, steps):
        u = (i + random.uniform(-0.30, 0.30)) / steps
        side = -side if random.random() < 0.8 else side
        o = side * random.uniform(0.35, 1.0) * amp
        pts.append((ax + dx * u + nx * o, ay + dy * u + ny * o))
    pts.append(b)
    return pts


def cut(polys, line):
    out = []
    for p in polys:
        try:
            parts = [g for g in split(p, LineString(line)).geoms if isinstance(g, Polygon) and g.area > 1]
        except Exception:
            parts = [p]
        out += parts or [p]
    return out


letters, wide = word()
polys = []
for l in letters:
    polys += [l] if isinstance(l, Polygon) else list(l.geoms)

main = jag((-60, 236), (wide + 60, 452), 23, 34)
polys = cut(polys, main)
# Side cracks run from the main one to the edge of the word, at a slant.
def on_main(x):
    for (x0, y0), (x1, y1) in zip(main, main[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return main[-1][1]

for x, up, lean in [(300, True, 120), (640, False, 110), (1010, True, 150), (1380, False, 60), (1905, True, 170), (2300, False, 130), (2720, True, 100)]:
    y = on_main(x)
    end = (x + lean, 760) if up else (x + lean, -60)
    polys = cut(polys, jag((x, y - (12 if up else -12)), end, 5, 20))
# Where the spike goes in, a bite of the B's stem breaks out in small bits.
bite = Polygon([(-20, 352), (34, 338), (70, 318), (112, 300), (131, 262), (104, 226), (84, 196), (38, 184), (-20, 160)])
rest, bits = [], []
for p in polys:
    if p.intersects(bite) and p.bounds[0] < 60:
        for g, to in ((p.difference(bite), rest), (p.intersection(bite), bits)):
            to += [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if isinstance(q, Polygon) and q.area > 1]
    else:
        rest.append(p)
for line in ([(-40, 300), (60, 268), (140, 280)], [(50, 400), (58, 270), (70, 150)], [(-40, 214), (56, 262), (150, 236)], [(20, 400), (26, 262), (6, 150)]):
    bits = cut(bits, line)
polys = rest

pieces = []
for p in polys + bits:
    if p.area < 60:
        continue
    pieces.append(dict(p=p, c=(p.centroid.x, p.centroid.y), up=1 if p.centroid.y > on_main(p.centroid.x) else -1,
                       fall=any(p is b for b in bits), area=p.area))
pieces.sort(key=lambda d: d["c"][0])


def rings(p):
    out = []
    p = orient(p.simplify(0.4), 1.0)
    for r in [p.exterior, *p.interiors]:
        pts = [(round(x, 1), round(-y, 1)) for x, y in r.coords[:-1]]
        out.append(pts)
    return out


def triangles(p):
    tris = shapely.constrained_delaunay_triangles(p.simplify(0.4))
    pts, idx, where = [], [], {}
    for t in tris.geoms:
        co = list(orient(t, 1.0).exterior.coords)[:-1]
        for x, y in co:
            k = (round(x, 1), round(-y, 1))
            if k not in where:
                where[k] = len(pts)
                pts.append(k)
            idx.append(where[k])
    return pts, idx


def flat(pts):
    return ", ".join("%g, %g" % (x, y) for x, y in pts)


out = ["class_name WordPieces",
       "## The word BREACH in pieces. Written by ui/type/make_word.py, never by hand.",
       "## Each: middle, side of the crack (-1 over it, 1 under it), whether it falls out, corners, triangles, edges.",
       "", "const WIDE := %d.0" % round(wide), "const SPIKE := Vector2(%g, %g)" % (IN[0], -IN[1]),
       "const CRACK: PackedFloat32Array = [%s]" % flat([(round(x, 1), round(-y, 1)) for x, y in main]),
       "const PIECES: Array[Dictionary] = ["]
for d in pieces:
    pts, idx = triangles(d["p"])
    out.append("\t{at = Vector2(%g, %g), side = %d, falls = %s, area = %d," % (round(d["c"][0], 1), round(-d["c"][1], 1), -d["up"], str(d["fall"]).lower(), d["area"]))
    out.append("\t\tcorners = [%s]," % flat(pts))
    out.append("\t\ttriangles = %s," % str(idx).replace("'", ""))
    out.append("\t\tedges = [%s]}," % ", ".join("[%s]" % flat(r) for r in rings(d["p"])))
out.append("]")
(mt.HERE.parent / "menu" / "word_pieces.gd").write_text("\n".join(out) + "\n")
print(len(pieces), "pieces,", sum(d["fall"] for d in pieces), "fall out, word", round(wide), "wide")

if len(sys.argv) > 1:
    from PIL import Image, ImageDraw
    k = 0.6
    im = Image.new("RGB", (int((wide + 200) * k), int(1000 * k)), (58, 52, 48))
    dr = ImageDraw.Draw(im)
    for d in pieces:
        oy = d["up"] * 9
        for i, r in enumerate(rings(d["p"])):
            q = [((x + 100) * k, (y + 800 - oy) * k) for x, y in r]
            dr.polygon(q, fill=((255, 122, 36) if d["fall"] else (244, 239, 228)) if i == 0 else (58, 52, 48), outline=(58, 52, 48))
    im.save(sys.argv[1])
