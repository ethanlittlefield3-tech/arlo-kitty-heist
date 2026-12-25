#!/usr/bin/env python3
"""Draws BREACH's own lettering: ui/type/breach_text.ttf and ui/type/breach_heavy.ttf.

Every letter is a few strokes of one width, cut from plate: straight lines and corners cut at 45
degrees, no curve anywhere. The strokes are written down below, a stroke is given its width by
shapely and the outline goes into a font file with fontTools.

  pip install fonttools shapely
  python3 ui/type/make_type.py            writes both fonts next to this file
  python3 ui/type/make_type.py out.png    and a sheet to look at (needs pillow)

Units: 1000 to the em, y goes up, 0 is the base line.
"""
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely import affinity
from shapely.geometry import LineString, MultiPolygon, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

HERE = Path(__file__).parent
CAP, XH, ASC, DESC = 700, 520, 740, -190


class Cut:
    """One weight: `s` is how wide a standing stroke is, a lying one is `k` of that."""

    def __init__(self, s, k, c, lc, side, wider):
        self.s, self.k, self.c, self.lc, self.side, self.wider = s, k, c, lc, side, wider
        self.h = s * k                       # a lying stroke

    # -- from strokes to a shape ------------------------------------------------

    def stroke(self, pts, closed=False, s=None):
        """A line of points, as wide as the weight says."""
        up = [(x, y / self.k) for x, y in pts]
        half = (s or self.s) / 2
        if closed:
            ring = Polygon(up)
            p = ring.buffer(half, join_style="mitre", mitre_limit=8).difference(
                ring.buffer(-half, join_style="mitre", mitre_limit=8))
        else:
            p = LineString(up).buffer(half, cap_style="flat", join_style="mitre", mitre_limit=8)
        return affinity.scale(p, 1, self.k, origin=(0, 0))

    def bar(self, x0, y0, x1, y1):
        return box(min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1))


