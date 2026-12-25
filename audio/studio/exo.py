"""The suit: feet, legs, jets, hook, pile and plate. All of it is heard from the inside, close and dry."""
import numpy as np
from dsp import *
from maker import sound
import dsp
from breaking import ROCK, boom, close, gone, norm, rain, stone
from real import CLANG, IRON, JUNK, RING, SHEET, SHOT, STONE, TWANG, big, cutout, dense, felt, pick, rec

LOWS = ["slam_02", "metal_08", "weird_05", "metal_09", "bfh1_hit_02", "door_close_03", "metal_slam_01"]
TIN = ["metal_02", "metal_11", "metal_03", "metal_01", "metal_hit_01", "metal_hit_03", "metal_hit_04"]
CATCH = ["switch_02", "key_open_02", "tools_01", "microwave_door_close", "tools_04", "key_open_01"]


def rattle(t, f=3200, density=70, after=0.03, t60=0.12):
    """Loose pins and covers that answer a blow."""
    x = crackle(t, density, 1.8) * env(t, (0, 0), (after, 1), (t, 0.05))
    y = bp(x, f * 0.6, f * 2.2, 2) + 0.5 * bp(x, f * 0.3, f * 0.6, 2)
    return y / (np.max(np.abs(y)) + 1e-9) * decay(t, t60 * 4)


def motor(t, f, whine=6.2, grit=0.4):
    """An electric joint: a gear tone, its whine, and the teeth. f: a pitch line."""
    base = saw(f) * 0.35 + square(f * 2.01, width=0.3) * 0.2
    teeth = 0.6 + 0.4 * saw(f * 0.25)
    top = fm(f * whine, 1.007, 1.6) * 0.22 + fm(f * whine * 1.51, 0.5, 0.8) * 0.1
    y = base * teeth + top + grit * bp(white(t), 1800, 7000) * 0.12 * teeth
    return bp(y, 160, 9000, 1)


# ---------------------------------------------------------------- feet

def ground(kind, i, big):
    t = 0.30 if not big else 0.45
    if kind == "concrete":
        grit = bp(crackle(t, 2600, 1.7), 1400, 9000, 1) * decay(t, 0.12 if not big else 0.22)
        return mix((grit / np.max(np.abs(grit)), -3), (slap(t, 500, 4200, 0.03), -6), (rubble(t, "concrete", env(t, (0, 60), (0.12, 40), (t, 0)), (0.03, 0.12 if not big else 0.25)), -4))
    if kind == "metal":
        return mix((struck(0.7, "plate", uni(120, 175), "sheet", 2600, 26, 0.8), 0), (struck(0.5, "bar", uni(300, 420), "sheet", 3500, 10, 0.4), -9), (slap(t, 1200, 7000, 0.010), -8))
    if kind == "glass":
        return mix((rubble(t, "glass", env(t, (0, 220), (0.10, 120), (t, 0)), (0.04, 0.35)), 0), (slap(t, 3000, 14000, 0.02), -12))
    if kind == "dirt":
        g = bp(crackle(t, 5200, 2.2), 200, 2400, 1) * decay(t, 0.16)
        return mix((g / np.max(np.abs(g)), 0), (slap(t, 120, 900, 0.07), -2))
    if kind == "wood":
        return mix((struck(0.3, "bar", uni(130, 190), "wood", 1800, 8, 1.3), 0), (slap(t, 500, 3600, 0.02), -8), (struck(0.3, "bar", uni(420, 640), "wood", 2600, 6, 0.6), -10))
    # water
    y = svf(white(t), glide(t, (0, 900), (0.05, 3200), (t, 500)), 1.2, "bp") * decay(t, 0.24, 0.006)
    for _ in range(9):
        f = uni(500, 1500)
        y = add(y, sine(glide(0.05, (0, f), (0.05, f * uni(1.4, 2.0)))) * decay(0.05, 0.045), uni(0.03, 0.22), uni(0.05, 0.25))
    return y


for _k in ("concrete", "metal", "glass", "dirt", "wood", "water"):
    sound("ground/%s" % _k, n=5, lufs=-22, push=4)(lambda i, k=_k: ground(k, i, False))
    sound("ground/%s_big" % _k, n=3, lufs=-19, push=4)(lambda i, k=_k: ground(k, i, True))


