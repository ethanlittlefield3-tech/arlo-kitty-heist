"""The band: a building site and a brass section. Each function returns one sound as a numpy array (mono unless it says stereo)."""
from functools import lru_cache

import numpy as np
from scipy import signal

from kit import (SR, adsr, biquad, bp, db, drive, fade, filt, hp, hz, lp, noise, peak, pulse, rng, saw, sine, slow,
                 sweep, tt)


# ---------------------------------------------------------------- struck things

def modes(freqs, amps, taus, seconds, seed, spread=0.0015):
    """Ringing solid: every mode is a pair a hair apart, so it beats like real steel."""
    t = tt(seconds)
    r = rng(seed)
    y = np.zeros_like(t)
    for f, a, tau in zip(freqs, amps, taus):
        if f > SR * 0.45:
            continue
        d = 1 + r.normal() * spread
        env = np.exp(-t / tau)
        y += a * env * (0.7 * np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) +
                        0.4 * np.sin(2 * np.pi * f * d * t + r.uniform(0, 6.28)))
    return y


BAR_RATIOS = np.array([1.0, 2.756, 5.404, 8.933, 13.34, 18.64, 24.81])      # a free steel bar
DRUM_RATIOS = np.array([1.0, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 4.06])


PIPE = np.array([146.8, 220.0, 349.2, 523.3, 790.0, 1187.0, 1764.0, 2630.0])       # the hollow steel pile itself, near D


@lru_cache(None)
def pile(vel=1.0, var=0, hiss=False, deep=1.0):
    """The kick: a pile driver. The hollow pile rings (this is what a laptop plays), the ground thumps, steam goes."""
    r = rng('pile', var)
    t = tt(0.75)
    f = 55 + 80 * np.exp(-t / 0.032) + 330 * np.exp(-t / 0.006)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.135) * (1 - np.exp(-t / 0.0008))
    knock = np.sin(2 * np.pi * np.cumsum(110 + 150 * np.exp(-t / 0.014)) / SR) * np.exp(-t / 0.07)
    y = drive(0.72 * deep * body + 0.8 * knock, 2.4)
    ring_ = modes(PIPE * r.uniform(.992, 1.008, 8), [.30, .55, .55, .5, .42, .34, .22, .12],
                  np.array([.10, .10, .085, .06, .048, .036, .026, .017]) * (.7 + .3 * vel), 0.5, ('pipe', var), 0.004)
    click = bp(noise(len(t), ('click', var)), 2600, 0.5) * np.exp(-t / 0.004)
    y[:len(ring_)] += 0.62 * vel ** .5 * np.tanh(ring_ * 1.2)
    y += 0.34 * click * vel
    if hiss:
        h = bp(noise(len(t), ('hiss', var)), 6800, 0.6)
        y += 0.085 * h * np.clip((t - 0.07) / 0.03, 0, 1) * np.exp(-np.maximum(t - 0.1, 0) / 0.14)
    return fade(np.tanh(y * .8) * 1.15 * vel, 0.0003, 0.05)


@lru_cache(None)
def drum(f0=66.0, vel=1.0, var=0, tau=0.55):
    """A drum the size of a water tank."""
    r = rng('drum', var, f0)
    t = tt(2.0)
    bend = 1 + 0.35 * np.exp(-t / 0.03) * vel
    y = np.zeros_like(t)
    for i, k in enumerate(DRUM_RATIOS):
        a = [1, .62, .5, .3, .33, .2, .2, .12, .1][i] * r.uniform(0.8, 1.2)
        y += a * np.exp(-t / (tau / (1 + 0.55 * i))) * np.sin(2 * np.pi * np.cumsum(f0 * k * bend) / SR + r.uniform(0, 1))
    slap = bp(noise(len(t), ('slap', var)), 780, 0.7) * np.exp(-t / 0.024) + \
        0.6 * bp(noise(len(t), ('slap2', var)), 2100, 0.8) * np.exp(-t / 0.009)
    y = drive(hp(y, 70, .6) * 0.62 + slap * 0.85 * vel, 2.1)
    return fade(y * vel, 0.0005, 0.1)


