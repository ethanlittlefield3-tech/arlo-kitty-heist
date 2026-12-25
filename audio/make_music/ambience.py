"""Air, wires, water and wheels: loops that join up without a seam. python3 ambience.py [names]"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy import signal

from instruments import modes
from kit import (SR, Tape, bp, ceiling, db, fade, hp, hz, lp, lufs, make_room, noise, ring, rng, save_ogg, saw, slow, sweep,
                 tone, true_peak, tt)

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'ambience')
RAW = os.environ.get('RAW', '/tmp/music_raw')

FAR = make_room(5.5, [(100, 2.2), (300, 3.4), (900, 3.4), (2500, 1.8), (7000, .7)], 'far', .05,
                [(90, .3, -.8), (160, .25, .7), (310, .2, -.3), (480, .12, .5)], build=.09)
HALL = make_room(3.0, [(100, 1.8), (300, 1.9), (900, 1.6), (2500, 1.1), (7000, .5)], 'hall', .015,
                 [(23, .4, -.6), (39, .35, .6), (58, .25, -.2)], build=.02)
NEAR = make_room(1.0, [(100, .5), (300, .6), (900, .6), (2500, .4), (7000, .25)], 'near', .004, [(11, .4, -.5), (19, .3, .5)], build=.005)


def band_loop(n, seed, points, colour=0.0):
    """Noise that joins up at its ends, shaped by a curve (Hz, dB)."""
    r = rng(seed, 'band')
    w = r.normal(size=n)
    x = tone(w, points)
    return x / np.std(x)


def moving(x, cut, q=1.0, kind='bp', times=1):
    """A moving filter over a loop: run it round twice, keep the second lap."""
    y = sweep(np.concatenate([x, x]), np.concatenate([cut, cut]), q, kind, times, 128)
    return y[len(x):]


def city_air():
    n = 60 * SR
    out = []
    base = band_loop(n, 'traffic m', [(20, -18), (45, -4), (90, 0), (200, -5), (500, -14), (1200, -24), (3000, -36), (9000, -52), (20000, -70)])
    for c in range(2):
        own = band_loop(n, ('traffic', c), [(20, -18), (45, -4), (90, 0), (200, -5), (500, -13), (1200, -22), (3000, -34), (9000, -50), (20000, -70)])
        wash = (0.6 * base + 0.8 * own) * slow(n, .22, ('wash', c), .55, 1.0)
        w = band_loop(n, ('wind', c), [(20, -30), (150, -8), (400, 0), (900, -4), (2500, -14), (8000, -34), (20000, -60)])
        gust = slow(n, .16, 'gust', 0, 1) ** 1.6
        blow = moving(w, 230 + 520 * gust * slow(n, .5, ('g', c), .7, 1.0), 1.1) * (0.15 + 0.85 * gust)
        hiss = band_loop(n, ('leaf', c), [(20, -60), (1500, -14), (4000, -3), (7000, 0), (12000, -8), (20000, -24)]) * gust ** 2
        out.append(wash * .75 + blow * .8 * (.25 + .75 * gust) + hiss * 0.02)
    x = tone(np.stack(out) * .12, [(20, -10), (60, -2), (120, 0), (300, -3), (700, -5), (1500, -4), (5000, -2), (20000, -2)])
    far = Tape(samples=n)
    r = rng('cars')
    for i in range(11):                                              # cars a few streets away
        d = r.uniform(4, 8)
        m = int(d * SR)
        t = np.linspace(-1, 1, m)
        env = np.exp(-(t / .42) ** 2)
        car = sweep(noise(m, ('car', i)), 260 + 500 * env, .7, 'lp', 2) * env * r.uniform(.16, .34)
        p0 = r.choice([-1, 1])
        pan = np.linspace(-p0 * .8, p0 * .8, m)
        far.add(np.stack([car * np.cos((pan + 1) * np.pi / 4), car * np.sin((pan + 1) * np.pi / 4)]), r.uniform(0, n), .8)
    # one siren far off, once in the minute, going away
    m = int(9.5 * SR)
    t = np.arange(m) / SR
    f = 640 + 260 * (0.5 - 0.5 * np.cos(2 * np.pi * t / 3.1)) ** .8
    f *= 1 + .02 * np.cos(np.pi * t / t[-1])
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) + .35 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    s = lp(s, 1100, .7, 2) * np.sin(np.pi * t / t[-1]) ** 1.5
    far.add(s, 34 * SR, .06, .55)
    for i, (sec, note, g, p) in enumerate(((9, 'F3', .055, -.7), (9.55, 'F3', .045, -.7), (47.5, 'A3', .04, .6))):      # a car horn, a reversing lorry's thump
        k = tt(.38)
        h = sum(np.sin(2 * np.pi * hz(note) * q * k) / q for q in (1, 1.26, 2, 2.52, 3))
        far.add(fade(lp(h, 900), .02, .12), sec * SR, g, p)
    for i in range(5):
        k = tt(1.2)
        b = np.sin(2 * np.pi * np.cumsum(60 + 30 * np.exp(-k / .05)) / SR) * np.exp(-k / .22)
        far.add(b, r.uniform(0, n), .16, r.uniform(-.8, .8))
    for i in range(14):                                              # somebody still working: a hammer on steel far away, uneven
        at = (14.5 + i * r.uniform(.62, .80)) if i < 6 else (51 + (i - 6) * r.uniform(.55, .74))
        h = modes([640, 1470, 2310, 3900], [1, .8, .5, .25], [.10, .07, .05, .03], .5, ('ham', i % 4))
        far.add(lp(h, 2600), at * SR, .035 * r.uniform(.7, 1.1), -.45 if i < 6 else .3)
    m = int(16 * SR)                                                 # an aeroplane, very high
    t = np.arange(m) / m
    pl = sweep(noise(m, 'plane'), 420 - 170 * t, .8, 'lp', 2) * np.sin(np.pi * t) ** 2
    far.add(np.stack([pl * np.cos(t * np.pi / 2), pl * np.sin(t * np.pi / 2)]), 17 * SR, .16)
    x = x + .5 * far.x + .9 * ring(far.x, FAR)
    return x


def city_inside():
    n = 48 * SR
    r = rng('inside')
    out = []
    m0 = band_loop(n, 'in m', [(20, -14), (50, 0), (110, -2), (240, -12), (600, -28), (2000, -48), (20000, -90)])
    for c in range(2):
        a = band_loop(n, ('in', c), [(20, -14), (50, 0), (110, -2), (240, -10), (600, -26), (2000, -46), (20000, -90)])
        whistle = moving(band_loop(n, ('gap', c), [(20, -40), (300, -8), (800, 0), (2500, -14), (20000, -60)]),
                         420 + 260 * slow(n, .3, ('gp', c), 0, 1), 6.0) * slow(n, .2, 'gapl', 0, 1) ** 2
        out.append((.6 * m0 + .7 * a) * slow(n, .2, ('ins', c), .6, 1) * .062 + whistle * .06)
    x = np.stack(out)
    t = Tape(samples=n)
    for i in range(9):                                              # the building settles
        f = r.uniform(95, 210)
        d = r.uniform(.6, 1.7)
        k = np.arange(int(d * SR)) / SR
        slip = np.zeros(len(k))
        pos = 0.0
        while pos < d - .02:
            j = int(pos * SR)
            L = int(r.uniform(60, 150))                              # a short slip: the beam sings, it does not thump
            slip[j:j + L] += (np.hanning(L) * r.uniform(.4, 1))[:len(slip) - j]
            pos += r.uniform(.012, .045) * (1 + 1.4 * pos)
        cr = hp(bp(slip, f * 3, 9) * 1.6 + bp(slip, f * 6.7, 12) * 1.5 + bp(slip, f * 11.3, 10), 170)
        cr /= np.abs(cr).max() + 1e-9
        t.add(fade(cr * np.sin(np.pi * k / d) ** .6, .01, .1), r.uniform(0, n), r.uniform(.05, .13), r.uniform(-.8, .8))
    for i in range(7):                                              # a drip of dust and small stones
        k = int(r.integers(3, 9))
        s = r.uniform(0, n)
        for j in range(k):
            f = r.uniform(900, 2600)
            t.add(modes([f, f * 1.7, f * 2.9], [1, .6, .3], [.012, .008, .005], .08, ('d', i, j)), s + r.exponential(.25) * SR, r.uniform(.02, .06), r.uniform(-.6, .6))
    return x + .5 * t.x + .9 * ring(t.x, HALL)


def field_hum():
    n = 32 * SR
    t = np.arange(n) / SR
    T = n / SR
    q = lambda f: round(f * T) / T                                   # every tone closes its circle in the loop
    y = np.zeros(n)
    for h, a in ((1, .8), (2, 1.0), (3, .55), (4, .5), (5, .2), (6, .28), (8, .2), (10, .1), (12, .1), (16, .06)):
        for d, g in ((0, 1.0), (.11 + .03 * h, .55), (-.19, .45)):
            y += a * g * np.sin(2 * np.pi * q(55.0 * h + d) * t + h * 1.3 + d * 9)
    y = np.tanh(y * .28)
    buzz = signal.square(2 * np.pi * q(110) * t, duty=.12)
    buzz = tone(buzz, [(20, -60), (500, -24), (1500, -6), (3200, 0), (6000, -6), (12000, -20), (20000, -40)])
    y = y * (.8 + .2 * slow(n, .4, 'fh', 0, 1)) + .10 * buzz * slow(n, 1.2, 'bz', .1, 1.0) ** 2
    air = band_loop(n, 'fair', [(20, -60), (800, -12), (2400, 0), (6000, -6), (20000, -30)])
    y += .04 * air * slow(n, .7, 'fbreath', .05, 1) ** 1.5
    r = rng('crackle')
    tp = Tape(samples=n)
    for i in range(46):                                              # tiny sparks along the wall
        L = int(r.uniform(.002, .012) * SR)
        s = hp(r.normal(size=L), 2500) * np.hanning(L)
        at = r.uniform(0, n)
        for j in range(int(r.integers(1, 5))):
            tp.add(s, at + j * r.uniform(.006, .03) * SR, r.uniform(.05, .16))
    return y * .5 + tp.x[0]


def wires():
    n = 40 * SR
    g = slow(n, .22, 'wg', 0, 1)
    src = band_loop(n, 'wires', [(20, -30), (100, -6), (500, 0), (3000, -6), (12000, -24), (20000, -40)])
    y = np.zeros(n)
    # the tone a wire sings rises with the wind and hops between its own notes
    for i, (f, a) in enumerate(((146.8, .5), (220, .7), (293.7, .8), (440, .6), (587, .45), (880, .22), (1174, .12))):
        k = slow(n, .35, ('wr', i), 0, 1)
        want = np.exp(-((g * 6.5 - i) / 1.5) ** 2) * (.35 + .65 * k)
        y += a * moving(src, f * (1 + .012 * (g - .5) + .004 * k), 42) * want * 5
    rush = moving(src, 420 + 900 * g, .8) * (.12 + .5 * g ** 1.5)
    return y * .30 + rush * .13


def birds():
    n = 45 * SR
    r = rng('birds')
    t = Tape(samples=n)
    def swallow(at, pan, g):
        k = int(r.integers(4, 11))
        s = at
        for j in range(k):
            d = r.uniform(.03, .075)
            m = int(d * SR)
            x = np.linspace(0, 1, m)
            f0 = r.uniform(3300, 5200)
            f = f0 * (1 + r.uniform(-.25, .3) * x + .12 * np.sin(np.pi * x * r.uniform(1, 3)))
            chirp = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * x) ** .8
            chirp *= 1 + .5 * np.sin(2 * np.pi * r.uniform(70, 140) * np.arange(m) / SR)
            t.add(chirp, s, g * r.uniform(.5, 1), pan)
            s += (d + r.uniform(.02, .09)) * SR
        m = int(r.uniform(.12, .22) * SR)                            # the little rattle they end with
        x = np.arange(m) / SR
        rat = np.sin(2 * np.pi * 3900 * x + 2.2 * np.sin(2 * np.pi * 95 * x)) * (np.sin(2 * np.pi * 38 * x) > 0) * np.hanning(m)
        if r.uniform() < .5:
            t.add(rat, s, g * .5, pan)
    def pigeon(at, pan, g):
        for j, (o, d, f) in enumerate(((0, .22, 330), (.30, .55, 392), (.98, .26, 345), (1.32, .2, 330))):
            m = int(d * SR)
            x = np.linspace(0, 1, m)
            fq = f * (1 + .06 * np.sin(np.pi * x))
            s = np.sin(2 * np.pi * np.cumsum(fq) / SR) + .18 * np.sin(4 * np.pi * np.cumsum(fq) / SR)
            s *= np.sin(np.pi * x) ** .7 * (1 + .35 * np.sin(2 * np.pi * 24 * np.arange(m) / SR))
            t.add(s, at + o * SR, g, pan)
    s = 1.5
    while s < 44:
        swallow(s * SR, r.uniform(-.9, .9), r.uniform(.05, .16))
        s += r.gamma(2.2, 1.5)
    for at, p, g in ((6, -.5, .06), (8.2, -.5, .075), (21, .6, .05), (23.2, .6, .065), (25.3, .6, .055), (38, -.2, .045)):
        pigeon(at * SR, p, g)
    m = int(1.6 * SR)                                                # wings leaving a ledge
    x = np.arange(m) / SR
    flap = bp(noise(m, 'flap'), 1300, .6) * np.clip(np.sin(2 * np.pi * (9.5 - 1.2 * x) * x), 0, 1) ** 2 * np.exp(-x / .55) * np.clip(x / .05, 0, 1)
    t.add(flap, 27.5 * SR, .28, .5)
    y = t.x + .9 * ring(t.x, FAR)
    return np.mean(y, axis=0)


def wind():
    """The rush in the helmet. Even, because the game moves its loudness and pitch with speed."""
    n = 30 * SR
    a = band_loop(n, 'hw1', [(20, -10), (60, 0), (160, -2), (420, -6), (1100, -10), (2600, -15), (6000, -24), (12000, -38), (20000, -55)])
    b = moving(band_loop(n, 'hw2', [(20, -40), (200, -6), (700, 0), (2000, -6), (8000, -26), (20000, -50)]), 640 + 420 * slow(n, 1.3, 'hwc', 0, 1), 1.4)
    c = moving(band_loop(n, 'hw3', [(20, -60), (900, -10), (2600, 0), (6000, -8), (20000, -36)]), 2300 + 900 * slow(n, 2.1, 'hwd', 0, 1), 3.0)
    flut = 1 + .16 * (slow(n, 7.0, 'fl', 0, 1) - .5) * 2
    return (a * .16 * flut + b * .16 * slow(n, 2.0, 'hb', .75, 1) + c * .035 * slow(n, 3.0, 'hc', .4, 1))


def train_roll():
    n = 36 * SR
    r = rng('train')
    y = band_loop(n, 'tr', [(20, -8), (45, 0), (90, -1), (180, -5), (420, -10), (1200, -16), (3500, -22), (9000, -38), (20000, -60)]) * .075
    y *= .75 + .25 * slow(n, 1.0, 'trl', 0, 1)
    whine = band_loop(n, 'trw', [(20, -60), (400, -20), (900, 0), (1300, -14), (3000, -26), (20000, -70)])
    y += moving(whine, 620 + 240 * slow(n, .3, 'tw', 0, 1), 5) * .016 * slow(n, .4, 'twl', 0, 1)
    t = Tape(samples=n)
    period = 1.5                                                     # rail joints: ta-tak, ta-tak
    k = int(n / SR / period)
    for i in range(k):
        for o, g in ((0, 1.0), (.105, .75), (.52, .6), (.625, .5)):
            s = modes([96, 178, 310, 690, 1210, 2280], [1, .8, .6, .4, .25, .12], [.07, .06, .045, .03, .02, .012], .4, ('j', i % 7, o))
            t.add(s, (i * period + o + r.normal() * .003) * SR, .34 * g * r.uniform(.85, 1.1))
    sq = Tape(samples=n)
    for at, d in ((7.3, 1.6), (19.8, 1.1), (29.0, 2.0)):             # a flange sings in a curve
        m = int(d * SR)
        x = np.arange(m) / SR
        f = 2380 + 40 * np.sin(2 * np.pi * 1.7 * x)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) + .5 * np.sin(2 * np.pi * np.cumsum(f * 1.503) / SR)
        sq.add(s * np.sin(np.pi * x / d) ** 2 * (1 + .5 * noise(m, at) * .2), at * SR, .012)
    return y + t.x[0] + sq.x[0]


def water_pour():
    n = 30 * SR
    r = rng('water')
    y = band_loop(n, 'wp', [(20, -34), (90, -12), (250, -4), (700, 0), (1800, -2), (5000, -8), (11000, -16), (20000, -30)]) * .036
    y *= .82 + .18 * slow(n, 3.0, 'wps', 0, 1)
    t = np.zeros(n + SR)
    for i in range(6500):                                            # bubbles: short falling-rising blips
        d = r.uniform(.006, .035)
        m = int(d * SR)
        x = np.arange(m) / SR
        f = np.exp(r.uniform(np.log(380), np.log(2600)))
        s = np.sin(2 * np.pi * np.cumsum(f * (1 + r.uniform(.1, .7) * x / d)) / SR) * np.exp(-x / d * 3.5) * np.clip(x / .001, 0, 1)
        a = int(r.uniform(0, n))
        t[a:a + m] += s * r.uniform(.02, .11) * r.uniform(.4, 1) * (900 / f) ** .5
    t[:SR] += t[n:]
    y += t[:n]
    low = band_loop(n, 'wpl', [(20, -20), (60, 0), (140, -3), (300, -16), (1000, -40), (20000, -80)]) * slow(n, 4.0, 'wpl', .3, 1) * .022
    return y + low


def fire():
    n = 32 * SR
    r = rng('fire')
    y = band_loop(n, 'fr', [(20, -14), (50, 0), (120, -3), (300, -8), (900, -15), (3000, -26), (20000, -60)]) * (.35 + .65 * slow(n, 5.0, 'frs', 0, 1) ** 1.5) * .085
    y += moving(band_loop(n, 'fr2', [(20, -40), (300, -5), (700, 0), (2000, -8), (20000, -44)]), 380 + 500 * slow(n, 3.0, 'fz', 0, 1), .9) * .06 * slow(n, 4.0, 'fq', .2, 1)
    t = np.zeros(n + SR)
    at = 0.0
    while at < n / SR:                                               # crackle comes in flurries
        burst = r.uniform() < .22
        for j in range(int(r.integers(4, 16)) if burst else 1):
            d = r.uniform(.0008, .005)
            m = int(d * SR) + 8
            s = r.normal(size=m) * np.exp(-np.arange(m) / m * 5)
            s = bp(np.pad(s, (0, 400)), np.exp(r.uniform(np.log(900), np.log(6500))), 1.4)
            a = int(((at + j * r.uniform(.004, .05)) % (n / SR)) * SR)
            t[a:a + len(s)] += s * r.uniform(.15, .95) * r.uniform(.25, 1) ** 1.5
        if r.uniform() < .05:
            m = 5000
            pop = np.sin(2 * np.pi * np.cumsum(190 + 300 * np.exp(-np.arange(m) / 300)) / SR) * np.exp(-np.arange(m) / 900)
            a = int((at % (n / SR)) * SR)
            t[a:a + m] += pop * r.uniform(.10, .24)
        at += r.exponential(.055)
    t[:SR] += t[n:]
    return y + t[:n] * .8


def balloon_loop():
    n = 34 * SR
    r = rng('balloon')
    y = band_loop(n, 'ba', [(20, -26), (100, -5), (260, 0), (600, -8), (1500, -18), (5000, -34), (20000, -70)]) * slow(n, .5, 'bas', .4, 1) * .035
    y += moving(band_loop(n, 'bh', [(20, -60), (800, -16), (2600, 0), (5200, -4), (20000, -30)]), 2700 + 700 * slow(n, .4, 'bhc', 0, 1), 1.0) * slow(n, .35, 'bhl', 0, 1) ** 2 * .022     # gas in a valve
    t = Tape(samples=n)
    s = .6
    while s < 33:                                                    # rope and skin rubbing
        d = r.uniform(.5, 1.7)
        m = int(d * SR)
        x = np.arange(m) / m
        rate = 26 + 55 * np.sin(np.pi * x) * r.uniform(.5, 1.2)
        ph = np.cumsum(rate) / SR
        pul = np.diff(np.floor(ph), prepend=0) * (1 + .4 * r.normal(size=m))
        f = r.uniform(260, 520) * (1 + .25 * np.sin(np.pi * x))
        c = sweep(pul, f, 11, 'bp', 1, 64) * 26 + sweep(pul, f * 2.35, 13, 'bp', 1, 64) * 17 + sweep(pul, f * 4.1, 10, 'bp', 1, 64) * 9
        t.add(fade(c * np.sin(np.pi * x) ** .7, .02, .08), s * SR, r.uniform(.22, .5))
        s += d + r.exponential(1.3) + .3
    low = band_loop(n, 'bl', [(20, -10), (40, 0), (75, -4), (140, -18), (400, -50), (20000, -90)]) * slow(n, .4, 'bll', .2, 1) * .018
    y = y + t.x[0] + low
    return y + .25 * np.mean(ring(t.x[0], FAR), axis=0)


def dust_haze():
    n = 30 * SR
    r = rng('dust')
    y = band_loop(n, 'dh', [(20, -60), (500, -20), (2200, -4), (5000, 0), (10000, -5), (20000, -20)]) * slow(n, 1.0, 'dhs', .5, 1) * .012
    t = np.zeros(n + SR)
    for i in range(1500):
        f = np.exp(r.uniform(np.log(1200), np.log(7000)))
        m = 500
        x = np.arange(m) / SR
        s = np.sin(2 * np.pi * f * x + r.uniform(0, 6)) * np.exp(-x / r.uniform(.0008, .0035))
        a = int(r.uniform(0, n))
        t[a:a + m] += s * r.uniform(.01, .06) * r.uniform(.2, 1)
    for i in range(40):
        f = r.uniform(400, 1100)
        a = int(r.uniform(0, n))
        s = modes([f, f * 1.9, f * 3.1], [1, .5, .3], [.012, .008, .005], .07, ('dp', i))
        t[a:a + len(s)] += s * r.uniform(.03, .10)
    t[:SR] += t[n:]
    return y + t[:n]


def debris_slide():
    n = 30 * SR
    r = rng('slide')
    y = band_loop(n, 'ds', [(20, -18), (60, -2), (140, 0), (400, -4), (1200, -8), (3200, -13), (8000, -25), (20000, -48)]) * (.5 + .5 * slow(n, 4.0, 'dss', 0, 1)) * .062
    y += moving(band_loop(n, 'ds2', [(20, -40), (500, -4), (1600, 0), (4000, -6), (20000, -36)]), 1200 + 900 * slow(n, 3.0, 'dsm', 0, 1), .9) * .05
    t = np.zeros(n + SR)
    for i in range(1700):
        big = r.uniform() < .16
        f = np.exp(r.uniform(np.log(90), np.log(320))) if big else np.exp(r.uniform(np.log(450), np.log(3200)))
        m = 6000 if big else 1400
        x = np.arange(m) / SR
        tau = r.uniform(.015, .04) if big else r.uniform(.002, .008)
        s = (np.sin(2 * np.pi * f * x) + .6 * np.sin(2 * np.pi * f * 1.73 * x + 1) + .4 * np.sin(2 * np.pi * f * 2.9 * x + 2)) * np.exp(-x / tau)
        s += r.normal(size=m) * np.exp(-x / .0015) * .5
        a = int(r.uniform(0, n))
        t[a:a + m] += s * (r.uniform(.10, .36) if big else r.uniform(.04, .22))
    t[:SR] += t[n:]
    return y + t[:n]


# Loudness: the same as the sound effects' own loops (audio/make), so either can take the other's place at the same level.
ALL = dict(city_air=(city_air, -19), city_inside=(city_inside, -22), field_hum=(field_hum, -20), wires=(wires, -23.7), birds=(birds, -20),
           wind=(wind, -16), train_roll=(train_roll, -19.7), water_pour=(water_pour, -19.8), fire=(fire, -20), balloon_loop=(balloon_loop, -21),
           dust_haze=(dust_haze, -23.7), debris_slide=(debris_slide, -19.8))


def make(name):
    t0 = time.time()
    fn, want = ALL[name]
    x = np.atleast_2d(fn())
    x = x - np.mean(x, axis=1, keepdims=True)
    x = ceiling(x * db(want - lufs(x if x.shape[0] == 2 else x[0])), -3.0)
    os.makedirs(RAW, exist_ok=True)
    np.save(os.path.join(RAW, 'amb_' + name + '.npy'), x.astype(np.float32))
    save_ogg(os.path.join(OUT, name + '.ogg'), x, 5)
    seam = np.max(np.abs(x[:, 0] - x[:, -1])) / (np.std(np.diff(x[0])) + 1e-9)
    return f'{name:13s} {x.shape[0]} ch {x.shape[1] / SR:5.1f} s  {lufs(x if x.shape[0] == 2 else x[0]):6.1f} LUFS  peak {true_peak(x):5.1f}  seam step {seam:4.1f} sigma  {time.time() - t0:.0f} s'


if __name__ == '__main__':
    names = sys.argv[1:] or list(ALL)
    with ProcessPoolExecutor(3) as ex:
        for r in ex.map(make, names):
            print(r, flush=True)
