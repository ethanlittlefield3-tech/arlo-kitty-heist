"""The suit: feet, legs, jets, hook, pile and plate. All of it is heard from the inside, close and dry."""
import numpy as np
from dsp import *
from maker import sound, free
import dsp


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

@sound("exo/foot", n=7, lufs=-21, push=4)
def foot(i):
    t = 0.42
    y = mix(
        (knock(t, uni(135, 165), uni(52, 62), 0.016, 0.17), 0),
        (struck(t, "plate", uni(185, 260), "robot", 1500, 14, 0.42), -13),
        (slap(t, 260, 2600, 0.035), -9),
        (slap(t, 1800, 7000, 0.008), -13),
        (rattle(t, uni(2600, 3900)), -23, uni(0.01, 0.03)),
        (hiss(0.16, uni(3600, 5200), 0.8) * decay(0.16, 0.13, 0.02), -29, uni(0.05, 0.09)),
    )
    return drive(y, 5)


@sound("exo/foot_heavy", n=6, lufs=-18, push=5)
def foot_heavy(i):
    t = 0.62
    y = mix(
        (knock(t, uni(125, 150), uni(42, 50), 0.022, 0.30), 1),
        (knock(t, uni(240, 300), uni(95, 120), 0.012, 0.10), -5),
        (struck(t, "plate", uni(140, 190), "robot", 1700, 18, 0.7), -10),
        (slap(t, 220, 2200, 0.05), -7),
        (slap(t, 1600, 8000, 0.010), -10),
        (rattle(t, uni(2200, 3400), 110), -19, uni(0.01, 0.03)),
        (hiss(0.24, uni(3000, 4600), 0.7) * decay(0.24, 0.20, 0.02), -24, uni(0.06, 0.10)),
    )
    return drive(y, 7)


@sound("exo/leg", n=6, lufs=-30, push=2)
def leg(i):
    t = 0.26
    f = glide(t, (0, uni(150, 190)), (0.09, uni(290, 380)), (t, uni(120, 170)))
    y = motor(t, f, uni(5.6, 7.4)) * env(t, (0, 0), (0.03, 1), (0.14, 0.8), (t, 0))
    return y + hiss(t, 5200, 0.6) * env(t, (0, 0), (0.12, 0), (0.15, 0.10), (t, 0))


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


@sound("exo/land", n=4, lufs=-15, push=6)
def land(i):
    t = 0.9
    y = mix(
        (knock(t, 118, uni(38, 44), 0.035, 0.46), 2),
        (knock(t, uni(210, 260), 82, 0.02, 0.16), -3),
        (struck(t, "plate", uni(95, 130), "robot", 1500, 22, 1.2), -9),
        (slap(t, 160, 2000, 0.08), -5),
        (slap(t, 1500, 8000, 0.014), -7),
        (rattle(t, 2600, 170), -15, 0.02),
        (motor(0.34, glide(0.34, (0, 260), (0.10, 130), (0.34, 190)), 5.2) * env(0.34, (0, 0), (0.03, 1), (0.34, 0)), -22, 0.03),
        (hiss(0.5, 3400, 0.7) * decay(0.5, 0.42, 0.03), -17, 0.10),
    )
    return drive(y, 8)


@sound("exo/land_big", n=3, lufs=-12, push=7)
def land_big(i):
    t = 1.6
    y = mix(
        (knock(t, 105, 31, 0.06, 0.95), 3),
        (bang(t, 0.7, 0.35, 0.6), -3),
        (land(i), -1),
        (rubble(t, "concrete", env(t, (0, 0), (0.02, 160), (0.5, 40), (t, 0)), (0.04, 0.5)), -7, 0.03),
    )
    return squeeze(drive(y, 7), -14, 2.5, 0.006, 0.12)


@sound("exo/settle", n=3, lufs=-28)
def settle(i):
    t = 0.7
    f = glide(t, (0, 210), (0.2, uni(120, 150)), (0.45, uni(170, 200)), (t, 150))
    return mix((motor(t, f, 5.0) * env(t, (0, 0), (0.05, 1), (0.5, 0.5), (t, 0)), 0), (hiss(t, 3800, 0.7) * decay(t, 0.5, 0.05), -7))


