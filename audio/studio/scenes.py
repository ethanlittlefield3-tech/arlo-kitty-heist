"""The title's wall, the suit that is put on, the Landlord's entrance and the ending.

These are heard once and with nothing beside them, so they are longer and wider than what the fight is made of.
Times come from ui/menu/wall.gd and flow/scenes/*.gd: when a picture changes there, look here too.
"""
import numpy as np
from dsp import *
from maker import sound
import dsp
from breaking import ROCK, boom, close, gone, norm, rain, stone, two
from exo import CATCH, LOWS, TIN, motor, rattle
from real import BLAST, CLANG, DEEP, IRON, POUR, SHEET, SHOT, STONE, _raw, big, cutout, dense, felt, pick, rec
from robots import CHORD, arc, around, blend, groan, organ, restless, still


def held(name, t, rate=1.0, lo=0.0):
    """A machine that runs, as a loop of t seconds."""
    x = pitched(_raw(name), rate)
    n = secs(t) + secs(0.4)
    x = np.tile(x[: len(x) - secs(0.02)], int(np.ceil(n / len(x))) + 1)[:n] if len(x) < n else x[:n]
    y = loop_of(x, 0.4)[: secs(t)]
    return norm(hp(y, lo) if lo else y)


def past(x, side, at=0.45, wide_=0.9):
    """Something that comes by one ear: it grows until `at` (0..1 of its length) and is gone behind."""
    n = len(x)
    u = np.linspace(0, 1, n)
    g = np.exp(-((u - at) / 0.22) ** 2)
    p = (0.5 + side * wide_ * 0.5 * np.clip(0.25 + u / at * 0.75, 0, 1)) * np.pi / 2
    return np.stack([x * g * np.cos(p), x * g * np.sin(p)], 1)


# ---------------------------------------------------------------- the title: a wall of concrete

@sound("scenes/saw", loop=True, lufs=-19, push=4)
def saw_():
    """A diamond blade as tall as a man in reinforced concrete: the motor, the segments that bite, water and grit."""
    t = 3.0
    turn_ = turns(9.0, t)                                       # the blade goes round nine times a second
    bite_ = turns(9.0 * 34, t)                                  # thirty-four segments
    ph = np.arange(secs(t)) / SR
    lean = 0.72 + 0.28 * np.sin(2 * np.pi * turn_ * ph) ** 2    # it is never quite round
    seg = np.maximum(np.sin(2 * np.pi * bite_ * ph), 0) ** 3
    grit = around(lambda v: formant(v, ((1250, 4, 0), (2300, 6, 2), (3700, 7, 0), (6100, 5, -6))), white(t) * (0.25 + 0.75 * seg))
    steel = around(lambda v: formant(v, ((2130, 40, 0), (3380, 45, -3), (5230, 45, -7))), white(t) * (0.3 + 0.7 * seg))
    slip = 0.75 + 0.25 * restless(t, 1.0, 1.0)
    return still(mix((norm(grit) * lean * slip, 0), (norm(steel) * lean, -5), (held("machine_10", t, 0.62), -5), (held("machine_04", t, 0.50, 120), -8),
                     (norm(around(lambda v: bp(v, 90, 420, 1), brown(t))) * lean, -7)))


@sound("scenes/letter", n=6, lufs=-13, push=8)
def letter(i):
    """A letter of a ton falls out of the wall and lands on its edge."""
    t = 1.7
    k = 0.92 + 0.035 * i
    y = mix((stone(i, t, 2.2, -3, 1, 2), 0),
            (gone(dense(rec(pick(DEEP, i), 0.42 * k), 9), 0.7, 0.03), 1),
            (knock(1.0, 150, 47, 0.05, 0.55), 1),
            (gone(dense(rec(pick(LOWS, i + 1), 0.45 * k), 8), 0.5, 0.02), -1),
            (gone(dense(rec(pick(DEEP, i + 2), 0.55), 6), 0.4), -7, uni(0.15, 0.2)))        # it falls over
    return drive(felt(close(in_room(y, "street", -20), t, 0.5), -4, -4), 5)


