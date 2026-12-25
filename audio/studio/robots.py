"""The robots. Each has a voice of its own, so that you know what comes before you see it:

Kites     thin wings and small motors that beat against each other
Hornet    four heavy rotors a little out of step, a turret that winds itself up
Bulwark   a diesel under armour; it blows a horn before it runs
Paver     two rollers that grind stone, tar, and a warning beeper that is nearly dead
Hive      a wide idling engine with something alive in its box; crawlers are clicks and teeth
Landlord  a house that walks: stone, pipes, loose windows, and an organ with a sore throat
Balloon   gas, rope and cloth
Magpie    relays, a magnet, and laughter
"""
import inspect
import numpy as np
from scipy import signal as sg
from dsp import *
from maker import sound
from real import rec, big, scatter, dense, felt, cutout, pick, STONE, BREAKS, POUR, GLASS, CLANG, SHEET, JUNK, WOOD, BLAST, SHOT, DEEP, IRON, RING, CREAK, TWANG
from breaking import close, gone, rain
import dsp


# ---------------------------------------------------------------- what they are made of

def n1(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def around(fn, x):
    """A filter over something that goes round: run it twice and keep the second time."""
    return fn(np.concatenate([x, x]))[-len(x):]


def closed(f):
    """Nudges a pitch line so that a whole number of turns fits into its loop."""
    total = np.sum(f) / SR
    return f * (max(1.0, round(total)) / total)


def restless(t, f, depth, rates=(1, 2, 3, 5, 8), start=None):
    """A pitch that never holds still, and still closes its loop."""
    x = np.arange(secs(t)) / secs(t)
    w = sum(np.sin(2 * np.pi * (k * x + dsp.R().random())) / (1 + 0.25 * j) for j, k in enumerate(rates))
    return closed(f * (1 + depth * w / np.sqrt(len(rates))))


def air(t, fn=pink, seam=0.5):
    """Noise that goes round."""
    seam = min(seam, t * 0.8)
    return loop_of(fn(t + seam), seam)


def ringing(train, body, loop=False):
    """A row of taps on a body that rings."""
    n = len(train)
    y = sg.fftconvolve(train, body)
    if not loop:
        return y
    out = y[:n].copy()
    rest = y[n:]
    while len(rest):
        m = min(n, len(rest))
        out[:m] += rest[:m]
        rest = rest[m:]
    return out


def slips(t, rate, jitter=0.18, rough=0.6):
    """A dry surface that sticks and lets go, `rate` times a second (a number or a line), never quite even."""
    n = secs(t)
    r = np.broadcast_to(np.asarray(rate, float), n)
    y = np.zeros(n)
    i = 0.0
    g = dsp.R()
    while i < n:
        k = int(i)
        y[k] += 1.0 - rough * g.random()
        i += SR / max(r[k], 0.4) * np.exp(g.normal(0, jitter))
    return y


def groan(t, rate, body, jitter=0.18, loop=False, bite=0.35):
    """Something heavy bending: slips that ring through a body."""
    s = slips(t, rate, jitter)
    y = ringing(s, body, loop)[: secs(t)]
    tick = bp(ringing(s, np.exp(-np.arange(secs(0.004)) / secs(0.0007)) * dsp.R().standard_normal(secs(0.004)), loop)[: secs(t)], 900, 7000, 1)
    return n1(n1(y) + bite * n1(tick))


def arc(t, buzz=118.0, dirt=1.0):
    """A spark that stands in the air: it lights again a hundred times a second, never twice the same."""
    n = secs(t)
    e = ringing(slips(t, buzz, 0.28, 0.8), np.exp(-np.arange(secs(0.012)) / secs(0.0022)))[:n]
    x = white(t) * e + crackle(t, 1500 * dirt, 1.8) * e * 1.6
    return n1(drive(n1(bp(x, 1500, 12000, 1) + 0.6 * bp(x, 350, 1500, 1)), 8, "tube"))


def engine(t, f, cyl=6, uneven=0.35, pipes=((88, 3.0, 0), (176, 2.6, -2), (390, 2.2, -7), (820, 2.0, -13)), clatter=0.22, puff=0.008, loop=False, dirt=10.0):
    """A big piston engine. f: firings a second. Each one is a puff down the pipe and a knock in the block."""
    n = secs(t)
    if np.ndim(f) == 0:
        f = np.full(n, float(f))
        if loop:
            f = f * (max(1, round(f[0] * t / cyl)) * cyl / t / f[0])
    k = np.floor(np.cumsum(f) / SR - 1e-9).astype(int)
    at = np.nonzero(np.diff(k, prepend=-1))[0]
    g = dsp.R()
    amp = 1.0 - uneven * g.random(cyl)
    train = np.zeros(n)
    train[at] = amp[np.arange(len(at)) % cyl]
    x = np.arange(secs(puff * 7)) / SR / (puff * 0.3)
    shape = x * np.exp(1 - x)
    low = ringing(train, shape, loop)[:n]
    rasp = low * (air(t) if loop else pink(t))
    src = low - np.mean(low) + 0.55 * rasp
    y = around(lambda v: formant(v, pipes), src) if loop else formant(src, pipes)
    y = n1(y)
    knock_ = np.zeros(n)
    knock_[at] = (0.5 + 0.5 * g.random(cyl))[np.arange(len(at)) % cyl]
    tick = ringing(knock_, struck(0.05, "block", 900, "iron", 5000, 10, 0.12), loop)[:n] + ringing(np.roll(knock_, secs(0.004)), slap(0.02, 1800, 7000, 0.006), loop)[:n]
    y = y + clatter * n1(tick)
    return n1(drive(n1(y), dirt, "tube"))


def rotor(t, f, chord=0.0016, hollow=0.35):
    """One rotor: every blade that comes round slaps the air. f: blades a second."""
    n = secs(t)
    f = np.full(n, turns(f, t)) if np.ndim(f) == 0 else closed(f)
    ph = np.cumsum(f) / SR + dsp.R().random()
    k = np.floor(ph).astype(int)
    at = np.nonzero(np.diff(k, prepend=k[0]))[0]
    train = np.zeros(n)
    train[at] = 1.0
    x = (np.arange(secs(chord * 12)) / SR - chord * 4) / chord
    hit = -x * np.exp(-0.5 * x * x) + hollow * np.exp(-0.5 * (x / 3.0) ** 2) * np.sin(x * 0.9)
    y = ringing(train, hit, True)
    wash = air(t) * (0.35 + 0.65 * (0.5 + 0.5 * np.cos(2 * np.pi * ph)) ** 2)
    return n1(y), wash


def throat(t, f, bands, voices=((1.0, 1.0), (1.006, 0.8), (0.503, 0.5)), growl=0.0, growl_f=31.0, dirt=10.0):
    """A horn or a voice: tones pushed through a shape that rings at `bands`."""
    y = sum(a * saw(f * r) for r, a in voices)
    if growl:
        y = y * (1 - growl + growl * (0.5 + 0.5 * np.sin(2 * np.pi * turn(np.full(len(y), growl_f) * (1 + 0.1 * wobble(t, 9))))))
    y = n1(formant(y, bands)) + 0.10 * n1(y)
    return n1(drive(n1(y), dirt, "tube"))


def down(t, f0, f1, dirt=6.0, bright=3600.0):
    """Power running out."""
    f = f1 + (f0 - f1) * np.exp(-t_axis(secs(t)) / (t * 0.33))
    y = saw(f) * 0.6 + square(f * 1.503, width=0.3) * 0.25 + fm(f * 5.1, 1.0, 1.4) * 0.25
    y = svf(y, glide(t, (0, bright), (t, 260)), 1.2, "lp") * (1 - 0.35 * (np.sin(2 * np.pi * turn(f * 0.11)) > 0.2))
    return n1(drive(n1(y), dirt)) * env(t, (0, 0), (0.02, 1), (t * 0.6, 0.55), (t, 0))


def servo_move(t, f0, f1, f2, whine=5.6, grit=0.4):
    f = glide(t, (0, f0), (t * 0.4, f1), (t, f2))
    y = saw(f) * 0.35 + square(f * 2.01, width=0.3) * 0.2 + fm(f * whine, 1.007, 1.4) * 0.2
    y = y + grit * bp(white(t), 1500, 6500) * 0.12
    return n1(bp(y, 130, 8000, 1)) * env(t, (0, 0), (0.05, 1), (t * 0.75, 0.85), (t, 0))


def windows(x, level=0.25, lo=1900, hi=6800):
    """Loose panes and frames that rattle along with whatever shakes them: x is what shakes."""
    d = n1(lp(x, 160))
    e = np.maximum(d - 0.12, 0) ** 1.5
    r = ringing(e * (0.4 + 0.6 * np.abs(dsp.R().standard_normal(len(x)))), struck(0.06, "glass", 2300, "glass", 9000, 8, 0.05))[: len(x)]
    return level * n1(bp(r + 0.4 * e * dsp.R().standard_normal(len(x)), lo, hi, 1))


def weight(t, f0, f1, drop, t60):
    """A blow that is felt: the low tone, and the two above it, which small speakers can play."""
    a = knock(t, f0, f1, drop, t60)
    b = knock(t, f0 * 2.05, f1 * 2.0, drop * 0.7, t60 * 0.7)
    c = knock(t, f0 * 3.2, f1 * 3.1, drop * 0.5, t60 * 0.35)
    return n1(drive(n1(0.75 * a + 0.9 * b + 0.35 * c), 7, "tube"))


def small(x, sub=-6.0, body=2.5, edge=3.0):
    """For a laptop: less of what it cannot play, more of what carries weight and edge."""
    return shelf(peak(shelf(x, 78, sub, False), 185, 0.8, body), 1700, edge)


def boom(t, size=1.0, bright=1.0, long=1.0):
    return n1(small(bang(t, size, bright, long), -9, 3, 4))


def even(x, window=0.06):
    """Scaled so that its loudest moment is as loud, to an ear at a laptop, as anything else that went through here."""
    y = hp(shelf(x if x.ndim == 1 else x.mean(1), 1500, 4.0), 75, 2)
    p = y ** 2
    n = min(len(p) - 1, secs(window))
    c = np.cumsum(np.concatenate([[0], p]))
    return x * (0.2 / np.sqrt(np.max(c[n:] - c[:-n]) / secs(window) + 1e-14))


def blend(*parts):
    """mix(), but 0 dB means "as loud as the others", whatever kind of sound it is.
    What comes after the first part is a little louder or softer each time, so that no two takes are the same."""
    return mix(*[(even(p[0]), p[1] + (uni(-1.4, 1.4) if k else 0.0)) + tuple(p[2:]) for k, p in enumerate(parts)])


def still(x):
    """A loop is turned until its ends lie where the least happens."""
    m = np.abs(x if x.ndim == 1 else x.mean(1))
    w = secs(0.03)
    e = around(lambda v: lp(v, 60, 2), m)
    rise = np.abs(np.roll(e, -w) - np.roll(e, w)) + 0.7 * e
    calm = around(lambda v: np.convolve(v, np.ones(2 * w) / (2 * w), "same"), rise)
    return np.roll(x, -int(np.argmin(calm)), 0)


def clang(t, f0, top=2600.0, long=1.0, count=44, spread=0.7, bend=0.015, stuff="sheet"):
    """Thick plate, hit hard. The tones that say steel lie between 500 and 4000 Hz."""
    f = tones_of("plate", f0, count, uni(1.3, 1.9))
    base, damp = STUFF[stuff]
    t60 = 0.9 * long * base * (np.maximum(f, 40) / 100.0) ** (-0.72 * damp)      # hollow steel: the middle rings on
    amp = (f / 900.0) ** 0.6 / (1 + (f / 900.0) ** 0.6) / (1 + (f / top) ** 2) * np.exp(dsp.R().normal(0, spread, len(f)))
    return n1(modes(t, f, t60, amp, bend))


def clatter(t, count, stuff="robot", sizes=(0.08, 0.6), start=(0.05, 0.5)):
    """Pieces that land and bounce, each quicker and quieter, as real ones do."""
    y = zeros(t + 1.0)
    for _ in range(count):
        size = logu(*sizes)
        p = chip(stuff, size)
        at = uni(*start)
        gap = uni(0.10, 0.28) * (0.6 + 0.7 * size)
        g = (0.1 + size) ** 0.8 * uni(0.5, 1.0)
        for _b in range(10):
            y = add(y, pitched(p, uni(0.97, 1.03)), at, g)
            at += gap
            gap *= uni(0.55, 0.72)
            g *= uni(0.5, 0.72)
            if gap < 0.012 or at > t:
                break
    return fade(n1(y[: secs(t)]), 0.0, t * 0.15)


def debris(t, stuff="concrete", much=1.0, big=0.6, first=0.0):
    """What comes down after a blow: a shower that thins out, and a few bigger pieces that bounce."""
    x = t_axis(secs(t)) - first
    fall = np.clip(np.clip(x / 0.04, 0, 1) * np.exp(-np.maximum(x, 0) / (t * 0.2)) - 0.035, 0, 1)
    y = rubble(t, stuff, 600 * much * fall, (0.02, 0.15), 1.9)[: secs(t)]
    return fade(n1(blend((y, 0), (clatter(t, max(2, int(6 * much)), stuff, (0.14, big), (first + 0.03, first + t * 0.35)), -2))), 0.0, t * 0.25)


def far_of(x, wet=2.0, cut=1300, where="far"):
    """The same thing from down the street: no edge left, and the walls talk back."""
    y = lp(x, cut, 1)
    y = in_room(y, where, wet, -6, False)
    return hp(y, 45)


def metal(name, rate, t60, push=7):
    """A recorded blow on steel, slowed until it is as big as the thing, pushed until it stands, with an end."""
    return gone(dense(rec(name, rate), push), t60, 0.012)


SHARED = "".join(inspect.getsource(f) for f in (n1, around, closed, restless, air, ringing, slips, groan, arc, engine, rotor, throat, down, servo_move, windows, weight, small, boom, even, blend, still, clang, clatter, debris, far_of, metal))


# ---------------------------------------------------------------- hits on any robot

@sound("robots/hit", n=6, lufs=-16, push=5)
def hit(i):
    """The shell takes it: thick plate gives a little, and what is loose inside answers."""
    t = 0.7
    return drive(blend(
        (metal(pick(CLANG, i), uni(0.60, 0.70), 0.62, 6), 0),
        (metal(pick(IRON, i), uni(0.74, 0.84), 0.40, 7), -1),
        (weight(t, uni(230, 270), uni(86, 100), 0.014, 0.17), -3),
        (slap(t, 900, 9000, 0.028), -5),
        (gone(hp(rec(pick(JUNK, i), uni(0.95, 1.2)), 600), 0.70, 0.05), -7, 0.035)), 5)


@sound("robots/hit_big", n=3, lufs=-15, push=5)
def hit_big(i):
    t = 1.5
    return small(drive(blend(
        (metal(pick(CLANG, i + 2), 0.36, 0.95, 8), 0),
        (metal(pick(IRON, i), 0.46, 0.70, 9), 0),
        (weight(t, 190, uni(60, 68), 0.03, 0.42), -1),
        (crunch(0.4, 2600, 300, 6000, 0.22), -7, 0.004),
        (slap(t, 700, 9000, 0.04), -4),
        (gone(rec(pick(JUNK, i + 1), 0.62), 1.1, 0.1), -9, 0.05)), 6), -3, 1, 1)


@sound("robots/weak", n=6, lufs=-14, push=6)
def weak(i):
    """The glowing spot: glass, a bright wet crack, and the current gets out."""
    t = 0.9
    f = uni(1400, 1800)
    cry = np.sin(2 * np.pi * turn(glide(t, (0, f), (0.05, f * 1.25), (0.32, f * 0.34), (t, f * 0.2))) + 2.2 * sine(uni(140, 180), t)) * decay(t, 0.42, 0.002)
    wet = svf(white(t), glide(t, (0, 6500), (0.07, 1300), (0.16, 3000), (0.3, 700), (t, 420)), 3.5, "bp") * decay(t, 0.34, 0.001)
    return punch(drive(blend(
        (slap(t, 1500, 14000, 0.035), -2),
        (gone(rec(pick(GLASS, i), uni(0.72, 0.9)), 0.55, 0.02), -2, 0.001),
        (metal(pick(CLANG, i + 1), uni(0.72, 0.85), 0.32, 6), -2),
        (wet, -6, 0.004),
        (arc(0.36, uni(95, 140)) * decay(0.36, 0.32), -4, 0.014),
        (cry, -8, 0.006),
        (weight(t, 290, uni(96, 112), 0.016, 0.22), -2)), 5), 3, 0)


@sound("robots/blocked", n=6, lufs=-18, push=4)
def blocked(i):
    """Armour. Nothing gets through: short, dull, and the blow slides off."""
    t = 0.5
    f = uni(1300, 2300)
    ping = sine(glide(t, (0, f), (0.2, f * uni(1.4, 1.8)), (t, f * 1.8))) * decay(t, uni(0.14, 0.26), 0.004)
    return drive(blend(
        (lp(metal(pick(IRON, i + 2), uni(0.86, 1.0), 0.20, 7), 2600), 0),
        (struck(t, "plate", (112, 151, 126, 168, 138, 119)[i], "robot", uni(800, 1250), 18, uni(0.34, 0.5)), -3),
        (weight(t, 215, uni(102, 122), 0.012, 0.11), -1),
        (slap(t, 350, 2600, 0.03), -5),
        (gone(hp(rec(pick(SHEET, i), 1.25), 900), 0.16), -11, 0.012),
        (ping, -18, 0.01)), 5)


@sound("robots/open", n=3, lufs=-13.5, push=6)
def opened(i):
    """Its armour springs open: two hard clacks, steam, and a whine that climbs and stays up. It says: now."""
    t = 1.2
    whine = glide(t, (0, 620), (0.05, 700), (0.34, 2300), (0.42, 2350), (t, 2350))
    sing = (sine(whine) + 0.5 * sine(whine * 1.5, start=0.3) + 0.35 * fm(whine * 2.0, 0.503, 1.1)) * (0.75 + 0.25 * sine(11, t))
    steam = bp(white(t), 2300, 9500, 1) * env(t, (0, 0), (0.07, 0), (0.09, 1), (0.30, 0.55), (0.9, 0.05), (t, 0))
    return drive(blend(
        (gone(dense(rec(pick(["key_open_02", "tools_01", "switch_02"], i), 0.55), 7), 0.14), -2),
        (metal(pick(IRON, i), 0.95, 0.12, 6), -3),
        (metal(pick(CLANG, i + 3), 0.92, 0.26, 6), 2, 0.075),
        (metal(pick(SHEET, i), 0.80, 0.30, 5), -2, 0.078),
        (weight(0.5, 260, 104, 0.014, 0.16), -2, 0.075),
        (slap(0.3, 1500, 13000, 0.03), -3, 0.075),
        (steam, -3),
        (sing * env(t, (0, 0), (0.06, 0.1), (0.34, 1), (0.6, 0.6), (t, 0)), -4),
        (arc(0.3, 130) * decay(0.3, 0.25), -8, 0.10)), 5)


@sound("robots/open_on", loop=True, lufs=-21, cut=90)
def open_on():
    """As long as it stands open: the same high tone, trembling, over crackle and steam."""
    t = 3.0
    f = np.full(secs(t), 2350.0)
    sing = (sine(f) + 0.5 * sine(f * 1.5) + 0.35 * sine(f * 2.0)) * (0.55 + 0.45 * sine(8, t))
    spit = zeros(t)
    for k in range(13):
        a = arc(uni(0.05, 0.16), uni(90, 150))
        spit = add(spit, gone(a, uni(0.06, 0.16)), (k + uni(0.1, 0.8)) / 13 * (t - 0.2), uni(0.35, 1.0))
    leak = around(lambda v: bp(v, 2600, 8800, 1), air(t, white)) * (0.7 + 0.3 * restless(t, 1.0, 0.9))
    return blend((fit(spit, t), 0), (leak, -7), (sing, -7))


@sound("robots/open_hit", n=3, lufs=-10.5, push=9)
def open_hit(i):
    """The one heavy blow into the opening: nothing hits harder but a falling house."""
    t = 3.0
    y = blend(
        (slap(0.4, 900, 14000, 0.05), -1),
        (gone(hp(rec(pick(SHOT, i), 0.8), 600), 0.22), -1),
        (metal(pick(CLANG, i), 0.34, 1.05, 9), 1),
        (metal(pick(IRON, i + 1), 0.42, 0.85, 10), 1),
        (gone(dense(rec(pick(BLAST, i), 0.46), 9), 0.95, 0.03), 0, 0.008),
        (weight(1.6, 185, 47, 0.05, 0.85), 1),
        (gone(rec(pick(SHEET, i + 1), 0.45), 0.8, 0.08), -5, 0.03),
        (arc(0.7, 88) * decay(0.7, 0.55), -7, 0.05),
        (down(1.5, 520, 40, 8, 4600), -17, 0.10),
        (lp(rain(2.6, STONE, env(2.6, (0, 0), (0.1, 26), (0.8, 10), (2.6, 0)), (0.22, 0.6)), 1800), -8, 0.12),
        (gone(rec(pick(JUNK, i), 0.55), 1.7, 0.2), -7, 0.16),
        (gone(hp(rec(pick(JUNK, i + 2), 0.95), 500), 1.2, 0.2), -12, 0.42))
    return close(drive(felt(fit(y, t), -4, -3), 6), t, 0.5)


@sound("robots/stagger", n=4, lufs=-17, push=4)
def stagger(i):
    """It loses its feet: motors fight for a moment, everything loose shakes."""
    t = 1.6
    f = uni(170, 210)
    lines = glide(t, (0, f), (0.12, f * 1.6), (0.35, f * 0.6), (0.6, f * 1.2), (0.95, f * 0.5), (t, f * 0.4))
    y = bp(saw(lines) * 0.5 + square(lines * 1.98, width=0.3) * 0.3 + fm(lines * 5.2, 1.0, 1.3) * 0.25, 150, 7000, 1) * env(t, (0, 0), (0.03, 1), (0.8, 0.6), (t, 0))
    body = struck(1.0, "plate", uni(130, 170), "robot", 1800, 22, 1.0)
    return drive(blend(
        (y * (0.65 + 0.35 * (sine(23, t) > 0)), -3),
        (metal(pick(CLANG, i + 1), 0.50, 0.60, 7), 0),
        (groan(t, glide(t, (0, 46), (0.5, 17), (t, 9)), body, 0.25) * env(t, (0, 0.3), (0.2, 1), (t, 0)), -3),
        (weight(0.5, 170, 72, 0.03, 0.26), -3, 0.02),
        (gone(rec(pick(JUNK, i), 0.8), 1.3, 0.2), -4, 0.06),
        (arc(0.25) * decay(0.25, 0.2), -9, uni(0.25, 0.5)),
        (arc(0.18) * decay(0.18, 0.15), -11, uni(0.6, 0.9))), 5)


@sound("robots/part_off", n=4, lufs=-15, push=6)
def part_off(i):
    """A piece is torn out: steel gives, cables snap, the current jumps after it."""
    t = 1.8
    body = clang(0.7, uni(190, 280), 4200, 0.6)
    tear = groan(0.5, glide(0.5, (0, 60), (0.26, 260), (0.5, 90)), body, 0.3, bite=0.8) * env(0.5, (0, 0.15), (0.24, 1), (0.5, 0))
    return drive(blend(
        (tear, -3),
        (slap(0.4, 700, 13000, 0.045), -1, 0.24),
        (metal(pick(SHEET, i), 0.62, 0.55, 7), 0, 0.225),
        (metal(pick(CLANG, i + 2), 0.55, 0.60, 7), -1, 0.24),
        (weight(0.6, 240, 80, 0.02, 0.28), -1, 0.24),
        (arc(0.45, uni(90, 130)) * decay(0.45, 0.4), -6, 0.26),
        (gone(rec(pick(JUNK, i + 1), 0.85), 1.5, 0.2), -4, 0.42)), 5)


@sound("robots/part_off_big", n=2, lufs=-14, push=6)
def part_off_big(i):
    t = 3.4
    body = clang(1.4, uni(80, 98), 2600, 1.4)
    tear = groan(0.8, glide(0.8, (0, 30), (0.5, 130), (0.8, 50)), body, 0.3, bite=0.7) * env(0.8, (0, 0.2), (0.42, 1), (0.8, 0))
    return drive(blend(
        (tear, -2), (slap(0.6, 500, 12000, 0.07), -1, 0.42), (weight(1.4, 160, 52, 0.05, 0.8), 0, 0.42), (boom(1.8, 1.2, 0.8, 0.8), -4, 0.43),
        (metal(pick(SHEET, i + 2), 0.36, 1.1, 8), 0, 0.40), (metal(pick(CLANG, i), 0.32, 1.3, 8), 0, 0.42),
        (arc(0.8, 84) * decay(0.8, 0.7), -9, 0.46),
        (gone(rec(pick(JUNK, i), 0.48), 2.4, 0.3), -3, 0.75), (gone(rec(pick(JUNK, i + 2), 0.7), 1.8, 0.2), -6, 1.25)), 5)


# ---------------------------------------------------------------- how they end

@sound("robots/die_small", n=5, lufs=-15, push=6)
def die_small(i):
    t = 1.4
    return drive(blend(
        (gone(dense(rec(pick(BLAST, i), uni(0.85, 1.0)), 8), 0.45, 0.02), 0),
        (boom(0.8, 0.28, 1.3, 0.5), -2),
        (metal(pick(SHEET, i), 0.95, 0.30, 6), -3),
        (slap(t, 1200, 14000, 0.03), -4),
        (down(0.7, uni(900, 1300), 120, 7, 5200), -11, 0.03),
        (arc(0.3, uni(110, 160)) * decay(0.3, 0.26), -6, 0.02),
        (weight(0.5, 260, 90, 0.02, 0.2), -3),
        (gone(hp(rec(pick(JUNK, i), uni(1.1, 1.3)), 300), 0.9, 0.15), -6, 0.12)), 5)


@sound("robots/die", n=4, lufs=-14, push=7)
def die(i):
    """It blows, the power runs out of it, and a ton of machine comes down."""
    t = 3.2
    fall = uni(0.75, 0.9)
    return drive(felt(blend(
        (gone(dense(rec(pick(BLAST, i), 0.50), 9), 1.1, 0.03), 1),
        (boom(2.0, 0.9, 1.1, 0.9), -1),
        (slap(0.5, 800, 13000, 0.05), -3),
        (gone(dense(rec(pick(BLAST, i + 2), 0.74), 8), 0.6, 0.02), -3, uni(0.16, 0.24)),
        (down(1.6, uni(360, 440), 46, 8, 4200), -8, 0.08),
        (arc(0.7, 105) * decay(0.7, 0.6), -10, 0.12),
        (weight(1.0, 180, 58, 0.04, 0.55), -2),
        (weight(0.8, 150, 62, 0.03, 0.4), -3, fall),
        (metal(pick(CLANG, i), 0.38, 1.0, 8), -1, fall),
        (metal(pick(IRON, i), 0.50, 0.60, 8), -1, fall),
        (gone(rec(pick(JUNK, i), 0.62), 1.8, 0.3), -3, fall + 0.02),
        (gone(hp(rec(pick(JUNK, i + 1), 1.0), 300), 1.2, 0.2), -8, 0.30)), -3, -6), 5)


@sound("robots/die_big", n=2, lufs=-13, push=7)
def die_big(i):
    """Something that weighed as much as a house stops for good."""
    y = blend(
        (gone(dense(rec(pick(BLAST, i), 0.34), 10), 2.0, 0.05), 1),
        (boom(3.0, 2.2, 1.0, 1.1), -1),
        (slap(0.8, 500, 12000, 0.08), -3),
        (gone(dense(rec(pick(BLAST, i + 1), 0.52), 9), 1.1, 0.03), -2, 0.34 + 0.05 * i),
        (gone(dense(rec(pick(BLAST, i + 3), 0.42), 9), 1.5, 0.03), 0, 0.92 + 0.06 * i),
        (down(3.0, 210, 28, 9, 3400), -7, 0.15),
        (groan(2.6, glide(2.6, (0, 40), (1.2, 16), (2.6, 7)), clang(1.6, 74, 1900, 1.6), 0.25) * env(2.6, (0, 0), (0.4, 1), (2.6, 0.2)), -4, 0.3),
        (weight(2.0, 130, 42, 0.09, 1.3), 1, 2.35),
        (metal(pick(CLANG, i), 0.26, 1.9, 9), 0, 2.35),
        (metal(pick(IRON, i), 0.34, 1.3, 9), 0, 2.35),
        (crunch(1.0, 2800, 180, 5200, 0.6), -5, 2.36),
        (gone(rec(pick(JUNK, i), 0.42), 2.6, 0.5), -2, 2.42),
        (gone(rec(pick(JUNK, i + 2), 0.75), 2.0, 0.3), -7, 1.2),
        (debris(2.6, "concrete", 1.0, 0.8), -7, 2.4))
    return drive(small(in_room(y, "street", -17), -5, 1, 1), 5)


@sound("robots/die_far", n=2, lufs=-18, push=3)
def die_far(i):
    return far_of(die(i), 1.0, 900)


@sound("robots/alert", n=3, lufs=-19, push=4)
def alert(i):
    """It has seen you: a rising bark. Bigger robots play it lower."""
    t = 0.75
    f0 = (196, 220, 174.6)[i]
    f = glide(t, (0, f0 * 0.8), (0.07, f0), (0.22, f0), (0.26, f0 * 1.5), (0.55, f0 * 1.5), (t, f0 * 1.42))
    e = env(t, (0, 0), (0.015, 1), (0.2, 0.8), (0.235, 0.15), (0.265, 1), (0.55, 0.8), (t, 0))
    y = throat(t, f, ((520, 4, 0), (1150, 5, 1), (2300, 5, -1), (3500, 5, -6)), ((1, 1), (1.01, 0.8), (2.005, 0.4)), 0.35, 38, 9) * e
    return blend((y, 0), (servo_move(0.5, 150, 330, 280), -12), (slap(0.05, 1500, 8000, 0.01), -9), (slap(0.05, 1500, 8000, 0.01), -10, 0.24))


# ---------------------------------------------------------------- how they walk

@sound("robots/step_small", n=6, lufs=-24, push=4)
def step_small(i):
    t = 0.25
    return drive(blend((struck(t, "bar", (455, 640, 520, 760, 575, 830)[i], "robot", uni(3200, 5200), 10, uni(0.28, 0.42)), 0), (weight(t, 260, uni(115, 165), 0.01, 0.08), -2), (slap(t, 900, 7000, 0.015), -4),
                       (servo_move(0.16, 240, 420, 300), -11, 0.02)), 4)


@sound("robots/step", n=6, lufs=-16, push=5)
def step(i):
    """Plates on a leg as thick as a tree: down, and the joints take it."""
    t = 0.85
    return drive(blend(
        (weight(t, uni(180, 205), uni(64, 72), 0.028, 0.34), 0),
        (clang(t, uni(108, 142), 1900, 0.65), -2),
        (slap(t, 240, 2600, 0.07), -5),
        (slap(t, 1400, 8000, 0.025), -8),
        (crunch(0.25, 2400, 500, 6000, 0.12), -11),
        (struck(0.4, "bar", uni(260, 330), "iron", 3600, 9, 0.35), -9, uni(0.07, 0.11)),
        (hiss(0.4, uni(2400, 3200), 0.7) * decay(0.4, 0.32, 0.02), -15, 0.10)), 5)


@sound("robots/servo_big", n=4, lufs=-21, push=3)
def servo_big(i):
    """The Landlord's hips start to turn: oil under pressure, a gear as tall as a door."""
    t = 1.5
    f = glide(t, (0, uni(52, 60)), (0.4, uni(84, 96)), (1.0, uni(74, 84)), (t, 50))
    y = bp(saw(f) * 0.6 + square(f * 2.0, width=0.3) * 0.35 + fm(f * 7.1, 1.0, 1.2) * 0.3, 90, 5200, 1)
    teeth = 0.55 + 0.45 * (np.sin(2 * np.pi * turn(f * 0.22)) > 0)
    e = env(t, (0, 0), (0.12, 1), (1.0, 0.8), (t, 0))
    return drive(blend(
        (y * teeth * e, 0),
        (groan(t, glide(t, (0, 14), (0.6, 34), (t, 12)), clang(0.9, uni(110, 150), 1900, 0.9), 0.3) * e, -4),
        (hiss(t, 1900, 0.6) * env(t, (0, 0), (0.2, 0.6), (1.0, 0.4), (1.08, 1), (t, 0)), -13),
        (clang(0.6, 140, 2200, 0.6), -7, 1.0)), 4)


# ---------------------------------------------------------------- shots

@sound("robots/shot", n=6, lufs=-17, push=6)
def shot(i):
    """A plain gun on a robot."""
    t = 0.5
    return punch(drive(blend((slap(t, uni(950, 1300), 13000, uni(0.025, 0.036)), 0), (boom(t, uni(0.12, 0.17), 1.3, 0.35), -2), (weight(t, 270, uni(98, 126), 0.014, 0.13), -3),
                             (struck(t, "pipe", uni(480, 700), "robot", 5200, 12, 0.35), -8), (slap(0.05, 1500, 7000, 0.01), -12, uni(0.05, 0.065))), 6), 3)


@sound("robots/bullet_hit", n=6, lufs=-23, push=6)
def bullet_hit(i):
    t = 0.38
    return blend((slap(t, 1800, 15000, 0.014), 0), (chip("concrete", 0.3), -2), (weight(t, 420, 170, 0.006, 0.05), -6),
                 (rubble(t, "concrete", env(t, (0, 700), (0.08, 260), (t, 0)), (0.02, 0.10)), -8, 0.01), (hiss(t, 2600, 0.5) * decay(t, 0.16, 0.004), -11))


@sound("robots/bullet_pass", n=6, lufs=-22, push=4)
def bullet_pass(i):
    """One that missed: it tears the air beside your head."""
    t = 0.32
    f = uni(3200, 4800)
    x = svf(white(t), glide(t, (0, f), (0.05, f * 0.7), (t, f * 0.22)), 4.0, "bp") * env(t, (0, 0), (0.03, 1), (0.08, 0.45), (t, 0), bend=0.6)
    buzz = 0.6 + 0.4 * np.sin(2 * np.pi * turn(glide(t, (0, 420), (t, 190))))
    return blend((x * buzz, 0), (slap(0.05, 2400, 14000, 0.01), -4, 0.018), (whoosh(t, 700, 2000, 420, 1.0, 0.14, 1.6), -3))


@sound("robots/rocket_fire", n=4, lufs=-16, push=5)
def rocket_fire(i):
    t = 1.3
    n = pink(t)
    burn = svf(n, glide(t, (0, 9000), (0.15, 4600), (t, 1000)), 0.7, "lp") + 1.2 * formant(n, [(170, 3, 2), (420, 3, 0), (1100, 2.5, -2)])
    burn = burn * (1 + 0.35 * sine(43, t)) * env(t, (0, 0), (0.02, 1), (0.3, 0.7), (t, 0), bend=0.4)
    return drive(blend((slap(t, 900, 12000, 0.035), -2), (weight(t, 200, 72, 0.025, 0.28), -2), (burn, 0, 0.012), (struck(t, "pipe", uni(240, 300), "robot", 3600, 14, 0.7), -9)), 5)


@sound("robots/rocket_blast", n=4, lufs=-13, push=7)
def rocket_blast(i):
    t = 2.4
    y = blend((boom(t, 1.0, 1.2, 0.9), 0), (slap(t, 700, 13000, 0.055), -2), (weight(t, 195, 56, 0.04, 0.6), -2), (crunch(0.5, 2600, 400, 7000, 0.3), -8, 0.01),
              (debris(t, "concrete", 1.1, 0.5), -9, 0.03))
    return drive(in_room(y, "street", -19), 5)


@sound("robots/blast_far", n=3, lufs=-18, push=3)
def blast_far(i):
    return far_of(rocket_blast(i), 1.0, 800)


@sound("robots/rocket_fly", loop=True, lufs=-20)
def rocket_fly():
    """A burning thing on its way: a low roar that flutters, and the air it splits."""
    t = 2.0
    n = air(t)
    y = around(lambda v: svf(v, 2400, 0.7, "lp") + formant(v, [(180, 3.5, 3), (430, 3, 2), (1250, 3, 0)]), n)
    y = n1(y) * (1 + 0.45 * sine(turns(31, t), t)) * (1 + 0.25 * sine(turns(7.5, t), t))
    w = around(lambda v: svf(v, 1900, 9.0, "bp"), air(t, white)) * (0.7 + 0.3 * sine(turns(6, t), t, 0.3))
    return n1(drive(n1(y), 5)) + 0.4 * n1(w)


@sound("robots/crash", n=4, lufs=-13, push=7)
def crash(i):
    """Tonnes of steel run into something."""
    t = 3.2
    crumple = groan(0.9, glide(0.9, (0, 260), (0.3, 120), (0.9, 24)), clang(0.5, uni(220, 290), 4600, 0.4), 0.35, bite=0.9) * env(0.9, (0, 1), (0.35, 0.7), (0.9, 0))
    y = blend((slap(0.6, 600, 12000, 0.08), -1), (weight(1.4, 185, 54, 0.045, 0.7), 0), (clang(2.2, uni(78, 104), 3600, 1.2), -1), (crumple, -2, 0.012), (crunch(0.8, 3600, 260, 7000, 0.45), -5, 0.008),
              (debris(1.8, "glass", 0.35, 0.3), -14, 0.04), (clatter(2.8, 16, "sheet", (0.08, 0.9), (0.1, 1.3)), -6), (boom(1.4, 1.0, 0.6, 0.7), -5, 0.01))
    return drive(in_room(y, "street", -20), 6)


@sound("robots/crash_far", n=2, lufs=-18, push=3)
def crash_far(i):
    return far_of(crash(i), 1.0, 1000)


@sound("robots/servo", loop=True, lufs=-24)
def servo_loop():
    """Any robot moving: gears with a little dirt in them."""
    t = 2.0
    f = restless(t, 118, 0.012)
    y = saw(f) * 0.4 + square(closed(f * 2.004), width=0.3) * 0.22 + 0.11 * np.sin(2 * np.pi * turn(restless(t, 743, 0.05, (1, 2, 3, 5, 7))) + 1.0 * np.sin(2 * np.pi * turn(closed(f * 2))))
    grit = around(lambda v: bp(v, 1500, 6000, 1), air(t, white)) * (0.5 + 0.5 * (np.sin(2 * np.pi * turn(closed(f * 0.25))) > 0))
    return around(lambda v: bp(v, 130, 6000, 1), n1(y)) + 0.10 * n1(grit)


@sound("robots/burn", loop=True, lufs=-22, cut=70)
def burn():
    """A wreck on fire, with a live cable in it."""
    t = 6.0
    n = air(t)
    line = np.interp(np.arange(secs(t)), np.linspace(0, secs(t), 49), np.append(uni(-1, 1, 48), 0))
    roar = around(lambda v: svf(v, 520, 0.7, "bp"), n) * (0.75 + 0.25 * line)
    pops = ringing(crackle(t, 34, 1.5), n1(slap(0.02, 700, 7000, 0.006) + 0.6 * struck(0.02, "block", 900, "wood", 4000, 8)), True)
    y = 0.8 * n1(roar) + 0.75 * n1(np.clip(pops, -6, 6)) + 0.25 * n1(around(lambda v: bp(v, 900, 5000, 1), air(t, white)) * (0.7 + 0.3 * line))
    for at, long in ((0.7, 0.3), (2.9, 0.16), (3.15, 0.22), (4.9, 0.12)):
        a = arc(long) * env(long, (0, 0), (0.01, 1), (long, 0))
        y[secs(at): secs(at) + len(a)] += 0.4 * a
    return still(y)


# ---------------------------------------------------------------- the Bulwark

@sound("robots/bulwark_loop", loop=True, lufs=-20, cut=40)
def bulwark_loop():
    """You can count its strokes: a slow, separate, heavy engine, and a generator on top."""
    t = 4.0
    y = engine(t, 13.5, 6, 0.5, ((104, 2.6, 0), (212, 2.4, 1), (430, 2.2, 0), (930, 2.0, -4), (1900, 2.0, -9)), 0.42, 0.009, True, 11)
    gen = np.sin(2 * np.pi * turn(restless(t, 587, 0.004)) + 0.8 * np.sin(2 * np.pi * turn(restless(t, 293.5, 0.003))))
    plates = ringing(slips(t, 13.5, 0.05, 0.9), clang(0.12, 420, 3600, 0.15), True)
    return still(n1(around(lambda v: small(v, -5, 1, 2), y)) + 0.05 * gen + 0.10 * n1(plates))


@sound("robots/bulwark_charge", n=3, lufs=-15, push=6)
def bulwark_charge(i):
    """The horn before it runs. The engine is already pulling."""
    t = 1.7
    k = (1.0, 0.97, 1.03)[i]
    f = glide(t, (0, 88 * k), (0.10, 116 * k), (0.62, 118 * k), (0.72, 156 * k), (1.35, 160 * k), (t, 140 * k))
    e = env(t, (0, 0), (0.05, 1), (0.58, 0.85), (0.66, 0.35), (0.76, 1), (1.35, 0.9), (t, 0))
    call = throat(t, f, ((430, 4, 0), (860, 5, 3), (1700, 5, 3), (2900, 6, -1)), ((1, 1), (1.008, 0.9), (1.5, 0.5), (0.5, 0.6)), 0.4, 27, 11) * e
    rev = engine(t, glide(t, (0, 16), (0.9, 40), (t, 52)), 6, 0.4, ((110, 2.6, 0), (230, 2.4, 0), (470, 2.2, -2), (980, 2, -6)), clatter=0.35) * env(t, (0, 0.4), (0.9, 1), (t, 0.3))
    return in_room(blend((call, 0), (rev, -7), (hiss(0.3, 3000, 0.6) * decay(0.3, 0.25, 0.01), -12), (clang(0.7, 125, 1900, 0.7), -7)), "street", -17)


@sound("robots/bulwark_slam", n=4, lufs=-13, push=7)
def bulwark_slam(i):
    t = 2.0
    return drive(blend((weight(t, 180, uni(52, 60), 0.05, 0.75), 0), (clang(t, uni(80, 100), 2700, 1.0), -1), (slap(t, 500, 10000, 0.07), -2),
                       (crunch(0.7, 3200, 240, 6500, 0.4), -5, 0.006), (boom(t, 0.9, 0.6, 0.7), -5),
                       (debris(t, "concrete", 1.0, 0.7), -7, 0.03), (clatter(t, 6, "robot", (0.08, 0.5), (0.1, 0.7)), -12)), 6)


@sound("robots/bulwark_trip", n=2, lufs=-14, push=6)
def bulwark_trip(i):
    """Twelve tonnes lose their footing: a scrape, a groan, and the whole front on the street."""
    fall = 0.75
    return drive(blend((scrape(0.7, env(0.7, (0, 0.2), (0.15, 1), (0.7, 0.5)), 150, "robot", 1.4), -4),
                       (groan(0.9, glide(0.9, (0, 22), (0.6, 60), (0.9, 30)), clang(1.0, 115, 2000, 1.0), 0.3) * env(0.9, (0, 0.3), (0.7, 1), (0.9, 0.4)), -3, 0.02),
                       (down(1.0, 260, 70, 8, 3200), -10, 0.05),
                       (bulwark_slam(i), 1, fall), (weight(1.0, 140, 62, 0.04, 0.5), -3, fall + 0.38), (clang(1.4, 132, 2000, 0.9), -6, fall + 0.38),
                       (clatter(2.0, 12, "robot", (0.08, 0.8), (0.05, 0.9)), -8, fall + 0.1)), 4)


@sound("robots/bulwark_shell", n=4, lufs=-14, push=7)
def bulwark_shell(i):
    """Its short gun: a deep cough out of a wide barrel, and the breech after it."""
    t = 1.3
    return drive(blend((boom(t, 0.55, 1.0, 0.5), 0), (weight(t, 185, uni(62, 70), 0.035, 0.36), -1), (slap(t, 500, 9000, 0.045), -4), (struck(t, "pipe", uni(130, 150), "iron", 3000, 18, 0.7), -5),
                       (struck(0.4, "bar", 300, "iron", 4200, 10, 0.35), -12, 0.34), (slap(0.06, 1100, 7000, 0.02), -14, 0.34), (struck(0.3, "bar", 410, "iron", 4200, 8, 0.25), -15, 0.47), (slap(0.06, 1100, 7000, 0.02), -16, 0.47),
                       (hiss(0.6, 2600, 0.6) * decay(0.6, 0.45, 0.02), -15, 0.2)), 6)


@sound("robots/bulwark_guard", n=3, lufs=-18, push=5)
def bulwark_guard(i):
    """The front plates close. No use hitting it there now."""
    t = 1.1
    y = zeros(t)
    for k, at in enumerate((0.0, 0.13, 0.30)):
        y = add(y, blend((clang(0.7, uni(140, 165) - 18 * k, 2400, 0.55), 0), (weight(0.4, 200, 86 - 6 * k, 0.018, 0.16), -2), (slap(0.1, 900, 7500, 0.02), -5)), at, (0.55, 0.72, 1.0)[k])
    return drive(blend((y, 0), (servo_move(0.42, 110, 190, 150, 6.0), -9), (hiss(0.4, 2700, 0.6) * decay(0.4, 0.3, 0.01), -14, 0.32)), 5)


# ---------------------------------------------------------------- the Paver

@sound("robots/paver_loop", loop=True, lufs=-19, cut=45)
def paver_loop():
    """Two drums on gravel, an engine that never hurries, and a beeper on its last battery."""
    t = 4.8
    mot = engine(t, 21.0, 4, 0.35, ((118, 3, 0), (240, 2.6, 0), (520, 2.2, -4), (1100, 2, -9)), 0.28, 0.007, True, 9)
    n = secs(t)
    roll = 0.55 + 0.45 * np.sin(2 * np.pi * np.arange(n) / n * 5) ** 2
    grit = rubble(t, "concrete", 240 * roll, (0.02, 0.26), 2.0, loop=True)
    gr = around(lambda v: bp(v, 260, 3600, 1), air(t)) * roll
    drum = ringing(slips(t, 9.0, 0.06, 0.5), struck(0.5, "pipe", 128, "iron", 900, 12, 0.5), True)
    y = blend((mot, -2), (grit, -2), (gr, -11), (drum, -6))[:n]
    # The beeper: it goes flat, stutters, and misses one in four.
    for k in (0, 1, 3):
        long = 0.42 if k != 3 else 0.26
        f = np.full(secs(long), 1046.0 * (0.985 if k == 1 else 1.0)) * (1 - 0.035 * (t_axis(secs(long)) / long) ** 2)
        b = square(f, width=0.5) * (0.75 + 0.25 * (sine(47 if k == 3 else 90, long) > 0)) * env(long, (0, 0), (0.004, 1), (long - 0.02, 0.8), (long, 0))
        y = add(y, even(bp(b, 700, 4200, 1)), 0.1 + k * 1.2, db(-4))[:n]
    return still(y)


@sound("robots/paver_lay", n=4, lufs=-18, push=5)
def paver_lay(i):
    """Hot stone pressed into the street."""
    t = 1.0
    return drive(blend((weight(t, 170, uni(68, 76), 0.03, 0.34), 0), (chip("concrete", 1.0), -1), (chip("stone", 0.8), -4, 0.05), (slap(t, 200, 2400, 0.09), -4),
                       (hiss(t, uni(1700, 2300), 0.5) * env(t, (0, 0), (0.06, 1), (0.4, 0.4), (t, 0)), -9, 0.04), (debris(t, "concrete", 0.5, 0.2), -11)), 5)


@sound("robots/paver_wall_up", n=3, lufs=-15, push=6)
def paver_wall_up(i):
    """A wall is pushed up out of the street: stone on stone, faster and faster, and it locks."""
    t = 2.2
    up = 1.05
    e = env(up, (0, 0.25), (0.2, 0.7), (up, 1))
    grind = groan(up, glide(up, (0, 34), (up, 120)), struck(0.3, "block", uni(165, 205), "stone", 1500, 18, 1.8), 0.3, bite=0.45) * e
    pour = rubble(up + 0.1, "concrete", env(up + 0.1, (0, 160), (up, 420), (up + 0.1, 60)), (0.02, 0.35))
    return drive(blend((shelf(grind, 2400, -4), 0), (pour, -5), (servo_move(up, 90, 160, 210, 6.4), -14), (bp(brown(up), 90, 500, 1) * e, -5),
                       (weight(1.0, 190, 62, 0.04, 0.5), 3, up), (chip("concrete", 1.0), 0, up), (slap(0.5, 400, 7000, 0.06), 0, up), (clang(0.9, 115, 2200, 0.6), -4, up), (debris(1.1, "concrete", 0.7, 0.4), -9, up)), 5)


@sound("robots/paver_jam", n=3, lufs=-16, push=5)
def paver_jam(i):
    """Something is in the rollers. The drive slips over its teeth."""
    t = 1.9
    teeth = groan(t, glide(t, (0, 24), (0.5, 9), (1.1, 13), (t, 6)), clang(0.4, uni(210, 270), 4200, 0.4), 0.12, bite=0.9)
    f = glide(t, (0, 210), (0.3, 120), (0.7, 160), (1.0, 100), (t, 70))
    y = blend((teeth * env(t, (0, 1), (1.1, 1), (t, 0)), 0), (bp(saw(f) + square(f * 1.98) * 0.5, 120, 5000, 1) * env(t, (0, 0), (0.05, 1), (1.4, 0.8), (t, 0)), -6),
              (scrape(1.4, env(1.4, (0, 1), (0.5, 0.3), (0.9, 0.8), (1.4, 0)), 170, "iron", 1.5), -7), (weight(0.6, 180, 70, 0.03, 0.26), -1))
    for k in range(3):
        f2 = np.full(secs(0.12), 1046 * (0.94 - 0.05 * k))
        y = add(y, even(bp(square(f2), 700, 4200, 1) * env(0.12, (0, 0), (0.004, 1), (0.11, 0.8), (0.12, 0))), 0.5 + 0.23 * k, db(-5))
    return drive(y, 4)


@sound("robots/paver_burst", n=2, lufs=-13, push=7)
def paver_burst(i):
    """The tar tank goes: a wet, heavy bang, then hot rain."""
    wet = svf(pink(1.4), glide(1.4, (0, 2600), (0.2, 700), (1.4, 180)), 1.6, "lp") * decay(1.4, 0.9, 0.004)
    drops = zeros(2.6)
    for _ in range(70):
        f = uni(260, 900)
        drops = add(drops, (sine(glide(0.07, (0, f), (0.07, f * uni(0.5, 0.75)))) + 0.4 * slap(0.07, 400, 3000, 0.01)) * decay(0.07, 0.06), 0.2 + uni(0, 1) ** 1.6 * 2.1, uni(0.1, 0.6))
    return drive(blend((boom(2.4, 1.3, 0.9, 0.9), 0), (weight(1.6, 180, 50, 0.05, 0.8), -1), (wet, -2, 0.01), (slap(0.6, 500, 9000, 0.07), -3), (drops, -11, 0.05),
                       (hiss(2.6, 1900, 0.5) * decay(2.6, 2.0, 0.05), -12, 0.08), (clatter(2.8, 12, "robot", (0.1, 0.9), (0.2, 1.4)), -7, 0.1)), 5)


# ---------------------------------------------------------------- the Hive Truck and what lives in it

def legs(t, per_second, f=(2300, 5200), loop=False):
    """Small hard feet, very many of them."""
    n = secs(t)
    y = np.zeros(n)
    for _ in range(4):
        fr = logu(*f)
        s = slips(t, np.asarray(per_second, float) / 4, 0.55, 0.9)
        y += ringing(s, struck(0.03, "bar", fr, "robot", 9000, 6, 0.10) + 0.5 * slap(0.03, 2500, 12000, 0.003), loop)[:n]
    return n1(y)


@sound("robots/truck_loop", loop=True, lufs=-19, cut=45)
def truck_loop():
    """A wide engine at idle; in the box behind it, hundreds of feet."""
    t = 5.0
    y = engine(t, 27.0, 8, 0.3, ((92, 2.4, -1), (186, 2.4, 0), (380, 2.2, -1), (820, 2.0, -6)), 0.18, 0.009, True, 10)
    turbo = around(lambda v: svf(v, 3100, 14, "bp"), air(t, white))
    n = secs(t)
    waves = 0.30 + 0.70 * np.maximum(np.sin(2 * np.pi * np.arange(n) / n * 2 + 0.7), 0) ** 1.5
    crawl = legs(t, 130, (1500, 3600), True) * waves
    box = around(lambda v: formant(v, [(310, 5, 0), (720, 5, 0), (1900, 4, 2)]), crawl)
    return still(blend((around(lambda v: small(v, -5, 1, 1), y), 0), (turbo, -14), (box, -3)))


@sound("robots/truck_door", n=3, lufs=-16, push=6)
def truck_door(i):
    """The shutter runs up and hits the stop."""
    t = 1.7
    run = 0.72
    slats = groan(run, glide(run, (0, 20), (0.25, 46), (run, 62)), struck(0.12, "plate", uni(520, 640), "sheet", 7000, 18, 0.3), 0.06, bite=0.9) * env(run, (0, 0.6), (run, 1))
    return drive(blend((slats, -1), (servo_move(run, 120, 210, 240), -14), (clang(1.0, uni(210, 260), 3800, 0.7), 1, run), (weight(0.6, 200, 80, 0.02, 0.24), -1, run), (slap(0.3, 900, 9000, 0.035), -3, run),
                       (legs(0.8, env(0.8, (0, 60), (0.3, 240), (0.8, 90)), (2200, 4800)) * env(0.8, (0, 0), (0.3, 1), (0.8, 0)), -9, run)), 5)


@sound("robots/truck_jam", n=3, lufs=-16, push=5)
def truck_jam(i):
    """The door cannot open. The motor pulls, the shutter bends, and they throw themselves against it."""
    t = 1.9
    f = glide(t, (0, 190), (0.25, 96), (0.6, 120), (1.2, 84), (t, 60))
    y = blend((bp(saw(f) + 0.5 * square(f * 2.02), 110, 5000, 1) * env(t, (0, 0), (0.05, 1), (1.4, 0.8), (t, 0)), -6),
              (groan(t, glide(t, (0, 30), (0.5, 12), (t, 22)), clang(0.6, uni(200, 250), 3600, 0.6), 0.3) * env(t, (0, 1), (1.4, 0.9), (t, 0)), -4), (legs(1.6, 190, (2000, 4600)) * env(1.6, (0, 1), (1.1, 1), (1.6, 0)), -10, 0.15))
    for k in range(5):
        y = add(y, blend((clang(0.5, uni(160, 225), 2800, 0.45), 0), (weight(0.3, 210, 96, 0.015, 0.13), -2), (slap(0.08, 700, 6000, 0.02), -5)), 0.25 + k * 0.29 + uni(-0.05, 0.05), uni(0.5, 1.0))
    return drive(y, 4)


@sound("robots/truck_burst", n=2, lufs=-12, push=7)
def truck_burst(i):
    """It bursts from the inside: the box swells, and everything in it cries at once."""
    swell = groan(0.55, glide(0.55, (0, 26), (0.55, 210)), clang(0.5, 180, 3600, 0.5), 0.25, bite=0.8) * env(0.55, (0, 0.1), (0.55, 1))
    cry = zeros(1.6)
    for k in range(16):
        f0 = uni(1500, 3600)
        long = uni(0.2, 0.6)
        c = np.sin(2 * np.pi * turn(glide(long, (0, f0), (long * 0.3, f0 * 1.3), (long, f0 * 0.35))) + 2.4 * sine(uni(60, 120), long)) * env(long, (0, 0), (0.02, 1), (long, 0))
        cry = add(cry, c, uni(0, 0.7), uni(0.3, 1))
    return drive(blend((swell, -4), (boom(2.6, 1.7, 1.1, 0.9), 1, 0.5), (slap(0.6, 600, 12000, 0.08), -1, 0.5), (weight(1.6, 175, 50, 0.06, 0.9), 0, 0.5),
                       (clang(2.2, 86, 3200, 1.2), -2, 0.5), (cry, -11, 0.55), (legs(1.6, env(1.6, (0, 320), (1.6, 40))) * env(1.6, (0, 1), (1.6, 0)), -14, 0.7),
                       (clatter(3.0, 20, "sheet", (0.08, 1.0), (0.15, 1.5)), -7, 0.55), (debris(2.4, "robot", 0.6, 0.5), -12, 0.55)), 5)


@sound("robots/truck_ram", n=3, lufs=-14, push=6)
def truck_ram(i):
    t = 2.0
    rev = engine(0.5, glide(0.5, (0, 34), (0.5, 72)), 8, 0.3, ((110, 2.4, 0), (230, 2.4, 0), (480, 2.2, -1), (1000, 2, -5))) * env(0.5, (0, 0.4), (0.45, 1), (0.5, 0))
    return drive(blend((rev, -5), (slap(0.5, 500, 10000, 0.065), -1, 0.42), (weight(1.2, 185, 56, 0.045, 0.6), 0, 0.42), (clang(1.4, uni(92, 112), 2900, 0.9), 0, 0.42),
                       (crunch(0.6, 3000, 260, 6000, 0.35), -5, 0.425), (clatter(1.6, 9, "sheet", (0.06, 0.6), (0.05, 0.6)), -9, 0.45)), 6)


@sound("robots/crawler_loop", loop=True, lufs=-23, cut=120)
def crawler_loop():
    """One crawler: six quick feet and a motor like a wasp in a tin."""
    t = 3.0
    n = secs(t)
    gait = 0.35 + 0.65 * (np.sin(2 * np.pi * np.arange(n) / n * 13) > -0.3)
    y = np.clip(legs(t, 58, (1700, 3400), True), -0.6, 0.6) * gait
    f = restless(t, 196, 0.07, (1, 2, 4, 7, 11))
    gate = np.clip(np.sin(2 * np.pi * np.arange(n) / n * 26) * 2 + 0.6, 0.15, 1)
    buzz = around(lambda v: bp(v, 420, 3800, 1), saw(f) * 0.5 + square(closed(f * 1.505), width=0.25) * 0.4) * gate
    return still(blend((y, 0), (buzz, -11)))


@sound("robots/crawler_bite", n=5, lufs=-18, push=5)
def crawler_bite(i):
    """Jaws: twice, quick, and they are live."""
    t = 0.42
    y = zeros(t)
    for at, g in ((0.0, 0.7), (uni(0.065, 0.085), 1.0)):
        y = add(y, blend((struck(0.2, "bar", uni(900, 1250), "iron", 9000, 9, 0.25), 0), (slap(0.06, 1700, 12000, 0.014), -1), (weight(0.15, 380, 150, 0.008, 0.06), -5)), at, g)
    return drive(blend((y, 0), (arc(0.2, 150) * decay(0.2, 0.17), -5, 0.08)), 5)


@sound("robots/crawler_die", n=5, lufs=-17, push=6)
def crawler_die(i):
    t = 0.9
    f0 = uni(2000, 2700)
    squeal = np.sin(2 * np.pi * turn(glide(0.5, (0, f0), (0.06, f0 * 1.2), (0.5, f0 * 0.22))) + 2.0 * sine(uni(70, 110), 0.5)) * decay(0.5, 0.36, 0.004)
    return drive(blend((slap(t, 1100, 13000, 0.025), 0), (boom(0.5, 0.16, 1.3, 0.35), -1), (weight(0.4, 320, 115, 0.016, 0.14), -4), (squeal, -8, 0.015), (arc(0.22, 140) * decay(0.22, 0.2), -7, 0.02),
                       (clatter(t, 6, "robot", (0.03, 0.2), (0.05, 0.35)), -9)), 5)


@sound("robots/crawler_leap", n=4, lufs=-18, push=5)
def crawler_leap(i):
    """The warning: it draws itself together, chirps, and lets go."""
    f0 = uni(1100, 1300)
    chirp = zeros(0.24)
    for k in range(4):
        c = np.sin(2 * np.pi * turn(glide(0.05, (0, f0 * (1 + 0.24 * k)), (0.05, f0 * (1.35 + 0.24 * k)))) + 1.6 * sine(210, 0.05)) * env(0.05, (0, 0), (0.006, 1), (0.05, 0))
        chirp = add(chirp, c, k * 0.055, 0.6 + 0.13 * k)
    return drive(blend((chirp, -1), (legs(0.24, 160), -10), (slap(0.2, 1200, 9000, 0.02), -4, 0.25), (struck(0.3, "string", uni(180, 230), "steel", 5000, 14, 0.3, 0.12), -4, 0.25), (weight(0.2, 300, 130, 0.012, 0.09), -6, 0.25),
                       (whoosh(0.3, 700, 3000, 900, 1.2, 0.3), -6, 0.26)), 4)


# ---------------------------------------------------------------- the Landlord

def stone(f=70.0, long=1.0):
    """What a house answers when you knock on all of it."""
    a = struck(1.6, "block", f, "stone", 900, 30, 6.0 * long)
    b = struck(1.6, "pipe", f * 1.9, "iron", 1100, 10, 0.9 * long)
    return n1(a + 0.35 * b)


def organ(t, notes, line, bright=(500, 2100), sick=0.010, breath=-13.0, late=0.05):
    """Pipes as long as a street is wide, none of them in tune, each a little late.
    notes: [(hertz, loudness), ...]; line: pitch over time, 1 = as written."""
    y = zeros(t)
    n = secs(t)
    for k, (f, a) in enumerate(notes):
        e = np.clip((t_axis(n) - late * k) / 0.09, 0, 1)
        for d in (-1.0, 0.8):
            w = line * (1 + sick * d * (0.6 + 0.4 * dsp.R().random()) + 0.003 * wobble(t, 2.5))
            y += a * e * (saw(f * w) * 0.5 + 0.28 * np.sin(2 * np.pi * turn(f * 2 * w)))
    b0, b1 = bright
    m = np.clip(np.interp(np.arange(n) / n, (0, 0.35, 0.7, 1), (0.2, 1, 0.8, 0.1)), 0, 1)
    y = svf(n1(y), b0 * (b1 / b0) ** m, 0.9, "lp")
    y = n1(n1(y) + 0.9 * n1(formant(y, [(240, 5, 0), (520, 5, 1), (1000, 5, 3), (1950, 5, 5)])))
    wind = svf(pink(t), np.clip(900 * line, 200, 4000), 2.5, "bp")
    return n1(drive(blend((y, 0), (wind, breath)), 5, "soft"))


CHORD = ((73.4, 1.0), (110.0, 0.75), (36.7, 0.6), (146.8, 0.7), (174.6, 0.30))


@sound("robots/landlord_step", n=6, lufs=-13, push=7)
def landlord_step(i):
    """A foot as big as a van. The street gives before the sound is over."""
    t = 2.2
    cracks = zeros(0.3)
    for k in range(5):
        cracks = add(cracks, slap(0.12, uni(500, 900), uni(4000, 8000), uni(0.02, 0.05)), 0.004 + uni(0, 0.11) * (k > 0), uni(0.4, 1.0))
    y = blend((weight(t, uni(160, 178), uni(52, 58), 0.05, 0.75), 1), (knock(t, 92, 38, 0.10, 1.0), -7), (slap(t, 180, 2400, 0.13), -3), (cracks, -2),
              (crunch(0.8, 3400, 180, 5600, 0.45), -5, 0.006), (clang(t, uni(70, 86), 1900, 1.1), -5), (debris(t, "concrete", 1.3, 0.7), -8, 0.03))
    y = blend((y, 0), (windows(y, 1.0), -17, 0.05))
    return drive(small(in_room(y, "street", -18), -3, 1, 1), 5)


@sound("robots/landlord_step_far", n=4, lufs=-17, push=4)
def landlord_step_far(i):
    x = blend((weight(1.6, uni(150, 165), 52, 0.06, 0.8), 0), (slap(1.6, 120, 1200, 0.16), -4), (crunch(0.6, 2000, 150, 1800, 0.4), -8))
    return far_of(x, 1.0, 700)


@sound("robots/landlord_loop", loop=True, lufs=-20, cut=45)
def landlord_loop():
    """The house on its back: pipes that hum, stone that works, panes in dry putty. Under it, a slow heart."""
    t = 7.0
    n = secs(t)
    x = np.arange(n) / n
    hum = sum(a * np.sin(2 * np.pi * (round(f * t) * x + dsp.R().random())) * (0.6 + 0.4 * np.sin(2 * np.pi * (k * x + dsp.R().random())))
              for f, a, k in ((73.4, 0.7, 3), (110.3, 1.0, 1), (146.8, 0.8, 5), (147.7, 0.5, 2), (220.5, 0.45, 4), (293.7, 0.25, 3), (440.4, 0.10, 6)))
    hum = around(lambda v: drive(n1(v), 9), hum)
    beat = zeros(t)
    for k in range(6):
        for d, g in ((0.0, 1.0), (0.26, 0.6)):
            b = weight(0.6, 170, 66, 0.03, 0.36) * g
            np.add.at(beat, (secs(k * t / 6 + d) + np.arange(len(b))) % n, b)
    work = zeros(t)
    for k in range(7):
        long = uni(0.5, 1.2)
        g = groan(long, glide(long, (0, uni(9, 16)), (long * 0.6, uni(24, 40)), (long, uni(8, 14))), stone(uni(95, 150)), 0.3)[: secs(long)] * env(long, (0, 0), (long * 0.4, 1), (long, 0))
        np.add.at(work, (int(uni(0, n)) + np.arange(len(g))) % n, even(g) * uni(0.4, 1.0))
    for k in range(3):
        long = uni(0.4, 0.8)
        g = groan(long, glide(long, (0, 20), (long * 0.5, uni(50, 80)), (long, 18)), struck(0.3, "bar", uni(260, 360), "wood", 2600, 12, 3.0), 0.25, bite=0.3) * env(long, (0, 0), (long * 0.4, 1), (long, 0))
        np.add.at(work, (int(uni(0, n)) + np.arange(len(g))) % n, even(g) * uni(0.3, 0.6))
    pane = around(lambda v: windows(v, 1.0), beat)
    return still(blend((hum, -3), (beat, -1), (work, -2), (pane, -15), (around(lambda v: bp(v, 250, 1400, 1), air(t)), -16)))


@sound("robots/landlord_call", n=3, lufs=-13, push=6)
def landlord_call(i):
    """The big one: it rears up. An organ with a sore throat, climbing until the feet come down."""
    t = 2.9
    k = (1.0, 0.944, 1.06)[i]
    line = k * glide(t, (0, 0.75), (0.16, 0.98), (0.5, 1.0), (1.25, 1.50), (1.65, 1.46), (t, 0.85))
    e = env(t, (0, 0), (0.08, 0.7), (1.2, 1), (1.65, 0.75), (t, 0), bend=0.15)
    pipes = organ(t, ((73.4, 1.0), (110.0, 0.6), (146.8, 0.5)), line, (520, 2600), 0.006, -20) * e
    brass = throat(t, 146.8 * line, ((330, 4, 0), (700, 5, 3), (1350, 5, 5), (2500, 5, 3)), ((1, 1), (1.007, 0.8), (0.5, 0.5)), 0.35, 19, 8) * e
    st = groan(2.0, glide(2.0, (0, 12), (1.0, 48), (2.0, 14)), stone(uni(80, 105)), 0.3) * env(2.0, (0, 0.2), (1.1, 1), (2.0, 0))
    y = blend((brass, 0), (pipes, -1), (st, -10), (rubble(2.0, "concrete", env(2.0, (0, 40), (1.2, 260), (2.0, 0)), (0.02, 0.25)), -17))
    return in_room(blend((y, 0), (windows(y, 1.0), -20)), "square", -15)


@sound("robots/landlord_lift", n=3, lufs=-15, push=5)
def landlord_lift(i):
    """One leg goes up, over you. Oil, a hip that complains, and the note climbs with the foot."""
    t = 1.5
    line = glide(t, (0, 0.8), (1.0, 1.5), (t, 1.45))
    e = env(t, (0, 0), (0.08, 0.7), (1.0, 1), (t, 0))
    return drive(blend((servo_move(t, 72, 140, 190, 7.0, 0.5), 0), (organ(t, ((146.8, 1), (220, 0.5)), line, (500, 2200)) * e, -4),
                       (groan(1.2, glide(1.2, (0, 16), (1.2, 70)), clang(0.8, uni(140, 170), 2600, 0.8), 0.25) * env(1.2, (0, 0.2), (1.0, 1), (1.2, 0)), -1),
                       (hiss(t, 2300, 0.6) * env(t, (0, 0), (0.1, 0.8), (1.0, 0.5), (t, 0)), -13), (debris(1.4, "concrete", 0.5, 0.3), -13)), 4)


@sound("robots/landlord_cough", n=2, lufs=-15, push=5)
def landlord_cough(i):
    """The chimneys clear themselves: three hollow knocks that climb, and a long breath in."""
    t = 1.4
    y = zeros(t)
    for k, f in enumerate((110, 139, 174.6)):
        body = struck(0.7, "pipe", f, "stone", 900, 9, 5.0) + 0.8 * sine(f, 0.7) * decay(0.7, 0.4, 0.004) + 0.4 * sine(f * 2.01, 0.7) * decay(0.7, 0.3, 0.004)
        y = add(y, blend((body, 0), (slap(0.2, 300, 3000, 0.05), -6), (weight(0.4, 200, 82, 0.02, 0.2), -4)), 0.02 + 0.24 * k, 0.65 + 0.17 * k)
    draw = svf(pink(0.62), glide(0.62, (0, 260), (0.62, 1700)), 3.5, "bp") * env(0.62, (0, 0), (0.55, 1), (0.62, 0), bend=0.8)
    return drive(blend((y, 0), (draw, -3, 0.55), (organ(1.2, ((146.8, 1), (220, 0.6)), glide(1.2, (0, 0.8), (1.0, 1.3), (1.2, 1.3)), (420, 1600)) * env(1.2, (0, 0), (0.9, 1), (1.2, 0)), -8), (debris(t, "stone", 0.4, 0.3), -12)), 4)


@sound("robots/landlord_summon", n=2, lufs=-14, push=5)
def landlord_summon(i):
    """The house bell. Its tenants come out."""
    t = 2.4
    bell = zeros(t)
    for k in range(8):
        bell = add(bell, struck(0.9, "bell", 440 * (1 + 0.014 * (k % 2)), "iron", 5200, 12, 0.8), 0.04 + 0.085 * k, 0.7 + 0.3 * (k % 2))[: secs(t)]
    line = glide(t, (0, 0.9), (0.3, 1.12), (0.9, 1.06), (t, 0.78))
    return drive(blend((bell, 0), (organ(t, CHORD[:4], line, (420, 1800)) * env(t, (0, 0), (0.1, 1), (1.1, 0.9), (t, 0)), -3),
                       (legs(1.3, env(1.3, (0, 60), (0.6, 260), (1.3, 60)), (1700, 3800)) * env(1.3, (0, 0), (0.5, 1), (1.3, 0)), -9, 0.6), (struck(1.0, "plate", 170, "wood", 1800, 16, 1.6), -3, 0.75), (weight(0.6, 180, 78, 0.02, 0.24), -3, 0.75)), 4)


@sound("robots/landlord_roar", n=2, lufs=-12, push=6)
def landlord_roar(i):
    """Somebody is on its back."""
    t = 2.7
    k = (1.0, 1.05)[i]
    x = t_axis(secs(t))
    shake = 1 + 0.06 * np.sin(2 * np.pi * 4.8 * x) * np.clip(x / 0.4, 0, 1)
    line = k * glide(t, (0, 0.95), (0.12, 1.26), (1.3, 1.50), (1.9, 1.2), (t, 0.7)) * shake
    e = env(t, (0, 0), (0.05, 1), (1.6, 0.95), (t, 0))
    y = blend((throat(t, 110.0 * line, ((340, 4, 0), (740, 4, 3), (1500, 4, 5), (2800, 5, 4)), ((1, 1), (1.012, 0.9), (0.5, 0.6)), 0.6, 23, 11) * e, 0),
              (organ(t, ((73.4, 1.0), (110.0, 0.7), (155.6, 0.5)), line, (700, 3000), 0.010, -18) * e, -3), (groan(1.8, glide(1.8, (0, 30), (0.8, 60), (1.8, 16)), stone(88), 0.35) * env(1.8, (0, 1), (1.8, 0)), -9),
              (rubble(2.2, "concrete", env(2.2, (0, 160), (1.2, 360), (2.2, 0)), (0.02, 0.35)), -13), (rubble(2.2, "glass", env(2.2, (0, 40), (0.8, 160), (2.2, 0)), (0.02, 0.2)), -18))
    return in_room(blend((y, 0), (windows(y, 1.0), -16)), "square", -13)


@sound("robots/landlord_slam", n=3, lufs=-13, push=7)
def landlord_slam(i):
    """Both front feet. After the blow the wave runs away through the street."""
    t = 4.2
    wave = bp(svf(brown(t), glide(t, (0, 900), (0.5, 520), (2.2, 200), (t, 120)), 0.9, "lp"), 55, 2000, 1) * env(t, (0, 0), (0.08, 1), (0.7, 0.8), (2.4, 0.25), (t, 0))
    y = blend((weight(2.2, 175, 50, 0.08, 1.2), 1), (knock(t, 84, 34, 0.14, 1.6), -6), (slap(0.8, 260, 9000, 0.14), -1), (boom(2.6, 2.4, 0.8, 1.0), 0), (crunch(1.4, 4200, 160, 6200, 0.8), -3, 0.008),
              (clang(2.2, 64, 2000, 1.3), -6), (wave, -4, 0.02), (debris(3.6, "concrete", 1.8, 1.0), -6, 0.03), (debris(2.6, "glass", 0.4, 0.3), -17, 0.15))
    return drive(small(in_room(y, "street", -16), -4, 1, 1), 6)


@sound("robots/landlord_slam_far", n=2, lufs=-16, push=4)
def landlord_slam_far(i):
    return far_of(landlord_slam(i)[: secs(3.0)], 1.0, 700)


@sound("robots/landlord_support", n=5, lufs=-15, push=6)
def landlord_support(i):
    """A column slides a notch out of its seat."""
    t = 1.5
    run = 0.5
    s = groan(run, glide(run, (0, 40), (0.3, 150), (run, 70)), clang(0.8, uni(170, 205), 4600, 0.8), 0.25, bite=0.7) * env(run, (0, 0.3), (0.3, 1), (run, 0.6))
    return drive(blend((s, 0), (scrape(run, env(run, (0, 0.5), (0.3, 1), (run, 0.4)), 210, "iron", 1.6), -4), (weight(0.8, 185, 66, 0.03, 0.36), 1, run - 0.04), (clang(1.0, uni(118, 140), 3600, 0.9), 0, run - 0.04),
                       (slap(0.2, 700, 9000, 0.04), -2, run - 0.04), (debris(1.0, "concrete", 0.8, 0.4), -9, run - 0.02), (arc(0.25, 95) * decay(0.25, 0.22), -10, run)), 5)


@sound("robots/landlord_support_off", n=2, lufs=-12, push=7)
def landlord_support_off(i):
    """Out. It rings, and the house comes down on what is left."""
    run = 0.42
    s = groan(run, glide(run, (0, 70), (run, 330)), clang(0.8, 180, 6000, 0.9), 0.25, bite=0.8) * env(run, (0, 0.25), (run, 1))
    y = blend((s, -3), (slap(0.6, 700, 14000, 0.07), 0, run), (struck(2.6, "bar", (146.8, 138.6)[i], "steel", 8000, 18, 0.9, 0.05), -4, run), (struck(2.6, "bell", 293.7, "iron", 5200, 12, 0.9), -8, run),
              (weight(1.6, 185, 52, 0.05, 0.9), 0, run + 0.02), (boom(2.0, 1.4, 0.9, 0.8), -2, run + 0.02), (arc(0.9, 88) * decay(0.9, 0.8), -10, run + 0.02),
              (weight(1.6, 135, 46, 0.07, 1.0), 0, run + 0.62), (groan(1.6, glide(1.6, (0, 40), (1.6, 12)), stone(90), 0.3) * env(1.6, (0, 1), (1.6, 0)), -4, run + 0.45),
              (debris(3.0, "concrete", 1.4, 0.9, 0.5), -5, run + 0.1), (debris(2.6, "glass", 0.4, 0.4, 0.5), -14, run + 0.1))
    return drive(small(in_room(y, "street", -18), -4, 1, 1), 5)


@sound("robots/landlord_stagger", n=3, lufs=-14, push=6)
def landlord_stagger(i):
    """The whole house rocks: chairs, plates and people's things go from one wall to the other."""
    y = blend((groan(2.6, glide(2.6, (0, 50), (0.7, 18), (1.5, 34), (2.6, 9)), stone(uni(78, 98)), 0.3) * env(2.6, (0, 1), (1.0, 0.8), (2.6, 0)), 0),
              (organ(2.6, CHORD[:4], glide(2.6, (0, 1.25), (0.5, 0.95), (2.6, 0.6)), (420, 1900), 0.018, late=0.0) * env(2.6, (0, 0), (0.05, 1), (1.0, 0.7), (2.6, 0)), -2),
              (weight(1.0, 170, 58, 0.04, 0.5), 1), (weight(1.0, 160, 56, 0.04, 0.5), -1, 0.85), (struck(1.6, "plate", 96, "wood", 1400, 20, 2.0), -5, 0.4), (struck(1.6, "plate", 118, "wood", 1400, 20, 2.0), -6, 1.15),
              (debris(2.8, "concrete", 0.9, 0.7), -7), (clatter(2.6, 10, "glass", (0.05, 0.4), (0.3, 1.3)), -14), (clatter(3.0, 14, "wood", (0.1, 1.0), (0.3, 1.5)), -8))
    return drive(blend((y, 0), (windows(y, 1.0), -17)), 4)


@sound("robots/landlord_tilt", n=4, lufs=-16, push=5)
def landlord_tilt(i):
    """It throws its weight to one side: timber and stone complain, everything slides."""
    t = 1.7
    e = env(t, (0, 0.15), (0.35, 1), (0.8, 0.5), (t, 0))
    return drive(blend((groan(t, glide(t, (0, 18), (0.35, 46), (0.9, 26), (t, 9)), stone(uni(92, 130)), 0.3) * e, 0),
                       (groan(t, glide(t, (0, 30), (0.3, 74), (t, 16)), struck(0.4, "bar", uni(240, 330), "wood", 2600, 12, 3.0), 0.3, bite=0.35) * e, -4),
                       (whoosh(0.9, 200, 760, 240, 0.8, 0.45), -7), (weight(0.8, 150, 60, 0.04, 0.4), -1, 0.36), (clatter(t, 8, "wood", (0.08, 0.7), (0.2, 0.8)), -9), (clatter(t, 6, "glass", (0.04, 0.25), (0.25, 0.9)), -15)), 4)


@sound("robots/landlord_mortar", n=4, lufs=-14, push=7)
def landlord_mortar(i):
    """A chimney coughs up a keg of bricks."""
    t = 2.0
    f = uni(74, 86)
    tube = sine(glide(t, (0, f * 1.9), (0.05, f * 1.15), (t, f))) * decay(t, 0.6, 0.003) + 0.6 * sine(f * 2.02, t) * decay(t, 0.4, 0.003) + 0.5 * struck(t, "pipe", f * 2.0, "stone", 1100, 9, 5.0)
    return drive(blend((tube, 0), (boom(1.2, 0.7, 0.9, 0.6), -1), (slap(0.4, 500, 8000, 0.05), -4), (weight(1.0, 200, 68, 0.03, 0.36), -2), (rubble(0.9, "brick", env(0.9, (0, 700), (0.2, 260), (0.9, 0)), (0.03, 0.5)), -8, 0.02),
                       (whoosh(1.2, 1500, 900, 380, 2.0, 0.08, 1.0), -11, 0.05)), 5)


@sound("robots/landlord_die", n=2, lufs=-12, push=7)
def landlord_die(i):
    """The columns are gone: floor falls on floor, and the pipes run out of air."""
    t = 5.0
    line = (1.0, 0.95)[i] * glide(t, (0, 1.45), (0.8, 1.15), (2.4, 0.55), (t, 0.34))
    y = zeros(t)
    for k, at in enumerate((0.0, 0.32, 0.58, 0.80)):
        y = add(y, blend((weight(1.2, 178 - 8 * k, 56 - 2 * k, 0.05, 0.6), 0), (crunch(0.6, 3600, 200, 6000, 0.35), -3), (slap(0.3, 400, 8000, 0.09), -3), (debris(1.8, "concrete", 1.2, 0.8), -7)), at, 0.62 + 0.13 * k)
    y = blend((y, 1), (organ(t, CHORD, line, (520, 2600), 0.02, -9, 0.0) * env(t, (0, 0), (0.05, 1), (1.6, 0.6), (t, 0)), 0),
              (groan(1.6, glide(1.6, (0, 90), (0.5, 40), (1.6, 14)), stone(84), 0.3) * env(1.6, (0, 1), (1.6, 0.2)), -4),
              (clatter(4.0, 18, "wood", (0.1, 1.0), (0.2, 2.4)), -10), (debris(3.0, "glass", 0.6, 0.4), -15))
    y = blend((y, 0), (windows(y, 1.0), -18))
    return drive(small(in_room(y, "square", -13), -4, 1, 1), 4)


@sound("robots/landlord_down", n=2, lufs=-13, push=7)
def landlord_down(i):
    """All of it meets the ground."""
    t = 7.0
    roll = bp(svf(brown(5.4), glide(5.4, (0, 900), (1.5, 420), (5.4, 130)), 0.9, "lp"), 55, 2000, 1) * env(5.4, (0, 0), (0.1, 1), (2.0, 0.45), (5.4, 0))
    y = blend((weight(3.0, 160, 46, 0.12, 1.9), 2), (knock(4.0, 78, 32, 0.2, 2.2), -6), (boom(3.4, 3.4, 0.8, 1.2), 1), (slap(1.0, 220, 8000, 0.2), -1), (crunch(2.4, 4600, 140, 5600, 1.4), -3, 0.01),
              (weight(2.0, 140, 48, 0.09, 1.2), 0, 0.7), (boom(2.4, 1.8, 0.8, 0.9), -3, 0.72), (crunch(1.2, 3600, 180, 5200, 0.7), -5, 0.72),
              (rubble(5.0, "concrete", env(5.0, (0, 300), (0.15, 1100), (1.4, 700), (3.2, 160), (5.0, 0)), (0.02, 0.4)), -5), (clatter(5.0, 26, "concrete", (0.3, 1.0), (0.3, 3.0)), -5), (debris(4.4, "glass", 0.9, 0.5), -15),
              (clatter(5.0, 20, "wood", (0.15, 1.0), (0.3, 3.0)), -10), (roll, -3),
              (organ(3.5, CHORD[:4], glide(3.5, (0, 0.6), (3.5, 0.3)), (300, 900), 0.03, -8, 0.0) * env(3.5, (0, 0), (0.3, 0.6), (3.5, 0)), -10, 0.4))
    return drive(small(in_room(fit(y, t), "street", -16), -4, 1, 1), 5)


# ---------------------------------------------------------------- the Kites

def thin(t, f, depth=0.02):
    """One small motor behind a tight wing."""
    a = restless(t, f, depth, (1, 2, 3, 5, 7, 11, 17))
    y = np.sin(2 * np.pi * turn(a) + 1.3 * np.sin(2 * np.pi * turn(closed(a * 2)))) + 0.4 * np.sin(2 * np.pi * turn(closed(a * 3.01))) + 0.18 * np.sin(2 * np.pi * turn(closed(a * 4.98)))
    flap = 0.55 + 0.45 * np.sin(2 * np.pi * turn(closed(np.full(secs(t), f / 21.0))))
    return y * flap


@sound("robots/kite_loop", loop=True, lufs=-25, cut=150)
def kite_loop():
    """Three that fly in one another's wind: their notes rub, and none of them can sit still."""
    t = 4.0
    y = thin(t, 587, 0.045) + 0.85 * thin(t, 606, 0.055) + 0.55 * thin(t, 880, 0.05)
    cloth = around(lambda v: bp(v, 1200, 6500, 1), air(t, white)) * (0.3 + 0.7 * np.maximum(np.sin(2 * np.pi * turn(closed(np.full(secs(t), 27.0)))), 0) ** 2)
    line = ringing(slips(t, 5.0, 0.5, 0.9), struck(0.35, "string", 1320, "steel", 9000, 8, 0.12), True)
    return still(blend((around(lambda v: drive(n1(v), 5), y), 0), (cloth, -5), (line, -12)))


@sound("robots/kite_dive", n=4, lufs=-16, push=5)
def kite_dive(i):
    """It folds its wings and comes: the note climbs until it is on you."""
    t = 1.15
    k = uni(0.94, 1.07)
    f = k * glide(t, (0, 620), (0.18, 780), (0.95, 2250), (t, 2400))
    e = env(t, (0, 0), (0.06, 0.5), (0.95, 1), (t, 0))
    trem = 0.55 + 0.45 * np.sin(2 * np.pi * turn(glide(t, (0, 24), (t, 62))))
    y = (np.sin(2 * np.pi * turn(f) + 1.6 * np.sin(2 * np.pi * turn(f * 1.5))) + 0.6 * saw(f * 1.013) + 0.5 * saw(f * 0.5)) * trem * e
    return drive(blend((bp(y, 400, 8000, 1), 0), (svf(white(t), glide(t, (0, 1200), (t, 5200)), 1.4, "bp") * e, -3), (slap(0.1, 900, 8000, 0.03), -8)), 4)


@sound("robots/kite_zap", n=5, lufs=-17, push=6)
def kite_zap(i):
    """A dry arc: it cracks, sticks for a moment and lets go."""
    t = 0.5
    long = uni(0.2, 0.3)
    return drive(blend((slap(t, 1800, 16000, 0.016), 1), (arc(long, uni(120, 170), 1.4) * env(long, (0, 1), (long * 0.7, 0.6), (long, 0)), 0, 0.004), (weight(0.3, 420, 140, 0.012, 0.10), -5),
                       (slap(0.05, 2400, 15000, 0.01), -3, long)), 5)


@sound("robots/kite_snag", n=4, lufs=-17, push=5)
def kite_snag(i):
    """Caught by the line: the wire sings, the motor stalls and screams."""
    t = 1.0
    f0 = uni(820, 980)
    f = glide(t, (0, f0), (0.08, f0 * 0.45), (0.25, f0 * 1.5), (0.4, f0 * 0.6), (0.6, f0 * 1.2), (t, f0 * 0.5))
    y = (saw(f) + 0.6 * np.sin(2 * np.pi * turn(f * 2.51) + 1.5 * sine(90, t))) * env(t, (0, 0), (0.02, 1), (0.6, 0.6), (t, 0))
    return drive(blend((struck(t, "string", uni(300, 360), "steel", 8000, 22, 0.4, 0.06), 0), (slap(t, 1300, 11000, 0.02), -2), (weight(0.3, 260, 105, 0.016, 0.13), -3), (bp(y, 400, 6000, 1), -4, 0.02),
                       (clatter(0.8, 5, "robot", (0.02, 0.15), (0.05, 0.3)), -12)), 4)


# ---------------------------------------------------------------- the Hornet

@sound("robots/hornet_loop", loop=True, lufs=-19, cut=60)
def hornet_loop():
    """Four rotors as long as a man, a little out of step. You hear it through walls."""
    t = 4.0
    slaps, wash = np.zeros(secs(t)), np.zeros(secs(t))
    for f, g in ((66.0, 1.0), (68.75, 0.9), (71.5, 0.95), (75.25, 0.8)):
        a, b = rotor(t, f, uni(0.0007, 0.0010))
        slaps += a * g
        wash += b * g
    body = around(lambda v: formant(v, [(142, 3.5, 4), (278, 3, 2), (560, 3, 1), (1180, 3, -1)]), n1(slaps))
    w = around(lambda v: bp(v, 420, 6500, 1), wash)
    esc = 0.5 * np.sin(2 * np.pi * turn(restless(t, 962, 0.012)) + 0.9 * np.sin(2 * np.pi * turn(restless(t, 481, 0.010)))) + 0.35 * np.sin(2 * np.pi * turn(restless(t, 1014, 0.014)))
    y = blend((slaps, -3), (body, 0), (w, -8), (esc, -18))
    return still(around(lambda v: drive(n1(peak(v, 150, 0.8, 3)), 5), y))


@sound("robots/hornet_spin", n=3, lufs=-17, push=5)
def hornet_spin(i):
    """The turret winds up: when the note stands still, it fires."""
    t = 1.25
    k = (1, 1.04, 0.97)[i]
    f = k * glide(t, (0, 95), (0.12, 170), (0.8, 610), (t, 640))
    e = env(t, (0, 0), (0.05, 0.6), (0.8, 1), (1.05, 0.9), (t, 0))
    y = saw(f) * 0.5 + square(f * 2.0, width=0.3) * 0.35 + fm(f * 3.0, 1.0, 1.2) * 0.5
    ratchet = ringing(np.diff(np.floor(np.cumsum(f * 0.12) / SR), prepend=0), struck(0.03, "bar", 1900, "iron", 9000, 6, 0.08))[: secs(t)]
    return drive(blend((bp(y, 300, 7500, 1) * e, 0), (ratchet * e, -5), (slap(0.1, 1100, 9000, 0.02), -4), (clang(0.5, 260, 4200, 0.4), -5), (svf(white(t), f * 5, 2.0, "bp") * e, -10)), 4)


@sound("robots/hornet_shot", n=6, lufs=-16, push=7)
def hornet_shot(i):
    """One round of a gun that is bolted on because nobody could hold it."""
    t = 0.6
    return punch(drive(blend((slap(t, 900, 13000, 0.035), 1), (boom(t, 0.26, 1.3, 0.35), 0), (weight(t, uni(225, 250), uni(80, 92), 0.022, 0.2), -1), (struck(t, "pipe", uni(280, 330), "iron", 4600, 14, 0.35), -7),
                             (struck(0.3, "bar", uni(760, 900), "iron", 8000, 8, 0.25), -11, uni(0.050, 0.060)), (slap(0.05, 1800, 9000, 0.012), -11, uni(0.050, 0.060)),
                             (svf(pink(t), glide(t, (0, 3200), (t, 350)), 0.7, "lp") * decay(t, 0.34, 0.005), -9)), 6), 4)


@sound("robots/gun_far", n=5, lufs=-20, push=4)
def gun_far(i):
    x = blend((weight(0.4, 220, 94, 0.02, 0.16), 0), (slap(0.4, 400, 3400, 0.04), -3))
    return far_of(x, 0.0, 1500, "street")


def bite(t, f, chord=0.0009, hollow=0.35):
    """Blades that change their speed: the slaps of `rotor`, once through instead of round and round."""
    ph = turn(f, dsp.R().random())
    k = np.floor(ph)
    train = np.zeros(secs(t))
    train[np.nonzero(np.diff(k, prepend=k[0]))[0]] = 1.0
    x = (np.arange(secs(chord * 12)) / SR - chord * 4) / chord
    return n1(ringing(train, -x * np.exp(-0.5 * x * x) + hollow * np.exp(-0.5 * (x / 3.0) ** 2) * np.sin(x * 0.9))[: secs(t)])


@sound("robots/hornet_dodge", n=3, lufs=-17, push=5)
def hornet_dodge(i):
    """It throws itself aside: four rotors bite at once, and a wall of air goes past you."""
    t = 1.15
    k = (1, 1.06, 0.95)[i]
    f = k * glide(t, (0, 70), (0.09, 132), (0.30, 122), (0.7, 84), (t, 72))
    e = env(t, (0, 0), (0.03, 1), (0.28, 0.85), (0.65, 0.3), (t, 0))
    s = sum(bite(t, f * r, uni(0.0007, 0.0010)) * g for r, g in ((1.0, 1.0), (1.045, 0.9), (0.96, 0.9), (1.09, 0.7)))
    body = formant(n1(s), [(150, 3, 4), (300, 3, 3), (620, 3, 2), (1250, 3, 1)])
    esc = 0.5 * np.sin(2 * np.pi * turn(f * 13.6) + 0.9 * np.sin(2 * np.pi * turn(f * 6.8)))
    return drive(blend((n1(s) * e, -3), (n1(body) * e, 0), (esc * e, -14), (whoosh(0.75, 260, 1500, 240, 0.9, 0.16, 1.4), -1), (weight(0.5, 190, 74, 0.05, 0.3), -4, 0.02), (slap(0.12, 500, 6000, 0.05), -8)), 4)


@sound("robots/hornet_jam", n=3, lufs=-15, push=7)
def hornet_jam(i):
    """A rotor meets something harder than itself: it hammers, chews, and stands still."""
    t = 1.5
    y = big(IRON[i], ((0.55, 0), (0.95, -3)))
    y = fit(y, t) * decay(t, 0.7)
    at, gap = 0.0, 0.021
    k = 0
    while at < 0.62:
        blade = rec(pick(IRON + CLANG, i * 5 + k), uni(1.1, 1.9), stop=0.12)
        y = add(y, blade * decay(len(blade) / SR, 0.08), at, uni(0.55, 0.9) * (1 - 0.5 * at / 0.62))
        at += gap
        gap *= 1.085
        k += 1
    f = glide(t, (0, 900), (0.05, 520), (0.30, 610), (0.62, 150), (t, 70))
    choke = bp(saw(f) + 0.6 * saw(f * 1.013) + fm(f * 1.5, 1, 1.4), 250, 5200, 1) * env(t, (0, 0), (0.02, 1), (0.5, 0.6), (0.95, 0))
    chew = scrape(0.7, glide(0.7, (0, 5.0), (0.7, 0.6)), 330, "iron", 1.0) * env(0.7, (0, 0), (0.03, 1), (0.7, 0))
    return drive(blend((n1(fit(y, t)), 0), (choke, -9), (chew, -7), (weight(0.5, 240, 82, 0.03, 0.26), -2), (slap(0.1, 900, 12000, 0.02), -3), (arc(0.35, 90) * decay(0.35, 0.3), -13, 0.05), (clatter(0.7, 5, "robot", (0.03, 0.2), (0.0, 0.4)), -11, 0.62)), 5)


@sound("robots/hornet_crash", n=2, lufs=-13, push=7)
def hornet_crash(i):
    """The blades eat the street, one after the other."""
    y = zeros(3.8)
    at = 0.0
    for k in range(9):
        y = add(y, blend((struck(0.4, "bar", uni(260, 520), "iron", 7000, 12, 0.35, 0.05), 0), (slap(0.12, 900, 12000, 0.025), -1), (weight(0.3, 240, 88, 0.02, 0.13), -1), (chip("concrete", 0.6), -5)), at, 1.0 - 0.06 * k)
        at += uni(0.045, 0.075) * (1 + 0.12 * k)
    f = glide(1.6, (0, 1000), (0.3, 1350), (1.6, 90))
    scream = bp(saw(f) + 0.6 * saw(f * 1.02) + fm(f * 1.5, 1, 1.4), 300, 6000, 1) * env(1.6, (0, 0), (0.05, 1), (0.8, 0.6), (1.6, 0))
    return drive(blend((y, 0), (scream, -8), (boom(2.4, 1.2, 1.1, 0.9), 1, 0.55), (weight(1.4, 185, 54, 0.05, 0.7), 0, 0.55), (clang(1.9, 94, 3200, 1.0), -2, 0.55),
                       (clatter(2.8, 16, "sheet", (0.08, 0.9), (0.1, 1.4)), -7, 0.55), (arc(0.8, 100) * decay(0.8, 0.7), -10, 0.8)), 5)


# ---------------------------------------------------------------- the Balloonist

@sound("robots/balloon_loop", loop=True, lufs=-21, cut=60)
def balloon_loop():
    """A gas bag at rest: the burner breathes, the leak never stops, ropes take the load."""
    t = 6.0
    n = secs(t)
    x = np.arange(n) / n
    breath = 0.15 + 0.85 * np.clip(np.sin(2 * np.pi * x * 2 - 0.6) * 1.6, 0, 1)
    fire = around(lambda v: svf(v, 1300, 0.8, "lp") + formant(v, [(160, 3, 3), (320, 3, 3), (700, 3, 0)]), air(t)) * breath * (1 + 0.3 * np.sin(2 * np.pi * x * round(17 * t)))
    leak = around(lambda v: svf(v, 4300, 3.0, "bp"), air(t, white)) * (0.8 + 0.2 * np.sin(2 * np.pi * x * 5))
    rope = zeros(t)
    for k in range(5):
        long = uni(0.6, 1.2)
        g = groan(long, glide(long, (0, uni(16, 26)), (long * 0.5, uni(44, 70)), (long, uni(14, 22))), struck(0.12, "bar", uni(420, 640), "wood", 3000, 8, 2.0), 0.16, bite=0.25)[: secs(long)]
        np.add.at(rope, (int((k + uni(0, 0.6)) / 5 * n) + np.arange(len(g))) % n, g * env(long, (0, 0), (long * 0.4, 1), (long, 0)) * uni(0.5, 1))
    skin = around(lambda v: bp(v, 90, 420, 1), air(t, brown)) * (0.6 + 0.4 * np.sin(2 * np.pi * x * 3 + 1))
    f = restless(t, 220, 0.012, (1, 2, 3))
    song = (np.sin(2 * np.pi * turn(f)) + 0.45 * np.sin(2 * np.pi * turn(closed(f * 2.005))) + 0.16 * np.sin(2 * np.pi * turn(closed(f * 3.01)))) * np.roll(breath, secs(0.18)) ** 2
    return still(blend((fire, 0), (song, -1), (leak, -15), (rope, -3), (skin, -10)))


@sound("robots/balloon_leak", loop=True, lufs=-20, cut=70)
def balloon_leak():
    """Gas out of a torn seam: a hard hiss, and the lips of the cloth beat in it."""
    t = 3.0
    n = secs(t)
    f = restless(t, 27.0, 0.10, (1, 2, 3, 5, 7))
    lips = np.zeros(n)
    lips[pulses(f)[1]] = 1.0
    flap = ringing(lips, slap(0.05, 160, 1500, 0.024), True)
    beat = 0.45 + 0.55 * np.maximum(np.sin(2 * np.pi * turn(f)), 0) ** 0.6
    jet = around(lambda v: svf(v, 2500, 1.3, "bp"), air(t, white)) * beat
    high = around(lambda v: bp(v, 4200, 12000, 1), air(t, white)) * (0.75 + 0.25 * beat)
    chest = around(lambda v: formant(v, [(210, 3, 3), (430, 3, 2), (860, 3, 1)]), air(t)) * beat
    return still(blend((jet, 0), (n1(flap), -4), (chest, -4), (high, -13)))


@sound("robots/balloon_drop", n=4, lufs=-17, push=5)
def balloon_drop(i):
    """A clamp opens and something round and heavy starts to fall."""
    t = 1.5
    f = glide(t, (0, uni(1500, 1700)), (t, uni(640, 760)))
    fall = (sine(f) + 0.35 * sine(f * 2.01) + 0.7 * n1(svf(white(t), f, 9, "bp"))) * env(t, (0, 0), (0.15, 0.6), (0.9, 1), (t, 0)) * (1 + 0.12 * sine(9, t))
    return drive(blend((struck(0.4, "bar", uni(340, 420), "iron", 5200, 10, 0.35), 0), (slap(0.1, 1100, 9000, 0.02), -2), (weight(0.4, 220, 98, 0.016, 0.15), -1), (fall, -7, 0.08), (hiss(0.4, 3000, 0.7) * decay(0.4, 0.3, 0.01), -11, 0.02)), 4)


@sound("robots/balloon_cut", n=3, lufs=-17, push=6)
def balloon_cut(i):
    """A rope parts: it cracks like a whip and runs out through its rings."""
    rings = zeros(0.6)
    for k in range(6):
        rings = add(rings, struck(0.15, "bar", uni(1300, 2100), "steel", 9000, 5, 0.12), 0.06 + 0.055 * k * (1 + 0.1 * k), 0.8 - 0.08 * k)
    return drive(blend((slap(0.4, 700, 14000, 0.035), 1), (weight(0.4, 300, 104, 0.02, 0.18), -2), (whoosh(0.4, 4200, 2000, 420, 1.3, 0.08, 1.0), -4, 0.01), (rings, -11), (hiss(1.0, 2400, 0.7) * decay(1.0, 0.8, 0.03), -11, 0.1),
                       (groan(0.4, glide(0.4, (0, 130), (0.4, 40)), struck(0.12, "bar", 520, "wood", 3000, 8, 2.0), 0.2) * env(0.4, (0, 1), (0.4, 0)), -8, 0.02)), 5)


@sound("robots/balloon_pop", n=3, lufs=-14, push=7)
def balloon_pop(i):
    """A soft, enormous clap, cloth tearing, and then the basket falls."""
    clap = bp(svf(pink(1.4), glide(1.4, (0, 5200), (0.05, 1700), (0.5, 420), (1.4, 160)), 0.8, "lp"), 60, 9000, 1) * decay(1.4, 0.8, 0.006)
    flaps = pulses(glide(1.5, (0, 27), (1.5, 10)), 0.024)[0] * bp(white(1.5), 260, 3200, 1) * env(1.5, (0, 1), (0.6, 0.45), (1.5, 0))
    tear = bp(crackle(0.5, 5200, 2.0), 900, 8000, 1) * env(0.5, (0, 1), (0.5, 0))
    fall = 1.5
    return drive(blend((clap, 0), (weight(1.6, 165, 50, 0.07, 0.9), 1), (slap(0.3, 500, 7000, 0.06), -5), (tear, -7, 0.01), (flaps, -8, 0.10), (hiss(1.6, 1700, 0.6) * decay(1.6, 1.2, 0.02), -12, 0.05),
                       (weight(0.8, 180, 68, 0.03, 0.34), -2, fall), (clang(1.3, 145, 2600, 0.7), -4, fall), (clatter(1.8, 9, "robot", (0.06, 0.6), (0.03, 0.6)), -9, fall)), 4)


# ---------------------------------------------------------------- the Magpie

def laugh(count, f0, rate=11.5, fall=0.96, dirt=8.0):
    """Chack-chack-chack, as a magpie does it, out of a speaker that belongs to somebody else."""
    t = count / rate + 0.12
    y = zeros(t)
    for k in range(count):
        long = 0.062
        f = f0 * fall ** k * uni(0.97, 1.03)
        s = (saw(glide(long, (0, f * 1.25), (0.012, f), (long, f * 0.8))) + 0.7 * white(long)) * env(long, (0, 0), (0.004, 1), (0.03, 0.7), (long, 0))
        y = add(y, s, k / rate * (1 + uni(-0.03, 0.03)), 0.75 + 0.25 * (k % 2))
    y = formant(y, [(1150, 5, 1), (2350, 5, 3), (3600, 6, -2)])
    return n1(drive(n1(y), dirt))


@sound("robots/magpie_loop", loop=True, lufs=-22, cut=90)
def magpie_loop():
    """Two small ducted fans, a magnet that hums, and relays that cannot keep quiet."""
    t = 4.0
    n = secs(t)
    fan = around(lambda v: svf(v, 1700, 1.8, "bp") + 0.5 * svf(v, 520, 2.0, "bp"), air(t))
    f = restless(t, 233, 0.03)
    blades = around(lambda v: bp(v, 260, 3600, 1), saw(f) * 0.5 + saw(closed(f * 1.027)) * 0.5)
    hum = np.sin(2 * np.pi * turn(np.full(n, turns(120, t)))) + 0.6 * np.sin(2 * np.pi * turn(np.full(n, turns(240, t)))) + 0.5 * np.sin(2 * np.pi * turn(np.full(n, turns(360, t))))
    relay = zeros(t)
    tick = n1(slap(0.02, 1800, 9000, 0.005) + 0.7 * struck(0.02, "bar", 2400, "iron", 9000, 5, 0.06))
    for start, count in ((0.35, 5), (1.2, 2), (1.6, 3), (2.3, 7), (3.45, 4)):
        for k in range(count):
            i = secs(start + 0.052 * k)
            relay[i:i + len(tick)] += tick * uni(0.4, 1)
    return still(blend((fan, -4), (blades, -3), (hum, -11), (relay, 0)))


@sound("robots/magpie_grab", n=4, lufs=-17, push=5)
def magpie_grab(i):
    """The magnet comes on and whatever it was belongs to the bird now."""
    t = 0.9
    hum = (240, 226, 254, 214)[i]
    up = glide(t, (0, 90), (0.16, hum), (t, hum))
    pull = bp(sine(up) + 0.6 * saw(up), 90, 2600, 1) * env(t, (0, 0), (0.14, 1), (0.3, 0.4), (t, 0))
    return drive(blend((slap(0.05, 1800, 10000, 0.01), -5), (pull, -4), (clang(0.7, uni(210, 280), 5200, 0.5), 0, 0.17), (slap(0.2, 1200, 11000, 0.025), -3, 0.17),
                       (weight(0.4, 240, 96, 0.016, 0.17), -2, 0.17), (laugh(2, 700, 12), -7, 0.34)), 4)


@sound("robots/magpie_drop", n=4, lufs=-18, push=5)
def magpie_drop(i):
    """Click. Not mine any more."""
    t = 0.8
    f = glide(t, (0, 240), (0.25, 70), (t, 60))
    return drive(blend((slap(0.06, 1500, 11000, 0.012), 0), (struck(0.2, "bar", uni(1500, 1900), "iron", 9000, 6, 0.12), -5), (slap(0.06, 1700, 9000, 0.010), -2, 0.05), (bp(saw(f), 80, 2200, 1) * decay(t, 0.4, 0.004), -4, 0.05),
                       (whoosh(0.6, 500, 1500, 340, 1.4, 0.3), -6, 0.08), (weight(0.3, 210, 96, 0.02, 0.13), -4, 0.05)), 4)


@sound("robots/magpie_call", n=4, lufs=-17, push=5)
def magpie_call(i):
    """It has picked you: it laughs, and then says your two notes."""
    a = laugh((6, 5, 7, 6)[i], (760, 800, 730, 780)[i], (12.5, 11.5, 13.5, 12)[i])
    lo, hi = ((880, 1174.7), (932, 1245), (880, 1318.5), (831, 1108.7))[i]
    two = zeros(0.42)
    for k, f in enumerate((hi, lo)):
        n = np.full(secs(0.18), f) * (1 + 0.02 * sine(31, 0.18))
        two = add(two, (square(n, width=0.35) + 0.5 * saw(n * 1.01)) * env(0.18, (0, 0), (0.006, 1), (0.14, 0.75), (0.18, 0)), k * 0.2)
    return blend((a, 0), (formant(two, [(1300, 4, 0), (2600, 4, 1), (4200, 5, -4)]), -2, len(a) / SR - 0.02))


# Recipes and tools that other recipes lean on: a change in them is a change in those.
SHARED += "".join(inspect.getsource(f) for f in (legs, stone, organ, thin, laugh, die, rocket_blast, crash, bulwark_slam, landlord_slam)) + repr(CHORD)
