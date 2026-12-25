"""The block itself: the air at the end of a warm day, wires, the field round it all, and the goods train.

Tones of the field, the horn and the wires sit on D and A, where the music is too.
"""
import inspect
import numpy as np
from dsp import *
from maker import sound
import dsp
from robots import n1, around, closed, restless, air, ringing, slips, groan, engine, weight, arc, far_of, small, blend, clang, still
import robots
from real import rec, big, scatter, dense, felt, pick, WOOD, SHEET, JUNK, IRON, RING, TWANG, CREAK


def lay(y, x, at, gain=1.0):
    """Puts x into the loop y; what runs over the end goes on at the start."""
    n = len(y)
    idx = (int(at * SR) + np.arange(len(x))) % n
    np.add.at(y, idx, x * gain if x.ndim == y.ndim else (x[:, None] if y.ndim == 2 else x.mean(1)) * gain)
    return y


def steady(x):
    """Scaled so that, taken as a whole, it is as loud to an ear at a laptop as anything else that went through here."""
    m = x if x.ndim == 1 else x.mean(1)
    y = around(lambda v: hp(shelf(v, 1500, 4.0), 75, 2), m)
    return x * (0.1 / np.sqrt(np.mean(y ** 2) + 1e-14))


def bed(*parts):
    """Layers that go on and on. 0 dB: as loud as the others."""
    return sum(steady(x) * db(g) for x, g in parts)


def tide(t, turns_, low=0.3, start=0.0):
    """A slow swell that closes its loop."""
    x = np.arange(secs(t)) / secs(t)
    return low + (1 - low) * (0.5 - 0.5 * np.cos(2 * np.pi * (turns_ * x + start)))


def chirp(notes):
    """A bird: [(seconds, from Hz, to Hz, loudness), ...], a gap is loudness 0."""
    out = []
    for long, a, b, g in notes:
        f = glide(long, (0, a), (long, b))
        out.append((np.sin(2 * np.pi * turn(f)) + 0.18 * np.sin(2 * np.pi * turn(f * 2))) * env(long, (0, 0), (min(0.012, long / 3), 1), (long * 0.6, 0.8), (long, 0)) * g)
    return np.concatenate(out)


def sparrow():
    out = []
    for _ in range(dsp.R().integers(2, 5)):
        f = uni(3300, 4300)
        out += [(0.035, f * 0.85, f * 1.18, 1), (0.05, f * 1.15, f * 0.88, 0.8), (uni(0.09, 0.22), 1000, 1000, 0)]
    return chirp(out)


def swift():
    long = uni(0.35, 0.6)
    f = glide(long, (0, uni(5200, 5800)), (long, uni(4200, 4700))) * (1 + 0.03 * sine(uni(45, 60), long))
    return sine(f) * env(long, (0, 0), (0.05, 1), (long * 0.7, 0.8), (long, 0)) * (0.6 + 0.4 * sine(uni(45, 60), long))


def thrush():
    out = []
    f = uni(1900, 2500)
    for k in range(dsp.R().integers(3, 6)):
        g = f * (1, 1.19, 0.94, 1.33, 1.06)[k % 5]
        out += [(uni(0.08, 0.2), g, g * uni(0.9, 1.12), 1), (uni(0.02, 0.07), 1000, 1000, 0)]
    return chirp(out)


SHARED = robots.SHARED + "".join(inspect.getsource(f) for f in (lay, steady, bed, tide, chirp, sparrow, swift, thrush))


