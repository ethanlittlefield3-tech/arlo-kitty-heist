"""Struck (Fx.hit) and landed (Fx.thud), by what it is made of and how big.

s: a fist-sized thing, m: a door, l: a car. Struck is the touch first; landed is the weight first.
"""
import numpy as np
from dsp import add, bp, db, drive, env, hp, knock, lp, mix, secs, slap, struck, uni
from maker import sound
from breaking import ROCK, close, gone, norm, pour, rain, stone
from real import CLANG, DEEP, IRON, JUNK, PANE, RING, SHARDS, SHEET, SPLASH, STONE, WOOD, GLASS, big, cutout, dense, felt, pick, rec, scatter

TIN = ["metal_02", "metal_11", "metal_03", "metal_01", "metal_hit_01", "metal_hit_03", "metal_hit_04"]
PLANK = ["wooden_01", "wooden_02", "wooden_03", "wooded_box_open", "bfh1_wood_hit_02"]
SOFT = ["other_07", "weird_05", "door_close_03", "slam_02"]


# ---------------------------------------------------------------- struck

@sound("hits/strike_concrete_s", n=6, lufs=-19, push=6)
def concrete_s(i):
    y = mix((rec(pick(STONE, i), 0.85, stop=0.35), 0), (hp(rec(pick(ROCK, i), 1.3, stop=0.2), 1200), -4), (slap(0.1, 1600, 10000, 0.03), -5), (knock(0.12, 280, 140, 0.01, 0.06), -5))
    return drive(close(y, 0.35), 4)


@sound("hits/strike_concrete_m", n=6, lufs=-16, push=7)
def concrete_m(i):
    y = mix((gone(dense(big(pick(ROCK, i), ((0.45, 0), (0.85, 0))), 6), 0.45, 0.02), 0), (slap(0.15, 1100, 9500, 0.05), -4), (knock(0.25, 220, 92, 0.018, 0.12), -2),
            (rec(pick(STONE, i + 2), 0.8, stop=0.35), -7, 0.05), (rain(0.6, STONE, env(0.6, (0, 0), (0.08, 24), (0.6, 0)), (0.7, 1.4)), -7, 0.04))
    return drive(close(y, 0.65), 5)


@sound("hits/strike_concrete_l", n=5, lufs=-13, push=8)
def concrete_l(i):
    y = mix((stone(i, 1.2, 1.4, 1, -2, 1), 0), (gone(dense(rec(pick(DEEP, i), 0.5), 8), 0.5, 0.03), -1), (rec(pick(IRON, i), 0.8), -12))
    return drive(close(y, 1.2), 5)


@sound("hits/strike_metal_s", n=7, lufs=-18, push=6)
def metal_s(i):
    y = mix((rec(pick(TIN, i), uni(0.9, 1.1)), 0), (slap(0.08, 2200, 12000, 0.03), -7), (knock(0.1, 320, 170, 0.01, 0.05), -7))
    return drive(close(y, 0.5), 4)


@sound("hits/strike_metal_m", n=6, lufs=-15, push=7)
def metal_m(i):
    y = mix((gone(dense(rec(pick(IRON, i), 0.85), 6), 0.6, 0.02), 0), (rec(pick(CLANG, i), 0.62), -2), (slap(0.12, 1500, 10000, 0.05), -4), (knock(0.25, 230, 96, 0.018, 0.12), -3),
            (rec(pick(RING, i), 0.9), -10))
    return drive(close(y, 0.95), 5)


@sound("hits/strike_metal_l", n=5, lufs=-12.5, push=8)
def metal_l(i):
    y = mix((gone(dense(rec(pick(IRON, i), 0.5), 8), 1.0, 0.04), 0), (big(pick(CLANG, i), ((0.36, 0), (0.7, -3))), -1), (rec(pick(RING, i), 0.55), -5), (slap(0.2, 1000, 10000, 0.07), -3),
            (knock(0.5, 180, 64, 0.03, 0.28), -1), (gone(big(pick(SHEET, i), ((0.6, 0),)), 0.6), -8, 0.04))
    return drive(felt(close(y, 1.6), -4, -5), 5)


