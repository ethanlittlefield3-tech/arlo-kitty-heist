"""The four gadgets and what swings on the hook. Each has a voice of its own, so that it is known with the eyes shut:

tether      steel rope: what flies hisses, what holds sings, what tears cracks like a whip
puck        weight itself: everything slides, down into it while it pulls, up and out when it flips
resonator   a tuning fork as big as a man: one clean tone, and what the tone does to a wall
palm        a magnet: mains hum, contactors, loose iron that cannot keep still
"""
import numpy as np
from dsp import *
from maker import sound
import dsp
from breaking import ROCK, boom, close, gone, norm, rain, stone
from exo import CATCH, LOWS, TIN, motor
from real import BLAST, CLANG, DEEP, IRON, JUNK, POUR, RING, SHEET, SHOT, STONE, TWANG, big, cutout, dense, felt, pick, rec
from robots import air, around, blend, closed, groan, restless, still, weight


def back(x):
    """Backwards: something is drawn in."""
    return x[::-1].copy()


def heavy(t, f=55.0):
    """What the puck does to the air: a deep hum that you have in your stomach. It keeps its note: the owner wants no sirens."""
    one = lambda k: np.sin(2 * np.pi * np.cumsum(np.full(secs(t), turns(f * k, t))) / SR)
    return norm(drive(norm(one(1.0) + 0.9 * one(2.01) + 0.6 * one(3.005) + 0.35 * one(4.02)), 5))


# ---------------------------------------------------------------- the tether

def rope(t, f, hard=9, dirt=0.35):
    """A steel rope that is tight: f its pitch, a line. Its tones beat against each other."""
    y = sum(np.sin(2 * np.pi * (np.cumsum(f * k * (1 + 0.0011 * k)) / SR + 0.21 * k)) / k ** 0.75 for k in range(1, hard + 1))
    return norm(drive(norm(y), 6)) + dirt * norm(bp(white(t), 1400, 5200, 1) * np.abs(norm(y)) ** 2)


@sound("gadgets/tether_fire", n=4, lufs=-16, push=6)
def tether_fire(i):
    """A spring as thick as an arm throws a claw, and the rope runs out after it, higher and higher."""
    t = 0.62
    spool, _ = pulses(glide(t, (0, 120), (0.08, 420), (0.34, 560), (t, 240)), 0.0016)
    y = mix((gone(dense(rec(pick(["spring_01", "spring_02", "spring_06", "spring_08"], i), 0.82), 7), 0.32, 0.01), 0),
            (gone(dense(rec(pick(IRON, i + 1), 1.2), 6), 0.2, 0.005), -1), (knock(0.3, 250, 96, 0.013, 0.12), -2), (slap(0.1, 1300, 12000, 0.035), -4),
            (norm(hiss(0.3, 4300, 0.5) * decay(0.3, 0.16, 0.002)), -7),
            (norm(bp(spool * white(t), 1600, 8000, 1)) * env(t, (0, 0), (0.05, 1), (0.36, 0.7), (0.5, 0)), -6, 0.01),
            (rope(0.4, glide(0.4, (0, 300), (0.3, 820), (0.4, 880)), 6) * env(0.4, (0, 0), (0.04, 1), (0.4, 0)), -15, 0.02))
    return drive(close(y, t), 5)


@sound("gadgets/tether_link", n=5, lufs=-16, push=6)
def tether_link(i):
    """The claw bites, and in the same moment the rope goes tight: its tone climbs and stands."""
    t = 0.8
    f = glide(t, (0, 74), (0.045, 104), (0.13, uni(142, 152)), (t, 150))
    y = mix((gone(dense(rec(pick(IRON, i), 1.05), 7), 0.32, 0.01), 0), (gone(dense(rec(pick(CLANG, i + 1), 0.95), 6), 0.28, 0.005), -2), (gone(rec(pick(TIN, i), 0.9), 0.2), -5, 0.028),
            (knock(0.3, 240, 88, 0.013, 0.13), -2), (slap(0.1, 1500, 12000, 0.04), -4),
            (rope(t, f, 11) * env(t, (0, 0), (0.035, 1), (0.14, 0.8), (t, 0)) ** 1.5, -5, 0.012), (gone(rec(pick(TWANG, i), 0.75, stop=0.6), 0.4), -9, 0.02))
    return drive(close(y, t, 0.4), 5)