@sound("exo/jump", n=4, lufs=-19, push=5)
def jump(i):
    t = 0.5
    f = glide(t, (0, 130), (0.10, uni(380, 470)), (t, 260))
    y = mix(
        (knock(t, 90, uni(150, 180), 0.03, 0.13), -1),
        (slap(t, 200, 1900, 0.05), -4),
        (motor(t, f, 5.6) * decay(t, 0.36, 0.008), -11),
        (hiss(t, uni(2600, 3400), 0.6) * decay(t, 0.30, 0.004), -6),
        (struck(t, "pipe", uni(260, 330), "robot", 3000, 12, 0.6), -14),
    )
    return drive(y, 5)


def jet(t, start, end, body=1.0, flutter=52.0):
    """Burning gas out of a narrow nozzle."""
    n = pink(t)
    f = glide(t, (0, start), (t * 0.25, (start * end) ** 0.5), (t, end))
    y = svf(n, f, 0.8, "lp")
    y = y + body * formant(n, [(170, 3.5, 5), (410, 3.0, 2), (930, 2.5, -3)])
    y *= 1 + 0.35 * sine(flutter * (1 + 0.1 * wobble(t, 12))) * (0.6 + 0.4 * wobble(t, 25))
    return drive(y * 0.5, 6)


@sound("exo/burst", n=5, lufs=-16, push=5)
def burst(i):
    t = 0.75
    y = mix(
        (jet(t, uni(7200, 9000), 420) * decay(t, 0.62, 0.006), 0),
        (knock(t, 130, uni(44, 52), 0.03, 0.26), 2),
        (slap(t, 900, 9000, 0.02), -5),
        (hiss(t, 6400, 0.5) * decay(t, 0.7, 0.05), -20),
    )
    return wide(drive(y, 4), 0.5, i + 1)


@sound("exo/pop", n=4, lufs=-15, push=5)
def pop(i):
    t = 0.7
    y = mix(
        (jet(t, 9500, 300) * decay(t, 0.42, 0.003), 0),
        (knock(t, 180, 55, 0.022, 0.22), 2),
        (slap(t, 1200, 11000, 0.012), -3),
        (jet(0.4, 5200, 700, 0.6) * decay(0.4, 0.26, 0.003), -4, 0.055),
    )
    return wide(drive(y, 5), 0.45, i + 11)


@sound("exo/kick", n=4, lufs=-16, push=5)
def kick(i):
    t = 0.6
    y = mix(
        (knock(t, 160, 64, 0.02, 0.2), 1),
        (struck(t, "plate", uni(170, 230), "robot", 2600, 20, 0.7), -5),
        (slap(t, 400, 5200, 0.03), -3),
        (jet(0.45, 7000, 500) * decay(0.45, 0.3, 0.004), -5, 0.02),
        (rubble(t, "concrete", env(t, (0, 90), (0.2, 30), (t, 0)), (0.03, 0.2)), -10),
    )
    return drive(y, 6)


@sound("exo/empty", n=3, lufs=-24)
def empty(i):
    t = 0.32
    y = mix((struck(t, "bar", uni(900, 1200), "robot", 5000, 6, 0.3), 0), (hiss(t, 4800, 0.8) * decay(t, 0.12, 0.004), -4, 0.03), (slap(0.05, 1500, 6000, 0.006), -2, uni(0.09, 0.12)))
    return y


# ---------------------------------------------------------------- the hook

@sound("exo/hook_fire", n=4, lufs=-17, push=5)
def hook_fire(i):
    t = 0.6
    zing = sine(glide(t, (0, uni(2400, 3000)), (0.35, 900), (t, 700))) * decay(t, 0.3, 0.004)
    y = mix(
        (knock(t, 210, 70, 0.014, 0.13), 1),
        (slap(t, 900, 9000, 0.014), -1),
        (hiss(t, 3000, 0.5) * decay(t, 0.16, 0.002), -3),
        (whoosh(0.4, 700, 3800, 1400, 1.4, 0.25), -6, 0.01),
        (zing * (1 + 0.5 * sine(90, t)), -22),
        (struck(t, "pipe", 420, "robot", 4200, 14, 0.5), -9),
    )
    return drive(y, 5)


