"""What breaks: concrete, glass, steel, whole floors, cars, water, blasts.

Every one of them is built the same way: a crack that says when, a body that says how big (real recordings played
slowly and pushed until they are solid), a low knock that is felt, and what comes down after it.
"""
import numpy as np
import dsp
from dsp import (SR, add, bang, bp, brown, conv, db, decay, drive, env, fade, fit, glide, hp, in_room, knock, limit, lp, mix, pan, peak, pink, punch,
                 room, secs, shelf, slap, squeeze, struck, svf, t_axis, uni, white, whoosh, wide, wobble, zeros)
from maker import sound
from real import (BLAST, BREAKS, CREAK, DEEP, GLASS, IRON, JUNK, PANE, POUR, RING, SHARDS, SHEET, SHOT, SPLASH, STONE, TWANG, WATER, big, cutout,
                  dense, felt, pick, rec, scatter)

ROCK = ["bfh1_rock_breaking_01", "bfh1_rock_breaking_02", "bfh1_rock_breaking_03", "bfh1_breaking_02", "bfh1_breaking_01"]


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def two(x):
    """Mono into both ears."""
    return x if x.ndim == 2 else np.stack([x, x], 1)


def close(x, t, last=0.35):
    """t seconds of it, the last part of them going down to nothing."""
    x = fit(x, t)
    k = secs(t * last)
    g = np.cos(np.linspace(0, np.pi / 2, k)) ** 1.5
    x = x.copy()
    x[-k:] *= g[:, None] if x.ndim == 2 else g
    return x


def gone(x, t60, hold=0.0):
    """The sound with an end of its own: it holds for a moment and then falls by 60 dB in t60 seconds."""
    k = np.maximum(t_axis(len(x)) - hold, 0.0)
    g = 10 ** (-3.0 * k / t60)
    return x * (g[:, None] if x.ndim == 2 else g)


def rain(t, names, line, rates, stereo=False, piece=0.6, top=9.0):
    """Pieces coming down, evened out so that no single one jumps out by more than `top` dB."""
    r = scatter(t, names, line, rates, stereo=stereo, piece=piece)[: secs(t)]
    rms = np.sqrt(np.mean(r ** 2) + 1e-12)
    return np.tanh(r / (rms * db(top))) * 0.35


def stone(i, t, size, crack=0.0, after=0.0, low=0.0):
    """Concrete giving way. size 0.2 a lump, 1 a piece of wall, 3 a column or a slab."""
    k = size ** -0.22                                          # bigger is slower
    m = size ** 0.35                                           # and takes longer
    y = zeros(t)
    # the crack: bright, a few hundredths of a second
    y = add(y, gone(hp(rec(pick(ROCK, i), 0.95 * k), 900), 0.30 * m, 0.01), 0.0, db(1 + crack))
    y = add(y, slap(0.16, 1100, 9000, 0.07), 0.0, db(-4 + crack))
    # the body: the same kind of break three sizes at once, pushed until it stands
    body = big(pick(ROCK, i + 1), ((0.26 * k, 2), (0.42 * k, 0), (0.70 * k, -3)))
    y = add(y, gone(dense(lp(body, 5200), 9), 0.75 * m, 0.03 * m), 0.002, db(1))
    y = add(y, gone(dense(rec(pick(DEEP, i), 0.62 * k), 7), 0.5 * m, 0.02), 0.0, db(-3 + low))
    y = add(y, knock(0.5 * m, 210 * k, 74 * k, 0.03, 0.24 * m), 0.0, db(-2 + low))
    # what falls after it
    if t > 0.5:
        line = env(t, (0, 0), (0.06, 40), (t * 0.35, 20), (t * 0.75, 4), (t, 0)) * size ** 0.25
        y = add(y, rain(t, STONE, line, (0.36 * k, 1.1)) * env(t, (0, 1), (t * 0.4, 0.7), (t, 0.1)), 0.03, db(-4 + after))
    return y


# ---------------------------------------------------------------- concrete

@sound("breaking/crack_s", n=5, lufs=-18, push=6)
def crack_s(i):
    """A tick in the wall: one line runs."""
    y = mix((hp(rec(pick(ROCK, i), uni(1.15, 1.4), stop=0.5), 700), 0), (slap(0.2, 1500, 11000, 0.05), -4), (rec(pick(STONE, i), 0.9, stop=0.3), -9, 0.03))
    return drive(close(y, 0.42), 5)


@sound("breaking/crack_m", n=5, lufs=-15, push=7)
def crack_m(i):
    """A wall that has to hold more than it can."""
    y = mix((big(pick(ROCK, i + 1), ((0.8, 0), (0.5, 0))), 0), (slap(0.25, 900, 9000, 0.08), -4), (knock(0.3, 240, 110, 0.02, 0.12), -5),
            (hp(rec(pick(ROCK, i + 3), 1.1, stop=0.4), 800), -7, uni(0.05, 0.09)), (scatter(0.8, STONE, env(0.8, (0, 0), (0.1, 16), (0.8, 0)), (0.6, 1.3)), -10, 0.08))
    return drive(close(y, 0.85), 6)


