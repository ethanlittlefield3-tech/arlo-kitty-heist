"""Tether, gravity puck, resonator, magnet palm, and the wrecking ball."""
from synth import *
from exo import cable_break, field, strain, heel


@sound("tether_fire", n=3, role="hit", stereo=True, tone="steel")
def tether_fire(r, v, s):
    """A harpoon: a hard cough of air, then the line singing after it."""
    m = Mix(0.8)
    m.add(shock(r, 0.9, 0.02), -3)
    m.add(thump(r, r.near(310), 92, 0.016, 0.15, 3.5), 0)
    m.add(thump(r, 140, 58, 0.02, 0.2, 3), -4)
    m.add(clang(r, r.near(820), 14, 0.06, 0.08, dur=0.16), -9)
    m.add(hiss(r, 0.18, 1800, 10000), -10, 0.002)
    m.add(zing(r, 0.75, 420, 9500, 0.024, 5, 0.05, 0.66), -9, 0.015)
    m.add(whoosh(r, 0.45, ((0, 2600), (0.3, 4200), (1, 1500)), 3, 0.12), -13, 0.01)
    return wide(r, m.x, 0.4)


def pluck(r, f0, ring=1.0, stiff=0.0006, dur=1.2, bright=0.8):
    """A thick taut cable plucked."""
    k = np.arange(1, 22)
    f = f0 * k * np.sqrt(1 + stiff * k * k)
    a = np.abs(np.sin(np.pi * k * 0.21)) / k ** bright
    return norm(modes(strike(r, 0.5, 0.3), f, lambda q: ring * (f0 / q) ** 0.45, a, N(dur)))


@sound("tether_link", n=3, role="hit", tone="steel")
def tether_link(r, v, s):
    m = Mix(1.2)
    m.add(clang(r, r.near(540), 18, 0.12, 0.08, dur=0.3), -4)
    m.add(clicks(r, (0, 0, 1), (0.03, -3, 1.3), f=1500, ring=0.035), -8, 0.03)
    m.add(thump(r, 200, 70, 0.014, 0.16, 3), -3)
    y = pluck(r, r.near(98, 0.05), 0.9)
    m.add(warp(y, 1 + 0.5 * (1 - np.exp(-T(N(0.75)) / 0.09))), -3, 0.05)   # the line is pulled tight: its note climbs
    m.add(zing(r, 0.6, 500, 9000, 0.016, 4, 0.05, 0.6), -14, 0.05)
    return m.x


@sound("tether_snap", n=2, role="hit", tone="steel")
def tether_snap(r, v, s):
    m = Mix(1.2)
    cable_break(r, m, 1.2)
    y = pluck(r, 130, 0.8)
    m.add(warp(y, np.exp(-T(N(0.9)) / 0.35) + 0.25), -7, 0.004)
    return m.x


@sound("puck_throw", n=2, role="soft", stereo=True, tone="gust")
def puck_throw(r, v, s):
    m = Mix(0.6)
    m.add(clicks(r, (0, 0, 1), f=1200, ring=0.04), -6)
    m.add(whoosh(r, 0.42, ((0, 400), (0.35, 1500), (1, 420)), 1.5, 0.3), 0)
    n = N(0.5)
    m.add(norm(np.sin(phase(segx(n, (0, 90), (0.5, 175)))) * np.sin(TAU * 21 * T(n)) ** 2 * bump(n, 0.15)), -9)
    return wide(r, m.x, 0.4)


@sound("puck_land", n=2, role="hit", tone="field")
def puck_land(r, v, s):
    m = Mix(0.9)
    m.add(thump(r, 190, 56, 0.02, 0.24, 3.5), 0)
    m.add(clang(r, r.near(380), 18, 0.12, 0.12, dur=0.3), -5)
    for k in range(3):                                                    # it arms: three falling notes
        n = N(0.12)
        f = 520 / 1.5 ** k
        m.add(lp(np.tanh(2 * np.sin(phase(np.full(n, f)))) * seg(n, (0, 0), (0.006, 1), (0.09, 0.6), (0.12, 0)), 2600), -18, 0.12 + 0.1 * k)
    return m.x