@sound("city/air", loop=True, lufs=-26)
def city_air():
    """Nobody here: a far road, a warm wind between the houses, a flag line, a loose sheet on a roof."""
    t = 22.0
    n = secs(t)
    out = np.zeros((n, 2))
    for c in range(2):
        road = around(lambda v: hp(svf(v, 380, 0.6, "lp"), 110, 2), air(t, brown, 1.5)) * tide(t, 2, 0.65, 0.2 * c)
        warm = around(lambda v: svf(v, 560, 0.6, "bp"), air(t, pink, 1.5)) * tide(t, 3, 0.35, 0.3 + 0.12 * c)
        walls = around(lambda v: formant(v, [(262, 7, 0), (394, 8, -2), (590, 8, -5), (1180, 6, -9)]), air(t, pink, 1.5)) * tide(t, 4, 0.2, 0.6 + 0.2 * c)
        leaves = around(lambda v: bp(v, 2200, 6500, 1), air(t, white, 1.5)) * tide(t, 5, 0.15, 0.1 + 0.1 * c) * tide(t, 3, 0.3, 0.3)
        out[:, c] = bed((road, -5), (warm, 0), (walls, -4), (leaves, -13))
    out *= 0.5 / np.max(np.abs(out))
    ev = np.zeros((n, 2))
    wind = tide(t, 3, 0.0, 0.3)
    at = 0.4
    while at < t:                                    # the flag line taps its mast when the wind is up
        g = wind[int(at * SR) % n]
        if g > 0.35:
            lay(ev, pan(struck(0.7, "bar", 1870 * uni(0.995, 1.005), "steel", 7000, 4, 0.35), -0.55), at, 0.16 * g * uni(0.3, 1))
        at += uni(0.28, 1.1)
    for at in (5.2, 13.9, 14.35):                    # a sheet on a roof lifts and lies down again
        lay(ev, pan(lp(struck(1.6, "plate", uni(58, 70), "sheet", 700, 26, 0.9) * env(1.6, (0, 0), (0.03, 1), (1.6, 0)), 1500), 0.5), at, uni(0.3, 0.5))
    for at, bird, p in ((2.1, sparrow, 0.7), (3.4, sparrow, 0.6), (8.8, thrush, -0.8), (11.3, thrush, -0.75), (16.2, swift, 0.2), (17.0, swift, 0.45), (19.4, sparrow, 0.65)):
        lay(ev, pan(lp(bird(), 5200, 1), p), at, 0.085)
    h = room("square")
    m = len(ev)
    wet = np.stack([np.fft.irfft(np.fft.rfft(ev[:, c]) * np.fft.rfft(np.pad(h[:, c], (0, max(0, m - len(h))))[:m]), m) for c in range(2)], 1)
    return still(out + ev * 0.6 + wet * 0.55)


@sound("city/wires", loop=True, lufs=-26)
def wires():
    """Wind on long wires: a few notes that swell one after the other."""
    t = 9.0
    y = zeros(t)
    for k, f in enumerate((146.8, 220.2, 293.7, 440.5, 554.4, 587.3)):
        w = around(lambda v: svf(v, f, 60, "bp"), air(t, white))
        y += n1(w) * tide(t, 1 + k % 3, 0.05, k * 0.27) * (1, 0.9, 0.8, 0.5, 0.16, 0.35)[k]
    buzz = ringing(slips(t, 60, 0.03, 0.3), n1(slap(0.01, 1500, 6000, 0.002)), True) * tide(t, 2, 0.1, 0.4)
    return still(n1(y) + 0.05 * n1(buzz) + 0.10 * n1(around(lambda v: bp(v, 300, 1600, 1), air(t))) * tide(t, 2, 0.3, 0.1))


@sound("city/birds", loop=True, lufs=-24)
def birds():
    t = 19.0
    y = zeros(t)
    for at, bird, g in ((0.6, sparrow, 1), (1.9, sparrow, 0.7), (4.3, thrush, 0.8), (6.0, sparrow, 0.5), (7.4, thrush, 0.6), (10.2, sparrow, 0.9), (11.0, sparrow, 0.6), (13.6, swift, 0.4), (14.5, swift, 0.5), (16.8, thrush, 0.7)):
        lay(y, bird(), at + uni(-0.3, 0.3), g)
    h = room("square").mean(1)
    wet = np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(np.pad(h, (0, max(0, len(y) - len(h))))[:len(y)]), len(y))
    return still(y + 0.35 * wet)