@sound("scenes/crack", n=2, lufs=-11, push=9)
def crack(i):
    """The spike goes in, and the lines run through the whole wall in a quarter of a second."""
    t = 1.9
    y = mix((gone(dense(big(pick(IRON, i), ((0.42, 2), (0.70, 0), (1.05, -3))), 9), 0.5, 0.03), 2),
            (gone(dense(rec(pick(CLANG, i), 0.72), 6), 0.45, 0.01), -2),
            (gone(hp(rec(pick(SHOT, i), 1.0), 900), 0.2), 0), (slap(0.2, 1000, 13000, 0.07), 0),
            (knock(0.8, 250, 74, 0.03, 0.3), -1))
    y = two(fit(y, t))
    at, gap = 0.035, 0.046
    for k in range(9):                                                                      # each line a little sooner than the last
        c = mix((hp(rec(pick(ROCK, i + k), uni(0.8, 1.3), stop=0.5), 500), 0), (slap(0.08, 1200, 11000, 0.02), -3), (rec(pick(STONE, i + k), 0.6, stop=0.3), -6))
        y = add(y, pan(norm(gone(c, 0.16)), 0.5 + (0.12 + 0.30 * k / 8) * (1 if k % 2 else -1)), at, db(-6 + 0.6 * k))
        at += gap
        gap *= 0.86
    last = mix((dense(big(pick(ROCK, i + 1), ((0.33, 2), (0.6, 0))), 8), 0), (knock(0.6, 170, 58, 0.04, 0.3), 0), (slap(0.2, 700, 9000, 0.06), -4))
    y = add(y, two(norm(gone(last, 0.6, 0.02))), 0.262, db(-1))
    y = add(y, rain(1.4, STONE, env(1.4, (0, 0), (0.2, 34), (0.6, 14), (1.4, 0)), (0.4, 1.3), stereo=True), 0.30, db(-7))
    return drive(close(y, t, 0.5), 5)


@sound("scenes/open", n=1, lufs=-10, push=9)
def open_(i):
    """The wall breaks towards you: the blow, a hundred pieces past both ears, and behind them the open air."""
    t = 4.4
    y = two(mix((boom(1, 2.6, 2.0, 0.9), -8),
                (gone(dense(big("bfh1_breaking_01", ((0.30, 2), (0.55, 1), (0.9, 0))), 11), 0.9, 0.06), 4),
                (gone(dense(big("bfh1_breaking_02", ((0.42, 2), (0.75, 0))), 11), 0.8, 0.05), 4),
                (gone(dense(big(ROCK[1], ((0.36, 1), (0.7, 0))), 11), 0.8, 0.05), 3),
                (gone(dense(rec("bfh1_hit_07", 0.5), 10), 0.8, 0.04), 1), (gone(dense(rec("cannon_03", 0.5), 9), 0.8, 0.04), 1),
                (gone(dense(cutout("metal_12", 0.30, 1.23, 0.5, 0.001), 8), 0.7, 0.02), -3),
                (gone(hp(rec(SHOT[1], 0.85), 500), 0.3), 2),
                (knock(1.6, 150, 48, 0.08, 0.6), -6), (slap(0.4, 700, 13000, 0.10), 1)))
    y = fit(y, t) * env(t, (0, 1), (0.10, 1), (0.34, 0.62), (t, 0.62))[:, None]
    for k in range(30):                                                                     # pieces that miss your head
        size = logu(0.25, 1.0)
        n = uni(0.20, 0.46) * (0.7 + size)
        w = whoosh(n, uni(400, 900) / size ** 0.5, uni(1300, 2600) / size ** 0.5, uni(170, 380), 1.1, 0.45, 1.8)
        c = fit(norm(gone(dense(rec(pick(STONE, k), 0.36 / size ** 0.4), 5), 0.4)), n)
        y = add(y, past(norm(w) * 0.9 + c * 0.45, (-1) ** k * uni(0.5, 1.0)), 0.10 + 0.045 * k ** 0.95 * uni(0.8, 1.15), db(-11 + 4 * size - 0.10 * k))
    y = add(y, rain(2.6, STONE, env(2.6, (0, 0), (0.12, 46), (0.7, 20), (1.6, 7), (2.6, 0)), (0.3, 1.2), stereo=True) * env(2.6, (0, 0.3), (0.2, 1), (1.2, 0.5), (2.6, 0.12))[:, None], 0.10, db(-9))
    y = add(y, rain(2.2, BREAKSBIG, env(2.2, (0, 0), (0.25, 5), (1.0, 3), (2.2, 0)), (0.26, 0.55), stereo=True, piece=1.0) * env(2.2, (0, 1), (2.2, 0.25))[:, None], 0.24, db(-8))
    # what lies behind the wall: height and air
    a = np.stack([lp(bp(white(t), 260, 5200, 1), 3800, 1) for _ in range(2)], 1) * env(t, (0, 0), (0.5, 0.15), (1.7, 1), (2.8, 0.7), (t, 0))[:, None]
    y = add(y, a / np.max(np.abs(a)), 0.0, db(-20))
    y = close(in_room(y, "far", -19), t, 0.55)
    return drive(felt(y, -5, -5), 5)