def jet(t, start, end, body=1.0, flutter=52.0):
    """Burning gas out of a narrow nozzle."""
    n = pink(t)
    f = glide(t, (0, start), (t * 0.25, (start * end) ** 0.5), (t, end))
    y = svf(n, f, 0.8, "lp")
    y = y + body * formant(n, [(170, 3.5, 5), (410, 3.0, 2), (930, 2.5, -3)])
    y *= 1 + 0.35 * sine(flutter * (1 + 0.1 * wobble(t, 12))) * (0.6 + 0.4 * wobble(t, 25))
    return drive(y * 0.5, 6)


# ---------------------------------------------------------------- the hook

@sound("exo/hook_fire", n=5, lufs=-16, push=6)
def hook_fire(i):
    """A charge the size of a cartridge, and forty metres of rope after it."""
    t = 0.62
    zing = sine(glide(t, (0, uni(2400, 3000)), (0.35, 900), (t, 700))) * decay(t, 0.3, 0.004)
    y = mix(
        (gone(rec(pick(["bang_05", "shot_03", "cannon_05", "shot_02", "shot_01"], i), 1.0), 0.22), 0),
        (knock(t, 230, 78, 0.014, 0.13), -1),
        (gone(rec(pick(IRON, i), 1.05), 0.25), -5),
        (slap(t, 900, 9000, 0.05), -4),
        (hiss(t, 3000, 0.5) * decay(t, 0.20, 0.002), -6),
        (whoosh(0.42, 700, 4200, 1400, 1.4, 0.25), -4, 0.01),
        (zing * (1 + 0.5 * sine(90, t)), -21),
    )
    return drive(close(y, t), 5)


@sound("exo/hook_bite", n=6, lufs=-15, push=6)
def hook_bite(i):
    """Three claws of steel go in, one after the other."""
    t = 0.85
    y = mix(
        (gone(dense(rec(pick(IRON, i), 0.95), 6), 0.45, 0.01), 0),
        (rec(pick(CLANG, i), 0.85), -2),
        (gone(rec(pick(ROCK, i), 0.95, stop=0.35), 0.3), -4),
        (slap(t, 1500, 12000, 0.05), -3),
        (knock(t, 220, 80, 0.012, 0.13), -2),
        (gone(rec(pick(TIN, i), 0.95), 0.3), -4, uni(0.030, 0.045)),
        (slap(0.06, 2200, 9000, 0.03), -8, 0.036),
        (gone(rec(pick(TIN, i + 2), 1.15), 0.25), -7, uni(0.062, 0.08)),
    )
    return drive(close(y, t), 5)


@sound("exo/hook_miss", n=3, lufs=-25)
def hook_miss(i):
    t = 0.55
    y = zeros(t)
    for k in range(7):
        y = add(y, slap(0.03, 1600, 7000, 0.006), 0.03 + k * 0.045 * (1 + 0.04 * k), 0.8 - k * 0.07)
    return mix((y, 0), (whoosh(0.4, 2400, 1500, 500, 1.3, 0.2), -9), (slap(0.06, 500, 5000, 0.012), 0, 0.37))


@sound("exo/hook_let", n=5, lufs=-21)
def hook_let(i):
    t = 0.5
    y = mix((rec(pick(CATCH, i), 0.8, stop=0.4), 0), (gone(rec(pick(TIN, i), 1.1), 0.25), -5), (knock(0.1, 300, 160, 0.01, 0.05), -7),
            (whoosh(0.34, 4200, 1900, 600, 1.6, 0.15), -4, 0.015), (sine(glide(t, (0, 1500), (t, 420))) * decay(t, 0.18), -21))
    return drive(close(y, t), 3)