@sound("gadgets/tether_snap", n=4, lufs=-13.5, push=7)
def tether_snap(i):
    """The rope tears under load: a crack, and both its ends whip past."""
    t = 1.15
    y = mix((gone(dense(rec(pick(SHOT, i), 1.05), 7), 0.25, 0.01), 0), (slap(0.2, 1000, 14000, 0.06), 0), (gone(dense(rec(pick(TWANG, i), 0.62), 6), 0.9, 0.03), 0, 0.003),
            (gone(dense(rec(pick(CLANG, i), 0.8), 6), 0.4, 0.005), -5), (knock(0.5, 260, 78, 0.02, 0.2), -2),
            (rope(1.0, glide(1.0, (0, 620), (0.08, 260), (0.5, 104), (1.0, 66)), 11) * decay(1.0, 1.1, 0.002), -1),
            (whoosh(0.32, 5200, 3400, 700, 1.3, 0.2), -4, 0.03), (whoosh(0.46, 3600, 2500, 420, 1.3, 0.25), -6, 0.13),
            (gone(rec(pick(SHEET, i), 1.2), 0.25), -8, uni(0.17, 0.24)))                    # it lashes against something
    return drive(close(y, t), 6)


@sound("gadgets/tether_strain", loop=True, lufs=-22, push=3)
def tether_strain():
    """A winch hauls on a rope that would rather not: it sings, it creaks, the drum clicks round."""
    t = 4.0
    n = secs(t)
    f = restless(t, 98.0, 0.010, (1, 2, 3, 5, 7))
    sing = sum(np.sin(2 * np.pi * (np.cumsum(closed(f * k * (1 + 0.0011 * k))) / SR + 0.21 * k)) / k ** 0.6 * (0.62 + 0.38 * np.sin(2 * np.pi * ((2 + 3 * k) * np.arange(n) / n + 0.3 * k))) for k in range(1, 10))
    creak = groan(t, 13.0, struck(0.9, "string", 247, "steel", 3600, 18, 0.7), 0.42, True)
    pawl, _ = pulses(np.full(n, turns(11.0, t)), 0.002)
    pawl = np.fft.irfft(np.fft.rfft(pawl) * np.fft.rfft(np.pad(gone(rec(TIN[0], 1.5), 0.06), (0, n))[:n]), n)
    drum = around(lambda v: bp(v, 200, 5200, 1), np.tile(motor(t / 4, np.full(secs(t / 4), turns(172, t / 4)), 5.2, 0.6), 4)[:n])
    return still(mix((norm(drive(norm(sing), 8)), 0), (norm(creak), -7), (norm(drum), -11), (norm(pawl), -9)))


# ---------------------------------------------------------------- the puck

@sound("gadgets/puck_throw", n=4, lufs=-20, push=4)
def puck_throw(i):
    """Out of the hand: a catch, a disc that spins faster, and the air already bends round it."""
    t = 0.55
    spin = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(glide(t, (0, 14), (t, 46))) / SR)
    y = mix((gone(dense(rec(pick(CATCH, i), 0.9), 5), 0.09), -2), (knock(0.2, 220, 120, 0.012, 0.08), -5),
            (whoosh(0.44, 380, 1900, 520, 1.2, 0.35) * fit(0.35 + 0.65 * spin, 0.44), 0, 0.012),
            (heavy(t, 82) * spin * env(t, (0, 0), (0.06, 1), (t, 0)), -6))
    return drive(close(y, t), 4)