BREAKSBIG = ["bfh1_breaking_01", "bfh1_breaking_02", "bfh1_rock_breaking_01", "bfh1_rock_breaking_02", "bfh1_rock_breaking_03"]


@sound("scenes/down", n=2, lufs=-11, push=9)
def down_(i):
    """Forty tons of wall drop into their place. After it there is no outside any more."""
    t = 2.2
    y = mix((gone(dense(big(pick(DEEP, i), ((0.26, 3), (0.42, 1), (0.7, -3))), 10), 1.0, 0.05), 2),
            (gone(dense(big(pick(ROCK, i), ((0.24, 2), (0.45, 0))), 9), 0.8, 0.04), 0),
            (gone(dense(rec("metal_slam_01", 0.36), 8), 0.8, 0.04), -1), (knock(1.4, 130, 38, 0.08, 0.9), 2), (slap(0.25, 400, 6000, 0.08), -4),
            (gone(dense(rec(pick(LOWS, i), 0.34), 8), 0.6, 0.03), -3, 0.11),                # it settles
            (rain(1.8, STONE, env(1.8, (0, 0), (0.1, 30), (0.7, 10), (1.8, 0)), (0.3, 0.9)), -9, 0.06))
    return drive(felt(close(in_room(lp(y, 6500, 1), "inside", -17), t, 0.5), -4, -3), 5)


# ---------------------------------------------------------------- the suit is put on

@sound("scenes/suit_open", lufs=-18, push=5)
def suit_open(i):
    """The back lets go: four catches, a breath of pressure, and the plates swing out on their motors."""
    t = 1.3
    y = zeros(t)
    for k, at in enumerate((0.0, 0.085, 0.155, 0.215)):
        y = add(y, norm(mix((gone(dense(rec(pick(CATCH, k), 0.62), 5), 0.12), 0), (gone(dense(rec(pick(IRON, k), 0.9), 5), 0.14), -3), (knock(0.15, 230, 110, 0.01, 0.07), -2))), at, db(-3 - k * 0.7))
    y = add(y, norm(hiss(0.8, 3300, 0.5) * env(0.8, (0, 0), (0.02, 1), (0.2, 0.5), (0.8, 0))), 0.23, db(-7))
    f = glide(0.85, (0, 105), (0.3, 190), (0.65, 170), (0.85, 90))
    y = add(y, norm(motor(0.85, f, 5.8)) * env(0.85, (0, 0), (0.08, 1), (0.68, 0.8), (0.85, 0)), 0.24, db(-7))
    y = add(y, norm(gone(dense(rec("door_close_03", 0.6), 5), 0.3)), 1.02, db(-6))
    return drive(close(in_room(y, "hall", -18), t, 0.25), 4)


@sound("scenes/plate", n=3, lufs=-16, push=6)
def plate_(i):
    """One heavy plate goes home and its catch falls in."""
    t = 0.75
    y = mix((gone(dense(rec(pick(["metal_slam_01", "door_close_03", "metal_09"], i), 0.55), 7), 0.55, 0.03), 1),
            (gone(rec(pick(SHEET, i), 0.72), 0.45), -4), (knock(0.5, 190, 74, 0.02, 0.2), -2), (slap(0.1, 700, 7000, 0.04), -3),
            (gone(dense(rec(pick(CATCH, i), 0.6), 5), 0.14), -5, uni(0.085, 0.11)), (rattle(0.4, 2400, 60), -20, 0.02))
    return drive(close(y, t), 4)