@sound("exo/hook_snap", n=3, lufs=-14, push=7)
def hook_snap(i):
    """The rope tears: a whip, close to the ear."""
    t = 1.2
    whip = sine(glide(t, (0, 2600), (0.12, 700), (t, 260))) * decay(t, 0.34) * (1 + 0.6 * sine(63, t))
    y = mix((gone(rec(pick(SHOT, i), 1.0), 0.3), 0), (slap(t, 900, 14000, 0.07), -2), (rec(pick(TWANG, i), 0.55, stop=0.8), -3, 0.004), (whip, -15), (knock(t, 260, 84, 0.02, 0.16), -2),
            (whoosh(0.5, 5000, 2400, 500, 1.2, 0.1), -5, 0.02))
    return drive(close(y, t), 5)


@sound("exo/reel", loop=True, lufs=-22)
def reel():
    """The drum pulls the rope in: its teeth and the rope over them. Hardly a note, so it does not wail as it gets faster."""
    t = 1.0
    drum, at = pulses(np.full(secs(t), 34.0), 0.004)
    gear = motor(t, np.full(secs(t), turns(98, t)), 5.0, 0.7) * (0.75 + 0.25 * sine(turns(17, t), t))
    rope = bp(np.tile(pink(t), 3), 500, 3600, 1)[secs(t): 2 * secs(t)] * (0.7 + 0.3 * sine(turns(34, t), t))
    return 0.35 * gear + 1.3 * bp(drum * white(t), 700, 5200) + 0.5 * bp(np.roll(drum, 300), 300, 900) + 0.35 * rope


@sound("exo/strain", loop=True, lufs=-24)
def strain():
    """A steel cable under more load than it likes."""
    t = 3.0
    y = zeros(t)
    for f, a in ((94, 1.0), (141, 0.7), (189, 0.5), (283, 0.35), (433, 0.2)):
        f0 = turns(f, t)
        y += a * sine(f0, t) * (0.6 + 0.4 * sine(turns(uni(0.6, 2.2), t), t, uni(0, 1)))
    grain = bp(np.tile(crackle(t / 3, 160, 1.6), 3), 700, 4200)
    return drive(y * 0.4, 9) * 0.7 + grain / (np.max(np.abs(grain)) + 1e-9) * 0.6


# ---------------------------------------------------------------- the pile: the best sound of the game

@sound("exo/pile_latch", n=4, lufs=-19, push=5)
def pile_latch(i):
    """A stage of the charge falls into its notch."""
    t = 0.38
    k = [0.80, 0.95, 1.12, 1.35][i]
    y = mix((gone(dense(rec("metal_09", 1.05 * k), 5), 0.22), 0), (rec("switch_02", 0.62 * k, stop=0.2), -3), (gone(rec("metal_11", 0.8 * k), 0.2), -4), (knock(t, 250 * k, 105 * k, 0.012, 0.09), -2),
            (norm(struck(t, "bar", 310 * k, "iron", 5200, 12, 0.35)), -7), (slap(0.05, 2400, 8000, 0.02), -7, 0.021))
    return drive(close(y, t), 5)


@sound("exo/pile_charge", loop=True, lufs=-20)
def pile_charge():
    """Pressure being wound up. The game raises its pitch with the charge."""
    t = 2.0
    f = turns(72, t)
    y = drive(saw(f, t) * 0.6 + saw(turns(72 * 1.505, t), t) * 0.35, 8)
    y = svf(np.tile(y, 2), 900, 1.4, "lp")[secs(t):]
    beat = 0.62 + 0.38 * square(turns(11, t), t, 0.35, 0.0)
    air = bp(np.tile(white(t), 2), 2600, 7800)[secs(t):] * (0.4 + 0.6 * beat)
    whine = fm(np.full(secs(t), turns(1180, t)), 1.5, 0.7) * 0.10 + fm(np.full(secs(t), turns(1775, t)), 1.0, 0.4) * 0.05
    return y * beat * 0.9 + air * 0.13 + whine


