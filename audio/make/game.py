"""Menus and messages. Small steel sounds and two or three clean notes: the same instrument as the display."""
from synth import *
from exo import field
from robots import ship


def note(r, f, d=0.5, soft=0.4):
    """A struck steel bar, damped: the display's own voice."""
    y = modes(strike(r, soft, 0.08), [f, f * 2.0, f * 2.76, f * 5.4], [d, d * 0.5, d * 0.35, d * 0.15], [1, 0.30, 0.22, 0.06], N(d * 1.4))
    return norm(y)


def latch(r, k=1.0, db=0.0):
    m = Mix(0.12)
    m.add(clicks(r, (0, 0, k), f=1250, ring=0.03), 0)
    m.add(thump(r, 260 * k, 130 * k, 0.008, 0.05, 2), -5)
    return m.x * dB(db)


@sound("ui_move", n=3, role="ui", stereo=True, wav=True)
def ui_move(r, v, s):
    m = Mix(0.1)
    m.add(clang(r, r.near(1700, 0.05), 7, 0.02, 0.1, dur=0.05, dirt=0.1), 0)
    m.add(thump(r, 420, 240, 0.006, 0.03, 1.5), -4)
    return wide(r, m.x, 0.25)


@sound("ui_pick", n=1, role="ui", stereo=True)
def ui_pick(r, v, s):
    m = Mix(0.5)
    m.add(latch(r), 0)
    m.add(latch(r, 0.8), -3, 0.05)
    m.add(note(r, 392, 0.32), -5, 0.004)
    m.add(note(r, 587.3, 0.32), -8, 0.05)
    return wide(r, m.x, 0.3)


@sound("ui_back", n=1, role="ui", stereo=True)
def ui_back(r, v, s):
    m = Mix(0.4)
    m.add(latch(r, 0.85), 0)
    m.add(note(r, 293.7, 0.25), -6, 0.004)
    return wide(r, m.x, 0.3)


@sound("ui_slide", n=3, role="ui", stereo=True, wav=True)
def ui_slide(r, v, s):
    m = Mix(0.05)
    m.add(clang(r, r.near(2300, 0.04), 5, 0.012, 0.08, dur=0.03, dirt=0.1), 0)
    m.add(thump(r, 600, 380, 0.004, 0.02, 1.5), -6)
    return wide(r, m.x, 0.2)


@sound("ui_start", n=1, role="big", stereo=True)
def ui_start(r, v, s):
    """The breech closes and the exo wakes."""
    m = Mix(2.2)
    m.add(latch(r, 0.8), -4)
    at = 0.09
    m.add(shock(r, 1.4, 0.03), -6, at)
    m.add(thump(r, 170, 41, 0.03, 0.8, 4), 0, at)
    m.add(thump(r, 390, 120, 0.02, 0.2, 4), -6, at)
    m.add(clang(r, 300, 24, 0.3, 0.12, dur=0.9), -7, at)
    n = N(1.9)
    x = field(r, n, segx(n, (0, 30), (1.2, 73.4), (1.9, 73.4)), 0.4)
    m.add(norm(sweep_lp(x, curve((0, 120), (1.1, 2600), (1.9, 300)), 2) * seg(n, (0, 0.3), (1.1, 1), (1.9, 0))), -7, at)
    m.add(hiss(r, 0.8, 1500, 9000, 0.02), -17, at + 0.05)
    return wide(r, bass_up(m.x, 0.4), 0.5)


@sound("ui_say", n=2, role="ui", stereo=True)
def ui_say(r, v, s):
    """A line of text arrives: a relay and a breath of static."""
    m = Mix(0.3)
    m.add(clicks(r, (0, 0, 1.4), f=1300, ring=0.02), 0)
    n = N(0.12)
    m.add(norm(noise(r, n, lo=900, hi=3800)) * seg(n, (0, 0), (0.01, 1), (0.12, 0)), -12, 0.01)
    m.add(note(r, 740, 0.12, 0.3), -9, 0.02)
    return wide(r, m.x, 0.3)


@sound("task_new", n=1, role="tick", stereo=True)
def task_new(r, v, s):
    m = Mix(1.2)
    m.add(latch(r, 0.9), -5)
    for f, at, a in ((293.7, 0.0, 0), (440, 0.13, -1), (293.7 * 2, 0.26, -3)):
        m.add(note(r, f, 0.6), a, at)
        m.add(note(r, f / 2, 0.5), a - 7, at)
    return wide(r, tail(r, m.x, 0.7, 4000, 250, 0.01, 0.2), 0.35)


@sound("task_done", n=1, role="hit", stereo=True, tone=None)
def task_done(r, v, s):
    m = Mix(1.6)
    m.add(thump(r, 170, 62, 0.02, 0.35, 3), -2)
    m.add(clang(r, 420, 18, 0.14, 0.1, dur=0.35), -9)
    for f, at, a in ((293.7, 0.0, -2), (440, 0.09, -2), (587.3, 0.18, -1), (880, 0.30, -5)):
        m.add(note(r, f, 0.9), a, at)
    m.add(norm(field(r, N(1.3), np.full(N(1.3), 146.8), 0.2) * bump(N(1.3), 0.25, 1, 1.5)), -15, 0.05)
    return wide(r, tail(r, m.x, 0.9, 4500, 200, 0.01, 0.22), 0.4)