@sound("gadgets/puck_land", n=4, lufs=-17, push=6)
def puck_land(i):
    """It claps on, three teeth hold it, and it takes a breath."""
    t = 0.5
    y = mix((gone(dense(rec(pick(["metal_09", "door_close_03", "metal_08"], i), 0.8), 6), 0.3, 0.01), 0), (gone(rec(pick(TIN, i), 0.9), 0.2), -3), (knock(0.25, 240, 92, 0.014, 0.12), -1), (slap(0.08, 1200, 9000, 0.03), -5))
    for k in range(3):
        y = add(y, norm(gone(rec(pick(CATCH, k + i), 1.25), 0.05)), 0.055 + 0.035 * k, db(-7 - k))
    gulp = np.sin(2 * np.pi * np.cumsum(glide(0.26, (0, 640), (0.2, 190), (0.26, 170))) / SR) * env(0.26, (0, 0), (0.05, 1), (0.26, 0))
    return drive(close(add(y, drive(gulp, 6), 0.12, db(-7)), t), 5)


@sound("gadgets/puck_pull", n=3, lufs=-13, push=7)
def puck_pull(i):
    """All that is loose jumps towards it: a blast played backwards, a stop that is felt, and a hum that holds it all."""
    t = 1.9
    at = 0.27                                                   # it closes here
    inn = mix((back(gone(dense(rec(pick(["slam_02", "metal_slam_01", "bfh1_hit_07"], i), 0.55), 8), 0.42, 0.01)), 0), (back(gone(hp(rec(pick(SHOT, i), 0.7), 500), 0.3)), -3),
              (norm(white(at) * 0 + bp(white(at), 260, 4200, 1) * np.linspace(0, 1, secs(at)) ** 3), -4))
    inn = inn[-secs(at):] if len(inn) >= secs(at) else np.concatenate([np.zeros(secs(at) - len(inn)), inn])
    y = norm(inn) * 0.8 * np.linspace(0.12, 1, len(inn)) ** 1.2
    y = add(y, norm(gone(dense(rec(pick(CATCH, i), 0.7), 6), 0.1)), 0.0, db(-7))            # something at once under the thumb
    hit = mix((weight(1.0, 150, 46, 0.06, 0.55), 0), (gone(dense(rec(pick(DEEP, i), 0.46), 9), 0.5, 0.03), 0), (gone(dense(big(pick(IRON, i), ((0.4, 1), (0.7, 0))), 8), 0.35, 0.01), -4), (slap(0.15, 500, 7000, 0.05), -5))
    y = add(y, norm(hit), at, db(1))
    tail = heavy(1.5) * env(1.5, (0, 0), (0.03, 1), (0.5, 0.55), (1.5, 0))
    y = add(y, tail * (0.6 + 0.4 * sine(glide(1.5, (0, 9), (1.5, 5)))), at, db(-6))
    y = add(y, norm(rain(1.3, STONE, env(1.3, (0, 30), (0.4, 14), (1.3, 0)), (0.5, 1.4))) * env(1.3, (0, 1), (1.3, 0)), at + 0.02, db(-10))
    return drive(felt(close(y, t, 0.5), -4, -4), 5)


@sound("gadgets/puck_push", n=3, lufs=-10.5, push=8)
def puck_push(i):
    """It flips: a gasp of a twentieth of a second, then everything it held goes outwards."""
    t = 2.0
    at = 0.05
    gasp = back(gone(dense(rec(pick(SHOT, i), 0.8), 7), 0.12, 0.0))[-secs(at):]
    y = norm(gasp) * np.linspace(0.1, 1, len(gasp)) * 0.6
    hit = mix((boom(i, t, 1.6, 0.8), -6), (gone(dense(big(pick(ROCK, i), ((0.36, 1), (0.7, 0))), 10), 0.7, 0.04), 1), (gone(dense(rec(pick(BLAST, i), 0.55), 9), 0.8, 0.04), 2), (gone(dense(rec("bfh1_hit_07", 0.5), 9), 0.7, 0.03), 1),
              (gone(hp(rec(pick(SHOT, i + 1), 0.95), 700), 0.25), 0), (slap(0.3, 800, 13000, 0.08), 0), (knock(1.0, 170, 48, 0.06, 0.5), -5),
              (whoosh(0.6, 2600, 900, 200, 0.8, 0.06, 1.2), -1, 0.01),
              (norm(rain(1.6, STONE, env(1.6, (0, 0), (0.12, 50), (0.6, 18), (1.6, 0)), (0.4, 1.3))) * env(1.6, (0, 1), (1.6, 0.1)), -8, 0.06),
              (norm(rain(1.2, IRON + TIN, env(1.2, (0, 0), (0.2, 9), (1.2, 0)), (0.6, 1.2))) * env(1.2, (0, 1), (1.2, 0.1)), -12, 0.12))
    return drive(punch(felt(close(add(y, norm(hit), at), t, 0.5), -5, -4), 3, 0), 5)