@sound("scenes/suit_shut", lufs=-14, push=7)
def suit_shut(i):
    """The last plate: a door as thick as an arm, the seal that takes the outside away, and three bolts."""
    t = 1.5
    y = mix((gone(dense(big("metal_slam_01", ((0.36, 3), (0.6, 0), (1.0, -5))), 9), 0.6, 0.03), 1), (gone(dense(rec("door_close_03", 0.40), 8), 0.5, 0.03), 0),
            (knock(0.9, 150, 46, 0.03, 0.45), 1), (slap(0.15, 500, 5000, 0.04), -5),
            (norm(lp(hiss(0.45, 1500, 0.4), 2600)) * env(0.45, (0, 0), (0.03, 1), (0.45, 0)), -8, 0.05))
    for k, at in enumerate((0.42, 0.53, 0.68)):
        y = add(y, norm(mix((gone(dense(rec(pick(CATCH, k + 1), 0.5), 6), 0.13), 0), (gone(dense(rec(pick(IRON, k), 0.72), 6), 0.2), 0), (knock(0.2, 190, 80, 0.012, 0.09), 0))), at, db(-5))
    return drive(close(in_room(y, "inside", -15), t), 4)


@sound("scenes/breath", lufs=-25, peak=-6, push=2)
def breath(i):
    """One breath in a helmet: in through the nose, out against the glass."""
    t = 1.5
    y = zeros(t)
    inn, out = 0.60, 0.78
    n = bp(pink(inn), 350, 6500, 1)
    a = formant(n, ((950, 3, 0), (1900, 4, 1), (3300, 4, 1), (5200, 4, -4))) * env(inn, (0, 0), (inn * 0.35, 0.8), (inn * 0.8, 1), (inn, 0)) ** 1.3
    y = add(y, a / np.max(np.abs(a)), 0.0, db(-3))
    n = bp(pink(out), 160, 4200, 1)
    b = formant(n, ((520, 3, 2), (1250, 4, 0), (2450, 4, -4))) * env(out, (0, 0), (0.05, 1), (out * 0.4, 0.55), (out, 0)) ** 1.2
    y = fit(add(y, b / np.max(np.abs(b)), inn + 0.05), t)
    d = secs(0.0009)                                            # the helmet: a small hard room round the head
    for g, k in ((0.42, 1), (0.25, 2.3), (0.16, 3.9)):
        y = y + g * np.concatenate([np.zeros(int(d * k)), y])[: len(y)]
    return hp(y, 120)


@sound("scenes/eyes", lufs=-22, push=4)
def eyes(i):
    """A cold lamp catches: two false starts, a third, and then it holds."""
    t = 1.15
    y = zeros(t)
    for at, long, g in ((0.0, 0.055, 0.6), (0.17, 0.085, 0.8), (0.33, 0.04, 0.6), (0.47, 0.68, 1.0)):
        m = saw(np.full(secs(long), 100.0)) * 0.5 + square(np.full(secs(long), 200.0), width=0.2) * 0.4
        buzz = norm(hp(drive(m, 10), 700) + 0.35 * bp(white(long), 2500, 9000) * np.abs(m))
        line = env(long, (0, 0.2), (0.012, 1), (min(0.09, long * 0.6), 0.45), (long, 0.0 if long > 0.2 else 0.3))
        glass = norm(struck(0.25, "glass", 3400, "glass", 12000, 8, 0.2))
        y = add(add(add(y, buzz * line, at + 0.006, 0.5 * g), glass, at, 0.35 * g), norm(gone(rec("switch_02", 1.7), 0.05)), at, 0.7 * g)
    return fit(y, t)


@sound("scenes/boot", lufs=-21, push=4)
def boot(i):
    """The visor wakes: the supply climbs, relays fall in one after the other, and at 1.4 s the picture is there."""
    t = 2.1
    f = glide(t, (0, 62), (0.5, 98), (1.3, 185), (1.45, 187), (t, 187))
    hum = (saw(f) * 0.6 + square(f * 2.0, width=0.32) * 0.4 + sine(f) * 0.4) * env(t, (0, 0), (0.25, 0.5), (1.3, 1), (1.42, 0.45), (t, 0))
    hum = hp(svf(hum, glide(t, (0, 420), (1.35, 3200), (1.5, 900), (t, 420)), 1.3, "lp"), 130)
    coil = fm(glide(t, (0, 700), (1.35, 3150), (t, 3150)), 1.0, 0.5) * env(t, (0, 0), (0.7, 0.25), (1.33, 1), (1.42, 0.12), (t, 0))
    y = mix((norm(hum), 0), (norm(coil), -19))
    for k, at in enumerate((0.10, 0.34, 0.45, 0.70, 0.78, 1.02)):
        y = add(y, norm(gone(rec(pick(CATCH, k), uni(1.0, 1.5)), 0.07)), at, db(-10 - (k % 3)))
    y = add(y, norm(mix((gone(rec("switch_02", 0.8), 0.10), 0), (knock(0.12, 420, 210, 0.01, 0.05), -4))), 1.40, db(-4))
    for k, r in enumerate((1.0, 1.5)):                          # two soft tones: ready
        y = add(y, sine(np.full(secs(0.5), 880.0 * r)) * decay(0.5, 0.42, 0.006), 1.41 + 0.075 * k, db(-17))
    return fit(y, t)