@sound("hits/strike_glass_s", n=5, lufs=-20, push=5)
def glass_s(i):
    return close(mix((rec(pick(PANE, i), uni(0.85, 1.05)), 0), (rec(pick(SHARDS, i), 1.1, stop=0.3), -8, 0.02), (knock(0.08, 420, 260, 0.01, 0.04), -12)), 0.5)


@sound("hits/strike_glass_m", n=5, lufs=-17, push=6)
def glass_m(i):
    y = mix((rec(pick(PANE, i), 0.6), 0), (rec(pick(GLASS, i), 1.1, stop=0.5), -5, 0.004), (knock(0.2, 260, 130, 0.015, 0.08), -7), (rec(pick(SHARDS, i), 0.9, stop=0.5), -8, 0.05))
    return drive(close(y, 0.8), 3)


@sound("hits/strike_glass_l", n=4, lufs=-15, push=7)
def glass_l(i):
    y = mix((big(pick(GLASS, i), ((0.6, 0), (1.0, -1))), 0), (rec(pick(PANE, i), 0.42), -2), (knock(0.35, 190, 84, 0.025, 0.16), -4), (rain(1.0, SHARDS, env(1.0, (0, 0), (0.08, 30), (1.0, 0)), (0.7, 1.5)), -6, 0.05))
    return drive(close(y, 1.2), 4)


@sound("hits/strike_wood_s", n=5, lufs=-19, push=6)
def wood_s(i):
    return drive(close(mix((rec(pick(PLANK, i), uni(0.85, 1.05)), 0), (slap(0.06, 1500, 8000, 0.02), -8)), 0.35), 3)


@sound("hits/strike_wood_m", n=5, lufs=-16, push=7)
def wood_m(i):
    y = mix((big(pick(PLANK, i), ((0.55, 0), (0.9, -3))), 0), (rec(pick(WOOD, i), 0.9, stop=0.4), -4, 0.004), (knock(0.2, 210, 100, 0.02, 0.10), -4))
    return drive(close(y, 0.65), 5)


@sound("hits/strike_wood_l", n=4, lufs=-14, push=7)
def wood_l(i):
    y = mix((big(pick(WOOD, i), ((0.5, 0), (0.85, 0))), 0), (gone(dense(rec(pick(PLANK, i), 0.4), 7), 0.5), -1), (knock(0.4, 170, 70, 0.03, 0.2), -2), (rec(pick(WOOD, i + 2), 0.75), -6, 0.09))
    return drive(close(y, 1.1), 5)


def soil(i, size):
    k = size ** -0.2
    y = mix((lp(rec(pick(SOFT, i), 0.8 * k), 1400), 0), (knock(0.25 * size ** 0.3, 150 * k, 62 * k, 0.025, 0.14 * size ** 0.4), -1),
            (bp(rain(0.35 + 0.2 * size, STONE, env(0.35 + 0.2 * size, (0, 120), (0.1, 50), (0.35 + 0.2 * size, 0)), (1.3, 2.4), piece=0.15), 700, 6000), -8, 0.004), (slap(0.12, 250, 2600, 0.07), -6))
    return y


@sound("hits/strike_dirt_s", n=5, lufs=-20, push=6)
def dirt_s(i):
    return drive(close(soil(i, 0.4), 0.4), 4)


@sound("hits/strike_dirt_m", n=5, lufs=-17, push=7)
def dirt_m(i):
    return drive(close(soil(i, 1.0), 0.65), 5)


@sound("hits/strike_dirt_l", n=4, lufs=-14, push=8)
def dirt_l(i):
    return drive(felt(close(soil(i, 2.6), 1.1), -3, -5), 6)