@sound("breaking/crack_l", n=4, lufs=-12, push=8)
def crack_l(i):
    """The whole wall splits: a shot, and the line that runs after it."""
    y = mix((dense(big(pick(ROCK, i), ((0.6, 0), (0.33, 2))), 8), 0), (rec(pick(SHOT, i), 0.7), -5), (slap(0.3, 700, 9000, 0.10), -3), (knock(0.5, 190, 66, 0.03, 0.24), -2))
    for k in range(4):                                             # the line runs away from you
        y = add(y, hp(rec(pick(ROCK, i + k + 1), 0.95 + 0.12 * k, stop=0.35), 600), 0.06 + 0.055 * k + uni(0, 0.02), db(-6 - 2.5 * k))
    y = add(y, norm(scatter(1.1, STONE, env(1.1, (0, 0), (0.15, 22), (1.1, 0)), (0.45, 1.2))), 0.1, db(-11))
    return drive(close(y, 1.25), 7)


@sound("breaking/wall_s", n=6, lufs=-17, push=7)
def wall_s(i):
    return drive(fit(stone(i, 0.75, 0.35, 0, -2, -3), 0.75), 5)


@sound("breaking/wall_m", n=6, lufs=-14, push=8)
def wall_m(i):
    return drive(fit(stone(i, 1.3, 1.0), 1.3), 6)


@sound("breaking/wall_l", n=5, lufs=-12, push=8)
def wall_l(i):
    y = stone(i, 2.2, 2.6, 0, 1, 1)
    y = add(y, gone(dense(rec(pick(POUR, i), 0.45, stop=1.6), 6), 1.6, 0.1), 0.06, db(-9))
    return drive(close(y, 2.2), 5)


@sound("breaking/column", n=4, lufs=-12, push=8)
def column(i):
    """A pillar bursts: the shot, the steel in it, the load coming down on what is left."""
    y = stone(i, 2.0, 2.0, 2, 0, 1)
    y = add(y, rec(pick(SHOT, i), 0.55), 0.0, db(-4))
    y = add(y, dense(rec(pick(IRON, i), 0.5), 6), 0.03, db(-9))
    y = add(y, norm(struck(0.9, "bar", uni(150, 190), "iron", 2600, 12, 0.5)), 0.02, db(-13))
    y = add(y, gone(dense(rec(pick(DEEP, i + 1), 0.38), 8), 0.7), uni(0.16, 0.22), db(-5))
    y = add(y, knock(0.6, 150, 58, 0.05, 0.35), 0.19, db(-6))
    return drive(close(y, 2.0), 5)


@sound("breaking/floor", n=4, lufs=-12, push=8)
def floor_(i):
    """A ceiling lets go: it tears along its edge, then it lands."""
    t = 3.0
    y = zeros(t)
    for k in range(4):
        y = add(y, hp(big(pick(ROCK, i + k), ((0.5, 0), (0.85, -3))), 300), 0.05 * k + uni(0, 0.02), db(-5 + k * 0.6))
    y = add(y, stone(i + 2, 2.4, 3.0, 0, 2, 1), 0.27, db(4))
    y = add(y, gone(dense(rec(pick(POUR, i), 0.4, stop=1.6), 7), 1.9, 0.15), 0.30, db(-6))
    y = add(y, bang(1.6, 1.2, 0.25, 0.8), 0.27, db(-5))
    y = wide(fit(y, t), 0.4, 3 + i)
    return drive(y, 6)


@sound("breaking/ring", n=3, lufs=-11, push=8)
def ring_(i):
    """The crusher's stroke: everything round it breaks in the same instant."""
    t = 2.8
    y = zeros(t)
    for k in range(7):
        y = add(y, gone(big(pick(ROCK, i + k), ((0.33 + 0.05 * k, 0), (0.6 + 0.06 * k, -2))), 0.9, 0.05), 0.012 * k, db(-3))
    y = add(y, bang(2.0, 1.8, 0.5, 0.9), 0.0, db(0))
    y = add(y, dense(rec(pick(IRON, i), 0.4), 8), 0.0, db(-4))
    y = add(y, knock(1.0, 150, 42, 0.05, 0.7), 0.0, db(0))
    y = add(y, rain(t, STONE, env(t, (0, 0), (0.1, 70), (1.0, 22), (t, 0)), (0.3, 1.0)) * env(t, (0, 1), (1.2, 0.5), (t, 0.1)), 0.05, db(-4))
    return drive(wide(close(y, t), 0.4, 5 + i), 6)