def wobble(r, n, f0, f1, rate0, rate1, dirt=2.5):
    """Bass that breathes: you feel the rate more than the note."""
    t = T(n)
    end = n / SR
    f = segx(n, (0, f0), (end, f1))
    ph = phase(f)
    w = phase(segx(n, (0, rate0), (end, rate1)))
    x = np.sin(ph) + 0.7 * np.sin(2 * ph + 0.6 * np.sin(w)) + 0.5 * np.sin(3 * ph) + 0.3 * np.sin(5 * ph)
    x = drive(x * (0.35 + 0.65 * (0.5 - 0.5 * np.cos(w))), dirt)
    lo = 0.5 - 0.5 * np.cos(w)
    grid = lambda q: np.interp(q, t, lo)
    return norm(sweep_lp(x, lambda q: 130 + 900 * grid(q) ** 2, 2))


@sound("puck_pull", n=2, role="big", tone="field")
def puck_pull(r, v, s):
    """The street breathes in: a swell heard backwards, then the floor drops."""
    m = Mix(1.9)
    n = N(1.8)
    m.add(thump(r, 60, 105, 0.12, 0.35, 3), -7)
    x = whoosh(r, 0.5, ((0, 140), (0.7, 900), (1, 3000)), 0.9, 0.92, 2.2, 0.5, -3)
    m.add(x, -5)
    src = clang(r, 170, 26, 0.5, 0.2, dur=0.6) + 0.6 * rubble(r, 0.6, 500, 0.3)
    m.add(swell_into(src, r, 0.46, 0.9, 3000), -7, 0.02)
    at = 0.46
    m.add(thump(r, 128, 31, 0.07, 1.0, 3.5), 0, at)
    m.add(thump(r, 300, 96, 0.04, 0.35, 4), -7, at)
    m.add(wobble(r, N(1.3), 47, 38, 7.5, 3.5) * ad(N(1.3), 0.02, 2.0), -3, at)
    m.add(boom(r, 0.6, 900, 70, 0.1, 3, att=0.004), -10, at)
    m.add(rubble(r, 0.9, 260, 0.2, 0.4, hi=0.7), -19, 0.2)
    return bass_up(m.x, 0.45)


@sound("puck_push", n=2, role="huge", tone="field")
def puck_push(r, v, s):
    m = Mix(1.7)
    m.add(shock(r, 2.4, 0.05), 0)
    n = N(1.4)
    m.add(thump(r, 150, 28, 0.09, 1.3, 3.5), 0)
    m.add(thump(r, 420, 105, 0.045, 0.4, 4), -5)
    m.add(boom(r, 0.7, 5200, 90, 0.08, 4), -5)
    m.add(whoosh(r, 1.1, ((0, 3800), (0.2, 1100), (1, 120)), 0.8, 0.06, 1, 1.3), -4)
    m.add(drive(np.sin(phase(segx(n, (0, 260), (0.2, 88), (1.4, 33)))) * ad(n, 0.002, 1.3), 5), -5)
    m.add(rubble(r, 1.2, 420, 0.3, 0.3), -12, 0.05)
    return street(r, bass_up(drive(m.x, 1.3), 0.45), 0.15)


@sound("puck_end", n=1, role="soft", tone="field")
def puck_end(r, v, s):
    m = Mix(1.0)
    n = N(0.7)
    m.add(wobble(r, n, 60, 24, 9, 2) * seg(n, (0, 1), (0.7, 0)), 0)
    m.add(arc(r, 0.4, 60) * np.linspace(1, 0, N(0.4)), -14)
    m.add(clang(r, 420, 14, 0.07, 0.15, dur=0.2), -9, 0.55)
    m.add(thump(r, 170, 74, 0.012, 0.1, 2.5), -6, 0.55)
    return m.x