@sound("city/field_hum", loop=True, lufs=-24)
def field_hum():
    """The wall round the block: a fifth that never quite agrees with itself."""
    t = 8.0
    n = secs(t)
    x = np.arange(n) / n
    y = np.zeros(n)
    for f, a, beat in ((73.4, 0.35, 1), (110.1, 0.45, 2), (146.8, 1.0, 3), (220.2, 0.85, 2), (293.7, 0.6, 5), (440.5, 0.42, 3), (587.3, 0.2, 4), (881.0, 0.11, 5), (1174.7, 0.05, 3)):
        k = round(f * t)
        for d in (0, beat):
            y += a * 0.5 * np.sin(2 * np.pi * ((k + d) * x + dsp.R().random()))
    y = around(lambda v: drive(n1(v), 7), y)
    sheen = around(lambda v: bp(v, 2600, 8000, 1), air(t, white)) * tide(t, 3, 0.2) * (0.6 + 0.4 * np.sin(2 * np.pi * x * round(73.4 * t)))
    ticks = ringing(crackle(t, 5, 2.0), n1(slap(0.02, 3000, 12000, 0.003)), True)
    return bed((y, 0), (sheen, -17)) + 0.05 * n1(np.clip(ticks, -4, 4))


@sound("city/field_touch", n=5, lufs=-15, push=5)
def field_touch(i):
    """It gives a little, sings, and pushes back."""
    t = 1.5
    f = (293.7, 220.2, 293.7, 440.5, 220.2)[i]
    bell = np.sin(2 * np.pi * turn(glide(t, (0, f * 1.06), (0.12, f), (t, f * 0.995))) + 3.4 * decay(t, 0.5) * np.sin(2 * np.pi * turn(np.full(secs(t), f * 1.503)))) * decay(t, 1.3, 0.004)
    low = np.sin(2 * np.pi * turn(glide(t, (0, 260), (0.1, 118), (0.3, 146.8), (t, 146.8)))) * decay(t, 0.8, 0.003)
    return small(drive(blend(
        (bell, 0),
        (low, -3),
        (arc(0.35, 146) * decay(0.35, 0.3), -5),
        (weight(0.6, 250, 104, 0.024, 0.24), -1),
        (slap(0.2, 1500, 12000, 0.02), -5),
        (whoosh(0.9, 900, 3600, 700, 1.2, 0.2), -11, 0.02)), 5), -5, 1, 1)


# ---------------------------------------------------------------- the goods train

@sound("city/train_horn", n=2, lufs=-12, push=6)
def train_horn(i):
    """Two chords on five horns: D minor, then a step up, long."""
    t = 3.4
    y = zeros(t)
    for (a, long), notes in zip(((0.0, 0.85), (1.05, 1.9)) if i == 0 else ((0.0, 1.35), (1.5, 1.45)),
                                ((146.8, 293.7, 349.2, 440.0, 523.3), (164.8, 329.6, 392.0, 493.9, 587.3))):
        for f in notes:
            d = uni(-0.006, 0.006)
            line = f * (1 + d) * glide(long + 0.2, (0, 0.90), (0.10, 1.0), (long - 0.02, 1.0), (long + 0.2, 0.93)) * (1 + 0.002 * wobble(long + 0.2, 14))
            e = env(long + 0.2, (0, 0), (uni(0.03, 0.07), 1), (long, 0.95), (long + 0.2, 0))
            v = saw(line) + 0.5 * square(line, width=0.3) + 0.12 * bp(pink(long + 0.2), 400, 5000, 1)[: len(line)]
            y = add(y, v * e, a, 0.5)[: secs(t)]
    y = n1(formant(y, [(480, 2.2, 0), (1050, 2.6, 2), (2100, 3, 1), (3300, 3.5, -5)])) + 0.2 * n1(y)
    return squeeze(in_room(drive(n1(y), 9), "square", -8), -14, 2.0, 0.01, 0.2)