@lru_cache(None)
def slab(vel=1.0, var=0):
    """The snare: a concrete slab cracking. A hard front, a short body, grit falling off."""
    r = rng('slab', var)
    t = tt(0.62)
    n = noise(len(t), ('slab', var))
    y = np.zeros_like(t)
    for f, q, a, tau in ((196, 5, 1.1, .055), (342, 5, 1.2, .05), (610, 4, 1.0, .045), (1080, 3, .95, .04),
                         (1900, 2.2, .75, .032), (3300, 1.6, .5, .024), (6200, 1.1, .32, .016)):
        y += a * bp(n, f * r.uniform(.96, 1.04), q) * np.exp(-t / tau)
    thump = np.sin(2 * np.pi * np.cumsum(168 + 120 * np.exp(-t / 0.01)) / SR) * np.exp(-t / 0.06)
    grit = np.zeros_like(t)
    for _ in range(int(70 * vel) + 20):
        i = int(min(r.exponential(0.09), 0.5) * SR) + int(0.008 * SR)
        L = int(r.uniform(0.001, 0.005) * SR)
        if i + L < len(t):
            grit[i:i + L] += r.normal() * np.hanning(L) * np.exp(-i / SR / 0.13)
    grit = bp(grit * n, 2600, 0.6)
    y = drive(0.5 * y + 0.7 * thump, 2.4) + 0.4 * grit
    return fade(y * vel, 0.0002, 0.05)


@lru_cache(None)
def beam(note, vel=1.0, var=0, ring=1.6, bright=1.0):
    """A hammer on a hung steel beam, tuned."""
    f = hz(note)
    r = rng('beam', note, var)
    # a free bar's own partials, but the second one held back and a clean double octave let through, so it reads as a note
    k = np.array([1.0, 2.0, 2.756, 4.0, 5.404, 8.933, 13.34, 18.64])
    a = np.array([1.0, .22, .26 * bright, .5 * bright, .34 * bright, .3 * bright, .18 * bright, .08 * bright]) * r.uniform(.8, 1.2, 8)
    tau = ring * np.array([1.0, .7, .3, .42, .2, .12, .07, .05])
    y = modes(f * k, a, tau, min(ring * 3.2, 5.0), ('beam', note, var), 0.0012)
    # the hum an octave down that a long beam has
    t = tt(len(y) / SR)
    y += 0.3 * np.exp(-t / (ring * .8)) * np.sin(2 * np.pi * f / 2 * t)
    hit = bp(noise(len(y), ('beamhit', var)), 3200, 0.7) * np.exp(-t / 0.004)
    y = np.tanh((y * 0.34 + 0.3 * hit) * (0.8 + 0.5 * vel)) * vel
    return fade(y, 0.0004, 0.2)


@lru_cache(None)
def tick(var=0, vel=1.0, pitch=1.0):
    """A small hammer on rebar: the hat."""
    r = rng('tick', var)
    f = np.array([2350, 3910, 5480, 7730, 10400]) * pitch * r.uniform(.985, 1.015, 5)
    y = modes(f, np.array([.7, .8, .55, .35, .2]) * r.uniform(.6, 1.3, 5), np.array([.035, .026, .02, .012, .008]), 0.16, ('t', var))
    t = tt(0.16)
    y += 0.7 * hp(noise(len(t), ('tn', var)), 5000) * np.exp(-t / 0.003)
    return fade(y * 0.3 * vel, 0.0001, 0.02)


@lru_cache(None)
def chain(var=0, vel=1.0, long=1.0):
    """A chain picked up and dropped: the shaker."""
    r = rng('chain', var)
    n = int(0.3 * long * SR)
    y = np.zeros(n + 6000)
    for _ in range(int(16 * long)):
        i = int(np.clip(r.gamma(2.0, 0.022 * long), 0, 0.28 * long) * SR)
        s = tick(int(r.integers(0, 40)), 1.0, r.uniform(0.75, 1.5))
        y[i:i + len(s)] += (s * r.uniform(.2, .8))[:len(y) - i]
    return fade(hp(y, 2500) * 0.55 * vel, 0.001, 0.03)