@sound("exo/hook_bite", n=5, lufs=-16, push=5)
def hook_bite(i):
    t = 0.8
    y = mix(
        (struck(t, "bar", uni(420, 560), "iron", 7000, 16, 0.55, 0.02), 0),
        (struck(t, "plate", uni(230, 310), "robot", 4200, 24, 0.7), -3),
        (slap(t, 1500, 12000, 0.006), 0),
        (knock(t, 190, 66, 0.012, 0.14), -1),
        (slap(0.04, 2200, 9000, 0.008), -4, uni(0.028, 0.045)),       # the second claw
        (struck(0.4, "bar", uni(700, 900), "iron", 8000, 10, 0.3), -8, uni(0.028, 0.045)),
    )
    return drive(y, 5)


@sound("exo/hook_miss", n=3, lufs=-25)
def hook_miss(i):
    t = 0.55
    y = zeros(t)
    for k in range(7):
        y = add(y, slap(0.03, 1600, 7000, 0.006), 0.03 + k * 0.045 * (1 + 0.04 * k), 0.8 - k * 0.07)
    return mix((y, 0), (whoosh(0.4, 2400, 1500, 500, 1.3, 0.2), -9), (slap(0.06, 500, 5000, 0.012), 0, 0.37))


@sound("exo/hook_let", n=4, lufs=-22)
def hook_let(i):
    t = 0.5
    return mix((slap(t, 1300, 8000, 0.008), 0), (struck(t, "bar", uni(620, 800), "robot", 5200, 9, 0.4), -4),
               (whoosh(0.32, 3800, 1700, 600, 1.6, 0.15), -5, 0.015), (sine(glide(t, (0, 1500), (t, 420))) * decay(t, 0.18), -20))


@sound("exo/hook_snap", n=2, lufs=-15, push=6)
def hook_snap(i):
    t = 1.1
    crackx = slap(t, 700, 14000, 0.02)
    whip = sine(glide(t, (0, 2600), (0.12, 700), (t, 260))) * decay(t, 0.34) * (1 + 0.6 * sine(63, t))
    return drive(mix((crackx, 2), (struck(t, "string", 210, "iron", 6000, 30, 0.8, 0.08), -2), (whip, -13), (knock(t, 260, 80, 0.02, 0.16), 0), (whoosh(0.5, 5000, 2400, 500, 1.2, 0.1), -6, 0.02)), 6)


@sound("exo/reel", loop=True, lufs=-22)
def reel():
    t = 1.0
    f = np.full(secs(t), turns(196, t))
    drum, at = pulses(np.full(secs(t), 34.0), 0.004)
    y = motor(t, f, 7.0, 0.7)
    y = y * (0.75 + 0.25 * sine(turns(17, t), t)) + 0.9 * bp(drum * white(t), 900, 5200)
    return y + 0.25 * bp(np.roll(drum, 300), 300, 900)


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

@sound("exo/pile_latch", n=4, lufs=-20, push=4)
def pile_latch(i):
    """A stage of the charge falls into its notch."""
    t = 0.35
    k = [0.82, 1.0, 1.22, 1.5][i]
    return drive(mix((struck(t, "bar", 310 * k, "iron", 5200, 12, 0.35), 0), (slap(t, 1400, 9000, 0.006), 1), (knock(t, 220 * k, 90 * k, 0.012, 0.09), 1), (slap(0.04, 2400, 8000, 0.005), -5, 0.021)), 5)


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


@sound("exo/pile_fire", n=4, lufs=-13, push=7)
def pile_fire(i):
    """The release: a latch, a powder charge, the steel running out."""
    t = 0.7
    y = mix(
        (slap(t, 1800, 13000, 0.004), 1),
        (bang(t, 0.35, 1.0, 0.35), 2, 0.002),
        (knock(t, 170, uni(48, 56), 0.022, 0.24), 3, 0.002),
        (struck(t, "pipe", uni(330, 390), "robot", 5200, 18, 0.6), -7),
        (whoosh(0.16, 900, 5200, 2600, 1.2, 0.35, 1.2), -4, 0.003),
    )
    return punch(drive(y, 8), 4, 0)