@sound("wave_start", n=1, role="big", stereo=True)
def wave_start(r, v, s):
    """Two drums and a low brass swell: brace."""
    m = Mix(3.0)
    for at, a in ((0, -3), (0.36, 0)):
        m.add(thump(r, 118, 40, 0.05, 0.9, 3.5), a, at)
        m.add(thump(r, 300, 105, 0.03, 0.25, 4), a - 6, at)
        m.add(boom(r, 0.5, 1600, 80, 0.06, 4), a - 6, at)
        m.add(clang(r, 150, 24, 0.3, 0.4, dur=0.7), a - 11, at)
    n = N(2.4)
    x = horn(r, n, [73.4, 110, 146.8], 1.05, 0.05, 0.03, 0.003, ((curve((0, 180), (0.5, 620), (2.4, 200)), 300, 1), (curve((0, 500), (0.5, 1700), (2.4, 500)), 600, 0.6)), 0.1)
    m.add(x * seg(n, (0, 0), (0.35, 1), (1.0, 0.8), (2.4, 0)), -4, 0.36)
    return wide(r, tail(r, bass_up(m.x, 0.4), 1.4, 2200, 90, 0.03, 0.22), 0.45)


@sound("boss_start", n=1, role="huge", stereo=True, tone=None)
def boss_start(r, v, s):
    m = Mix(5.6)
    m.add(ship(r, 4.0, 36.7, 1.1), -2, 0.35)
    for at, a in ((0, 0), (0.62, -2), (2.4, -1)):
        m.add(shock(r, 2.4, 0.06), a - 5, at)
        m.add(thump(r, 96, 27, 0.08, 1.8, 3.5), a, at)
        m.add(thump(r, 260, 82, 0.04, 0.5, 4.5), a - 5, at)
        m.add(boom(r, 1.3, 2200, 55, 0.14, 4), a - 4, at)
        m.add(clang(r, 82, 28, 0.8, 0.5, 0.55, dur=2.0), a - 9, at)
    m.add(groan(r, 3.0, segx(N(3), (0, 18), (3, 44)), 24, 80, 1600, 0.6) * bump(N(3), 2.0), -9, 0.8)
    return wide(r, tail(r, bass_up(m.x, 0.45), 2.4, 1800, 60, 0.05, 0.3, dur=2.0), 0.5)


@sound("win", n=1, role="big", stereo=True)
def win(r, v, s):
    """The dust settles: open fifths, struck and held."""
    m = Mix(5.2)
    m.add(thump(r, 110, 37, 0.06, 1.4, 3.2), 0)
    m.add(clang(r, 147, 26, 0.7, 0.3, 0.5, dur=2.0), -10)
    for f, at, a in ((146.8, 0, 0), (220, 0.16, -1), (293.7, 0.32, -1), (370, 0.52, -2), (440, 0.72, -2), (587.3, 0.98, -1)):
        m.add(note(r, f, 2.2), a - 3, at)
        m.add(note(r, f * 1.003, 1.8), a - 9, at + 0.01)
    n = N(4.6)
    x = horn(r, n, [73.4, 110, 146.8, 220, 293.7], 1.25, 0.03, 0.02, 0.003, ((curve((0, 250), (1.6, 900), (4.6, 260)), 500, 1), (curve((0, 700), (1.6, 2300), (4.6, 600)), 900, 0.45)), 0.2)
    m.add(x * seg(n, (0, 0), (1.3, 1), (2.6, 0.7), (4.6, 0)), -6, 0.2)
    return wide(r, tail(r, bass_up(m.x, 0.3), 2.0, 3200, 120, 0.02, 0.28), 0.5)


@sound("lose", n=1, role="big", stereo=True)
def lose(r, v, s):
    m = Mix(4.4)
    m.add(thump(r, 100, 31, 0.08, 1.8, 3.2), 0)
    m.add(clang(r, 98, 26, 0.7, 0.5, 0.5, dur=2.0), -8)
    for f, at in ((220, 0), (174.6, 0.42), (146.8, 0.84)):
        m.add(note(r, f, 1.8), -4, at)
    n = N(4.0)
    x = horn(r, n, [73.4, 87.3, 110], 1.25, 0.03, 0.02, 0.004, ((curve((0, 700), (4.0, 140)), 300, 1), (curve((0, 1600), (4.0, 400)), 600, 0.4)), 0.15)
    m.add(warp(np.concatenate([x, np.zeros(N(1))]), segx(n, (0, 1.0), (4.0, 0.84)))[:n] * seg(n, (0, 0), (0.3, 1), (2.6, 0.5), (4.0, 0)), -5, 0.1)
    return wide(r, tail(r, bass_up(m.x, 0.35), 1.8, 1800, 80, 0.03, 0.25), 0.45)


@sound("ears_ring", n=1, role="soft", stereo=True)
def ears_ring(r, v, s):
    """After something far too loud."""
    n = N(4.0)
    t = T(n)
    a = np.sin(TAU * 4180 * t) + 0.6 * np.sin(TAU * 4196 * t) + 0.35 * np.sin(TAU * 6270 * t)
    b = np.sin(TAU * 4172 * t) + 0.6 * np.sin(TAU * 4201 * t) + 0.35 * np.sin(TAU * 6251 * t)
    e = seg(n, (0, 0), (0.05, 1), (1.0, 0.55), (4.0, 0)) ** 1.6
    return np.stack([a * e, b * e]) * 0.2