@sound("scenes/arm", lufs=-18, push=5)
def arm(i):
    """An arm of two hundred kilos lifts itself for the first time and finds its stop."""
    t = 1.05
    f = glide(0.62, (0, 78), (0.18, 172), (0.45, 150), (0.62, 96))
    y = mix((norm(motor(0.62, f, 5.2, 0.6)) * env(0.62, (0, 0), (0.05, 1), (0.5, 0.85), (0.62, 0)), -2), (norm(motor(0.62, f * 0.503, 7.1)) * env(0.62, (0, 0), (0.08, 1), (0.62, 0)), -6),
            (gone(dense(rec("metal_09", 0.62), 6), 0.35), -1, 0.60), (gone(dense(rec("tools_04", 0.6), 5), 0.14), -5, 0.655), (knock(0.3, 200, 78, 0.015, 0.14), -1, 0.60),
            (norm(hiss(0.3, 3600, 0.6) * decay(0.3, 0.25, 0.01)), -12, 0.62), (rattle(0.5, 2600, 60), -19, 0.61))
    return drive(close(y, t), 4)


@sound("scenes/clamp", lufs=-15, push=7)
def clamp(i):
    """A clamp as thick as a leg springs open."""
    t = 0.7
    y = mix((norm(hiss(0.28, 2600, 0.5) * decay(0.28, 0.2, 0.004)), -5), (gone(dense(rec("metal_hit_03", 0.60), 7), 0.35, 0.01), 0, 0.028), (gone(dense(rec("metal_07", 0.62), 7), 0.35, 0.02), 0, 0.03),
            (knock(0.4, 210, 74, 0.016, 0.18), 0, 0.03), (slap(0.1, 1000, 9000, 0.03), -4, 0.028), (gone(rec("spring_06", 0.6), 0.25), -12, 0.05),
            (gone(rec("metal_sheet_03", 0.8), 0.25), -9, 0.15))
    return drive(close(in_room(y, "hall", -19), t), 4)


@sound("scenes/drop", lufs=-12, push=8)
def drop(i):
    """Four hundred and fifty kilos fall for a third of a second, and the legs take them."""
    t = 1.5
    w = 0.02
    y = mix((gone(dense(big("slam_02", ((0.40, 3), (0.62, 0), (1.0, -5))), 9), 0.6, 0.03), 1, w), (gone(dense(rec("metal_08", 0.46), 8), 0.6, 0.03), 0, w), (knock(1.0, 150, 44, 0.05, 0.5), 2, w),
            (gone(rec("metal_sheet_02", 0.55), 0.5), -6, w), (slap(0.2, 500, 8000, 0.05), -4, w),
            (norm(hiss(0.6, 2300, 0.5) * env(0.6, (0, 0), (0.05, 1), (0.6, 0))), -11, 0.07), (norm(motor(0.5, glide(0.5, (0, 210), (0.12, 95), (0.5, 120)), 5.6)) * env(0.5, (0, 0), (0.03, 1), (0.5, 0)), -12, 0.05),
            (rain(1.0, STONE, env(1.0, (0, 0), (0.08, 28), (1.0, 0)), (0.4, 1.2)), -10, 0.06), (rattle(0.8, 2300, 90), -17, 0.04))
    return drive(felt(close(in_room(y, "hall", -17), t), -4, -4), 5)


@sound("scenes/visor", lufs=-20, push=5)
def visor(i):
    """The lids slide over the glass and meet."""
    t = 0.6
    s = bp(white(0.15), 700, 5200, 1) * env(0.15, (0, 0), (0.09, 1), (0.15, 0.4))
    y = mix((norm(s), -9), (gone(dense(rec("microwave_door_close", 0.62), 6), 0.2), 0, 0.135), (gone(dense(rec("metal_09", 0.95), 5), 0.2), -4, 0.137), (knock(0.25, 230, 90, 0.012, 0.1), -2, 0.137))
    return drive(close(in_room(y, "inside", -18), t), 3)