def build(cut: Cut):
    s, h, c, lc = cut.s, cut.h, cut.c, cut.lc
    st = cut.stroke
    glyphs = {}

    def w(x):                                # a width drawn for the text weight, in this one
        return x + cut.wider

    def put(ch, wide, shapes, left="|", right="|", low=None, high=None, adv=None):
        """`left` and `right`: what stands at that side: | a stem, ( a cut corner, / a slope, . air."""
        g = unary_union(shapes)
        if low is not None or high is not None:
            g = g.intersection(box(-400, low if low is not None else -500, 1800, high if high is not None else 1200))
        air = {"|": cut.side, "(": cut.side * 0.80, "/": cut.side * 0.30, ".": cut.side * 0.55}
        l, r = air[left], air[right]
        if adv is not None:                  # the same room for every digit
            l = r = (adv - wide) / 2
        glyphs[ch] = (affinity.translate(g, l, 0), round(wide + l + r))

    def loop(l, r, b, t, q):
        return st([(l + q, b), (r - q, b), (r, b + q), (r, t - q), (r - q, t), (l + q, t), (l, t - q), (l, b + q)], True)

    # Middle lines of the strokes that touch the edges of the letter's box.
    L, B, T, X = s / 2, h / 2, CAP - h / 2, XH - h / 2
    M = CAP * 0.515                          # the bar in the middle sits a little high
    a = CAP * 0.10                           # how far an open end comes back

    # ------------------------------------------------------------ capitals
    W = w(500); R = W - s / 2; big = min(c * 1.75, (R - L) * 0.42)
    put("A", W, [st([(L, 0), (L, T - big * 1.25), (L + big, T), (R - big, T), (R, T - big * 1.25), (R, 0)]),
                 st([(L, CAP * 0.30), (R, CAP * 0.30)])], "(", "(")
    W = w(470); R = W - s / 2; r2 = R - 18
    put("B", W, [st([(L, 0), (L, CAP)]), st([(L, T), (r2 - c, T), (r2, T - c), (r2, M + c * 0.8), (r2 - c * 0.8, M), (L, M)]),
                 st([(L, M), (R - c * 0.8, M), (R, M - c * 0.8), (R, B + c), (R - c, B), (L, B)])], "|", "(")
    W = w(455); R = W - s / 2
    put("C", W, [st([(R, T - c - a), (R, T - c), (R - c, T), (L + c, T), (L, T - c), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, B + c + a)])], "(", "(")
    W = w(480); R = W - s / 2
    put("D", W, [st([(L, 0), (L, CAP)]), st([(L, T), (R - c, T), (R, T - c), (R, B + c), (R - c, B), (L, B)])], "|", "(")
    W = w(400)
    put("E", W, [st([(W, T), (L, T), (L, B), (W, B)]), st([(L, M), (W - 30, M)])], "|", ".")
    W = w(390)
    put("F", W, [st([(W, T), (L, T), (L, 0)]), st([(L, M - 12), (W - 30, M - 12)])], "|", ".")
    W = w(480); R = W - s / 2
    put("G", W, [st([(R, T - c - a * 0.7), (R, T - c), (R - c, T), (L + c, T), (L, T - c), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, M - 20), (W * 0.52, M - 20)])], "(", "|")
    W = w(490); R = W - s / 2
    put("H", W, [st([(L, 0), (L, CAP)]), st([(R, 0), (R, CAP)]), st([(L, M), (R, M)])])
    put("I", s, [st([(L, 0), (L, CAP)])])
    W = w(400); R = W - s / 2
    put("J", W, [st([(R, CAP), (R, B + c), (R - c, B), (L + c, B), (L, B + c), (L, B + c + a)])], "(", "|")
    W = w(490); R = W - s / 2
    put("K", W, [st([(L, 0), (L, CAP)]), st([(L + 10, M - 70), (R - s * 0.05, CAP + 60)]), st([(L + s * 0.95, M + 14), (R + 6, -60)])], "|", "/", 0, CAP)
    W = w(380)
    put("L", W, [st([(L, CAP), (L, B), (W, B)])], "|", ".")
    W = w(620) + cut.wider * 0.6; R = W - s / 2; mid = W / 2
    put("M", W, [st([(L, 0), (L, CAP)]), st([(R, 0), (R, CAP)]), st([(L - 30, CAP + 50), (mid, CAP * 0.30), (R + 30, CAP + 50)])], low=0, high=CAP)
    W = w(510); R = W - s / 2
    put("N", W, [st([(L, 0), (L, CAP)]), st([(R, 0), (R, CAP)]), st([(L - 40, CAP + 70), (R + 40, -70)])], low=0, high=CAP)
    glyphs["N"] = (glyphs["N"][0].intersection(box(cut.side, 0, cut.side + W, CAP)), glyphs["N"][1])
    glyphs["M"] = (glyphs["M"][0].intersection(box(cut.side, 0, cut.side + w(620) + cut.wider * 0.6, CAP)), glyphs["M"][1])
    W = w(490); R = W - s / 2
    put("O", W, [loop(L, R, B, T, c)], "(", "(")
    W = w(460); R = W - s / 2; pm = CAP * 0.43
    put("P", W, [st([(L, 0), (L, CAP)]), st([(L, T), (R - c, T), (R, T - c), (R, pm + c), (R - c, pm), (L, pm)])], "|", "(")
    W = w(490); R = W - s / 2
    put("Q", W, [loop(L, R, B, T, c), st([(W * 0.52, CAP * 0.30), (W + 14, -70)], s=s * 0.92)], "(", "(", low=-60)
    W = w(480); R = W - s / 2
    put("R", W, [st([(L, 0), (L, CAP)]), st([(L, T), (R - 8 - c, T), (R - 8, T - c), (R - 8, pm + c), (R - 8 - c, pm), (L, pm)]),
                 st([(W * 0.50, pm), (R + 10, -70 + 34)])], "|", "/", 0, CAP)
    W = w(460); R = W - s / 2; q = min(c, (T - M) / 2)
    put("S", W, [st([(R, T - c - a * 0.6), (R, T - c), (R - c, T), (L + q, T), (L, T - q), (L, M + q), (L + q, M), (R - q, M), (R, M - q), (R, B + q), (R - q, B), (L + c, B), (L, B + c), (L, B + c + a * 0.6)])], "(", "(")
    W = w(450)
    put("T", W, [st([(0, T), (W, T)]), st([(W / 2, 0), (W / 2, CAP)])], ".", ".")
    W = w(480); R = W - s / 2
    put("U", W, [st([(L, CAP), (L, B + c), (L + c, B), (R - c, B), (R, B + c), (R, CAP)])])
    W = w(520); e = s * 0.56
    put("V", W, [st([(e - 26, CAP + 60), (W / 2, B * 0.2), (W - e + 26, CAP + 60)])], "/", "/", 0, CAP)
    W = w(740) + cut.wider * 0.6
    put("W", W, [st([(e - 16, CAP + 60), (W * 0.285, B * 0.2), (W * 0.5, CAP * 0.92), (W * 0.715, B * 0.2), (W - e + 16, CAP + 60)])], "/", "/", 0, CAP)
    W = w(510)
    put("X", W, [st([(e - 34, CAP + 60), (W - e + 34, -60)]), st([(W - e + 34, CAP + 60), (e - 34, -60)])], "/", "/", 0, CAP)
    W = w(500)
    put("Y", W, [st([(e - 34, CAP + 60), (W / 2, CAP * 0.40), (W - e + 34, CAP + 60)]), st([(W / 2, 0), (W / 2, CAP * 0.44)])], "/", "/", 0, CAP)
    W = w(440)
    put("Z", W, [st([(0, T), (W, T)]), st([(0, B), (W, B)]), st([(W - s * 0.62, T + h * 0.2), (s * 0.62, B - h * 0.2)])], ".", ".", 0, CAP)

    # ------------------------------------------------------------ small letters
    m = XH * 0.555
    W = w(415); R = W - s / 2; q = lc * 0.8
    put("a", W, [st([(L + 12, X - lc - 6), (L + 12, X - lc), (L + 12 + lc, X), (R - lc, X), (R, X - lc), (R, 0)]),
                 st([(R, m), (L + q, m), (L, m - q), (L, B + q), (L + q, B), (R - q * 0.9, B), (R, B + q * 0.9)])], "(", "|", low=0)
    W = w(430); R = W - s / 2
    bowl_r = [(L, X), (R - lc, X), (R, X - lc), (R, B + lc), (R - lc, B), (L, B)]
    bowl_l = [(R, X), (L + lc, X), (L, X - lc), (L, B + lc), (L + lc, B), (R, B)]
    put("b", W, [st([(L, 0), (L, ASC)]), st(bowl_r)], "|", "(")
    put("d", W, [st([(R, 0), (R, ASC)]), st(bowl_l)], "(", "|")
    put("p", W, [st([(L, DESC), (L, XH)]), st(bowl_r)], "|", "(")
    put("q", W, [st([(R, DESC), (R, XH)]), st(bowl_l)], "(", "|")
    W = w(395); R = W - s / 2; la = XH * 0.07
    put("c", W, [st([(R, X - lc - la), (R, X - lc), (R - lc, X), (L + lc, X), (L, X - lc), (L, B + lc), (L + lc, B), (R - lc, B), (R, B + lc), (R, B + lc + la)])], "(", "(")
    W = w(430); R = W - s / 2; em = XH * 0.49
    put("e", W, [st([(L, em), (R, em), (R, X - lc), (R - lc, X), (L + lc, X), (L, X - lc), (L, B + lc), (L + lc, B), (R - lc, B), (R - lc * 0.25, B + lc * 0.75)])], "(", "(")
    W = w(290); fx = w(200) * 0.42
    put("f", W, [st([(W, ASC - h / 2), (fx + lc, ASC - h / 2), (fx, ASC - h / 2 - lc), (fx, 0)]), st([(0, X), (W - 8, X)])], ".", ".")
    W = w(430); R = W - s / 2; db = DESC + h / 2
    put("g", W, [st(bowl_l), st([(R, XH), (R, db + lc), (R - lc, db), (L + 24, db)])], "(", "|")
    W = w(420); R = W - s / 2
    arch = [(L, X), (R - lc, X), (R, X - lc), (R, 0)]
    put("h", W, [st([(L, 0), (L, ASC)]), st(arch)])
    put("n", W, [st([(L, 0), (L, XH)]), st(arch)])
    put("u", W, [st([(R, 0), (R, XH)]), st([(R, B), (L + lc, B), (L, B + lc), (L, XH)])])
    dot = h * 1.12
    put("i", s, [st([(L, 0), (L, XH)]), cut.bar(0, XH + h * 0.62, s, XH + h * 0.62 + dot)])
    W = w(210); R = W - s / 2
    put("j", W, [st([(R, XH), (R, db + lc), (R - lc, db), (0, db)]), cut.bar(R - s / 2, XH + h * 0.62, R + s / 2, XH + h * 0.62 + dot)], "/", "|")
    W = w(430); R = W - s / 2
    put("k", W, [st([(L, 0), (L, ASC)]), st([(L, XH * 0.36), (R + 4, XH + 60)]), st([(L + s * 0.9, XH * 0.56), (R + 14, -60)])], "|", "/", 0)
    glyphs["k"] = (unary_union([glyphs["k"][0].intersection(box(0, 0, 2000, XH)), box(cut.side, 0, cut.side + s, ASC)]), glyphs["k"][1])
    W = s + 74
    put("l", W, [st([(L, ASC), (L, B + lc * 0.55), (L + lc * 0.55, B), (W, B)])], "|", ".")
    W = w(650) + cut.wider * 0.7; R = W - s / 2; mx = W / 2; ml = lc * 0.86
    put("m", W, [st([(L, 0), (L, XH)]), st([(mx, 0), (mx, X)]), st([(L, X), (R - ml, X), (R, X - ml), (R, 0)])])
    W = w(430); R = W - s / 2
    put("o", W, [loop(L, R, B, X, lc)], "(", "(")
    W = w(300)
    put("r", W, [st([(L, 0), (L, XH)]), st([(L, X - lc * 0.55), (L + lc * 0.55, X), (W, X)])], "|", "/")
    W = w(395); R = W - s / 2; sm = XH * 0.505; q = min(lc, (X - sm) / 2)
    put("s", W, [st([(R, X - q - 4), (R, X - q), (R - q, X), (L + q, X), (L, X - q), (L, sm + q), (L + q, sm), (R - q, sm), (R, sm - q), (R, B + q), (R - q, B), (L + q, B), (L, B + q), (L, B + q + 4)])], "(", "(")
    W = w(300)
    put("t", W, [st([(fx, ASC - 70), (fx, B + lc), (fx + lc, B), (W, B)]), st([(0, X), (W - 4, X)])], ".", ".")
    W = w(440); e = s * 0.55
    put("v", W, [st([(e - 24, XH + 50), (W / 2, B * 0.2), (W - e + 24, XH + 50)])], "/", "/", 0, XH)
    W = w(650) + cut.wider * 0.7
    put("w", W, [st([(e - 16, XH + 50), (W * 0.285, B * 0.2), (W * 0.5, XH * 0.90), (W * 0.715, B * 0.2), (W - e + 16, XH + 50)])], "/", "/", 0, XH)
    W = w(440)
    put("x", W, [st([(e - 36, XH + 50), (W - e + 36, -50)]), st([(W - e + 36, XH + 50), (e - 36, -50)])], "/", "/", 0, XH)
    put("y", W, [st([(e - 24, XH + 50), (W / 2 + 4, B * 0.2)]), st([(W - e + 24, XH + 50), (W * 0.5 - (W * 0.5 - e) * (-DESC - 0) / XH * 1.0, DESC - 20)])], "/", "/", DESC, XH)
    W = w(385)
    put("z", W, [st([(0, X), (W, X)]), st([(0, B), (W, B)]), st([(W - s * 0.64, X + h * 0.2), (s * 0.64, B - h * 0.2)])], ".", ".", 0, XH)

    # ------------------------------------------------------------ figures: all as wide as each other
    F = w(455); adv = F + 2 * cut.side * 0.85; R = F - s / 2
    fig = lambda ch, shapes, low=0, high=CAP: put(ch, F, shapes, low=low, high=high, adv=adv)
    fig("0", [loop(L, R, B, T, c)])
    ox = F * 0.54
    fig("1", [st([(ox, 0), (ox, CAP)]), st([(ox, T - 4), (F * 0.06, CAP * 0.70)])])
    fig("2", [st([(L, T - c - a * 0.7), (L, T - c), (L + c, T), (R - c, T), (R, T - c), (R, CAP * 0.56), (L + s * 0.10, B)]), st([(0, B), (F, B)])])
    q = min(c, (T - M) / 2)
    fig("3", [st([(L, T - c - a * 0.3), (L, T - c), (L + c, T), (R - 8 - q, T), (R - 8, T - q), (R - 8, M + q), (R - 8 - q, M), (F * 0.34, M)]),
              st([(F * 0.34, M), (R - q, M), (R, M - q), (R, B + q), (R - q, B), (L + c, B), (L, B + c), (L, B + c + a * 0.3)])])
    fy = CAP * 0.235
    fig("4", [st([(F * 0.72, 0), (F * 0.72, CAP)]), st([(F, fy), (0, fy)]), st([(F * 0.66, CAP + 40), (s * 0.40, fy)])])
    glyphs["4"] = (glyphs["4"][0].intersection(box((adv - F) / 2, 0, (adv + F) / 2, CAP)), glyphs["4"][1])
    fm = CAP * 0.60
    fig("5", [st([(F - 14, T), (L + 6, T), (L + 6, fm), (R - c, fm), (R, fm - c), (R, B + c), (R - c, B), (L + c, B), (L, B + c), (L, B + c + a * 0.3)])])
    sm6 = CAP * 0.575
    fig("6", [loop(L, R, B, sm6, c), st([(R - 6, T - c - 4), (R - 6, T - c), (R - 6 - c, T), (L + c, T), (L, T - c), (L, B + c)])])
    fig("9", [loop(L, R, CAP - sm6, T, c), st([(L + 6, B + c + 4), (L + 6, B + c), (L + 6 + c, B), (R - c, B), (R, B + c), (R, T - c)])])
    fig("7", [st([(0, T), (F, T)]), st([(F - s * 0.62, T + h * 0.2), (F * 0.34, -40)])])
    fig("8", [loop(L, R, B, M, min(c, (M - B) / 2)), loop(L + 10, R - 10, M, T, min(c, (T - M) / 2))])

    # ------------------------------------------------------------ signs
    d = s * 1.06
    put(".", d, [cut.bar(0, 0, d, d * cut.k)], ".", ".")
    put(",", d, [Polygon([(0, 0), (0, d * cut.k), (d, d * cut.k), (d, 0), (d * 0.42, -h * 0.95), (d * 0.02, -h * 0.95), (d * 0.38, 0)])], ".", ".")
    y2 = XH - d * cut.k
    put(":", d, [cut.bar(0, 0, d, d * cut.k), cut.bar(0, y2, d, y2 + d * cut.k)], ".", ".")
    put(";", d, [glyphs[","][0].buffer(0), cut.bar(cut.side * 0.55, y2, cut.side * 0.55 + d, y2 + d * cut.k)], ".", ".")
    glyphs[";"] = (affinity.translate(glyphs[";"][0], -cut.side * 0.55, 0), glyphs[","][1])
    put("!", d, [cut.bar(0, 0, d, d * cut.k), Polygon([(d * 0.03, CAP), (d * 0.97, CAP), (d * 0.82, h * 2.1), (d * 0.18, h * 2.1)])], ".", ".")
    W = w(410); R = W - s / 2; qx = W * 0.46
    put("?", W, [st([(L, T - c - a * 0.3), (L, T - c), (L + c, T), (R - c, T), (R, T - c), (R, CAP * 0.60), (qx, CAP * 0.40), (qx, h * 2.0)]), cut.bar(qx - d / 2, 0, qx + d / 2, d * cut.k)], "(", "(")
    tick = Polygon([(0, CAP + 20), (d, CAP + 20), (d * 0.72, CAP * 0.66), (d * 0.28, CAP * 0.66)])
    put("'", d, [tick], ".", ".")
    put('"', d * 2.35, [tick, affinity.translate(tick, d * 1.35, 0)], ".", ".")
    hook = Polygon([(0, CAP + 20), (d, CAP + 20), (d, CAP + 20 - d * 0.75), (d * 0.45, CAP * 0.66), (0.05 * d, CAP * 0.66), (d * 0.36, CAP + 20 - d * 0.75), (0, CAP + 20 - d * 0.75)])
    put("\u2019", d, [hook], ".", ".")
    put("\u2018", d, [affinity.rotate(hook, 180, origin=(d / 2, (CAP * 1.66 + 20) / 2))], ".", ".")
    put("\u201d", d * 2.3, [hook, affinity.translate(hook, d * 1.3, 0)], ".", ".")
    put("\u201c", d * 2.3, [affinity.rotate(x, 180, origin=(d * 1.15, (CAP * 1.66 + 20) / 2)) for x in (hook, affinity.translate(hook, d * 1.3, 0))], ".", ".")
    y = CAP * 0.375
    put("-", w(250), [cut.bar(0, y - h / 2, w(250), y + h / 2)], ".", ".")
    put("\u2013", w(430), [cut.bar(0, y - h / 2, w(430), y + h / 2)], ".", ".")
    put("\u2212", w(400), [cut.bar(0, y - h / 2, w(400), y + h / 2)], ".", ".")
    W = w(400)
    put("+", W, [cut.bar(0, y - h / 2, W, y + h / 2), cut.bar(W / 2 - s / 2, y - W / 2 * 0.96, W / 2 + s / 2, y + W / 2 * 0.96)], ".", ".")
    put("=", W, [cut.bar(0, y + h * 0.45, W, y + h * 1.45), cut.bar(0, y - h * 1.45, W, y - h * 0.45)], ".", ".")
    put("\u00d7", W, [st([(30, y - W * 0.40), (W - 30, y + W * 0.40)]), st([(30, y + W * 0.40), (W - 30, y - W * 0.40)])], ".", ".")
    W = w(380)
    put("/", W, [st([(s * 0.42, -110), (W - s * 0.42, CAP + 70)])], "/", "/", -60, CAP + 20)
    put("\\", W, [st([(s * 0.42, CAP + 70), (W - s * 0.42, -110)])], "/", "/", -60, CAP + 20)
    W = w(230); pc = lc * 1.1
    put("(", W, [st([(W, CAP + 40 - h / 2), (L + pc, CAP + 40 - h / 2), (L, CAP + 40 - h / 2 - pc), (L, -100 + h / 2 + pc), (L + pc, -100 + h / 2), (W, -100 + h / 2)])], "(", ".")
    put(")", W, [st([(0, CAP + 40 - h / 2), (W - L - pc, CAP + 40 - h / 2), (W - L, CAP + 40 - h / 2 - pc), (W - L, -100 + h / 2 + pc), (W - L - pc, -100 + h / 2), (0, -100 + h / 2)])], ".", "(")
    put("[", W, [st([(W, CAP + 40 - h / 2), (L, CAP + 40 - h / 2), (L, -100 + h / 2), (W, -100 + h / 2)])], "|", ".")
    put("]", W, [st([(0, CAP + 40 - h / 2), (W - L, CAP + 40 - h / 2), (W - L, -100 + h / 2), (0, -100 + h / 2)])], ".", "|")
    t = s * 0.72
    small = Cut(t, cut.k, c * 0.52, lc * 0.52, cut.side, 0)
    def ringlet(x, y0, wide, tall):
        l, r, b, o, q = x + t / 2, x + wide - t / 2, y0 + t * cut.k / 2, y0 + tall - t * cut.k / 2, c * 0.52
        return small.stroke([(l + q, b), (r - q, b), (r, b + q), (r, o - q), (r - q, o), (l + q, o), (l, o - q), (l, b + q)], True)
    rw = w(262)
    put("%", rw * 2 + s * 1.2, [ringlet(0, CAP * 0.47, rw, CAP * 0.53), ringlet(rw + s * 1.2, 0, rw, CAP * 0.53),
                                small.stroke([(rw * 0.66, -60), (rw * 1.34 + s * 1.2, CAP + 60)])], "(", "(", 0, CAP)
    put("\u00b0", w(240), [ringlet(0, CAP * 0.53, w(240), CAP * 0.49)], "(", "(")
    put("\u2026", d * 4.4, [cut.bar(d * 1.7 * i, 0, d * 1.7 * i + d, d * cut.k) for i in range(3)], ".", ".")
    W = w(530); R = W * 0.80; q = c * 0.8; am = CAP * 0.56
    put("&", W, [st([(R - s / 2, T - q - 10), (R - s / 2, T - q), (R - s / 2 - q, T), (L + 16 + q, T), (L + 16, T - q), (L + 16, am + 20), (W + 10, -70)]),
                 st([(L + 60, am - 8), (L + q * 0.8, am - 8), (L, am - 8 - q * 0.8), (L, B + q), (L + q, B), (R - q * 1.1, B), (W - s * 0.42, CAP * 0.27), (W - s * 0.42, CAP * 0.40)])], "(", "/", 0, CAP)
    W = w(520)
    put("#", W, [small.stroke([(W * 0.22, 0), (W * 0.34, CAP)]), small.stroke([(W * 0.62, 0), (W * 0.74, CAP)]),
                 small.stroke([(0.02 * W, CAP * 0.33), (W * 0.93, CAP * 0.33)]), small.stroke([(W * 0.07, CAP * 0.67), (W * 0.98, CAP * 0.67)])], "/", "/", 0, CAP)
    W = w(320)
    put("*", W, [small.stroke([(W / 2, CAP * 0.50), (W / 2, CAP + 20)]), small.stroke([(0, CAP * 0.64), (W, CAP * 0.88)]), small.stroke([(0, CAP * 0.88), (W, CAP * 0.64)])], ".", ".")
    put("|", s * 0.8, [cut.bar(0, DESC, s * 0.8, ASC)])
    W = w(420)
    put("<", W, [st([(W + 20, y + W * 0.52), (s * 0.5, y), (W + 20, y - W * 0.52)])], ".", ".")
    put(">", W, [st([(-20, y + W * 0.52), (W - s * 0.5, y), (-20, y - W * 0.52)])], ".", ".")
    put("_", w(400), [cut.bar(0, -h, w(400), 0)], ".", ".")
    glyphs[" "] = (Polygon(), round(200 + cut.side * 0.6))
    glyphs["\u00a0"] = glyphs[" "]
    return glyphs