@sound("exo/pile_fire", n=5, lufs=-13, push=8)
def pile_fire(i):
    """The release: a powder charge behind eighty kilos of steel, and the steel running out."""
    t = 0.75
    y = mix(
        (gone(dense(rec(pick(["cannon_03", "cannon_05", "bang_05", "shot_03", "bang_01"], i), 0.72), 7), 0.4, 0.015), 0),
        (bang(t, 0.35, 1.0, 0.35), 0),
        (gone(hp(rec(pick(SHOT, i + 1), 1.05), 900), 0.2), -2),
        (slap(t, 1200, 12000, 0.06), -4),
        (knock(t, 210, uni(66, 74), 0.022, 0.2), 0),
        (gone(rec(pick(SHEET, i), 1.15, stop=0.3), 0.22), -8, 0.006),
        (whoosh(0.16, 900, 5200, 2600, 1.2, 0.35, 1.2), -5, 0.003),
        (hiss(0.5, 3600, 0.6) * decay(0.5, 0.4, 0.02), -15, 0.05),
    )
    return drive(felt(close(y, t), -4, -6), 5)


@sound("exo/pile_hit", n=6, lufs=-10, push=9)
def pile_hit(i):
    """Steel driven into the target. The crack and the weight in one instant; a breath later the ram meets its stop."""
    t = 1.5
    iron = big(pick(IRON, i), ((0.42, 2), (0.70, 0), (1.05, -3)))
    y = mix(
        (slap(0.2, 1000, 13000, 0.075), 1),
        (gone(hp(rec(pick(SHOT, i), 1.05), 1100), 0.18), 0),
        (gone(dense(iron, 9), 0.55, 0.035), 3),
        (gone(dense(big(pick(ROCK, i), ((0.33, 2), (0.6, 0), (1.0, -3))), 9), 0.55, 0.03), 1),
        (gone(dense(rec("cannon_02", 0.55), 7), 0.5, 0.04), 0),
        (knock(t, 250, uni(80, 88), 0.024, 0.30), 2),
        (gone(rec(pick(RING, i), 0.52), 0.55), -12, 0.003),
        # the stop
        (gone(dense(rec(pick(IRON, i + 2), 0.60), 7), 0.4, 0.01), -3, 0.074),
        (knock(0.4, 170, 62, 0.02, 0.2), -2, 0.074),
        (slap(0.1, 1400, 9000, 0.04), -8, 0.074),
        (rain(1.3, STONE, env(1.3, (0, 0), (0.12, 36), (0.6, 12), (1.3, 0)), (0.4, 1.2)) * env(1.3, (0, 1), (1.3, 0.1)), -8, 0.08),
    )
    return drive(punch(felt(close(y, t), -5, -4), 3, 0), 6)


@sound("exo/pile_ram", n=4, lufs=-9, push=9)
def pile_ram(i):
    """What a full charge adds: the air itself is hit, and the whole street hears it."""
    t = 2.4
    y = mix(
        (boom(i, t, 1.8, 0.6), 1),
        (gone(dense(rec("slam_02", 0.34), 9), 0.9, 0.05), 0),
        (gone(dense(cutout("metal_12", 0.30, 1.23, 0.34, 0.001), 8), 1.2, 0.05), 0),
        (gone(rec(pick(["gong_02", "gong_01"], i), 0.30), 1.0), -13),
        (knock(t, 120, 42, 0.10, 0.9), 0),
        (whoosh(0.5, 2600, 900, 200, 0.8, 0.05, 1.2), -8, 0.01),
    )
    return drive(felt(close(y, t), -5, -4), 5)


@sound("exo/pile_tail", n=3, lufs=-22, push=3)
def pile_tail(i):
    """The street answers."""
    x = pile_hit(i)
    y = in_room(x, "street", 0, -60, True)
    return hp(y, 90)[secs(0.02):]


@sound("exo/pile_tail_in", n=3, lufs=-20, push=3)
def pile_tail_in(i):
    x = pile_hit(i)
    return hp(in_room(x, "inside", 0, -60, True), 70)[secs(0.006):]


@sound("exo/pile_back", n=4, lufs=-22, push=4)
def pile_back(i):
    """The pile is drawn in again and locks."""
    t = 0.66
    f = glide(t, (0, 170), (0.3, 270), (0.42, 220), (t, 200))
    y = mix((motor(t, f, 5.4) * env(t, (0, 0), (0.05, 1), (0.36, 0.9), (0.42, 0)), -7), (gone(rec(pick(SHEET, i), 0.85, stop=0.35), 0.5), -8, 0.02), (hiss(t, 3300, 0.6) * decay(t, 0.4, 0.01), -8),
            (gone(dense(rec(pick(IRON, i), 1.0), 5), 0.25), 0, 0.40), (rec(pick(CATCH, i), 0.7, stop=0.2), -4, 0.39), (knock(0.2, 220, 95, 0.014, 0.08), -1, 0.40))
    return drive(close(y, t, 0.2), 4)