for _k, (_n, _t, _r, _l) in {"s": (4, 0.55, 1.05, -21), "m": (4, 0.95, 0.62, -17), "l": (3, 1.7, 0.36, -14)}.items():
    def _water(i, t=_t, r=_r):
        y = mix((big(pick(SPLASH, i), ((r, 0), (r * 1.7, -3))), 0), (rec(pick(["plop_01", "plop_02"], i), r * 0.7), -5), (knock(0.3, 170 * r ** 0.4, 80 * r ** 0.4, 0.03, 0.13 / r ** 0.5), -8))
        return drive(close(y, t), 4)
    sound("hits/strike_water_" + _k, n=_n, lufs=_l, push=6)(_water)
    sound("hits/thud_water_" + _k, n=_n, lufs=_l, push=6)(lambda i=0, t=_t, r=_r, f=_water: f(i + 1, t * 1.1, r * 0.85))


@sound("hits/strike_field_s", n=3, lufs=-19, push=5)
def field_s(i):
    return zap(i, 0.4, 1.3)


@sound("hits/strike_field_m", n=3, lufs=-16, push=6)
def field_m(i):
    return zap(i, 0.7, 1.0)


@sound("hits/strike_field_l", n=3, lufs=-14, push=7)
def field_l(i):
    return zap(i, 1.2, 0.7)