# ---------------------------------------------------------------- a house climbs out of the street

@sound("scenes/swell", lufs=-14, push=5)
def swell(i):
    """Something as big as a house pushes from below: a growl you feel, then the paving cracks, and then it is there (1.1 s)."""
    t = 2.2
    up = env(t, (0, 0.04), (0.5, 0.32), (1.05, 1), (1.3, 0.6), (t, 0))
    low = bp(brown(t), 38, 140, 1) * (0.5 + 0.5 * np.abs(wobble(t, 7)))
    stone_ = norm(rain(t, POUR + ["bfh1_rock_breaking_02"], 3 + 14 * up, (0.22, 0.45), piece=1.2))
    y = mix((norm(low) * up, 2), (stone_ * up, -4), (groan(t, glide(t, (0, 9), (1.05, 42), (t, 12)), struck(1.6, "plate", 74, "iron", 1900, 24, 1.4), 0.3) * up, 1))
    for k, at in enumerate((0.44, 0.63, 0.76, 0.87, 0.95, 1.02, 1.08)):
        c = mix((big(pick(ROCK, k), ((0.55, 0), (0.33, 1))), 0), (slap(0.2, 700, 9000, 0.06), -4), (knock(0.3, 170, 70, 0.03, 0.15), -3))
        y = add(y, norm(gone(c, 0.35)), at, db(-9 + 1.2 * k))
    return drive(felt(close(y, t, 0.4), -5, -3), 5)


def heave(k):
    """One push of the house: brick grinds on stone, fast at first and then slower, and something in it is bent."""
    t = 0.98
    v = env(t, (0, 0), (0.05, 1), (0.28, 0.72), (0.65, 0.3), (t, 0))
    y = two(mix((stone(k, 1.4, 1.8 + 0.4 * (k == 0), 1, 0, 1), 2), (gone(dense(big(pick(BREAKSBIG, k), ((0.34, 2), (0.62, 0))), 11), 0.6, 0.05), 2),
                (gone(hp(rec(pick(SHOT, k), 0.8), 500), 0.3), -2), (knock(0.8, 140, 48, 0.07, 0.45), -6), (slap(0.3, 600, 10000, 0.08), -3)))
    grind = np.stack([norm(rain(t, POUR, 34 * v, (0.26, 0.6), piece=0.7)) for _ in range(2)], 1) * v[:, None]
    grit = rain(t, STONE, 70 * v, (0.35, 1.2), stereo=True) * v[:, None]
    low = np.stack([bp(brown(t), 45, 190, 1) for _ in range(2)], 1) * (v * (0.5 + 0.5 * np.abs(wobble(t, 9))))[:, None]
    bent = groan(t, glide(t, (0, 74), (0.4, 38), (t, 12)), struck(1.6, "plate", (84, 66, 75)[k], "iron", 2300, 26, 1.5), 0.3) * v ** 0.5
    y = add(y, grind, 0.02, db(-1))
    y = add(y, norm(grit), 0.02, db(-8))
    y = add(y, norm(low), 0.0, db(-6))
    return add(y, pan(bent, (0.4, 0.62, 0.45)[k]), 0.03, db(-4))


@sound("scenes/rise", lufs=-11.5, push=7)
def rise(i):
    """A brick house comes up through the paving in three heaves (0, 0.85, 1.72 s), and for a second it rains grit."""
    t = 4.2
    y = two(fit(mix((boom(2, 2.6, 2.0, 0.9), -9), (knock(1.6, 140, 46, 0.09, 0.7), -7), (slap(0.35, 600, 11000, 0.10), -2)), t))
    for k, at in enumerate((0.0, 0.85, 1.72)):
        h = heave(k)
        y = add(y, h / np.max(np.abs(h)), at, db((1, -1, 0)[k]))
    going = env(t, (0, 0), (0.3, 0.5), (1.8, 0.8), (2.6, 1), (3.6, 0.35), (t, 0))
    y = add(y, rain(t, STONE, 34 * going, (0.35, 1.3), stereo=True) * going[:, None], 0.0, db(-11))
    y = add(y, rain(t, BREAKSBIG, 3 * going, (0.28, 0.5), stereo=True, piece=1.0) * going[:, None], 0.0, db(-9))
    return drive(felt(close(in_room(y, "far", -20), t, 0.4), -5, -5), 5)