NAMES = {" ": "space", "\u00a0": "nbspace", ".": "period", ",": "comma", ":": "colon", ";": "semicolon", "!": "exclam",
         "?": "question", "'": "quotesingle", '"': "quotedbl", "\u2019": "quoteright", "\u2018": "quoteleft",
         "\u201d": "quotedblright", "\u201c": "quotedblleft", "-": "hyphen", "\u2013": "endash", "\u2212": "minus",
         "+": "plus", "=": "equal", "\u00d7": "multiply", "/": "slash", "\\": "backslash", "(": "parenleft", ")": "parenright",
         "[": "bracketleft", "]": "bracketright", "%": "percent", "\u00b0": "degree", "\u2026": "ellipsis", "&": "ampersand",
         "#": "numbersign", "*": "asterisk", "|": "bar", "<": "less", ">": "greater", "_": "underscore",
         **{str(i): n for i, n in enumerate("zero one two three four five six seven eight nine".split())}}

KERN = """
languagesystem DFLT dflt;
languagesystem latn dflt;
@round = [a c d e g o q s];
@stem = [m n p r u];
@slope = [v w y];
feature kern {
    pos [T] @round %(t)d; pos [T] @stem %(ts)d; pos [T] @slope %(ts)d; pos [T] [A] %(a)d; pos [T] [period comma hyphen] %(p)d;
    pos [V W Y] @round %(ts)d; pos [V W Y] @stem %(v)d; pos [V W Y] [A] %(a)d; pos [V W Y] [period comma] %(p)d;
    pos [P F] [A] %(a)d; pos [P F] [period comma] %(p)d; pos [P F] @round %(v)d;
    pos [A] [T] %(a)d; pos [A] [V W Y] %(a)d; pos [L] [T V W Y] %(a)d; pos [L] [y v quoteright quotesingle] %(ts)d;
    pos [r] [period comma] %(ts)d; pos [r] [a] %(v)d; pos @slope [period comma] %(ts)d; pos [f] [period comma a] %(v)d;
    pos [k K R X x] @round %(v)d; pos [zero one two three four five six seven eight nine] [colon] -6; pos [seven] [period comma] %(ts)d;
} kern;
"""