@sound("puck_field", role="loop", loop=True, tone="engine")
def puck_field(r, v, s):
    n = LN(4.0)
    t = T(n)
    ph = phase(np.full(n, 41.0), True)
    w = phase(np.full(n, 3.0), True)
    lo = 0.5 - 0.5 * np.cos(w)
    x = np.sin(ph) + 0.8 * np.sin(2 * ph + 0.8 * np.sin(w)) + 0.6 * np.sin(3 * ph) + 0.35 * np.sin(5 * ph) + 0.2 * np.sin(7 * ph)
    x = drive(x * (0.35 + 0.65 * lo), 3)
    x = sweep_lp(x, lambda q: 140 + 800 * np.interp(np.mod(q, n / SR), t, lo) ** 2, 2, True)
    air = sweep_bp(noise(r, n, lo=80, tilt=-3), lambda q: 380 + 260 * np.sin(TAU * 3 * q / (n / SR) + 1.2), 1.4, True)
    x = x / rms(x) + 0.35 * air / rms(air) + 0.3 * grains(r, n, 26, "stone", 0.15, 0, 0.6, loop=True)
    return x


@sound("resonator_stick", n=2, role="hit", tone="steel")
def resonator_stick(r, v, s):
    m = Mix(0.8)
    m.add(clang(r, r.near(620), 16, 0.08, 0.08, dur=0.2), -3)
    m.add(thump(r, 210, 76, 0.014, 0.14, 3), -1)
    m.add(clicks(r, (0, 0, 0.9), (0.035, -2, 1.15), (0.07, -3, 1.3), f=1300, ring=0.03), -7, 0.05)
    n = N(0.5)
    x = np.sin(phase(segx(n, (0, 180), (0.5, 247)))) * (0.5 + 0.5 * np.sin(phase(segx(n, (0, 6), (0.5, 22)))))
    m.add(drive(x, 3) * bump(n, 0.35, 1.5, 0.6), -11, 0.16)
    return m.x


@sound("resonator_pulse", n=2, role="hit", sets=("s", "m", "l"), tone="field")
def resonator_pulse(r, v, s):
    """Two notes a hair apart beat against each other, and what they stand on starts to rattle."""
    k = {"s": 0, "m": 1, "l": 2}[s]
    d = 0.75
    n = N(d)
    f = [98, 123.5, 164.8][k]
    gap = [9, 14, 22][k]
    ph = T(n) * TAU
    a = np.sin(ph * f) + np.sin(ph * (f + gap)) + 0.5 * np.sin(ph * f * 2.01) + 0.5 * np.sin(ph * (f * 2 + gap * 1.5)) + 0.3 * np.sin(ph * f * 4.02)
    m = Mix(d)
    m.add(drive(a, [1.5, 2.5, 4.0][k]) * seg(n, (0, 0), (0.012, 1), (0.3, 0.7), (d, 0)), 0)
    m.add(thump(r, 150, 52, 0.02, 0.3, 3), -3 + k)
    beat = (0.5 + 0.5 * np.cos(ph * gap)) ** 3
    chatter = grains(r, n, [160, 420, 900][k], "stone", [0.12, 0.2, 0.3][k]) + 0.5 * grains(r, n, [60, 140, 260][k], "metal", 0.15, 0, 0.7)
    m.add(norm(chatter * beat) * seg(n, (0, 0.6), (0.1, 1), (d, 0)), [-15, -9, -5][k])
    if k == 2:
        m.add(groan(r, d, 60, 14, 150, 1800, 0.2) * bump(n, 0.2), -10)
    return m.x


@sound("resonator_break", n=2, role="huge")
def resonator_break(r, v, s):
    m = Mix(2.2)
    m.add(shock(r, 1.4, 0.04), 0)
    for k in range(6):
        m.add(snap(r, r.u(2, 7), 900, 8000), -4 - k, 0.0 + 0.016 * k * r.u(0.7, 1.4))
    m.add(thump(r, 170, 36, 0.05, 0.9, 4), 0)
    m.add(thump(r, 380, 120, 0.02, 0.25, 4), -5)
    m.add(boom(r, 0.6, 4200, 100, 0.06, 4), -5)
    n = N(0.6)
    ph = T(n) * TAU
    m.add(drive(np.sin(ph * 247) + np.sin(ph * 275) + np.sin(ph * 494), 4) * ad(n, 0.001, 0.5), -11)
    m.add(rubble(r, 1.9, 800, 0.4, 0.45), -6, 0.03)
    return street(r, bass_up(m.x, 0.45), 0.12)