@sound("breaking/trim", n=5, lufs=-19, push=6)
def trim(i):
    """A ledge or a corner breaks off."""
    y = mix((rec(pick(ROCK, i), 1.05, stop=0.35), 0), (rec(pick(STONE, i), 0.8, stop=0.4), -3, 0.02), (scatter(0.6, STONE, env(0.6, (0, 0), (0.1, 18), (0.6, 0)), (0.7, 1.5)), -7, 0.06))
    return drive(close(y, 0.65), 4)


@sound("breaking/crate", n=4, lufs=-16, push=7)
def crate(i):
    """A loose piece bursts for good."""
    y = mix((gone(dense(big(pick(BREAKS, i), ((0.55, 0), (0.95, -2))), 6), 0.55, 0.02), 0), (knock(0.25, 200, 85, 0.02, 0.12), -4), (scatter(0.7, STONE, env(0.7, (0, 0), (0.06, 26), (0.7, 0)), (0.6, 1.4)), -8, 0.04))
    return drive(close(y, 0.8), 5)


@sound("breaking/dust", n=4, lufs=-24, push=4)
def dust(i):
    """Grit runs down a wall."""
    t = 1.6
    g = scatter(t, STONE, env(t, (0, 30), (0.4, 55), (t, 0)), (1.1, 2.2), piece=0.25)[: secs(t)]
    air = bp(pink(t), 900, 6000) * env(t, (0, 0), (0.2, 1), (t, 0), bend=1)
    return mix((hp(norm(g), 500), 0), (norm(air), -17))


# ---------------------------------------------------------------- a house comes down

def fall(t, land, size, i, slabs, wet=-15):
    """land: when the mass meets the ground. slabs: how many pieces are heard by themselves.
    The shape is the point: a shot, a breath, a growing pour, the ground, and a long way down to silence."""
    after = t - land
    y = np.zeros((secs(t), 2))
    # it lets go
    y = add(y, two(stone(i, 1.4, 1.8, 3, -4, -2)), 0.0, db(-3))
    for k in range(4):
        y = add(y, pan(gone(hp(rec(pick(ROCK, i + k), 0.62 + 0.1 * k, stop=0.5), 400), 0.4), uni(-0.7, 0.7)), 0.05 + 0.07 * k, db(-9))
    # it comes: a pour that grows until the ground, and runs out after it
    pour_ = np.zeros((secs(t), 2))
    for k, at in enumerate(np.arange(0, t, 0.42)):
        pour_ = add(pour_, pan(rec(pick(POUR, k + i), uni(0.28, 0.5), stop=1.2), uni(-0.8, 0.8)), at)[: secs(t)]
    pour_ = norm(squeeze(drive(norm(pour_), 8), -18, 2.5))
    line = env(t, (0, 0.0), (0.10, 0.10), (land * 0.6, 0.22), (land, 0.62), (land + 0.12 * after, 0.50), (land + 0.45 * after, 0.13), (t, 0.0))
    y = add(y, pour_[: secs(t)] * line[:, None], 0.0, 0.9)
    # pieces by themselves: thicker towards the ground, thinner after it
    for k in range(slabs):
        u = (k + dsp.R().random()) / slabs
        at = 0.25 + (u ** 0.85) * (land + 0.55 * after - 0.25)
        g = -13 + 6 * np.exp(-((at - land) / 0.5) ** 2) - 9 * max(0.0, (at - land) / after) + uni(-2, 2)
        y = add(y, pan(stone(i + k, 0.9, float(np.exp(uni(np.log(0.7), np.log(3.5)))), -3, -6, 1), uni(-0.85, 0.85)), at, db(g))
    # the ground
    m = size ** 0.3
    boom_ = mix((bang(2.6, 1.7 * size, 0.35, 0.9), 1), (gone(dense(rec("cannon_02", 0.30), 7), 1.0 * m, 0.05), -3), (knock(1.6, 118, 40, 0.09, 0.9 * m), 0),
                (gone(dense(rec("slam_02", 0.36), 8), 0.7 * m, 0.05), 0), (gone(dense(big("bfh1_breaking_01", ((0.24, 0), (0.45, 0), (0.8, -3))), 8), 1.0 * m, 0.08), 4),
                (gone(dense(rec("bfh1_falling_05", 0.42, stop=1.2), 8), 1.3 * m, 0.10), 0, 0.02))
    y = add(y, two(boom_), land, db(5))
    y = add(y, two(knock(1.0, 92, 38, 0.10, 0.7)), land + 0.40, db(-6))
    # what still rolls, and the dust
    y = add(y, rain(t, STONE, env(t, (0, 3), (land, 46), (land + 0.3 * after, 20), (t * 0.92, 2), (t, 0)), (0.3, 1.1), stereo=True)
            * env(t, (0, 0.2), (land, 1), (land + 0.5 * after, 0.35), (t, 0.08))[:, None], 0.0, db(-5))
    air = np.stack([bp(pink(t), 260, 3400), bp(pink(t), 260, 3400)], 1) * env(t, (0, 0), (land, 0.5), (land + 0.25 * after, 1.0), (t, 0), bend=1)[:, None]
    y = add(y, norm(air), 0.0, db(-20))
    y = in_room(close(y, t, 0.3), "street", wet, 0, True)
    return drive(norm(felt(y)), 4)