@sound("exo/spike_set", n=4, lufs=-13, push=8)
def spike_set(i):
    """A rail spike goes in and stays: the ring is held by what it stands in."""
    t = 1.1
    y = mix((gone(dense(rec(pick(CLANG, i), 0.8), 6), 0.5, 0.01), 0), (gone(dense(rec(pick(IRON, i), 0.85), 7), 0.4, 0.02), 0), (slap(t, 1400, 13000, 0.06), -2), (knock(t, 250, 88, 0.016, 0.18), 0),
            (gone(big(pick(ROCK, i), ((0.5, 0), (0.9, 0))), 0.4), -2), (gone(norm(struck(t, "bar", uni(510, 590), "steel", 12000, 14, 0.6, 0.03)), 0.7), -10), (norm(struck(t, "bar", uni(1750, 2050), "steel", 14000, 5, 0.4)), -16),
            (rain(0.8, STONE, env(0.8, (0, 0), (0.1, 26), (0.8, 0)), (0.6, 1.3)), -10, 0.05))
    return drive(close(y, t), 6)


@sound("exo/spike_blast", n=4, lufs=-9.5, push=9)
def spike_blast(i):
    """The spike is driven home: it goes through, and something big gives."""
    t = 2.4
    y = mix((boom(i, t, 1.2, 0.9), 1), (gone(dense(rec(pick(CLANG, i), 0.6), 7), 0.7, 0.02), 0), (norm(struck(t, "bar", uni(270, 300), "steel", 9000, 18, 0.7, 0.06)), -6),
            (stone(i, 2.0, 2.2, 1, 2, 0), 2, 0.02), (slap(0.3, 900, 14000, 0.09), -2))
    return drive(felt(close(y, t), -4, -5), 5)


# ---------------------------------------------------------------- the plate

@sound("exo/plate_up", n=3, lufs=-19, push=5)
def plate_up(i):
    """Leaves of steel fan out and lock, and the field comes on."""
    t = 0.6
    y = zeros(t)
    for k in range(4):
        y = add(y, gone(rec(pick(["metal_11", "metal_02", "tools_03", "metal_03"], k + i), 0.95 + 0.1 * k), 0.2), 0.008 + k * 0.034, db(-6 + 1.6 * k))
    y = add(y, gone(rec(pick(SHEET, i), 1.4, stop=0.3), 0.25), 0.0, db(-8))
    y = add(y, gone(dense(rec("metal_09", 1.1), 5), 0.25), 0.135, db(-1))
    hum = drive(sine(glide(t, (0, 70), (0.14, 146), (t, 146))) + 0.5 * sine(glide(t, (0, 140), (0.14, 293), (t, 293))), 8)
    y = mix((y, 0), (hum * env(t, (0, 0), (0.12, 0), (0.18, 1), (t, 0)), -7), (whoosh(0.3, 400, 2400, 900, 1.1, 0.4), -9))
    return drive(close(y, t), 3)


@sound("exo/plate_down", n=3, lufs=-23)
def plate_down(i):
    t = 0.42
    y = zeros(t)
    for k in range(3):
        y = add(y, gone(rec(pick(["metal_03", "metal_02", "metal_11"], k + i), 1.0 - 0.1 * k), 0.18), 0.008 + k * 0.032, db(-3))
    y = mix((y, 0), (sine(glide(t, (0, 146), (t, 62))) * decay(t, 0.22), -8), (gone(rec(pick(CATCH, i), 0.75, stop=0.2), 0.2), -2, 0.10), (knock(0.12, 200, 100, 0.012, 0.06), -5, 0.10))
    return drive(close(y, t), 3)