@sound("resonator_hum", role="loop", loop=True)
def resonator_hum(r, v, s):
    n = LN(3.0)
    ph = phase(np.full(n, 110.0), True)
    cyc = ph[-1] / TAU
    b = (cyc + round(8 * n / SR)) / cyc
    b2 = (2 * cyc + round(13 * n / SR)) / cyc
    x = drive(np.sin(ph) + np.sin(ph * b) + 0.6 * np.sin(2 * ph) + 0.6 * np.sin(ph * b2) + 0.3 * np.sin(4 * ph), 2.2)
    beat = (0.5 + 0.5 * np.cos(ph * (b - 1))) ** 2
    y = grains(r, n, 130, "stone", 0.12, 0, 0.6, loop=True) + 0.6 * grains(r, n, 50, "metal", 0.12, 0, 0.6, loop=True)
    return x / rms(x) + 0.55 * y / rms(y) * beat


def coil(r, n, f=50.0, loop=False):
    """A big electromagnet: mains hum you can lean on."""
    ph = phase(np.full(n, f) if not isinstance(f, np.ndarray) else f, loop)
    x = np.sin(ph) + 0.9 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.6 * np.sin(4 * ph) + 0.3 * np.sin(6 * ph) + 0.25 * np.sin(8 * ph) + 0.12 * np.sin(12 * ph) + 0.08 * np.sin(16 * ph)
    return drive(x, 1.8)


@sound("magnet_on", n=2, role="soft", stereo=True, tone="field")
def magnet_on(r, v, s):
    m = Mix(0.7)
    m.add(clicks(r, (0, 0, 0.8), f=900, ring=0.05), -5)
    m.add(thump(r, 150, 62, 0.02, 0.2, 3), -2)
    n = N(0.6)
    m.add(coil(r, n, segx(n, (0, 28), (0.16, 52), (0.6, 50))) * seg(n, (0, 0), (0.1, 1), (0.6, 0)), -2, 0.01)
    m.add(np.sin(phase(segx(n, (0, 1500), (0.3, 3300), (0.6, 3500)))) * bump(n, 0.15), -27)
    return wide(r, m.x, 0.4)


@sound("magnet_catch", n=3, role="hit", stereo=True, tone="steel")
def magnet_catch(r, v, s):
    m = Mix(0.9)
    n = N(0.8)
    m.add(coil(r, n, segx(n, (0, 44), (0.14, 62), (0.8, 50))) * seg(n, (0, 0.2), (0.12, 1), (0.8, 0)), -6)
    t = 0.0
    for k in range(r.i(6, 9)):                                            # bits arrive one by one, then the lump
        kind = "stone" if r.u(0, 1) < 0.65 else "metal"
        from synth import _bank
        g = _bank(kind)[r.i(15, 60)]
        m.add(g, r.u(-15, -7) + k * 0.6, t)
        t += r.u(0.008, 0.026)
    m.add(thump(r, 210, 58, 0.02, 0.26, 3.5), 0, t)
    m.add(clang(r, r.near(280), 20, 0.09, 0.3, dur=0.25), -7, t)
    m.add(rubble(r, 0.3, 200, 0.2, 0.08, hi=0.7), -13, t)
    return wide(r, m.x, 0.35)


@sound("magnet_throw", n=3, role="big", stereo=True, tone="field")
def magnet_throw(r, v, s):
    m = Mix(0.95)
    m.add(shock(r, 1.0, 0.03), -3)
    n = N(0.6)
    m.add(coil(r, n, segx(n, (0, 210), (0.12, 66), (0.6, 30))) * ad(n, 0.001, 0.5), -1)
    m.add(thump(r, 230, 44, 0.03, 0.4, 4), 0)
    m.add(whoosh(r, 0.6, ((0, 500), (0.2, 1900), (1, 260)), 1.2, 0.15), -5, 0.01)
    m.add(arc(r, 0.12, 200), -14)
    m.add(rubble(r, 0.3, 300, 0.2, 0.07, hi=0.7), -14, 0.005)
    return wide(r, bass_up(m.x, 0.35), 0.4)