@sound("gadgets/puck_end", n=3, lufs=-19, push=5)
def puck_end(i):
    """It lets go: the tone drops out of the air, and so does everything else."""
    t = 1.1
    f = glide(0.42, (0, 520), (0.30, 92), (0.42, 58))
    down = drive(np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.4 * np.sin(2 * np.pi * np.cumsum(f * 2.01) / SR), 7) * env(0.42, (0, 0), (0.02, 1), (0.42, 0)) * (0.55 + 0.45 * sine(glide(0.42, (0, 34), (0.42, 8))))
    y = mix((norm(down), 0), (gone(dense(rec(pick(CATCH, i), 0.7), 5), 0.1), -5, 0.36), (knock(0.3, 130, 58, 0.03, 0.15), -3, 0.36),
            (norm(rain(0.7, STONE + TIN, env(0.7, (0, 0), (0.08, 26), (0.7, 0)), (0.5, 1.2))) * env(0.7, (0, 1), (0.7, 0.1)), -4, 0.34))
    return drive(close(y, t), 4)


@sound("gadgets/puck_field", loop=True, lufs=-20, push=4)
def puck_field():
    """It pulls: a deep hum that throbs, the air dragged round it, and grit that goes round and round."""
    t = 4.0
    n = secs(t)
    x = np.arange(n) / n
    beat = 0.60 + 0.40 * np.sin(2 * np.pi * 22 * x + 0.8 * np.sin(2 * np.pi * 2 * x))           # five and a half a second
    round_ = 0.5 + 0.5 * np.sin(2 * np.pi * 7 * x)
    drag = around(lambda v: svf(v, np.tile(420 + 900 * round_ ** 2, 2), 1.6, "bp"), air(t)) * (0.4 + 0.6 * round_)
    grit = norm(np.tile(rain(t / 2, STONE, np.full(secs(t / 2), 26.0), (0.7, 1.6)), 3)[secs(t / 2) // 2:][:n])
    grit = around(lambda v: bp(v, 700, 9000, 1), grit) * (0.35 + 0.65 * np.roll(round_, n // 20))
    return still(mix((heavy(t) * beat, -2), (norm(drag), 0), (loop_fix(grit), -6)))


def loop_fix(x, seam=0.12):
    """Rounds off the place where a loop meets itself."""
    m = secs(seam)
    y = loop_of(np.concatenate([x, x[:m]]), seam)[: len(x)]
    return np.pad(y, (0, len(x) - len(y)))


# ---------------------------------------------------------------- the resonator

FORK = 174.0                                                    # its tone at half power; the hum's pitch follows it (p0, p1 in cues/gadgets.gd)


def fork(t, f, long=1.0, hard=1.0):
    """A tuning fork: one tone, its twin that beats with it, and far above it the clang of the prongs."""
    return norm(modes(t, [f, f * 1.0045, f * 2.0, f * 6.27, f * 6.31, f * 17.55], [long, long, long * 0.5, long * 0.30, long * 0.28, long * 0.07], [1.0, 0.75, 0.42, 0.60 * hard, 0.45 * hard, 0.20 * hard]))


@sound("gadgets/reso_stick", n=4, lufs=-18, push=6)
def reso_stick(i):
    """The fork goes into the wall and stands there trembling."""
    t = 1.0
    shiver = 1 + 0.75 * np.sin(2 * np.pi * np.cumsum(glide(t, (0, 27), (0.3, 19), (t, 8))) / SR) * env(t, (0, 1), (0.6, 0.35), (t, 0))
    y = mix((gone(dense(rec(pick(IRON, i), 1.15), 6), 0.2, 0.005), 0), (gone(rec(pick(ROCK, i), 1.05, stop=0.4), 0.25), -2), (slap(0.1, 1400, 12000, 0.035), -4), (knock(0.25, 260, 100, 0.012, 0.1), -3),
            (norm(drive(fork(t, FORK * (0.98 + 0.01 * i), 2.6, 1.2), 4)) * shiver * decay(t, 1.3), 1, 0.004), (norm(rain(0.5, STONE, env(0.5, (0, 0), (0.06, 24), (0.5, 0)), (0.8, 1.6))), -13, 0.05))
    return drive(close(y, t, 0.4), 4)


def pulse(i, f, power):
    """One beat of it: the tone swells and is gone before the next, and the wall answers, the more the harder it is shaken."""
    t = 0.44
    tone = drive(fork(t, f, 1.3, 0.7 + 0.5 * power), 3 + 5 * power) * env(t, (0, 0), (0.014, 1), (0.10, 0.62), (0.30, 0.2), (t, 0))
    y = mix((norm(tone), 0), (weight(0.3, 105 + 40 * power, 62 + 14 * power, 0.03, 0.16), -7 + 3 * power),
            (norm(gone(bp(white(t), 200, 1500 + 2500 * power, 1), 0.12)), -17 + 6 * power))
    y = add(y, norm(rain(t, STONE, env(t, (0, 60 * power), (0.12, 26 * power), (t, 0)), (0.7, 1.7))) * decay(t, 0.7), 0.012, db(-21 + 9 * power))
    if power > 0.3:
        y = add(y, norm(gone(hp(rec(pick(["bfh1_glass_falling_01", "metal_sheet_04", "bfh1_metal_falling_02"], i), 1.3, stop=0.3), 900), 0.15)), 0.008, db(-22 + 8 * power))
    if power > 0.8:
        y = add(y, norm(gone(rec(pick(ROCK, i), 1.15, stop=0.3), 0.12)), 0.004, db(-8))
    return drive(close(y, t, 0.35), 2 + 2 * power)


@sound("gadgets/reso_pulse_s", n=3, lufs=-19, push=4)
def reso_pulse_s(i):
    return pulse(i, FORK * 0.96, 0.25)


@sound("gadgets/reso_pulse_m", n=4, lufs=-16.5, push=5)
def reso_pulse_m(i):
    return pulse(i, FORK * 1.09, 0.6)


@sound("gadgets/reso_pulse_l", n=5, lufs=-14, push=6)
def reso_pulse_l(i):
    return pulse(i, FORK * 1.22, 1.0)


@sound("gadgets/reso_break", n=3, lufs=-10, push=8)
def reso_break(i):
    """The tone runs up to where nothing can follow it, and the wall is sand."""
    t = 2.6
    at = 0.075
    run = drive(np.sin(2 * np.pi * np.cumsum(glide(at + 0.05, (0, 700), (at, 3300), (at + 0.05, 3600))) / SR), 6) * env(at + 0.05, (0, 0.25), (at, 1), (at + 0.05, 0))
    hit = mix((stone(i, t, 2.4, 3, 2, 0), 3), (gone(dense(big(pick(ROCK, i + 1), ((0.42, 1), (0.8, 0))), 10), 0.7, 0.03), 2), (gone(dense(rec(pick(["bfh1_glass_breaking_01", "bfh1_glass_breaking_04", "bfh1_glass_breaking_05"], i), 0.6), 7), 0.6, 0.02), -3),
              (gone(dense(rec(pick(CLANG, i), 0.75), 6), 0.45, 0.01), -4), (slap(0.3, 900, 14000, 0.08), 1), (knock(1.0, 190, 54, 0.05, 0.45), -4), (gone(dense(rec(pick(BLAST, i), 0.6), 8), 0.6, 0.03), -1),
              (norm(bp(crackle(1.7, 2600, 1.4), 900, 9000, 1)) * env(1.7, (0, 0), (0.12, 1), (0.6, 0.5), (1.7, 0)), -12, 0.05),        # sand
              (fork(1.2, FORK * 1.9, 0.9, 1.0), -13, 0.0))
    y = add(norm(run) * 0.45, norm(hit), at)
    return drive(felt(close(y, t, 0.5), -5, -4), 5)


@sound("gadgets/reso_hum", loop=True, lufs=-22, push=3)
def reso_hum():
    """The fork at work. The game raises its pitch with its power."""
    t = 3.0
    n = secs(t)
    x = np.arange(n) / n
    line = lambda f: np.sin(2 * np.pi * np.cumsum(np.full(n, turns(f, t))) / SR)
    y = line(FORK) + 0.75 * line(FORK * 1.0077) + 0.60 * line(FORK * 2.0) + 0.35 * line(FORK * 3.01)
    shine = (line(FORK * 6.27) + 0.8 * line(FORK * 6.31)) * (0.55 + 0.45 * np.sin(2 * np.pi * 13 * x))
    teeth = np.maximum(line(FORK), 0) ** 6 * white(t)                                       # it chatters against the stone it stands in
    teeth = around(lambda v: bp(v, 1100, 6500, 1), teeth)
    return still(mix((norm(drive(norm(y), 4)), 0), (norm(shine), -6), (norm(teeth), -9)))


# ---------------------------------------------------------------- the palm

def mains(t, f=100.0, edge=0.5, loop=False):
    """What a big coil does to its own iron: a hundred beats a second, and all their overtones."""
    n = secs(t)
    line = np.full(n, turns(f, t) if loop else f) if np.ndim(f) == 0 else f
    ph = np.cumsum(line) / SR
    y = 0.8 * np.sin(2 * np.pi * ph) + 0.6 * np.sin(4 * np.pi * ph + 0.6) + 0.5 * np.sin(6 * np.pi * ph + 1.9) + 0.35 * np.sin(10 * np.pi * ph + 0.4)
    iron = np.tanh(6 * np.sin(2 * np.pi * ph + 1.4 * np.sin(4 * np.pi * ph)))
    iron = formant(iron, ((620, 4, 2), (1350, 5, 2), (2700, 6, -1))) if not loop else around(lambda v: formant(v, ((620, 4, 2), (1350, 5, 2), (2700, 6, -1))), iron)
    return norm(norm(y) + edge * norm(iron))


@sound("gadgets/magnet_on", n=3, lufs=-21, push=5)
def magnet_on(i):
    """A contactor falls in, and the coil pulls itself tight."""
    t = 0.62
    y = mix((gone(dense(rec(pick(CATCH, i), 0.62), 6), 0.12), 0), (gone(dense(rec(pick(IRON, i), 1.2), 5), 0.12), -4, 0.004), (knock(0.2, 230, 110, 0.012, 0.08), -3),
            (mains(t, 100.0, 0.9) * env(t, (0, 0), (0.05, 1), (0.16, 0.6), (t, 0)), -2, 0.006), (fm(glide(0.3, (0, 420), (0.12, 1250), (0.3, 1300)), 1.0, 0.7) * env(0.3, (0, 0), (0.08, 1), (0.3, 0)), -17))
    return drive(close(y, t, 0.4), 4)


@sound("gadgets/magnet_catch", n=5, lufs=-16, push=7)
def magnet_catch(i):
    """Steel claps into the hand and chatters on it until it lies still."""
    t = 0.72
    chatter = norm(np.maximum(np.sin(2 * np.pi * np.cumsum(glide(0.42, (0, 64), (0.42, 100))) / SR), 0) ** 5)
    chatter = norm(np.convolve(chatter * uni(0.6, 1.0, len(chatter)), gone(rec(pick(TIN, i), 1.3, stop=0.05), 0.03))[: secs(0.42)]) * decay(0.42, 0.42)
    y = mix((gone(dense(rec(pick(IRON, i), 0.82), 7), 0.4, 0.01), 0), (gone(dense(rec(pick(CLANG, i), 0.8), 7), 0.35, 0.008), -1), (knock(0.4, 230, 76, 0.016, 0.18), 0), (slap(0.1, 1300, 11000, 0.04), -4),
            (gone(rec(pick(SHEET, i + 1), 0.9), 0.3), -5, 0.03), (chatter, -5, 0.035), (mains(t, 100.0, 1.0) * env(t, (0, 0), (0.02, 1), (0.25, 0.5), (t, 0)), -6))
    return drive(close(y, t, 0.4), 5)


@sound("gadgets/magnet_hold", loop=True, lufs=-25, push=3)
def magnet_hold():
    """It holds: the hum, and what hangs in it cannot keep quite still."""
    t = 4.0
    n = secs(t)
    x = np.arange(n) / n
    y = mains(t, 100.0, 0.8, True) * (0.82 + 0.18 * np.sin(2 * np.pi * 5 * x + np.sin(2 * np.pi * 3 * x)))
    ticks = np.zeros(n)
    for _ in range(13):
        a = int(dsp.R().integers(n))
        for k in range(int(dsp.R().integers(3, 9))):                                        # a short chatter, then quiet
            ticks[(a + int(k * SR / 100)) % n] += uni(0.3, 1.0) * 0.8 ** k
    loose = np.fft.irfft(np.fft.rfft(ticks) * np.fft.rfft(np.pad(gone(rec(TIN[2], 1.2, stop=0.1), 0.05), (0, n))[:n]), n)
    return still(mix((y, 0), (norm(loose), -5)))


@sound("gadgets/magnet_throw", n=4, lufs=-13.5, push=7)
def magnet_throw(i):
    """The coil is turned round: what hung on it is thrown off it."""
    t = 0.85
    y = mix((gone(dense(rec(pick(["cannon_03", "cannon_05", "bang_01"], i), 0.72), 8), 0.4, 0.015), 0), (gone(dense(rec(pick(IRON, i), 0.72), 7), 0.35, 0.01), 0), (weight(0.6, 250, 62, 0.035, 0.28), 1),
            (slap(0.15, 900, 11000, 0.05), -2), (whoosh(0.4, 900, 2800, 380, 1.0, 0.16, 1.4), 0, 0.012), (gone(rec(pick(SHEET, i), 0.95), 0.3), -4, 0.012),
            (mains(0.35, glide(0.35, (0, 210), (0.12, 120), (0.35, 62)), 1.0) * decay(0.35, 0.3, 0.003), -3))
    return drive(felt(close(y, t), -4, -6), 5)


@sound("gadgets/magnet_drop", n=3, lufs=-21, push=5)
def magnet_drop(i):
    """The current is off: the hum sags, and it all falls out of the hand."""
    t = 0.85
    y = mix((gone(dense(rec(pick(CATCH, i + 1), 0.72), 5), 0.1), 0), (knock(0.2, 200, 95, 0.012, 0.08), -4), (mains(0.3, glide(0.3, (0, 100), (0.3, 38)), 0.9) * env(0.3, (0, 1), (0.3, 0)), -2))
    at = 0.13
    for k in range(5):
        y = add(y, norm(gone(rec(pick(TIN + JUNK, i * 3 + k), uni(0.85, 1.25), stop=0.5), 0.25)), at, db(-3 - 1.8 * k))
        at += uni(0.045, 0.11)
    return drive(close(y, t), 4)


# ---------------------------------------------------------------- what swings on the hook

@sound("gadgets/haul", loop=True, lufs=-20, push=4)
def haul():
    """Tons on a rope, going round: air that has to make way, and the rope that has to hold it."""
    t = 5.0
    n = secs(t)
    x = np.arange(n) / n
    gust = 0.55 + 0.45 * (0.5 * np.sin(2 * np.pi * 3 * x) + 0.3 * np.sin(2 * np.pi * 7 * x + 1.1) + 0.2 * np.sin(2 * np.pi * 11 * x + 2.3))
    wide_ = around(lambda v: svf(v, np.tile(170 + 520 * gust ** 2, 2), 1.1, "bp"), air(t)) * gust
    edge = around(lambda v: svf(v, np.tile(900 + 1700 * gust, 2), 1.4, "bp"), air(t, white)) * gust ** 2
    f = restless(t, 82.0, 0.03, (1, 2, 3, 5, 7))
    line = sum(np.sin(2 * np.pi * (np.cumsum(closed(f * k)) / SR + 0.21 * k)) / k ** 0.7 for k in range(1, 8)) * (0.5 + 0.5 * gust)
    creak = groan(t, 7.0, struck(1.0, "string", 196, "steel", 3000, 18, 0.9), 0.5, True)
    return still(mix((norm(wide_), 0), (norm(edge), -6), (norm(drive(norm(line), 7)), -8), (norm(creak), -12)))


@sound("gadgets/haul_throw", n=4, lufs=-15, push=6)
def haul_throw(i):
    """It is let go: the claw springs open, the rope sings out, and tons of it are on their way."""
    t = 0.95
    y = mix((gone(dense(rec(pick(IRON, i), 0.95), 7), 0.22, 0.005), -1), (gone(dense(rec(pick(CATCH, i), 0.7), 6), 0.1), -4, 0.02), (weight(0.5, 190, 58, 0.04, 0.26), -1), (slap(0.1, 900, 8000, 0.035), -6),
            (rope(0.7, glide(0.7, (0, 128), (0.06, 250), (0.7, 176)), 8) * decay(0.7, 0.8, 0.004), -9, 0.01),
            (whoosh(0.85, 240, 980, 130, 0.8, 0.16, 1.2), 2, 0.01), (whoosh(0.55, 1200, 3400, 600, 1.2, 0.18, 1.6), -7, 0.01))
    return drive(felt(close(y, t, 0.5), -4, -6), 5)


# ---------------------------------------------------------------- the belt

@sound("gadgets/switch", n=4, lufs=-24, push=4)
def switch_(i):
    """The belt goes on by one."""
    t = 0.24
    y = mix((gone(rec(pick(CATCH, i), 1.05), 0.07), 0), (norm(motor(0.09, glide(0.09, (0, 260), (0.09, 380)), 5.0) * env(0.09, (0, 0), (0.02, 1), (0.09, 0))), -10, 0.01),
            (gone(dense(rec(pick(CATCH, i + 2), 0.8), 4), 0.09), -1, 0.085), (knock(0.12, 300, 170, 0.008, 0.05), -6, 0.085))
    return close(y, t)


@sound("gadgets/empty", n=2, lufs=-23, push=4)
def empty_(i):
    """Nothing there: a dry relay, twice, and a dull no."""
    t = 0.30
    y = zeros(t)
    for at, g in ((0.0, 1.0), (0.10, 0.8)):
        y = add(y, norm(gone(rec(pick(CATCH, i + 1), 1.15), 0.05)), at, g)
        y = add(y, norm(drive(square(np.full(secs(0.06), 172.0 - 14 * i), width=0.35), 3)) * env(0.06, (0, 0), (0.004, 1), (0.05, 0.8), (0.06, 0)), at + 0.006, 0.30 * g)
    return lp(close(y, t, 0.4), 4200, 1)


@sound("gadgets/ready", n=1, lufs=-25, push=2)
def ready_(i):
    """It is back: a catch, and two small clear tones."""
    t = 0.55
    ting = lambda f: norm(modes(0.42, [f, f * 2.76, f * 5.4], [0.36, 0.14, 0.05], [1.0, 0.25, 0.10]))
    return close(mix((gone(rec("switch_02", 1.2), 0.05), -5), (ting(784.0), 0, 0.012), (ting(1174.7), -1, 0.085)), t, 0.5)