@sound("breaking/collapse_s", n=3, lufs=-13, push=5)
def collapse_s(i):
    return fall(3.4, 0.55, 0.8, i * 5, 7)


@sound("breaking/collapse_m", n=3, lufs=-11, push=6)
def collapse_m(i):
    return fall(5.0, 0.95, 1.4, i * 5 + 1, 13)


@sound("breaking/collapse_l", n=2, lufs=-10, push=6)
def collapse_l(i):
    return fall(7.5, 1.7, 2.4, i * 5 + 2, 24)


@sound("breaking/down", n=2, lufs=-9, push=6)
def down(i):
    """A whole house is on the ground. The last thing it does."""
    y = fall(8.0, 0.5, 3.4, i * 5 + 3, 20, -11)
    y = add(y, two(bang(4.0, 4.0, 0.22, 1.1)), 0.5, db(-3))
    y = add(y, two(knock(2.4, 78, 34, 0.2, 1.7)), 0.52, db(-9))
    return drive(norm(felt(y, -5, -5)), 2)


@sound("breaking/groan", n=4, lufs=-17, push=5)
def groan(i):
    """What still stands complains: slow steel, and ticks where it lets go."""
    t = 4.4
    a = cutout(pick(["door_01", "door_02"], i), 0.35 + 0.2 * (i % 3), 1.45, 0.17 + 0.03 * (i % 3), 0.05)
    b = cutout(pick(["door_02", "door_01"], i), 0.3, 1.2, 0.115 + 0.02 * (i % 2), 0.05)
    line = env(t, (0, 0), (0.5, 1), (1.7, 0.7), (2.8, 0.95), (t, 0), bend=1)
    y = mix((fit(norm(a), t), 0), (fit(lp(norm(b), 900), t), 0, 0.25)) [: secs(t)] * line
    y = drive(norm(y), 9)
    y = y + conv(y, struck(0.8, "beam" if False else "plate", 92 + 9 * i, "iron", 900, 16, 0.8))[: len(y)] * 0.02
    y = mix((norm(y), 0), (norm(svf(brown(t), 90 + 40 * wobble(t, 3), 1.6, "bp")) * line, -9))
    for k in range(5):
        y = add(y, hp(rec(pick(ROCK, i + k), uni(0.7, 1.1), stop=0.3), 400), uni(0.3, 3.4), db(uni(-15, -8)))
    return in_room(close(y, t), "street", -13, 0, None)


# ---------------------------------------------------------------- glass

@sound("breaking/glass_s", n=5, lufs=-18, push=6)
def glass_s(i):
    t = 0.8
    y = mix((rec(pick(GLASS, i), 1.0), 0), (rec(pick(PANE, i), 0.8), -4), (hp(rec(pick(GLASS, i + 2), 1.25), 1500), -7, 0.02))
    y = add(y, norm(scatter(t, SHARDS + PANE, env(t, (0, 0), (0.06, 26), (t, 0)), (0.9, 1.7), piece=0.3)), 0.05, db(-9))
    return drive(close(y, t), 3)


@sound("breaking/glass_m", n=5, lufs=-15, push=7)
def glass_m(i):
    """A window: it cracks, bursts, and rains."""
    t = 1.6
    y = mix((big(pick(GLASS, i), ((0.62, 0), (1.0, 0))), 0), (rec(pick(PANE, i + 1), 0.6), -5), (knock(0.2, 260, 120, 0.02, 0.09), -9), (hp(rec(pick(GLASS, i + 3), 1.1), 1200), -4, 0.035))
    y = add(y, norm(scatter(t, SHARDS + PANE, env(t, (0, 0), (0.08, 44), (0.5, 26), (t, 0)), (0.7, 1.7), piece=0.35)), 0.06, db(-7))
    return drive(close(y, t), 4)


@sound("breaking/glass_l", n=4, lufs=-12.5, push=8)
def glass_l(i):
    """A whole front of it."""
    t = 2.8
    y = zeros(t)
    for k in range(5):
        y = add(y, big(pick(GLASS, i + k), ((0.45 + 0.05 * k, 0), (0.85 + 0.05 * k, -1))), 0.03 * k + uni(0, 0.02), db(-1.2 * k))
    y = add(y, dense(rec(pick(DEEP, i), 0.8), 5), 0.0, db(-9))
    y = add(y, knock(0.4, 190, 80, 0.03, 0.2), 0.0, db(-7))
    y = wide(fit(y, t), 0.5, i + 2)
    y = add(y, norm(scatter(t, SHARDS + PANE, env(t, (0, 0), (0.12, 90), (0.8, 50), (1.7, 14), (t, 0)), (0.5, 1.7), stereo=True, piece=0.4)), 0.06, db(-6))
    return drive(close(y, t), 4)