def outline(g):
    pen = TTGlyphPen(None)
    parts = [] if g.is_empty else (list(g.geoms) if isinstance(g, MultiPolygon) or hasattr(g, "geoms") else [g])
    for p in parts:
        if not isinstance(p, Polygon) or p.area < 30:
            continue
        p = orient(p.simplify(0.6), -1.0)
        for ring in [p.exterior, *p.interiors]:
            pts = [(round(x), round(y)) for x, y in ring.coords[:-1]]
            pts = [q for i, q in enumerate(pts) if q != pts[i - 1]]
            if len(pts) < 3:
                continue
            pen.moveTo(pts[0])
            for q in pts[1:]:
                pen.lineTo(q)
            pen.closePath()
    return pen.glyph()


def write(cut: Cut, style: str, file: Path):
    glyphs = build(cut)
    names = {ch: NAMES.get(ch, ch) for ch in glyphs}
    order = [".notdef", *names.values()]
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({ord(ch): n for ch, n in names.items()})
    shapes = {".notdef": outline(box(60, 0, 400, CAP).difference(box(120, 60, 340, CAP - 60)))}
    metrics = {".notdef": (460, 60)}
    for ch, (g, adv) in glyphs.items():
        shapes[names[ch]] = outline(g)
        metrics[names[ch]] = (adv, 0 if g.is_empty else round(g.bounds[0]))
    fb.setupGlyf(shapes)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=900, descent=-240)
    fb.setupNameTable({"familyName": "Breach", "styleName": style, "uniqueFontIdentifier": "Breach " + style,
                       "fullName": "Breach " + style, "psName": "Breach-" + style, "version": "Version 1.000",
                       "licenseDescription": "CC0 1.0, made for the BREACH sample"})
    fb.setupOS2(sTypoAscender=900, sTypoDescender=-240, sTypoLineGap=0, usWinAscent=940, usWinDescent=260,
                sxHeight=XH, sCapHeight=CAP, usWeightClass=700 if style == "Text" else 900)
    fb.setupPost()
    k = cut.side
    addOpenTypeFeaturesFromString(fb.font, KERN % dict(t=-round(k * 1.15), ts=-round(k * 0.62), a=-round(k * 0.95), p=-round(k * 1.35), v=-round(k * 0.34)))
    fb.save(file)
    return glyphs