def wound(name, line):
    """A recorded machine whose speed follows a line: 1 is as recorded. It really runs down."""
    x = loop_of(_raw(name), 0.12)
    at = np.cumsum(line) % (len(x) - 1)
    k = at.astype(int)
    return norm(x[k] + (x[k + 1] - x[k]) * (at - k))


@sound("scenes/dies", lufs=-12, push=7)
def dies(i):
    """The heart of the house gives out: the motor chokes, coughs, catches once more, and all its pipes run out of air."""
    t = 3.8
    speed = glide(t, (0, 1.0), (0.5, 0.92), (0.62, 0.42), (0.9, 0.84), (1.35, 0.62), (1.5, 0.30), (1.85, 0.52), (2.4, 0.26), (3.0, 0.15), (t, 0.11))
    lives = env(t, (0, 1), (0.55, 1), (0.61, 0.06), (0.80, 0.10), (0.86, 1), (1.40, 0.9), (1.46, 0.05), (1.68, 0.08), (1.76, 0.9), (2.3, 0.75), (2.36, 0.06), (2.55, 0.6), (3.2, 0.4), (t, 0))
    motor_ = mix((wound("machine_08", speed * 2.6), 0), (wound("machine_06", speed * 0.9), -4), (wound("machine_11", speed * 1.1), -8))
    pipes = organ(t, CHORD, glide(t, (0, 1.22), (0.7, 1.0), (1.6, 0.8), (2.6, 0.5), (t, 0.36)), (300, 1500), 0.022, -24, 0.0)
    y = blend((norm(drive(motor_, 6)) * lives, 1),
              (pipes * env(t, (0, 0), (0.06, 1), (0.58, 1), (0.66, 0.45), (0.95, 0.9), (1.9, 0.75), (3.2, 0.3), (t, 0)), -3),
              (groan(2.6, glide(2.6, (0, 20), (0.5, 78), (1.5, 34), (2.6, 9)), struck(2.0, "plate", 58, "iron", 2100, 28, 1.8), 0.3) * env(2.6, (0, 0), (0.4, 1), (2.6, 0)), -4, 0.7))
    for k, at in enumerate((0.63, 1.48, 2.38)):                                             # it coughs
        c = blend((gone(dense(rec(pick(BLAST, k + 1), 0.55), 9), 0.35, 0.02), 0), (gone(dense(rec(pick(LOWS, k), 0.5), 8), 0.4, 0.02), -1), (hiss(0.5, 1500, 0.4) * decay(0.5, 0.35, 0.01), -7, 0.02))
        y = add(y, norm(c) * np.max(np.abs(y)), at, db((-1, -2, -4)[k]))
    return drive(felt(close(in_room(y, "square", -17), t, 0.4), -4, -4), 5)


# ---------------------------------------------------------------- the ending

@sound("scenes/field_off", lufs=-18, push=4)
def field_off(i):
    """The wall of light round the block lets go: its hum sinks, tears once, and leaves only the wind."""
    t = 4.0
    f = glide(t, (0, 100), (0.5, 104), (2.0, 41), (2.6, 24), (t, 20))
    e = env(t, (0, 0.6), (0.4, 1), (1.7, 0.7), (2.6, 0), (t, 0))
    hum = sum(sine(f * k, start=0.13 * k) * g for k, g in ((1, 0.35), (2, 0.8), (3, 1.0), (4, 0.8), (5, 0.45), (6, 0.6), (8, 0.4), (12, 0.2))) * (0.7 + 0.3 * sine(f * 0.11))
    shine = fm(f * 18.0, 1.0, 1.2) * env(t, (0, 0.3), (0.45, 1), (1.6, 0.25), (2.3, 0), (t, 0))
    spit = arc(1.7, 92) * env(1.7, (0, 0.15), (0.35, 1), (0.6, 0.35), (1.7, 0))
    y = two(mix((norm(drive(hum, 6)) * e, 0), (norm(shine) * e, -15), (spit, -7, 0.1), (gone(dense(rec("bang_07", 0.4), 6), 0.9), -6, 0.45), (knock(1.0, 90, 34, 0.1, 0.7), -4, 0.45)))
    w = np.stack([svf(pink(t), 420 + 260 * wobble(t, 0.7), 1.6, "bp") for _ in range(2)], 1) * env(t, (0, 0), (1.2, 0.1), (2.6, 1), (3.3, 0.8), (t, 0))[:, None]
    return add(fit(y, t), w / np.max(np.abs(w)), 0.0, db(-9))