# ---------------------------------------------------------------- steel, cars

@sound("breaking/metal_groan", n=5, lufs=-17, push=5)
def metal_groan(i):
    """Steel under more than it was made for: it sings, and it slips."""
    t = 2.6
    name, a, b, r = [("door_01", 0.3, 1.5, 0.42), ("door_02", 0.4, 1.7, 0.46), ("wood_squeak_01", 0.0, 1.2, 0.30), ("door_01", 1.0, 2.3, 0.34), ("wood_squeak_02", 0.0, 1.2, 0.34)][i % 5]
    x = fit(norm(cutout(name, a, b, r, 0.03)), t)
    y = drive(x, 10)
    body = struck(1.0, "pipe", 130 + 22 * i, "steel", 2600, 24, 0.9)
    high = fit(norm(cutout(name, a, b, r * 2.1, 0.03)), t)
    y = mix((norm(y), 0), (norm(conv(x, body)[: secs(t)]), -4), (hp(high, 700), -7), (hp(norm(conv(high, body)[: secs(t)]), 900), -8))
    y = y * env(t, (0, 0.2), (0.25, 1), (t * 0.6, 0.85), (t, 0), bend=1)
    return drive(norm(y), 5)


@sound("breaking/metal_snap", n=5, lufs=-13, push=8)
def metal_snap(i):
    """A beam or a rope lets go."""
    t = 1.6
    y = mix((rec(pick(SHOT, i), 0.85), -1), (dense(rec(pick(IRON, i), 0.75), 7), 0), (slap(0.2, 1200, 12000, 0.06), -4), (knock(0.35, 230, 78, 0.02, 0.16), -3),
            (rec(pick(TWANG, i), 0.42 + 0.05 * (i % 3), stop=0.6), -7, 0.012), (rec(pick(RING, i), 0.62), -6, 0.004), (whoosh(0.35, 700, 3800, 900, 1.1, 0.3), -15, 0.05))
    return drive(close(y, t), 6)


def wreck_iron(i, t, slow):
    """A great heap of steel meets the ground."""
    y = zeros(t)
    y = add(y, dense(cutout("metal_12", 0.30, 1.23, slow, 0.001), 9), 0.0, db(0))
    y = add(y, dense(rec(pick(IRON, i), slow * 1.05), 8), 0.0, db(-1))
    y = add(y, big(pick(JUNK, i), ((slow, 0), (slow * 1.9, -2))), 0.02, db(-2))
    y = add(y, big(pick(SHEET, i), ((slow * 1.2, 0), (slow * 2.2, -3))), 0.05, db(-5))
    y = add(y, rec(pick(RING, i), slow * 0.9), 0.0, db(-6))
    y = add(y, slap(0.25, 900, 10000, 0.08), 0.0, db(-5))
    y = add(y, knock(0.9, 170, 52, 0.05, 0.5), 0.0, db(-1))
    return y


@sound("breaking/crane", n=2, lufs=-10, push=6)
def crane(i):
    """The crane goes: a rope, the mast folding, a breath of air, the street."""
    t = 6.6
    y = np.zeros((secs(t), 2))
    y = add(y, two(metal_snap(i)), 0.0, db(-2))
    y = add(y, two(metal_snap(i + 2)), 0.34, db(-6))
    for k in range(4):
        g = drive(cutout(pick(["door_01", "door_02"], k + i), 0.2 + 0.25 * k, 1.5 + 0.2 * k, 0.30 - 0.035 * k, 0.05), 9)
        y = add(y, pan(g, [-0.4, 0.4, -0.15, 0.2][k]), 0.12 + 0.36 * k, db(-7 + 0.8 * k))
    y = add(y, two(whoosh(1.5, 160, 900, 1500, 0.9, 0.96, 1.6)), 0.75, db(-9))
    y = fit(y, t) * env(t, (0, 1), (0.8, 0.45), (2.0, 0.7), (2.2, 0.35), (t, 0.0))[:, None]
    land = 2.25
    y = add(y, two(gone(wreck_iron(i, 3.0, 0.30), 2.4, 0.08)), land, db(5))
    y = add(y, two(bang(2.6, 2.2, 0.30, 0.9)), land, db(3))
    for k in range(6):
        y = add(y, pan(gone(wreck_iron(i + k, 1.6, uni(0.45, 0.85)), 1.0, 0.03), uni(-0.8, 0.8)), land + 0.30 + 0.30 * k + uni(0, 0.12), db(-6 - 3.0 * k))
    y = add(y, two(stone(i, 2.0, 3.0, 0, 0, 0)), land + 0.03, db(-3))
    y = add(y, rain(3.6, JUNK + SHEET + STONE, env(3.6, (0, 0), (0.2, 20), (1.6, 7), (3.6, 0)), (0.4, 1.1), stereo=True, piece=0.9) * env(3.6, (0, 1), (1.2, 0.5), (3.6, 0.06))[:, None], land + 0.15, db(-7))
    return drive(norm(in_room(close(y, t), "street", -14, 0, True)), 4)