#              s    k     c    lc  side wider
TEXT = Cut(112, 0.88, 118, 96, 58, 0)
HEAVY = Cut(156, 0.77, 106, 86, 50, 62)

if __name__ == "__main__":
    write(TEXT, "Text", HERE / "breach_text.ttf")
    write(HEAVY, "Heavy", HERE / "breach_heavy.ttf")
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw, ImageFont
        im = Image.new("RGB", (1900, 1500), (58, 52, 48))
        dr = ImageDraw.Draw(im)
        ink = (244, 239, 228)
        y = 20
        for file, size, text in [
            ("breach_heavy", 190, "BREACH"), ("breach_heavy", 64, "Play  Free play  Training  Challenges  Quit"),
            ("breach_heavy", 64, "The block is yours  0123456789  10:12"), ("breach_heavy", 40, "ABCDEFGHIJKLMNOPQRSTUVWXYZ & abcdefghijklmnopqrstuvwxyz"),
            ("breach_text", 64, "ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789"), ("breach_text", 64, "abcdefghijklmnopqrstuvwxyz .,:;!?'\"()[]+-=/%&#*°×…"),
            ("breach_text", 40, "Its front can't be hurt. Get behind it.  Hook a car, swing it. “Nailed it”"),
            ("breach_text", 28, "Its front can't be hurt. Get behind it.  Hook a car, swing it.  Clear the street  Bring down the Landlord  Top speed 41 m/s"),
            ("breach_text", 24, "Through every ring. Be fast.  Bronze 1:40.0  Best 0:58.4  Mouse speed  Stick speed  View 95°  Turned round  Automatic (High)  100 %"),
            ("breach_heavy", 30, "Mouse speed  Stick speed  View  Up and down  Shake  Quality  Automatic (High)  Full screen  Everything 80 %"),
            ("breach_heavy", 24, "Bulwark  Paver  Hive Truck  The Landlord  Kites  Balloonist  Hornet  Magpie  Hook a car  Go on  Start over  Leave to title"),
        ]:
            f = ImageFont.truetype(str(HERE / (file + ".ttf")), size)
            dr.text((30, y), text, font=f, fill=ink)
            y += int(size * 1.32) + 14
        im.save(sys.argv[1])