@sound("exo/pile_hit", n=5, lufs=-10, push=9)
def pile_hit(i):
    """Steel driven into the target. First the crack, then, a breath later, the weight."""
    t = 1.5
    ring = struck(t, "bar", uni(150, 176), "iron", 5200, 20, 0.75, 0.03) + 0.5 * struck(t, "bar", uni(395, 440), "iron", 9000, 12, 0.5, 0.02)
    y = mix(
        (slap(t, 900, 15000, 0.007), 4),
        (free("impactMetal_heavy_00%d" % (i % 5), 0.6), -5),
        (knock(t, 260, 92, 0.010, 0.13), 2),
        (ring / np.max(np.abs(ring)), -5),
        (crunch(0.5, 3200, 220, 5200, 0.30), -6, 0.004),
        (knock(t, uni(98, 108), uni(33, 37), 0.075, 0.85), 5, 0.018),
        (bang(t, 0.9, 0.5, 0.7), 0, 0.022),
    )
    return punch(squeeze(drive(y, 9), -12, 2.2, 0.010, 0.14), 5, 0)


@sound("exo/pile_ram", n=3, lufs=-9, push=9)
def pile_ram(i):
    """What a full charge adds: the air itself is hit."""
    t = 2.4
    y = mix(
        (knock(t, 88, 27, 0.13, 1.5), 5),
        (bang(t, 2.4, 0.55, 1.0), 2),
        (whoosh(0.09, 400, 2600, 5200, 0.9, 0.95, 2.5), -9),
        (struck(t, "plate", uni(58, 70), "iron", 700, 26, 0.9), -7, 0.01),
    )
    return squeeze(drive(y, 9), -13, 2.5, 0.012, 0.18)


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


@sound("exo/pile_back", n=3, lufs=-23, push=3)
def pile_back(i):
    """The pile is drawn in again and locks."""
    t = 0.62
    f = glide(t, (0, 170), (0.3, 270), (0.42, 220), (t, 200))
    return mix((motor(t, f, 5.4) * env(t, (0, 0), (0.05, 1), (0.36, 0.9), (0.42, 0)), -6), (hiss(t, 3300, 0.6) * decay(t, 0.4, 0.01), -7),
               (struck(0.25, "bar", 360, "iron", 5200, 9, 0.3), 0, 0.40), (slap(0.05, 1300, 8000, 0.007), 0, 0.40), (knock(0.2, 190, 80, 0.014, 0.08), 1, 0.40))


@sound("exo/spike_set", n=3, lufs=-13, push=7)
def spike_set(i):
    """A rail spike goes in and stays: the ring is held by what it stands in."""
    t = 1.1
    return drive(mix((struck(t, "bar", uni(510, 590), "steel", 12000, 14, 0.5, 0.03), 0), (slap(t, 1600, 15000, 0.008), 2), (knock(t, 230, 76, 0.016, 0.2), 3),
                     (crunch(0.35, 3000, 400, 7000, 0.2), -4), (struck(t, "bar", uni(1750, 2050), "steel", 14000, 5, 0.35), -10)), 7)


@sound("exo/spike_blast", n=3, lufs=-9, push=9)
def spike_blast(i):
    """The spike is driven home: it goes through, and something big gives."""
    t = 2.2
    return squeeze(drive(mix((slap(t, 800, 16000, 0.010), 4), (struck(t, "bar", uni(270, 300), "steel", 9000, 18, 0.7, 0.06), -2),
                             (crunch(0.9, 4200, 160, 6500, 0.55), 0, 0.012), (knock(t, 120, 30, 0.10, 1.2), 6, 0.016), (bang(t, 1.6, 0.9, 0.9), 2, 0.02),
                             (rubble(t, "concrete", env(t, (0, 0), (0.08, 150), (0.7, 40), (t, 0)), (0.05, 0.8)), -8, 0.05)), 9), -12, 2.3, 0.01, 0.16)


# ---------------------------------------------------------------- the plate

@sound("exo/plate_up", n=3, lufs=-19, push=4)
def plate_up(i):
    """Leaves of steel fan out and lock, and the field comes on."""
    t = 0.6
    y = zeros(t)
    for k in range(4):
        y = add(y, struck(0.25, "plate", 420 + 90 * k, "robot", 5200, 14, 0.4), 0.012 + k * 0.034, 0.5 + 0.14 * k)
        y = add(y, slap(0.04, 1800, 9000, 0.005), 0.012 + k * 0.034, 0.5)
    hum = drive(sine(glide(t, (0, 70), (0.14, 146), (t, 146))) + 0.5 * sine(glide(t, (0, 140), (0.14, 293), (t, 293))), 8)
    return mix((y, 0), (hum * env(t, (0, 0), (0.12, 0), (0.18, 1), (t, 0)), -8), (whoosh(0.3, 400, 2400, 900, 1.1, 0.4), -9))