def zap(i, t, r):
    """The border answers: a wall of current, and nothing of it gives."""
    n = secs(t)
    f = np.full(n, 118.0 * r)
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(f) / 48000)) * (0.6 + 0.4 * np.random.default_rng(i).random(n // 400 + 1).repeat(400)[:n])
    y = mix((bp(buzz, 220, 5200), 0), (slap(t, 1800, 12000, 0.05), -1), (norm(struck(t, "glass", 640 * r, "glass", 7000, 10, 1.4)), -4), (knock(t, 210 * r, 95 * r, 0.02, 0.14), -2))
    return drive(gone(norm(y), t * 1.1, 0.02), 5)


for _k in "sml":
    sound("hits/thud_field_" + _k, n=2, lufs={"s": -21, "m": -18, "l": -16}[_k], push=5)(lambda i=0, k=_k: zap(i + 3, {"s": 0.35, "m": 0.6, "l": 1.0}[k], {"s": 1.15, "m": 0.85, "l": 0.6}[k]))


sound("ground/field", n=2, lufs=-23, push=5)(lambda i=0: zap(i + 5, 0.3, 1.4))
sound("ground/field_big", n=2, lufs=-19, push=5)(lambda i=0: zap(i + 7, 0.45, 1.1))


# ---------------------------------------------------------------- landed

@sound("hits/thud_concrete_s", n=7, lufs=-21, push=6)
def t_concrete_s(i):
    y = mix((rec(pick(STONE, i), uni(0.7, 0.95), stop=0.4), 0), (knock(0.1, 210, 120, 0.012, 0.05), -5), (rec(pick(STONE, i + 4), 1.1, stop=0.2), -9, uni(0.06, 0.12)))
    return close(y, 0.42)


@sound("hits/thud_concrete_m", n=7, lufs=-17.5, push=7)
def t_concrete_m(i):
    y = mix((big(pick(STONE, i), ((0.4, 0), (0.75, -2))), 0), (gone(dense(rec(pick(DEEP, i), 0.75), 6), 0.4, 0.01), -3), (knock(0.25, 170, 78, 0.02, 0.13), -1), (rec(pick(STONE, i + 3), 0.8, stop=0.3), -9, uni(0.10, 0.16)))
    return drive(close(y, 0.75), 5)


@sound("hits/thud_concrete_l", n=6, lufs=-14, push=8)
def t_concrete_l(i):
    y = mix((gone(dense(rec(pick(DEEP, i), 0.45), 8), 0.7, 0.03), 0), (gone(dense(big(pick(STONE, i), ((0.26, 0), (0.45, 0))), 7), 0.8, 0.03), 0), (knock(0.6, 140, 54, 0.04, 0.32), 1),
            (gone(big(pick(ROCK, i), ((0.5, 0), (0.85, -3))), 0.5), -4), (rain(1.3, STONE, env(1.3, (0, 0), (0.1, 20), (1.3, 0)), (0.5, 1.2)), -8, 0.05))
    return drive(felt(close(y, 1.4), -4, -4), 6)


@sound("hits/thud_metal_s", n=6, lufs=-20, push=6)
def t_metal_s(i):
    return close(mix((rec(pick(TIN, i + 2), uni(0.75, 0.95)), 0), (rec(pick(JUNK, i), 1.2, stop=0.35), -7, uni(0.05, 0.1))), 0.55)


@sound("hits/thud_metal_m", n=6, lufs=-16.5, push=7)
def t_metal_m(i):
    y = mix((gone(dense(rec(pick(IRON, i), 0.7), 6), 0.6, 0.02), 0), (big(pick(JUNK, i), ((0.6, 0), (1.0, -4))), -2), (knock(0.3, 170, 76, 0.022, 0.15), -2), (rec(pick(SHEET, i), 0.8), -8, 0.09))
    return drive(close(y, 1.0), 5)


@sound("hits/thud_metal_l", n=5, lufs=-13, push=8)
def t_metal_l(i):
    y = mix((gone(dense(rec(pick(IRON, i), 0.42), 8), 1.0, 0.04), 0), (gone(dense(big(pick(JUNK, i), ((0.33, 0), (0.6, -1))), 6), 1.1, 0.04), -2), (knock(0.7, 140, 50, 0.04, 0.36), 0),
            (rec(pick(RING, i), 0.45), -8), (gone(rec(pick(SHEET, i), 0.5), 0.8), -8, 0.10), (slap(0.15, 900, 8000, 0.05), -7))
    return drive(felt(close(y, 1.7), -4, -4), 6)


@sound("hits/thud_glass_s", n=5, lufs=-22, push=5)
def t_glass_s(i):
    return close(mix((rec(pick(SHARDS, i), uni(0.9, 1.15), stop=0.4), 0), (rec(pick(PANE, i), 1.2), -6)), 0.45)


@sound("hits/thud_glass_m", n=5, lufs=-18, push=6)
def t_glass_m(i):
    return close(mix((rec(pick(GLASS, i), 0.9), 0), (rec(pick(SHARDS, i), 0.7), -3, 0.03), (knock(0.15, 220, 110, 0.015, 0.07), -8)), 0.9)


@sound("hits/thud_glass_l", n=4, lufs=-15.5, push=7)
def t_glass_l(i):
    y = mix((big(pick(GLASS, i + 1), ((0.55, 0), (0.95, 0))), 0), (gone(dense(rec(pick(DEEP, i), 0.7), 5), 0.4), -4), (rain(1.2, SHARDS, env(1.2, (0, 0), (0.08, 36), (1.2, 0)), (0.6, 1.4)), -5, 0.04))
    return drive(close(y, 1.3), 4)


@sound("hits/thud_wood_s", n=5, lufs=-21, push=6)
def t_wood_s(i):
    return close(mix((rec(pick(PLANK, i + 1), uni(0.7, 0.9)), 0), (rec(pick(PLANK, i + 3), 1.05), -9, uni(0.07, 0.12))), 0.4)


@sound("hits/thud_wood_m", n=5, lufs=-17.5, push=7)
def t_wood_m(i):
    return drive(close(mix((big(pick(PLANK, i), ((0.45, 0), (0.75, -4))), 0), (knock(0.25, 160, 80, 0.02, 0.12), -2), (rec(pick(WOOD, i), 0.8, stop=0.4), -9, 0.05)), 0.7), 4)


@sound("hits/thud_wood_l", n=4, lufs=-14.5, push=7)
def t_wood_l(i):
    y = mix((gone(dense(rec(pick(PLANK, i), 0.33), 7), 0.7), 0), (big(pick(WOOD, i), ((0.45, 0), (0.8, -3))), -4), (knock(0.5, 135, 58, 0.035, 0.25), 0))
    return drive(felt(close(y, 1.1), -3, -5), 5)


for _k, (_n, _t, _s, _l) in {"s": (5, 0.35, 0.35, -22), "m": (5, 0.6, 1.0, -18), "l": (4, 1.1, 3.0, -14.5)}.items():
    sound("hits/thud_dirt_" + _k, n=_n, lufs=_l, push=7)(lambda i=0, t=_t, s=_s: drive(close(lp(soil(i + 1, s), 3200), t), 5))