@sound("exo/plate_hold", loop=True, lufs=-26)
def plate_hold():
    """The field standing: the game raises pitch and level with what it has stored."""
    t = 2.0
    y = sum(a * sine(turns(f, t), t, uni(0, 1)) for f, a in ((73.4, 1), (146.8, 0.8), (147.8, 0.5), (220.2, 0.45), (293.7, 0.3), (440.5, 0.12)))
    y = drive(y * 0.35, 9)
    buzz = bp(np.tile(crackle(t / 2, 420, 2.2), 2), 1600, 6400)
    return y * (0.85 + 0.15 * sine(turns(7, t), t)) + 0.35 * buzz / np.max(np.abs(buzz))


@sound("exo/plate_catch", n=6, lufs=-14, push=7)
def plate_catch(i):
    """A blow that stops dead: a deep gong with the ring swallowed."""
    t = 0.95
    up = sine(glide(t, (0, 146), (0.4, 293), (t, 293))) * env(t, (0, 0), (0.05, 0.9), (0.35, 0.35), (t, 0))
    y = mix((gone(dense(rec(pick(["gong_02", "metal_12", "metal_05", "gong_02", "metal_10", "metal_04"], i), [0.95, 0.9, 0.7, 0.8, 0.75, 0.72][i]), 5), 0.6, 0.02), 0),
            (gone(dense(rec(pick(IRON, i), 0.8), 6), 0.45, 0.01), 0), (knock(t, 220, 78, 0.018, 0.22), 0), (slap(t, 1000, 10000, 0.05), -3), (norm(struck(t, "plate", uni(118, 140), "iron", 1700, 26, 0.55, 0.02)), -4),
            (up, -14), (hiss(t, 5600, 0.8) * decay(t, 0.2, 0.004), -14))
    return drive(close(y, t), 6)


@sound("exo/plate_perfect", n=2, lufs=-13.5, push=6)
def plate_perfect(i):
    """Caught at the very last moment: the gong rings free."""
    t = 2.0
    b = struck(t, "bell", 293.7, "steel", 5200, 12, 0.9) + 0.6 * struck(t, "bell", 440.5, "steel", 6000, 9, 0.7)
    return mix((plate_catch(i), 0), (rec("gong_01", 0.62 + 0.04 * i), -4), (norm(b), -7), (whoosh(0.5, 3000, 9000, 6000, 1.0, 0.2), -18))


@sound("exo/plate_full", n=1, lufs=-19)
def plate_full():
    t = 1.0
    y = sum(sine(f, t) * decay(t, 0.8 / (k * 0.4 + 1), 0.004) * 0.6 ** k for k, f in enumerate((440.5, 587.3, 880.9, 1174.7)))
    return mix((y, 0), (struck(t, "plate", 420, "robot", 6000, 14, 0.4), -6), (hiss(t, 6400, 0.9) * decay(t, 0.4, 0.05), -16))


@sound("exo/plate_release", n=4, lufs=-9.5, push=9)
def plate_release(i):
    """Everything it took, given back at once: a drawn breath, then a wall of air."""
    t = 2.3
    at = 0.115
    suck = whoosh(0.12, 300, 1900, 5200, 0.8, 0.97, 2.2)
    wave = svf(pink(t), glide(t, (0, 9000), (0.10, 2400), (0.7, 320), (t, 120)), 0.8, "lp") * decay(t, 1.0, 0.002)
    y = mix((suck, -8), (boom(i, t, 1.5, 0.8), 2, at), (norm(wave), 0, at), (gone(dense(rec(pick(["gong_02", "gong_01"], i), 0.42), 7), 0.9, 0.03), -2, at),
            (gone(dense(rec("slam_02", 0.4), 8), 0.6, 0.03), 0, at), (norm(struck(t, "bell", 146.8, "steel", 3000, 12, 1.0, 0.05)), -9, at), (knock(t, 160, 48, 0.07, 0.8), 1, at))
    return drive(felt(close(y, t), -4, -5), 5)


# ---------------------------------------------------------------- the body of the suit