@sound("exo/plate_down", n=2, lufs=-24)
def plate_down(i):
    t = 0.4
    y = zeros(t)
    for k in range(3):
        y = add(y, struck(0.2, "plate", 560 - 90 * k, "robot", 4500, 12, 0.35), 0.01 + k * 0.03, 0.6)
    return mix((y, 0), (sine(glide(t, (0, 146), (t, 62))) * decay(t, 0.22), -7), (slap(0.05, 900, 5000, 0.01), -2, 0.10))


@sound("exo/plate_hold", loop=True, lufs=-26)
def plate_hold():
    """The field standing: the game raises pitch and level with what it has stored."""
    t = 2.0
    y = sum(a * sine(turns(f, t), t, uni(0, 1)) for f, a in ((73.4, 1), (146.8, 0.8), (147.8, 0.5), (220.2, 0.45), (293.7, 0.3), (440.5, 0.12)))
    y = drive(y * 0.35, 9)
    buzz = bp(np.tile(crackle(t / 2, 420, 2.2), 2), 1600, 6400)
    return y * (0.85 + 0.15 * sine(turns(7, t), t)) + 0.35 * buzz / np.max(np.abs(buzz))


@sound("exo/plate_catch", n=5, lufs=-14, push=6)
def plate_catch(i):
    """A blow that stops dead: a deep gong with the ring swallowed."""
    t = 0.9
    g = struck(t, "plate", uni(118, 140), "iron", 1700, 26, 0.55, 0.02)
    up = sine(glide(t, (0, 146), (0.4, 293), (t, 293))) * env(t, (0, 0), (0.05, 0.9), (0.35, 0.35), (t, 0))
    return drive(mix((g, 1), (knock(t, 190, 62, 0.018, 0.24), 3), (slap(t, 900, 9000, 0.010), 0), (up, -13), (hiss(t, 5600, 0.8) * decay(t, 0.2, 0.004), -14)), 7)


@sound("exo/plate_perfect", n=2, lufs=-14, push=5)
def plate_perfect(i):
    """Caught at the very last moment: the gong rings free."""
    t = 1.8
    b = struck(t, "bell", 293.7, "steel", 5200, 12, 0.9) + 0.6 * struck(t, "bell", 440.5, "steel", 6000, 9, 0.7)
    return mix((plate_catch(i), 0), (b / np.max(np.abs(b)), -6), (whoosh(0.5, 3000, 9000, 6000, 1.0, 0.2), -20))


@sound("exo/plate_full", n=1, lufs=-19)
def plate_full():
    t = 1.0
    y = sum(sine(f, t) * decay(t, 0.8 / (k * 0.4 + 1), 0.004) * 0.6 ** k for k, f in enumerate((440.5, 587.3, 880.9, 1174.7)))
    return mix((y, 0), (struck(t, "plate", 420, "robot", 6000, 14, 0.4), -6), (hiss(t, 6400, 0.9) * decay(t, 0.4, 0.05), -16))


@sound("exo/plate_release", n=3, lufs=-9, push=8)
def plate_release(i):
    """Everything it took, given back at once: a drawn breath, then a wall of air."""
    t = 2.2
    suck = whoosh(0.12, 300, 1900, 5200, 0.8, 0.97, 2.2)
    ringing = struck(t, "bell", 146.8, "steel", 3000, 12, 1.0, 0.05)
    wave = svf(pink(t), glide(t, (0, 9000), (0.10, 2400), (0.7, 320), (t, 120)), 0.8, "lp") * decay(t, 1.1, 0.002)
    return squeeze(drive(mix((suck, -8), (wave * 0.4, 2, 0.115), (knock(t, 130, 34, 0.09, 1.1), 6, 0.115), (slap(t, 600, 12000, 0.012), 2, 0.115), (ringing, -7, 0.115), (bang(t, 1.4, 0.6, 0.8), 0, 0.118)), 8), -12, 2.3, 0.01, 0.16)


# ---------------------------------------------------------------- the body of the suit