@sound("city/train_roll", loop=True, lufs=-16)
def train_roll():
    """An engine of a thousand horses, five wagons, and the joints of the rails: ta-dam, ta-dam."""
    t = 4.0
    n = secs(t)
    x = np.arange(n) / n
    diesel = engine(t, 54.0, 12, 0.35, ((108, 3, 0), (216, 2.6, 0), (430, 2.4, -4), (900, 2.2, -8)), 0.2, 0.006, True, 10)
    rumble = around(lambda v: hp(svf(v, 420, 0.7, "lp"), 80, 2), air(t, brown)) * (0.75 + 0.25 * np.sin(2 * np.pi * x * 7))
    steel = around(lambda v: formant(v, [(520, 9, 0), (1180, 11, 0), (2350, 11, -2), (3700, 10, -6)]), air(t, white)) * (0.55 + 0.45 * np.sin(2 * np.pi * x * 9)) * (0.7 + 0.3 * np.sin(2 * np.pi * x * 5 + 1.0))
    clacks = zeros(t)
    for k in range(8):                               # 25 m a second over rails of 12 m: two axles, and the next pair
        for d, g in ((0.0, 1.0), (0.078, 0.85), (0.27, 0.55), (0.348, 0.5)):
            hit = blend((weight(0.4, 240, 104, 0.018, 0.13), 0), (clang(0.4, uni(250, 280), 3400, 0.35), -1), (slap(0.1, 900, 7000, 0.022), -3))
            lay(clacks, hit, k * t / 8 + d + uni(-0.006, 0.006), g * uni(0.8, 1.0))
    loose = ringing(crackle(t, 16, 1.8), struck(0.25, "plate", 340, "sheet", 4200, 16, 0.25), True)
    y = bed((diesel, -3), (rumble, 0), (steel, -7), (clacks, 1), (np.clip(loose / (np.std(loose) + 1e-9), -5, 5), -13))
    return still(around(lambda v: drive(n1(small(v, -7, 1, 0)), 5), y))


@sound("city/train_brake", n=2, lufs=-13, push=5)
def train_brake(i):
    """Steel shoes on steel wheels, and wagon runs into wagon."""
    t = 4.6
    e = env(t, (0, 0), (0.15, 1), (2.8, 0.8), (t, 0))
    y = zeros(t)
    for f, g, w in ((640, 0.5, 0.012), (1130, 1.0, 0.016), (1175, 0.7, 0.02), (2290, 0.6, 0.02), (3380, 0.3, 0.025)):
        line = f * uni(0.96, 1.04) * glide(t, (0, 1.05), (2.6, 1.0), (t, 0.86)) * (1 + w * wobble(t, 11))
        y += g * np.sin(2 * np.pi * turn(line) + 0.8 * np.sin(2 * np.pi * turn(line * 0.5))) * (0.55 + 0.45 * np.clip(wobble(t, 7) + 0.4, 0, 1))
    shriek = n1(drive(n1(y), 10)) * e
    judder = groan(t, glide(t, (0, 60), (2.8, 26), (t, 8)), struck(0.4, "plate", 190, "iron", 2800, 20, 0.6), 0.2) * e
    out = blend((shriek, -4), (bp(white(t), 1500, 8000, 1) * e, -13), (judder, 0), (svf(brown(t), 420, 0.8, "lp") * e, -5))
    for k in range(5):
        wagon = blend((clang(1.2, uni(110, 140), 2600, 1.0), 0), (weight(0.7, 210, 82, 0.03, 0.32), 0), (slap(0.2, 700, 8000, 0.035), -4))
        out = add(out, wagon, 0.18 + 0.23 * k * (1 + 0.12 * k), 1.25 - 0.13 * k)
    return squeeze(in_room(small(drive(out, 5), -6, 2, 1), "square", -14), -13, 2.0)


# ---------------------------------------------------------------- cars