@sound("breaking/car_crush", n=4, lufs=-13, push=8)
def car_crush(i):
    """Sheet metal folds, the glass goes."""
    t = 1.7
    y = mix((dense(big(pick(SHEET, i), ((0.42, 0), (0.75, 0))), 7), 0), (dense(rec(pick(IRON, i + 1), 0.7), 7), -1), (big(pick(JUNK, i), ((0.55, 0), (0.95, -3))), -4, 0.03),
            (knock(0.4, 190, 68, 0.03, 0.2), -2), (slap(0.15, 1300, 9000, 0.05), -6), (big(pick(GLASS, i), ((0.9, 0), (1.2, -3))), -6, 0.05),
            (drive(cutout("door_01", 0.4 + 0.2 * i, 1.0 + 0.2 * i, 0.9, 0.03), 8), -13, 0.12))
    y = add(y, norm(scatter(1.4, SHARDS + JUNK, env(1.4, (0, 0), (0.1, 22), (1.4, 0)), (0.8, 1.5), piece=0.4)), 0.1, db(-12))
    return drive(close(y, t), 6)


def boom(i, t, size, bright=0.8):
    """A blast with real powder in it: all of it in the first tenth of a second, then it only falls."""
    k = size ** -0.25
    m = size ** 0.35
    y = mix((gone(dense(big(pick(BLAST, i), ((0.36 * k, 2), (0.6 * k, 0), (1.0 * k, -3))), 9), 1.1 * m, 0.03 * m), 0),
            (bang(t, size, bright, 0.75), 2),
            (gone(hp(rec(pick(SHOT, i), 0.9 * k), 700), 0.25), -2),
            (slap(0.25, 900, 11000, 0.08), -3),
            (gone(dense(rec("cannon_02", 0.55 * k), 6), 0.8 * m, 0.03), -4),
            (knock(1.2 * m, 150 * k, 46 * k, 0.05 * m, 0.5 * m), -1))
    return fit(felt(y, -5, -4), t)


@sound("breaking/blast_s", n=5, lufs=-14, push=8)
def blast_s(i):
    t = 1.5
    y = boom(i, t, 0.4, 1.0)
    y = add(y, norm(scatter(t, STONE, env(t, (0, 0), (0.12, 16), (t, 0)), (0.7, 1.4))), 0.1, db(-15))
    return drive(close(y, t), 6)


@sound("breaking/blast_m", n=5, lufs=-11, push=8)
def blast_m(i):
    t = 2.8
    y = boom(i, t, 1.1)
    y = add(y, rain(t, STONE, env(t, (0, 0), (0.2, 26), (1.2, 10), (t, 0)), (0.4, 1.2)) * env(t, (0, 1), (t, 0.1)), 0.12, db(-10))
    return drive(norm(in_room(close(y, t), "street", -14, 0, None)), 5)


@sound("breaking/blast_l", n=4, lufs=-9, push=9)
def blast_l(i):
    t = 4.6
    y = two(boom(i, t, 3.0))
    y = add(y, two(boom(i + 2, 2.0, 0.8)), 0.11, db(-6))
    y = add(y, rain(t, STONE + JUNK, env(t, (0, 0), (0.3, 34), (1.8, 12), (t, 0)), (0.35, 1.2), stereo=True) * env(t, (0, 1), (t, 0.08))[:, None], 0.2, db(-9))
    return drive(norm(in_room(close(y, t), "street", -13, 0, True)), 5)


@sound("breaking/blast_far", n=4, lufs=-14, push=6)
def blast_far(i):
    """The same a few streets away: the front is gone, the houses hand it on."""
    t = 3.8
    y = zeros(t)
    for k, at in enumerate((0.0, 0.17, 0.34, 0.62, 0.95)):
        y = add(y, lp(rec(pick(BLAST, i + k), uni(0.26, 0.4)), 1100 - 170 * k), at + uni(0, 0.04), db(-3.2 * k))
    y = add(y, lp(bang(2.4, 2.6, 0.25, 1.2), 600), 0.0, db(-1))
    roll = svf(brown(t), 150, 0.8, "lp") * env(t, (0, 0), (0.15, 1), (1.2, 0.5), (t, 0), bend=1) * (1 + 0.5 * wobble(t, 8))
    y = add(y, norm(roll), 0.05, db(-6))
    return in_room(close(y, t), "street", -6, 0, True)