@sound("exo/thrust", loop=True, lufs=-19)
def thrust():
    t = 2.0
    n = np.tile(pink(t), 2)
    y = svf(n, 2600, 0.7, "lp") + formant(n, [(150, 3.5, 6), (390, 3, 2), (880, 2.5, -2)])
    y = y[secs(t):] * (1 + 0.3 * sine(turns(47, t), t))
    return wide(drive(y * 0.4, 6), 0.5, 5)


@sound("exo/wind", loop=True, lufs=-24)
def wind():
    """Air over the hull at speed."""
    t = 6.0
    n = np.tile(pink(t), 2)
    w = np.tile(0.75 + 0.25 * sine(turns(0.5, t), t) * sine(turns(0.33, t), t, 0.3), 2)
    a = svf(n, 420 * w + 160, 0.9, "bp") * 1.3 + svf(n, 1500 * w, 1.6, "bp") * 0.5 + svf(n, 5200 * w, 0.9, "bp") * 0.22
    n2 = np.tile(pink(t), 2)
    b = svf(n2, 460 * w + 120, 0.9, "bp") * 1.3 + svf(n2, 1700 * w, 1.6, "bp") * 0.5 + svf(n2, 4800 * w, 0.9, "bp") * 0.22
    return np.stack([a, b], 1)[secs(t):]


@sound("exo/servo", loop=True, lufs=-28)
def servo():
    t = 1.5
    f = np.full(secs(t), turns(148, t))
    y = motor(t, f, 6.0, 0.25)
    y2 = motor(t, np.full(secs(t), turns(148 * 1.26, t)), 4.6, 0.2)
    return bp(np.tile(y + 0.4 * y2, 2), 220, 5200, 1)[secs(t):]


@sound("exo/idle", loop=True, lufs=-34)
def idle():
    """The suit when nothing happens: a fan, a pump, a transformer."""
    t = 4.0
    y = 0.5 * sine(turns(60, t), t) + 0.35 * sine(turns(120, t), t, 0.2) + 0.12 * sine(turns(180, t), t, 0.4) + 0.05 * sine(turns(360, t), t, 0.1)
    fan = svf(np.tile(pink(t), 2), 700, 1.2, "bp")[secs(t):] * (0.8 + 0.2 * sine(turns(23, t), t))
    pump, _ = pulses(np.full(secs(t), 1.5), 0.09)
    return drive(y * 0.5, 6) * 0.7 + fan * 0.35 + 0.10 * bp(pump * white(t), 200, 900)


@sound("exo/slide", loop=True, lufs=-19)
def slide():
    t = 2.0
    x = scrape(t + 0.4, 0.8 + 0.2 * wobble(t + 0.4, 9), 190, "robot", 1.6)
    return loop_of(x, 0.4)


@sound("exo/low", loop=True, lufs=-26)
def low():
    """The hull is nearly gone: a slow double pulse."""
    t = 1.2
    y = zeros(t)
    for at, g in ((0.0, 1.0), (0.18, 0.7)):
        b = sine(660, 0.11) * env(0.11, (0, 0), (0.008, 1), (0.09, 0.8), (0.11, 0)) + 0.35 * sine(1320, 0.11) * decay(0.11, 0.1)
        y = add(y, b, at, g)[: secs(t)]
        y = add(y, knock(0.3, 80, 48, 0.03, 0.2), at, 1.2 * g)[: secs(t)]
    return y


@sound("exo/hurt", n=5, lufs=-13, push=6)
def hurt(i):
    """A hit on the hull, heard from inside it."""
    t = 0.8
    return drive(mix((struck(t, "plate", uni(105, 150), "robot", 1900, 26, 1.0), 0), (knock(t, 210, 58, 0.02, 0.24), 3), (slap(t, 300, 4200, 0.03), 0), (rattle(t, 2300, 240), -7, 0.01),
                     (crush(bp(white(0.12), 900, 5200), 4, 14) * decay(0.12, 0.1), -13, uni(0.05, 0.1))), 9)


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
    return squeeze(drive(mix((bang(t, 1.3, 0.8, 0.8), 2), (struck(t, "plate", 82, "robot", 1500, 30, 1.8, 0.05), 0), (down, -7), (crunch(1.0, 2600, 200, 5200, 0.7), -7, 0.05),
                             (rattle(2.0, 2100, 160, 0.1, 1.2), -13, 0.2)), 7), -13, 2.2)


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