@lru_cache(None)
def gravel(var=0, vel=1.0, dur=0.2):
    """A shovel into gravel: the brush."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    r = rng('gravel', var)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.4 * (0.35 + 0.65 * np.repeat(r.uniform(0, 1, n // 160 + 1) ** 2, 160)[:n])
    y = bp(noise(n, ('gr', var)), 2100, 0.55) * env
    return fade(y * 0.4 * vel, 0.003, 0.01)


@lru_cache(None)
def steam(dur=0.35, var=0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = bp(noise(n, ('steam', var)), 7200, 0.5) * np.clip(t / 0.02, 0, 1) * np.exp(-t / (dur * 0.42))
    return fade(y * 0.24, 0.002, 0.03)


@lru_cache(None)
def wrench(dur, var=0, up=False):
    """An impact wrench: a fast steel rattle with its motor under it. For fills."""
    n = int(dur * SR)
    y = np.zeros(n + 9000)
    t = 0.0
    r = rng('wrench', var)
    k = 0
    while t < dur - 0.01:
        x = t / dur
        rate = 21 + 9 * (x if up else 1 - x)
        s = tick(k % 13, 1.0, (0.62 + 0.25 * (x if up else 0)) * r.uniform(.98, 1.02))
        i = int(t * SR)
        g = 0.75 + 0.25 * np.sin(np.pi * x)
        y[i:i + len(s)] += s * g * 1.3
        b = slab(0.5, k % 5)[:2600] * np.linspace(1, 0, 2600) ** 2
        y[i:i + 2600] += b * 0.2 * g
        t += 1 / rate
        k += 1
    m = np.arange(n) / SR
    f = 146.83 * (1 + 0.5 * (m / dur if up else 1 - m / dur))
    motor = sweep(saw(f, n), np.full(n, 900.0), 1.2) * np.sin(np.pi * np.clip(m / dur, 0, 1)) ** .5
    y[:n] += 0.12 * motor
    return fade(y * 0.8, 0.002, 0.05)


@lru_cache(None)
def dropped_steel(var=0, vel=1.0):
    """A load of pipes let go: the crash cymbal."""
    r = rng('crash', var)
    n = int(3.2 * SR)
    y = np.zeros(n)
    base = [hz(x) for x in ('D4', 'F4', 'A4', 'C5', 'E5', 'G4')]
    for k in range(26):
        i = int(min(r.gamma(1.2, 0.07), 0.7) * SR) if k else 0
        f = base[int(r.integers(0, 6))] * r.choice([1, 2, 0.5, 1.5])
        m = modes(f * BAR_RATIOS[:6], np.array([.5, .8, .8, .6, .4, .25]) * r.uniform(.5, 1.2, 6),
                  np.array([.5, .5, .42, .3, .2, .12]) * r.uniform(.5, 1.6), 1.8, ('cr', var, k), 0.002)
        g = np.exp(-i / SR / 0.3) * r.uniform(.4, 1)
        y[i:i + len(m)] += (m * g)[:n - i]
    t = np.arange(n) / SR
    wash = bp(noise(n, ('wash', var)), 5200, 0.45) * np.exp(-t / 0.42)
    y = np.tanh(0.13 * y + 0.16 * wash)
    return fade(y * vel, 0.0005, 0.4)


@lru_cache(None)
def giant_step(var=0, vel=1.0):
    """The Landlord puts a foot down: ground, then the street answering."""
    r = rng('giant', var)
    t = tt(3.0)
    f = 36.7 + 60 * np.exp(-t / 0.05) + 200 * np.exp(-t / 0.009)
    b = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.26) * (1 - np.exp(-t / 0.001))
    k = np.sin(2 * np.pi * np.cumsum(73.4 + 110 * np.exp(-t / 0.04)) / SR) * np.exp(-t / 0.17)
    y = drive(0.75 * b + 1.0 * k, 3.2)
    hitn = bp(noise(len(t), ('gst', var)), 420, 0.5) * np.exp(-t / 0.05) + .5 * bp(noise(len(t), ('gst2', var)), 1500, .6) * np.exp(-t / .02)
    y += 0.55 * np.tanh(hitn)
    y += 0.5 * drum(58.0, 1.0, var + 20, 0.8)[:len(t)].copy() if len(t) <= len(drum(58.0, 1.0, var + 20, 0.8)) else \
        0.5 * np.pad(drum(58.0, 1.0, var + 20, 0.8), (0, len(t) - len(drum(58.0, 1.0, var + 20, 0.8))))
    rubble = np.zeros_like(t)
    for _ in range(110):
        i = int((0.05 + r.exponential(0.32)) * SR)
        L = int(r.uniform(0.002, 0.014) * SR)
        if i + L < len(t):
            rubble[i:i + L] += r.normal() * np.hanning(L) * np.exp(-i / SR / 0.5)
    rubble = bp(rubble * noise(len(t), ('rub', var)), 1100, 0.5)
    groan = modes([73.4, 146.8 * 1.01, 221, 311, 440], [.5, .5, .3, .2, .1], [.9, .7, .5, .4, .3], 3.0, ('gro', var), 0.004)
    y = y + 0.55 * rubble + 0.2 * groan
    return fade(y * vel, 0.0005, 0.4)


# ---------------------------------------------------------------- strings and bars that play notes

@lru_cache(None)
def cable(note, dur=0.5, vel=1.0, damp=0.35, var=0, ring=1.8):
    """A steel cable, plucked. damp 0 bright .. 1 dull."""
    f = hz(note)
    period = SR / f
    d = damp * 0.5
    N = int(period - 1.0 - 1e-6)
    fr = period - 1.0 - N
    # loop: damping [d/2, 1-d, d/2] (one sample of delay) and a linear fraction
    c = np.convolve([d / 2, 1 - d, d / 2], [1 - fr, fr])
    g = 10 ** (-3 * period / SR / ring)
    n = int((dur + min(ring, 1.4)) * SR)
    r = rng('cable', note, var)
    ex = np.zeros(n)
    L = N + 2
    burst = r.uniform(-1, 1, L)
    burst = lp(burst, 900 + 5200 * vel, 0.6)
    # pluck position: a notch
    p = max(int(L * 0.13), 1)
    ex[:L] += burst
    ex[p:p + L] -= burst * 0.8
    a = np.zeros(N + 5)
    a[0] = 1
    a[N:N + 4] -= g * c
    y = signal.lfilter([1.0], a, ex)
    # a cable also has the stiff zing on top
    t = np.arange(n) / SR
    y /= np.max(np.abs(y)) + 1e-9
    y += 0.12 * vel * np.exp(-t / 0.02) * np.sin(2 * np.pi * (f * 7.3 + 900 * np.exp(-t / .006)) * t)
    y = peak(y, 420, 3.0, 1.0)
    y = peak(y, 1500, 2.0, 1.2)
    env = np.ones(n)
    k = int(dur * SR)
    env[k:] = np.exp(-(np.arange(n - k) / SR) / 0.11)
    y = np.tanh(y * env * 1.1)
    return fade(y * vel * 0.6, 0.0005, 0.03)


def bass(note, dur, vel=1.0, bright=1.0, var=0, slide=None):
    """The pulse: saw and square through a closing filter into a hot amplifier. Loud between 80 and 700 Hz so small speakers carry it."""
    n = int(dur * SR)
    f0 = hz(note)
    e = adsr(n, 0.004, 0.16, 0.62, 0.05)
    m = len(e)
    t = np.arange(m) / SR
    f = np.full(m, f0)
    if slide is not None:
        f = f0 + (hz(slide) - f0) * np.exp(-t / 0.035)
    r = rng('bass', note, var)
    x = 0.55 * saw(f * 1.0015, m, r.uniform()) + 0.45 * saw(f * 0.9985, m, r.uniform()) + 0.35 * pulse(f * 2, m, 0.42, r.uniform())
    cut = 140 + (380 + 1500 * bright * vel) * np.exp(-t / 0.11) + 260 * bright
    y = sweep(x, cut, 1.1, times=1)
    y = sweep(y, cut * 1.6, 0.7)
    sub = np.sin(2 * np.pi * np.cumsum(f) / SR)
    y = drive(y * 0.9 * e + 0.3 * sub * e, 2.8)
    grit = drive(bp(y, 520, 0.7) * 1.5, 3.0)
    y = lp(0.8 * y + 0.55 * grit, 3400, 0.6)
    return fade(y * vel * 0.62, 0.001, 0.006)


def brass(note, dur, vel=0.8, var=0, attack=0.07, dark=0.0, growl=0.0, vib=0.0, rel=0.22, voices=6):
    """Low brass: a stack of saws whose filter opens with the breath. Stereo."""
    n = int(dur * SR)
    f0 = hz(note)
    r = rng('brass', note, var, dur)
    e = adsr(n, attack, 0.5, 0.78, rel, 2.2)
    m = len(e)
    t = np.arange(m) / SR
    swell = 1 + 0.12 * np.sin(np.pi * np.clip(t / max(dur, .1), 0, 1))
    e = e * swell
    out = np.zeros((2, m))
    scoop = -0.35 * np.exp(-t / 0.045)
    vibr = vib * 0.12 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.35) / 0.5, 0, 1)
    for v in range(voices):
        cents = np.linspace(-9, 9, voices)[v] + r.normal() * 1.5
        drift = 0.02 * np.sin(2 * np.pi * r.uniform(.1, .5) * t + r.uniform(0, 6))
        f = f0 * 2 ** ((scoop + vibr + drift + cents / 100) / 12)
        s = saw(f, m, r.uniform())
        p = np.linspace(-0.8, 0.8, voices)[v]
        a = (p + 1) * np.pi / 4
        out[0] += s * np.cos(a)
        out[1] += s * np.sin(a)
    out /= voices ** 0.5
    fall = (1 - 0.65 * dark)
    cut = 160 + f0 * 0.8 + (3000 * vel ** 1.5 * fall) * e ** 1.6
    br = noise(m, ('breath', var, note))
    y = np.empty_like(out)
    for c in range(2):
        s = sweep(out[c], cut, 0.75)
        s = sweep(s, cut * 1.25, 0.7)
        s = s * e
        if growl:
            s = s * (1 - growl * 0.5 * (1 + np.sin(2 * np.pi * (27 + 2 * np.sin(t * 1.3)) * t)))
        s = drive(s * 0.9, 1.5 + vel)
        s = peak(s, 520, 3.5, 1.1)
        s = peak(s, 1250, 2.0, 1.3)
        s = s + 0.02 * vel * bp(br, 1400, 0.6) * e * np.exp(-t / 0.12)
        y[c] = s
    return fade(y * vel * 0.5, 0.002, 0.01)


def horn(notes=('D2', 'A2'), dur=2.4, vel=1.0, var=0):
    """A ship's horn, or whatever the Landlord has instead of a voice. Stereo."""
    n = int(dur * SR)
    e = adsr(n, 0.16, 0.6, 0.9, 0.55, 1.6)
    m = len(e)
    t = np.arange(m) / SR
    out = np.zeros((2, m))
    r = rng('horn', var)
    for i, nt in enumerate(notes):
        f0 = hz(nt)
        for v in range(3):
            bend = -1.1 * np.exp(-t / 0.09) - 0.9 * np.clip((t - dur) / 0.55, 0, 1) ** 2
            f = f0 * 2 ** ((bend + r.normal() * 0.05 + 0.03 * np.sin(2 * np.pi * r.uniform(.3, 1.1) * t)) / 12)
            s = 0.7 * pulse(f, m, 0.23, r.uniform()) + 0.4 * saw(f * 1.002, m, r.uniform())
            p = [-0.6, 0.0, 0.6][v] * (1 if i % 2 == 0 else -1)
            a = (p + 1) * np.pi / 4
            out[0] += s * np.cos(a) / len(notes)
            out[1] += s * np.sin(a) / len(notes)
    air = bp(noise(m, ('air', var)), 520, 0.6) * 0.22
    y = np.empty_like(out)
    for c in range(2):
        s = sweep(out[c], 260 + 1300 * e ** 2 * vel, 0.9)
        s = lp(s, 2200, 0.6) + air
        s = drive(s * e, 2.2)
        s = peak(s, 330, 4, 1.2)
        s = peak(s, 760, 3, 1.4)
        y[c] = s
    return fade(y * vel * 0.55, 0.004, 0.02)