@sound("city/car_alarm", n=3, loop=True, lufs=-18)
def car_alarm(i):
    """What a cheap car screams: a small horn that is too small for its job. Lights blink at the same beat."""
    t = 2.4
    y = zeros(t)
    if i == 0:                       # the horn, on and off
        for k in range(4):
            long = 0.31
            s = square(np.full(secs(long), 418.0), width=0.4) + 0.9 * square(np.full(secs(long), 512.0), width=0.45)
            lay(y, s * env(long, (0, 0), (0.008, 1), (long - 0.03, 0.95), (long, 0)), 0.02 + 0.6 * k)
    elif i == 1:                     # two notes, back and forth
        for k in range(8):
            f = (988.0, 740.0)[k % 2]
            s = square(np.full(secs(0.295), f), width=0.5) + 0.3 * square(np.full(secs(0.295), f * 1.013), width=0.5)
            lay(y, s * env(0.295, (0, 0), (0.004, 1), (0.28, 1), (0.295, 0)), 0.3 * k)
    else:                            # it climbs, again and again
        for k in range(4):
            f = glide(0.52, (0, 620), (0.52, 1480))
            lay(y, square(f, width=0.5) * env(0.52, (0, 0), (0.006, 1), (0.49, 1), (0.52, 0)), 0.6 * k)
    y = around(lambda v: formant(v, [(900, 2.5, 0), (1750, 3, 2), (3100, 3.5, 0)]), y)
    y = around(lambda v: drive(n1(v), 9), y)
    h = room("street").mean(1)
    wet = np.fft.irfft(np.fft.rfft(np.tile(y, 2)) * np.fft.rfft(np.pad(h, (0, max(0, 2 * len(y) - len(h))))[: 2 * len(y)]), 2 * len(y))[: len(y)]
    return still(n1(y) + 0.10 * n1(wet))


# ---------------------------------------------------------------- things in the rooms and on the street

def note(t, f0, hard, long):
    """One string of a piano: a little sharp towards the top, and slowly beating against its twin."""
    y = struck(t, "string", f0, "steel", hard, 22, long, 0.0, 0.5)
    return y + 0.8 * struck(t, "string", f0 * (1 + uni(0.0008, 0.0025)), "steel", hard, 16, long, 0.0, 0.5)


@sound("city/strings", n=3, lufs=-15, push=5)
def strings(i):
    """A piano, a clock, a drum kit: something with music in it is smashed, and all of it speaks at once."""
    t = 3.4
    y = np.zeros(secs(t))
    base = (49.0, 55.0, 43.65)[i]                                      # G, A, F: no chord anybody would play
    for k in range(34):
        f = base * 2 ** (uni(0, 4.6))
        y = add(y, note(t, f, uni(1500, 4200), uni(3.0, 6.5)) * uni(0.25, 1.0) * (base / f) ** 0.12, uni(0, 0.05) if k < 22 else uni(0.05, 0.6))[: secs(t)]
    buzz = bp(np.sign(y) * np.abs(y) ** 0.5, 900, 5200, 1) * (0.5 + 0.5 * np.abs(wobble(t, 24))) * decay(t, 2.2)     # loose strings rattle on the frame
    case = add(big(WOOD[i % 4], ((0.45, 0), (0.8, -2))), rec(WOOD[(i + 2) % 6], 0.7), 0.12, 0.6)
    keys = scatter(1.4, ["wood_cracking_01", "wood_cracking_02"], np.linspace(26, 3, secs(1.4)), (0.9, 2.2), piece=0.12)
    hold = env(t, (0, 1), (1.4, 0.75), (2.6, 0.3), (t, 0))
    return drive(blend((n1(y) * hold, 0), (n1(buzz) * hold, -10), (case, -3), (weight(0.7, 175, 62, 0.04, 0.4), -6), (n1(keys), -11, 0.08)), 5)