@sound("breaking/car_blast", n=3, lufs=-10, push=8)
def car_blast(i):
    """A tank goes up, and the car comes down again."""
    t = 3.4
    y = two(boom(i, t, 1.6))
    y = add(y, two(gone(wreck_iron(i, 1.6, 0.6), 0.9, 0.03)), 0.02, db(-5))
    y = add(y, two(big(pick(GLASS, i), ((0.7, 0), (1.1, -1)))), 0.05, db(-8))
    y = add(y, two(whoosh(0.9, 200, 900, 300, 0.7, 0.25, 1.0)), 0.06, db(-9))
    y = add(y, two(gone(wreck_iron(i + 1, 1.2, 0.62), 0.7, 0.03)), 1.05 + 0.1 * i, db(-11))
    y = add(y, rain(t, JUNK + SHARDS + SHEET, env(t, (0, 0), (0.3, 16), (1.4, 9), (t, 0)), (0.6, 1.4), stereo=True) * env(t, (0, 1), (t, 0.08))[:, None], 0.25, db(-12))
    return drive(norm(in_room(close(y, t), "street", -14, 0, True)), 5)


# ---------------------------------------------------------------- water

def pour(t, rate, i=0, stereo=True):
    """A lot of water: the two recordings laid over each other until no single one is heard."""
    out = np.zeros((secs(t) + secs(2), 2))
    step = 0.55
    for k, at in enumerate(np.arange(-0.6, t, step)):
        n = pick(WATER, k + i)
        long = len(rec(n, 1.0)) / dsp.SR
        a = dsp.R().uniform(0.2, max(0.3, long - 1.8))
        x = cutout(n, a, a + 1.5, rate * uni(0.85, 1.15), 0.35)
        s = max(0, secs(max(at, 0)))
        e = min(len(out), s + len(x))
        out[s:e] += pan(x, uni(-0.9, 0.9))[: e - s]
    out = out[: secs(t)]
    return norm(out) if stereo else norm(out.mean(1))


@sound("breaking/tank", n=1, lufs=-11, push=6)
def tank():
    """The tank on the roof bursts: steel first, then tonnes of water on the street."""
    t = 6.5
    y = np.zeros((secs(t), 2))
    y = add(y, two(metal_snap(1)), 0.0, db(0))
    y = add(y, two(rec("gong_02", 0.36)), 0.0, db(-3))
    y = add(y, two(drive(cutout("door_02", 0.4, 1.6, 0.4, 0.05), 9)), 0.05, db(-9))
    w = squeeze(drive(pour(t, 0.42), 8), -18, 2.5) * env(t, (0, 0), (0.25, 0.12), (0.75, 0.55), (1.1, 1.0), (2.4, 0.45), (4.4, 0.10), (t, 0))[:, None]
    y = add(y, norm(w), 0.0, db(1))
    w2 = pour(t, 0.85, 1) * env(t, (0, 0), (0.6, 0.1), (1.1, 1.0), (2.6, 0.45), (4.8, 0.15), (t, 0))[:, None]
    y = add(y, hp(norm(w2), 700), 0.0, db(-5))
    y = add(y, two(mix((bang(2.0, 1.4, 0.2, 0.9), 0), (dense(rec("splash_01", 0.33), 8), 0), (dense(rec("splash_02", 0.42), 8), -2, 0.06), (knock(1.2, 110, 40, 0.08, 0.8), 0))), 0.75, db(2))
    return drive(norm(in_room(close(y, t), "street", -15, 0, True)), 4)


@sound("breaking/splash_s", n=4, lufs=-20, push=5)
def splash_s(i):
    return fit(mix((rec(pick(SPLASH, i), uni(0.95, 1.2)), 0), (rec(pick(["plop_01", "plop_02"], i), uni(0.6, 0.9)), -8)), 0.8)


@sound("breaking/splash_m", n=4, lufs=-17, push=6)
def splash_m(i):
    y = mix((big(pick(SPLASH, i), ((0.6, 0), (0.95, -2))), 0), (rec(pick(["plop_01", "plop_02"], i), 0.35), -6), (knock(0.25, 170, 80, 0.03, 0.12), -8), (rec(pick(SPLASH, i + 1), 1.1), -9, 0.12))
    return drive(close(y, 1.3), 4)


@sound("breaking/splash_l", n=3, lufs=-13, push=7)
def splash_l(i):
    t = 2.4
    y = mix((dense(big(pick(SPLASH, i), ((0.33, 0), (0.6, 0))), 7), 0), (dense(rec(pick(DEEP, i), 0.5), 6), -5), (knock(0.6, 130, 48, 0.05, 0.4), -3), (big(pick(SPLASH, i + 1), ((0.45, 0), (0.9, -3))), -5, 0.16))
    w = pour(t, 0.75, i, False) * env(t, (0, 0), (0.2, 1), (1.0, 0.5), (t, 0), bend=1)
    return drive(fit(add(y, w, 0.0, db(-7)), t), 5)