def pad(notes, dur, vel=0.6, var=0, attack=1.1, rel=1.9, cut=900.0, air=0.35):
    """The golden hour: a wide warm bank of voices. Stereo."""
    n = int(dur * SR)
    e = adsr(n, attack, 1.0, 0.9, rel, 1.5)
    m = len(e)
    t = np.arange(m) / SR
    out = np.zeros((2, m))
    r = rng('pad', var, *notes)
    for nt in notes:
        f0 = hz(nt)
        for v in range(4):
            c = np.array([-11, -4, 4, 11])[v] + r.normal() * 1.5
            f = f0 * 2 ** ((c / 100 + 0.035 * np.sin(2 * np.pi * r.uniform(.08, .3) * t + r.uniform(0, 6))) / 12)
            s = saw(f, m, r.uniform())
            p = [-0.95, 0.45, -0.45, 0.95][v]
            a = (p + 1) * np.pi / 4
            out[0] += s * np.cos(a)
            out[1] += s * np.sin(a)
    out /= (len(notes) * 4) ** 0.5
    y = np.empty_like(out)
    lfo = 1 + 0.3 * np.sin(2 * np.pi * 0.11 * t + r.uniform(0, 6))
    for c in range(2):
        s = sweep(out[c], cut * lfo * (0.55 + 0.45 * e), 0.7, block=128)
        s = lp(s, cut * 2.2, 0.6)
        y[c] = s * e
    if air:
        for k, nt in enumerate(notes[-2:]):
            f = hz(nt) * 2
            sh = np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * 0.21 * t)) * (0.5 + 0.5 * np.sin(2 * np.pi * (0.13 + .05 * k) * t))
            y[k % 2] += air * 0.10 * sh * e
            y[1 - k % 2] += air * 0.05 * sh * e
    return fade(y * vel * 0.42, 0.01, 0.05)