@sound("city/extinguisher", loop=True, lufs=-18, cut=120)
def extinguisher():
    """A bottle that was hit flies about on its own jet: it spins, and the hiss comes round with it."""
    t = 2.4
    n = secs(t)
    x = np.arange(n) / n
    round_ = 0.5 + 0.5 * np.sin(2 * np.pi * (x * 13 + 0.35 * np.sin(2 * np.pi * x * 2)))
    f = 2600 + 1500 * round_
    jet = around(lambda v: svf(v, np.concatenate([f, f]), 1.0, "bp"), air(t, white)) * (0.45 + 0.55 * round_)
    high = around(lambda v: bp(v, 5200, 14000, 1), air(t, white)) * (0.55 + 0.45 * round_)
    body = around(lambda v: formant(v, [(520, 4, 4), (1090, 4, 2), (1750, 4, 1)]), air(t)) * (0.6 + 0.4 * np.roll(round_, n // 26))
    return still(blend((jet, 0), (high, -9), (body, -4)))


@sound("city/skid", loop=True, lufs=-17, cut=60)
def skid():
    """Steel over the street: a roof, a wheel that does not turn. It grinds, jumps, and now and then it screams."""
    t = 4.0
    n = secs(t)
    v = 0.72 + 0.28 * np.interp(np.arange(n) / n, np.linspace(0, 1, 24), np.append(dsp.R().random(23), 0.0))
    v = around(lambda w: lp(w, 9, 1), v)
    grind = loop_of(scrape(t + 0.4, np.append(v, v[: secs(0.4)]), 150, "robot", 1.5), 0.4)[:n]
    jumps = pulses(restless(t, 17.0, 0.22, (1, 2, 3, 5, 8, 13)))[1]
    train = np.zeros(n)
    train[jumps] = dsp.R().random(len(jumps)) ** 1.5
    bump = rec(IRON[1], 0.9, stop=0.16)
    knocks = ringing(train, bump * decay(len(bump) / SR, 0.12), True)
    sheet = ringing(np.roll(train, secs(0.021)), rec(SHEET[2], 0.75, stop=0.22), True)
    street = around(lambda w: bp(w, 180, 2600, 1), air(t)) * v
    f = restless(t, 1720, 0.05, (1, 2, 3, 7))
    open_ = np.clip(np.interp(np.arange(n) / n, np.linspace(0, 1, 13), np.append(dsp.R().random(12) ** 3, 0.0)), 0, 1)
    scream = (np.sin(2 * np.pi * turn(f) + 0.8 * np.sin(2 * np.pi * turn(closed(f * 0.5)))) + 0.5 * np.sin(2 * np.pi * turn(closed(f * 1.51)))) * around(lambda w: lp(w, 12, 1), open_)
    return still(blend((n1(grind), 0), (n1(street), -5), (n1(knocks), -4), (n1(sheet), -8), (n1(scream), -14)))


@sound("city/canvas", n=4, lufs=-19, push=6)
def canvas(i):
    """Half a ton falls into sailcloth: the air goes out of it, the cloth cracks, the ropes creak, and it throws back.
    Made low: the game plays it a quarter higher."""
    t = 1.2
    k = 0.94 + 0.04 * i
    cloth = hp(lp(rec("bfh1_wood_hit_02", 0.55 * k), 2400, 1), 60)
    puff = whoosh(0.34, 260 * k, 620 * k, 150, 0.7, 0.18, 1.2)
    flap = 0.35 + 0.65 * np.abs(np.sin(np.pi * np.cumsum(np.linspace(26, 11, secs(0.6))) / SR + uni(0, 1)))
    sail = bp(white(0.6), 420, 3400 * k, 1) * flap * env(0.6, (0, 0), (0.012, 1), (0.10, 0.42), (0.6, 0))
    back = bp(white(0.4), 300, 2300 * k, 1) * env(0.4, (0, 0), (0.05, 1), (0.4, 0))
    rope = rec(pick(CREAK, i), 0.62 * k, stop=0.7)
    y = blend((n1(cloth), 0), (weight(0.7, 135 * k, 52 * k, 0.05, 0.32), -1), (n1(puff), -4), (n1(sail), -5),
              (n1(back), -10, 0.19), (weight(0.4, 95 * k, 60 * k, 0.05, 0.2), -9, 0.18), (n1(rope) * decay(len(rope) / SR, 0.9), -13, 0.07))
    return drive(fit(y, t) * env(t, (0, 1), (0.8, 1), (t, 0)), 4)