@sound("magnet_drop", n=2, role="soft", stereo=True, tone="steel")
def magnet_drop(r, v, s):
    m = Mix(0.9)
    n = N(0.4)
    m.add(coil(r, n, segx(n, (0, 50), (0.4, 24))) * seg(n, (0, 1), (0.4, 0)), -4)
    m.add(clicks(r, (0, 0, 0.7), f=900, ring=0.05), -8)
    m.add(rubble(r, 0.6, 130, 0.4, 0.15, hi=0.85), -3, 0.16)
    m.add(thump(r, 160, 60, 0.015, 0.16, 3), -5, 0.2)
    return wide(r, m.x, 0.3)


@sound("magnet_hold", role="loop", loop=True, stereo=True, tone="engine")
def magnet_hold(r, v, s):
    n = LN(4.0)
    x = coil(r, n, 50.0, True)
    x = x / rms(x) * drift(r, n, 7, 0.7, 1.0)
    y = grains(r, n, 9, "stone", 0.25, 0.1, 0.8, loop=True) + 0.5 * grains(r, n, 4, "metal", 0.2, 0, 0.7, loop=True)
    return wide_loop(r, x + 0.30 * y / rms(y) + 0.05 * noise(r, n, lo=2000, hi=6000), 0.35)


@sound("gadget_switch", n=3, role="tick", stereo=True)
def gadget_switch(r, v, s):
    m = Mix(0.25)
    m.add(clicks(r, (0, 0, 1), (0.042, -2, 1.3), f=r.near(1050), ring=0.035), 0)
    m.add(thump(r, 260, 130, 0.008, 0.06, 2), -6)
    m.add(servo(r, 0.12, 420, 640), -20)
    return wide(r, m.x, 0.3)


@sound("gadget_empty", n=2, role="tick", stereo=True, tone="field")
def gadget_empty(r, v, s):
    m = Mix(0.4)
    n = N(0.09)
    for at in (0, 0.13):
        m.add(clicks(r, (0, 0, 0.7), f=900, ring=0.03), -3, at)
        m.add(lp(np.tanh(3 * np.sin(phase(np.full(n, 116.5)))), 1500) * seg(n, (0, 0), (0.006, 1), (0.07, 0.8), (0.09, 0)), -3, at)
    return wide(r, m.x, 0.25)


@sound("gadget_ready", n=1, role="tick", stereo=True)
def gadget_ready(r, v, s):
    m = Mix(0.7)
    m.add(clicks(r, (0, 0, 1.2), f=1200, ring=0.03), -8)
    for f, at, a in ((440, 0.01, 0), (659.3, 0.085, -1)):
        y = modes(strike(r, 0.4, 0.1), [f, f * 2.0, f * 2.76, f * 4.1], [0.32, 0.2, 0.12, 0.08], [1, 0.35, 0.3, 0.12], N(0.5))
        m.add(norm(y), -2 + a, at)
    return wide(r, m.x, 0.35)


@sound("tether_strain", role="loop", loop=True)
def tether_strain(r, v, s):
    return strain(r, LN(5.0), 15)


@sound("haul", role="loop", loop=True)
def haul(r, v, s):
    """A ton of rubble swinging on a cable: air that heaves, and the line complaining."""
    n = LN(2.8)
    w = phase(np.full(n, 1 / 1.4), True)
    lo = 0.5 - 0.5 * np.cos(w)
    t = T(n)
    x = sweep_bp(noise(r, n, lo=40, tilt=-3.5), lambda q: 130 + 520 * np.interp(np.mod(q, n / SR), t, lo), 1.0, True)
    x = x / rms(x) * (0.15 + 0.85 * lo ** 1.5)
    y = strain(r, n, 9)
    return x + 0.4 * y / rms(y) * (0.3 + 0.7 * lo) + 0.12 * grains(r, n, 14, "stone", 0.2, 0, 0.7, loop=True)