def bowed(note, dur, vel=0.7, var=0, attack=0.35, rel=0.9, glass=0.5):
    """A bow drawn along a steel edge: harmonics that swell in and out by themselves, and the grain of the bow. Stereo."""
    n = int(dur * SR)
    e = adsr(n, attack, 0.8, 0.88, rel, 1.7)
    m = len(e)
    t = np.arange(m) / SR
    f0 = hz(note)
    r = rng('bowed', note, var)
    out = np.zeros((2, m))
    parts = [(1, 1.0), (2, .55), (3, .42), (4, .2), (5, .16), (2.756, .22 * glass), (5.404, .18 * glass), (8.933, .08 * glass), (6, .1), (7, .06)]
    wob = 0.05 * np.sin(2 * np.pi * 4.6 * t + 1) * np.clip((t - .4) / .8, 0, 1)
    ph = 2 * np.pi * np.cumsum(f0 * 2 ** ((wob - 0.25 * np.exp(-t / 0.07)) / 12)) / SR
    for k, a in parts:
        if f0 * k > 11000:
            continue
        am = np.interp(t, np.linspace(0, t[-1], max(int(t[-1] * 3), 3)), r.uniform(.45, 1.1, max(int(t[-1] * 3), 3)))
        s = a * am * np.sin(ph * k + r.uniform(0, 6.28))
        p = r.uniform(-.7, .7)
        out[0] += s * np.cos((p + 1) * np.pi / 4)
        out[1] += s * np.sin((p + 1) * np.pi / 4)
    grain = bp(noise(m, ('grain', note, var)), min(f0 * 4, 3000), 1.2) * (0.6 + 0.4 * np.sin(ph) ** 2)
    out += 0.05 * grain
    out = np.tanh(out * 0.6)
    return fade(out * e * vel * 0.55, 0.004, 0.02)


def rise(dur, seed=0, lo=300.0, hi=5200.0):
    """A swell into a bar line: scraped steel and air. Stereo."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = t / dur
    out = []
    for c in range(2):
        w = noise(n, ('rise', seed, c))
        y = sweep(w, lo * (hi / lo) ** x, 1.6, 'bp')
        out.append(y * x ** 2.2)
    out = np.stack(out)
    f = 146.83 * 2 ** (x ** 2)
    s = sweep(saw(f, n) + saw(f * 1.007, n), 300 + 2600 * x ** 2, 1.0) * x ** 2.5
    out = out * 0.5 + 0.12 * s
    return fade(out, 0.01, 0.01)