@sound("breaking/water", loop=True, lufs=-20)
def water():
    """It pours out of a broken pipe."""
    t = 8.0
    a = pour(t + 1.0, 0.9)
    b = pour(t + 1.0, 0.5, 1)
    return dsp.loop_of(mix((a, 0), (b, -2), (np.stack([bp(pink(t + 1.0), 700, 6000), bp(pink(t + 1.0), 700, 6000)], 1) * 0.5, -16)), 1.0)


# ---------------------------------------------------------------- what goes on

@sound("breaking/roar", loop=True, lufs=-13, push=6)
def roar():
    """So much breaks that nothing is heard by itself: a slope of concrete in motion."""
    t = 7.0
    x = scatter(t, POUR + STONE + BREAKS, 30, (0.24, 0.9), stereo=True, loop=True, piece=1.2)
    y = squeeze(drive(norm(x), 12), -20, 4, 0.004, 0.12)
    low = np.tile(brown(t / 1.0), 1)
    low = dsp.loop_of(svf(brown(t + 0.6), 95, 1.0, "lp") * (1 + 0.5 * wobble(t + 0.6, 6)), 0.6)
    return mix((norm(y), 0), (two(norm(low)), -6))


@sound("breaking/slide", loop=True, lufs=-19, push=4)
def slide():
    """A heap that is still finding its place."""
    t = 6.0
    x = scatter(t, STONE + POUR, 16, (0.45, 1.3), stereo=True, loop=True, piece=0.7)
    return squeeze(drive(norm(x), 6), -22, 3, 0.004, 0.12)


@sound("breaking/haze", loop=True, lufs=-29)
def haze():
    """Dust in the air, and now and then a grain."""
    t = 9.0
    a = dsp.loop_of(np.stack([bp(pink(t + 1), 300, 2600), bp(pink(t + 1), 300, 2600)], 1) * (0.7 + 0.3 * wobble(t + 1, 0.8))[:, None], 1.0)
    g = scatter(t, STONE, 5, (0.9, 2.0), stereo=True, loop=True, piece=0.3)
    return mix((norm(a), 0), (norm(g), -4))


@sound("breaking/fire", loop=True, lufs=-22)
def fire():
    """A wreck burns: the draught, the flutter, the cracks."""
    t = 8.0
    m = t + 1.0
    draught = np.stack([hp(svf(pink(m), 260 + 120 * wobble(m, 3), 0.8, "lp"), 70) for _ in range(2)], 1)
    flutter = np.stack([bp(pink(m), 300, 2400) * (0.35 + 0.65 * np.maximum(wobble(m, 11), 0) ** 1.5) for _ in range(2)], 1)
    y = dsp.loop_of(mix((norm(draught), 0), (norm(flutter), -1)), 1.0)
    snaps = scatter(t, ["wood_cracking_01", "wood_cracking_02", "wood_breaking_01"], 7, (0.9, 1.9), stereo=True, loop=True, piece=0.18)
    return mix((y, 0), (hp(norm(snaps), 500), -3))


@sound("breaking/smoke", loop=True, lufs=-30)
def smoke():
    t = 6.0
    return dsp.loop_of(np.stack([svf(pink(t + 1), 420 + 160 * wobble(t + 1, 2), 0.7, "lp") for _ in range(2)], 1), 1.0)


# ---------------------------------------------------------------- what flies past your head

def fly(t, low, high, tumble, body):
    """Air that a tumbling thing pushes aside. It is loudest 0.22 s after it begins (PEAK in ../passing.gd)."""
    at = 0.22 / t
    turn_ = 0.62 + 0.38 * np.sin(2 * np.pi * np.cumsum(glide(t, (0, tumble * 1.1), (0.22, tumble), (t, tumble * 0.8))) / SR + uni(0, 6))
    y = norm(whoosh(t, low * 1.5, high, low, 0.9, at, 1.3)) + 0.35 * norm(whoosh(t, low * 5, high * 3.2, low * 3, 1.2, at, 1.8))
    y = norm(y) * turn_
    if body:
        y = y + body * norm(bp(brown(t), 48, 170, 1)) * env(t, (0, 0), (0.22, 1), (t, 0)) ** 1.5 * turn_
    return norm(y) * env(t, (0, 0), (0.05, 0.25), (0.20, 1), (0.26, 1), (t * 0.75, 0.22), (t, 0))


@sound("breaking/fly_s", n=6, lufs=-20, push=4)
def fly_s(i):
    return drive(fly(uni(0.40, 0.48), uni(330, 480), uni(1500, 2300), uni(19, 28), 0.0), 4)


@sound("breaking/fly_m", n=5, lufs=-17, push=5)
def fly_m(i):
    return drive(fly(uni(0.60, 0.75), uni(150, 210), uni(700, 1050), uni(9, 13), 0.3), 5)


@sound("breaking/fly_l", n=4, lufs=-14, push=5)
def fly_l(i):
    return drive(fly(uni(0.95, 1.15), uni(85, 110), uni(380, 540), uni(5, 7), 0.7), 6)