@sound("exo/low", loop=True, lufs=-26)
def low():
    """The hull is nearly gone: a slow heart under you, and with each beat the frame ticks. No alarm: the owner wants no sirens."""
    t = 1.2
    y = zeros(t)
    for at, g in ((0.0, 1.0), (0.20, 0.7)):
        y = add(y, knock(0.4, 92, 46, 0.03, 0.24), at, 1.0 * g)[: secs(t)]
        y = add(y, bp(brown(0.18), 140, 700, 1) * decay(0.18, 0.12, 0.004), at, 1.3 * g)[: secs(t)]
        y = add(y, struck(0.25, "bar", 236, "wood", 1600, 6, 0.5), at, 1.7 * g)[: secs(t)]
        y = add(y, slap(0.05, 1300, 6500, 0.007), at + 0.01, 0.35 * g)[: secs(t)]
    return y


@sound("exo/hurt", n=6, lufs=-13, push=8)
def hurt(i):
    """A hit on the hull, heard from inside it."""
    t = 0.85
    y = mix((gone(dense(rec(pick(IRON, i), 0.66), 8), 0.5, 0.02), 1), (gone(rec(pick(CLANG, i), 0.55), 0.5), -4), (norm(struck(t, "plate", uni(105, 150), "robot", 1900, 26, 0.9)), -4), (knock(t, 230, 72, 0.02, 0.2), 0),
            (slap(t, 500, 6000, 0.05), -4), (gone(rec(pick(JUNK, i), 0.95), 0.5), -9, 0.03), (rattle(t, 2300, 240), -10, 0.01),
            (crush(bp(white(0.12), 900, 5200), 4, 14) * decay(0.12, 0.1), -15, uni(0.05, 0.1)))
    return drive(close(y, t), 7)


@sound("exo/repair", lufs=-20)
def repair():
    t = 1.4
    y = zeros(t)
    for k, f in enumerate((293.7, 440.5, 587.3)):
        y = add(y, (sine(f, 0.8) + 0.3 * sine(f * 2, 0.8)) * decay(0.8, 0.7, 0.02), 0.12 + k * 0.13, 0.5)
    return mix((y, 0), (motor(0.5, glide(0.5, (0, 130), (0.5, 330)), 5) * env(0.5, (0, 0), (0.1, 1), (0.5, 0)), -10), (hiss(t, 4200, 0.6) * decay(t, 0.8, 0.1), -14))


@sound("exo/death", lufs=-11, push=8)
def death():
    """The hull goes. Everything runs down."""
    t = 3.6
    f = glide(t, (0, 230), (0.5, 160), (3.2, 26), (t, 24))
    down = drive(saw(f) * 0.5 + saw(f * 1.503) * 0.3, 7)
    down = svf(down, glide(t, (0, 3800), (3.0, 240), (t, 200)), 1.5, "lp") * env(t, (0, 0), (0.15, 1), (2.6, 0.7), (t, 0))
    y = mix((boom(0, 2.4, 1.4, 0.8), 2), (gone(dense(rec("metal_12", 0.42), 8), 1.4, 0.05), 0), (rec("gong_02", 0.33), -5), (down, -8), (gone(rec("bfh1_metal_falling_01", 0.55), 1.4), -6, 0.25),
            (gone(rec("bfh1_metal_falling_03", 0.6), 1.2), -10, 0.8), (rattle(2.0, 2100, 160, 0.1, 1.2), -14, 0.2))
    return drive(felt(close(y, t), -4, -6), 5)


@sound("exo/back", lufs=-18)
def back():
    """A fresh suit wakes."""
    t = 2.0
    f = glide(t, (0, 40), (1.1, 185), (t, 190))
    up = motor(t, f, 6, 0.2) * env(t, (0, 0), (0.3, 0.6), (1.2, 1), (t, 0))
    y = mix((up, -7), (sine(glide(t, (0, 55), (1.0, 110), (t, 110))) * env(t, (0, 0), (0.6, 1), (t, 0)), -3))
    for k, f0 in enumerate((293.7, 440.5, 587.3, 880.9)):
        y = add(y, sine(f0, 0.5) * decay(0.5, 0.4, 0.005), 1.05 + k * 0.07, 0.22)
    return mix((y, 0), (struck(0.4, "bar", 330, "iron", 4800, 10, 0.3), -3, 1.0), (slap(0.05, 1200, 8000, 0.007), -3, 1.0))
