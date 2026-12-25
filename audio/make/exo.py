"""The exo itself: weight, hydraulics, compressed air, steel. Stereo, because you sit inside it."""
from synth import *


def heel(r, m, weight=1.0, at=0.0, db=0.0):
    """A steel boot coming down: clack, body, grit."""
    f = r.near(300, 0.1) / weight ** 0.35
    m.add(clang(r, f, 18, 0.055 * weight ** 0.3, 0.30, 0.45, dur=0.22), db - 8, at)
    m.add(thump(r, r.near(150) / weight ** 0.2, r.near(50) / weight ** 0.25, 0.016, 0.17 * weight ** 0.4, 2.4), db, at)
    m.add(thump(r, r.near(330), r.near(125), 0.011, 0.085 * weight ** 0.3, 3), db - 6, at)
    m.add(grit(r, 0.075 * weight ** 0.3), db - 19, at + 0.002)


@sound("step", n=6, role="step", stereo=True)
def step(r, v, s):
    m = Mix(0.4)
    heel(r, m)
    toe = r.u(0.082, 0.115)
    m.add(clang(r, r.near(520, 0.12), 12, 0.04, 0.2, dur=0.12), -17, toe)
    m.add(thump(r, 190, 85, 0.01, 0.07, 2), -14, toe)
    m.add(servo(r, 0.24, r.near(210), r.near(340)), -30, 0.03)
    m.add(clicks(r, (0, 0, r.near(1.0, 0.2)), (r.u(0.03, 0.05), -5, r.near(1.4, 0.2)), f=1500, ring=0.035), -27, r.u(0.16, 0.2))
    return wide(r, m.x, 0.25)


@sound("step_heavy", n=5, role="step", stereo=True)
def step_heavy(r, v, s):
    m = Mix(0.55)
    heel(r, m, 1.9)
    toe = r.u(0.095, 0.13)
    m.add(clang(r, r.near(380, 0.12), 14, 0.06, 0.25, dur=0.18), -14, toe)
    m.add(rubble(r, 0.35, 170, 0.12, 0.09, hi=0.55), -20, 0.01)
    m.add(servo(r, 0.34, r.near(170), r.near(260)), -27, 0.02)
    m.add(rattle(r, 0.3, 34, fall=0.09, lo=0.1, hi=0.5), -24, 0.03)
    return wide(r, m.x, 0.25)


@sound("land", n=3, role="hit", stereo=True, sets=("s", "m", "l"))
def land(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    w = [1.5, 2.6, 4.5][k]
    m = Mix([0.55, 0.9, 1.5][k])
    heel(r, m, w)
    heel(r, m, w * 0.8, r.u(0.018, 0.035), -4)
    # the legs take it: oil forced through valves, a joint groaning
    m.add(hiss(r, 0.22 + 0.1 * k, 900, 5200, 0.008), [-22, -17, -15][k], 0.03)
    m.add(servo(r, 0.3 + 0.12 * k, r.near(420), r.near(190), 0.3), [-25, -21, -19][k], 0.02)
    m.add(rattle(r, 0.35 + 0.15 * k, 30, fall=0.1 + 0.04 * k, lo=0.1, hi=0.7), [-22, -17, -15][k], 0.015)
    if k:
        m.add(boom(r, 0.35 * k, 1600, 70, 0.05, 3), [-60, -10, -5][k])
        m.add(rubble(r, 0.5 * k, 300 * k, 0.22, 0.13 * k, hi=0.75), [-60, -15, -9][k], 0.008)
    if k == 2:
        m.add(shock(r, 1.5, 0.05), -6)
        m.add(thump(r, 92, 31, 0.05, 0.8, 2.2), 0)
        m.add(boom(r, 1.3, 700, 60, 0.2, 2.5, att=0.03), -13, 0.02)
    return wide(r, bass_up(m.x, 0.5), 0.3)


@sound("jump", n=4, role="step", stereo=True, tone="gust")
def jump(r, v, s):
    m = Mix(0.5)
    m.add(thump(r, 74, 150, 0.05, 0.13, 2.6), -3)                       # pushes up, so the tone rises
    m.add(clang(r, r.near(420), 14, 0.05, 0.3, dur=0.15), -13)
    m.add(hiss(r, 0.26, 700, 6500, 0.004), -7, 0.006)
    m.add(thump(r, 300, 120, 0.012, 0.09, 3), -9)
    m.add(servo(r, 0.3, r.near(240), r.near(620)), -29)
    m.add(grit(r, 0.09), -20)
    return wide(r, m.x, 0.3)


def valve(r, m, power=1.0, at=0.0, db=0.0):
    """A pressure valve slams open: the crack before the roar."""
    m.add(shock(r, r.u(0.7, 1.0), 0.03), db - 2, at)
    m.add(snap(r, 5, 1200, 8000), db - 9, at)
    m.add(thump(r, r.near(165), r.near(46), 0.028, 0.26 * power, 3.2), db - 1, at)
    m.add(thump(r, r.near(360), r.near(140), 0.018, 0.12 * power, 3.5), db - 6, at)


@sound("double_jump", n=3, role="hit", stereo=True, tone="gust")
def double_jump(r, v, s):
    m = Mix(0.85)
    valve(r, m)
    n = N(0.6)
    m.add(norm(jet(r, n, 520, 0.6) * seg(n, (0, 0), (0.004, 1), (0.10, 0.85), (0.3, 0.2), (0.6, 0))), -3)
    m.add(whoosh(r, 0.42, ((0, 500), (0.35, 2600), (1, 900)), 1.4, 0.25), -11)
    m.add(servo(r, 0.4, 500, r.near(1150), 0.05), -25, 0.01)
    valve(r, m, 0.6, 0.075, -8)
    return wide(r, m.x, 0.45)


@sound("wall_kick", n=4, role="hit", stereo=True)
def wall_kick(r, v, s):
    m = Mix(0.7)
    heel(r, m, 2.2)
    m.add(clang(r, r.near(230), 22, 0.13, 0.25, dur=0.35), -10)
    m.add(rubble(r, 0.4, 420, 0.2, 0.08, hi=0.7), -13, 0.004)
    valve(r, m, 0.7, 0.045, -5)
    n = N(0.35)
    m.add(norm(jet(r, n, 480) * ad(n, 0.004, 0.33)), -9, 0.045)
    return wide(r, m.x, 0.35)


@sound("thrust_burst", n=5, role="hit", stereo=True, tone="gust")
def thrust_burst(r, v, s):
    m = Mix(0.8)
    valve(r, m)
    n = N(0.72)
    hold = r.u(0.13, 0.17)
    m.add(norm(jet(r, n, r.near(400, 0.1), 0.65) * seg(n, (0, 0), (0.005, 1), (hold, 0.8), (hold + 0.14, 0.28), (0.45, 0.07), (0.72, 0))), -1)
    m.add(hiss(r, 0.6, 2600, 11000, 0.003), -17, 0.01)
    m.add(clang(r, r.near(640), 10, 0.05, 0.2, dur=0.12), -20)
    m.add(whoosh(r, 0.55, ((0, 900), (0.3, 420), (1, 160)), 1.2, 0.18), -9)
    return wide(r, m.x, 0.45)


@sound("thrust_empty", n=2, role="soft", stereo=True, tone="steel")
def thrust_empty(r, v, s):
    m = Mix(0.45)
    for k, at in enumerate((0, 0.075, 0.16)):
        m.add(clang(r, r.near(700), 10, 0.035, 0.12, dur=0.09), -3 * k, at)
        m.add(thump(r, 210, 90, 0.01, 0.06, 2), -5 - 3 * k, at)
    m.add(hiss(r, 0.3, 1800, 7000, 0.004, 0.8), -9, 0.01)
    return wide(r, m.x, 0.3)


@sound("slide_start", n=2, role="hit", stereo=True, tone="steel")
def slide_start(r, v, s):
    m = Mix(0.7)
    heel(r, m, 1.7)
    n = N(0.6)
    x = noise(r, n, lo=350, hi=7500, tilt=-2) * (1 + 0.6 * noise(r, n, lo=30, hi=160))
    m.add(norm(x * seg(n, (0, 0), (0.03, 1), (0.6, 0))), -9, 0.01)
    m.add(groan(r, 0.6, 120, 12, 500, 4200, 0.12, g=1.6) * bump(n, 0.12), -14, 0.02)
    return wide(r, m.x, 0.35)


@sound("grapple_fire", n=4, role="hit", stereo=True, tone="steel")
def grapple_fire(r, v, s):
    m = Mix(0.75)
    m.add(shock(r, 0.8, 0.02), -5)
    m.add(thump(r, r.near(260), r.near(78), 0.02, 0.17, 3), 0)          # the launcher's tube
    m.add(clang(r, r.near(560), 14, 0.07, 0.12, dur=0.2), -9)
    m.add(hiss(r, 0.22, 1800, 9500), -11, 0.003)
    # the drum spins up as the hook runs out
    n = N(0.62)
    spin = segx(n, (0, 70), (0.08, 240), (0.62, 120))
    ph = phase(spin)
    ticks = np.maximum(0, np.sin(ph)) ** 24
    whizz = modes(ticks + 0.25 * noise(r, n, lo=2000, hi=9000) * (0.4 + ticks), dense(r, 1100, 6500, 9), 0.012)
    m.add(norm(whizz * seg(n, (0, 0), (0.03, 1), (0.3, 0.6), (0.62, 0))), -14, 0.02)
    m.add(whoosh(r, 0.5, ((0, 1500), (0.2, 3800), (1, 1100)), 2.2, 0.15), -15, 0.01)
    m.add(zing(r, 0.5, 500, 9000, 0.012, 3, 0.06, 0.5), -19, 0.05)
    return wide(r, m.x, 0.35)


@sound("grapple_hit", n=4, role="hit", tone="steel")
def grapple_hit(r, v, s):
    m = Mix(0.9)
    m.add(clang(r, r.near(480, 0.12), 22, 0.16, 0.06, 0.6, dur=0.5), -2)   # a hard steel bite
    m.add(beam(r, r.near(820, 0.1), 0.3, 0.05, 6), -12)
    m.add(thump(r, 240, 80, 0.012, 0.12, 3), -3)
    m.add(snap(r, 4, 2500, 9500), -8)
    m.add(clicks(r, (0, 0, 1), (0.034, -2, 1.25), (0.062, -4, 1.5), f=1300, ring=0.04), -9, 0.045)   # the jaws lock
    m.add(zing(r, 0.8, 320, 8000, r.near(0.02, 0.2), 6, 0.045, 0.66), -8, 0.01)
    m.add(rubble(r, 0.3, 260, 0.1, 0.08, hi=0.5), -18, 0.005)
    return m.x


@sound("grapple_miss", n=2, role="soft")
def grapple_miss(r, v, s):
    m = Mix(0.6)
    m.add(clang(r, r.near(900), 10, 0.05, 0.1, dur=0.12), -3)
    m.add(clang(r, r.near(1300), 8, 0.04, 0.1, dur=0.1), -9, r.u(0.05, 0.08))
    n = N(0.5)
    ph = phase(segx(n, (0, 60), (0.5, 260)))
    m.add(norm(modes(np.maximum(0, np.sin(ph)) ** 20, dense(r, 1200, 5200, 8), 0.012) * bump(n, 0.3)), -8, 0.05)
    return m.x


@sound("grapple_release", n=3, role="soft", stereo=True, tone="steel")
def grapple_release(r, v, s):
    m = Mix(0.55)
    m.add(clicks(r, (0, 0, 1), (0.028, -4, 0.8), f=1150, ring=0.045), 0)
    m.add(thump(r, 230, 95, 0.012, 0.08, 2.5), -5)
    m.add(zing(r, 0.45, 400, 9000, 0.012, 3, 0.05, 0.5), -9, 0.01)
    m.add(whoosh(r, 0.35, ((0, 1200), (0.3, 3000), (1, 900)), 2, 0.3), -9)
    return wide(r, m.x, 0.35)


def cable_break(r, m, deep=1.0, db=0.0):
    m.add(shock(r, 0.7, 0.03), db)
    m.add(snap(r, 9, 1500, 9500), db - 3)
    m.add(zing(r, 0.9, 260, 9500, r.near(0.028, 0.15), 6, 0.04, 0.7), db - 4, 0.004)
    m.add(whoosh(r, 0.4, ((0, 700), (0.3, 4200), (1, 700)), 2.0, 0.28), db - 5, 0.02)
    m.add(snap(r, 3, 2500, 10000), db - 5, r.u(0.17, 0.21))                # the end of the whip
    m.add(thump(r, 210 / deep, 62 / deep, 0.02, 0.22 * deep, 3), db - 3)


@sound("grapple_snap", n=2, role="hit", tone="steel")
def grapple_snap(r, v, s):
    m = Mix(1.0)
    cable_break(r, m)
    m.add(rattle(r, 0.4, 40, fall=0.12, lo=0.0, hi=0.4), -16, 0.05)
    return m.x


@sound("driver_fire", n=3, role="big", stereo=True)
def driver_fire(r, v, s):
    """The signature: KA (the piston's stop) and CHUNK (three tons of push), an instant apart."""
    m = Mix(1.1)
    m.add(clicks(r, (0, 0, 1), f=1700, ring=0.02), -13)
    ka = 0.006
    m.add(shock(r, 0.6, 0.015), -5, ka)
    m.add(clang(r, r.near(620, 0.05), 26, 0.09, 0.05, 0.5, dur=0.25), -5, ka)
    m.add(thump(r, 420, 190, 0.008, 0.05, 3), -5, ka)
    m.add(hiss(r, 0.05, 900, 9000, 0.001), -10, ka)
    ch = ka + r.u(0.030, 0.034)
    m.add(shock(r, 1.8, 0.05), -1, ch)
    m.add(thump(r, r.near(205, 0.03), 41, 0.026, 0.52, 5, att=0.0006), 0, ch)
    m.add(thump(r, 390, r.near(118), 0.02, 0.2, 5), -4, ch)
    m.add(boom(r, 0.22, 2600, 180, 0.025, 4), -5, ch)
    m.add(beam(r, r.near(172, 0.03), 0.8, 0.12, 11, 1.1), -7, ch)        # the rail goes on ringing
    m.add(clang(r, r.near(310, 0.05), 24, 0.26, 0.08, 0.6, dur=0.7), -8, ch)
    m.add(hiss(r, 0.55, 1300, 9000, 0.02, 0.75), -17, ch + 0.05)         # exhaust
    m.add(rattle(r, 0.4, 42, fall=0.1, lo=0.0, hi=0.6), -19, ch + 0.03)
    return wide(r, bass_up(drive(m.x, 1.5), 0.45), 0.35)


@sound("driver_hit", n=4, role="huge")
def driver_hit(r, v, s):
    m = Mix(1.7)
    m.add(shock(r, 2.0, 0.05), 0)
    m.add(snap(r, 8, 900, 8500), -5)
    m.add(thump(r, r.near(180, 0.04), 36, 0.034, 0.75, 4.5, att=0.0005), 0)
    m.add(thump(r, r.near(420), 135, 0.018, 0.2, 5), -5)
    m.add(boom(r, 0.5, 4200, 110, 0.05, 4), -4)
    m.add(clang(r, r.near(240, 0.08), 26, 0.3, 0.1, 0.6, dur=0.9), -9)
    m.add(beam(r, r.near(150, 0.04), 1.0, 0.2, 10, 1.4), -13)
    for k in range(3):                                                    # what it hits cracks a moment later
        m.add(snap(r, r.u(2, 5), 1200, 7500), -8 - 2 * k, 0.012 + r.u(0.0, 0.05) * (k + 1))
    m.add(rubble(r, 1.2, 620, 0.33, 0.22), -9, 0.03)
    return street(r, bass_up(drive(m.x, 1.4), 0.5), 0.12)


@sound("driver_reload", n=3, role="hit", stereo=True, tone="steel")
def driver_reload(r, v, s):
    m = Mix(0.6)
    m.add(servo(r, 0.2, 260, 520, 0.2), -17)
    m.add(clicks(r, (0, -6, 1.1), (0.045, -6, 1.2), (0.085, -5, 1.3), f=1400, ring=0.022), -8)
    at = r.u(0.17, 0.19)
    m.add(clang(r, r.near(410), 20, 0.09, 0.1, dur=0.3), -1, at)          # the breech goes home
    m.add(thump(r, 230, 72, 0.014, 0.16, 3), 0, at)
    m.add(clang(r, r.near(760), 14, 0.06, 0.08, dur=0.2), -7, at + 0.043)
    m.add(hiss(r, 0.22, 2200, 9000), -17, at + 0.05)
    return wide(r, m.x, 0.35)


@sound("spike_set", n=3, role="big", tone="steel")
def spike_set(r, v, s):
    """A rail spike driven home: three times the ring of an ordinary hit."""
    m = Mix(1.5)
    m.add(shock(r, 1.2, 0.03), -2)
    m.add(thump(r, 230, 58, 0.02, 0.32, 4), 0)
    m.add(beam(r, r.near(290, 0.05), 1.1, 0.08, 10, 1.5), -4)
    m.add(beam(r, r.near(410, 0.05), 0.8, 0.06, 8, 1.2), -9, 0.002)
    m.add(clang(r, r.near(520), 20, 0.12, 0.08, dur=0.3), -6)
    m.add(snap(r, 6, 1500, 9000), -7)
    m.add(rubble(r, 0.7, 380, 0.22, 0.14, hi=0.8), -13, 0.01)
    m.add(arc(r, 0.12, 120), -20, 0.05)
    return m.x


@sound("spike_blast", n=3, role="huge")
def spike_blast(r, v, s):
    m = Mix(1.8)
    m.add(shock(r, 1.6, 0.05), 0)
    m.add(boom(r, 0.75, 6500, 120, 0.06, 4.5), -2)
    m.add(thump(r, 170, 38, 0.04, 0.7, 4), 0)
    m.add(thump(r, 390, 130, 0.02, 0.22, 4), -6)
    m.add(beam(r, r.near(260), 0.8, 0.06, 9, 1.1), -11)
    m.add(grains(r, N(1.2), lambda t: 260 * np.exp(-t / 0.2), "metal", 0.25, 0, 0.8), -14, 0.02)
    m.add(rubble(r, 1.3, 520, 0.3, 0.25), -10, 0.03)
    return street(r, bass_up(m.x, 0.5), 0.2)


# ---------------------------------------------------------------- the Rebound Plate

def field(r, n, f, spread=0.5, move=1.5, loop=False):
    """A stretched electric sheet: buzzing tones sliding against each other."""
    ph = phase(f, loop)
    d = drift(r, n, move, -1, 1) * np.pi * spread
    x = saw(ph, 1.05, 50) - saw(ph + np.pi + d, 1.05, 50)
    k = (lambda q: max(1, round(q * ph[-1] / TAU)) / (ph[-1] / TAU)) if loop else (lambda q: q)
    x = x + 0.5 * saw(ph * k(1.004), 1.1, 40) + 0.35 * np.sin(ph * k(0.5))
    return x / rms(x)


@sound("plate_up", n=2, role="hit", stereo=True, tone="field")
def plate_up(r, v, s):
    m = Mix(0.6)
    m.add(clicks(r, (0, 0, 0.8), (0.04, -2, 1.0), (0.08, -1, 0.9), f=980, ring=0.05), -7)   # leaves fold out
    m.add(thump(r, 190, 80, 0.014, 0.12, 2.5), -5, 0.08)
    n = N(0.5)
    x = field(r, n, segx(n, (0, 48), (0.12, 104), (0.5, 98)))
    x = sweep_lp(x, curve((0, 200), (0.12, 3600), (0.5, 500)), 2)
    m.add(norm(x * seg(n, (0, 0), (0.05, 0.6), (0.12, 1), (0.5, 0))), -5, 0.03)
    m.add(arc(r, 0.2, 100), -21, 0.08)
    return wide(r, m.x, 0.45)


@sound("plate_down", n=2, role="soft", stereo=True, tone="field")
def plate_down(r, v, s):
    m = Mix(0.5)
    n = N(0.32)
    x = sweep_lp(field(r, n, segx(n, (0, 100), (0.32, 42))), curve((0, 2600), (0.32, 160)), 2)
    m.add(norm(x * seg(n, (0, 0.9), (0.32, 0))), -4)
    m.add(clicks(r, (0, 0, 1.0), (0.05, -2, 0.85), f=900, ring=0.05), -6, 0.13)
    m.add(thump(r, 170, 70, 0.012, 0.1, 2.5), -8, 0.18)
    return wide(r, m.x, 0.4)


@sound("plate_catch", n=5, role="big", stereo=True, tone="field")
def plate_catch(r, v, s):
    """The sheet takes the blow: steel for an instant, then rubber."""
    m = Mix(0.95)
    m.add(shock(r, 0.7, 0.02), -5)
    m.add(clang(r, r.near(700, 0.1), 16, 0.05, 0.08, dur=0.14), -10)
    n = N(0.85)
    f0 = r.near(84, 0.05)
    y = modes(strike(r, 1.4, 0.2), skin(f0 * 1.05), lambda f: 0.62 * (f0 / f) ** 0.55, [1, .8, .6, .55, .45, .4, .35, .3, .25, .25, .2, .2], N(1.3))
    rate = 1 + 0.55 * np.exp(-T(n) / 0.028) + 0.05 * np.exp(-T(n) / 0.2) * np.sin(TAU * 17 * T(n))
    m.add(drive(warp(y, rate), 2.2), -1)
    m.add(thump(r, 260, 58, 0.03, 0.42, 3), -1)
    x = sweep_lp(field(r, n, f0 * (1 + 0.5 * np.exp(-T(n) / 0.05))), curve((0, 5200), (0.10, 1100), (0.85, 220)), 2)
    m.add(norm(x * ad(n, 0.002, 0.6)), -6)
    m.add(arc(r, 0.3, 160) * np.linspace(1, 0, N(0.3)), -15, 0.01)
    return wide(r, bass_up(m.x, 0.35), 0.45)


@sound("plate_full", n=1, role="hit", stereo=True, tone="field")
def plate_full(r, v, s):
    m = Mix(1.0)
    m.add(clicks(r, (0, 0, 0.8), (0.055, -1, 1.1), f=1100, ring=0.05), -6)
    n = N(0.9)
    for f, a in ((110, 0), (165, -4), (220.6, -6)):
        x = sweep_lp(field(r, n, np.full(n, f), 0.3), curve((0, 400), (0.12, 4200), (0.9, 700)), 2)
        m.add(norm(x * seg(n, (0, 0), (0.09, 1), (0.25, 0.6), (0.9, 0))), -5 + a, 0.04)
    m.add(thump(r, 120, 62, 0.03, 0.3, 3), -3, 0.055)
    m.add(arc(r, 0.3, 70), -20, 0.06)
    return wide(r, m.x, 0.5)


@sound("plate_release", n=2, role="huge", stereo=True, sets=("m", "l"), tone="field")
def plate_release(r, v, s):
    big = s == "l"
    d = 1.9 if big else 1.2
    m = Mix(d)
    n = N(d)
    m.add(shock(r, 1.8 if big else 1.2, 0.05), 0)
    m.add(boom(r, 0.8 if big else 0.5, 7500, 100, 0.07, 4), -4)
    fall = segx(n, (0, 520), (0.10, 190), (0.35, 74), (d, 27))
    x = saw(phase(fall), 1.15, 60) + 0.7 * saw(phase(fall * 1.011), 1.15, 60)
    x = sweep_lp(x, curve((0, 9000), (0.15, 3200), (0.5, 700), (d, 120)), 2)
    m.add(drive(x * ad(n, 0.002, d), 2.5), -1)
    m.add(thump(r, 130, 29 if big else 38, 0.12, d * 0.8, 3), 0)
    m.add(whoosh(r, d * 0.8, ((0, 6000), (0.2, 1400), (1, 160)), 0.9, 0.06, 1, 1.4), -5)
    y = modes(strike(r, 1.0), skin(72), lambda f: 0.7 * (72 / f) ** 0.5, None, N(1.2))
    m.add(warp(y, 1 + 0.8 * np.exp(-T(N(0.7)) / 0.03)), -6)
    m.add(arc(r, 0.5, 200) * np.linspace(1, 0, N(0.5)) ** 2, -13, 0.01)
    m.add(rubble(r, d * 0.8, 260, 0.2, 0.3, hi=0.7), -19, 0.12)
    return wide(r, bass_up(drive(m.x, 1.3), 0.45), 0.55)


# ---------------------------------------------------------------- harm, repair, start and stop

@sound("hurt", n=4, role="hit", stereo=True, tone="field")
def hurt(r, v, s):
    m = Mix(0.8)
    m.add(shock(r, 1.3, 0.03), -4)
    m.add(thump(r, 200, 52, 0.022, 0.3, 4), 0)
    m.add(clang(r, r.near(260, 0.15), 24, 0.14, 0.15, dur=0.4), -4)       # the hull, heard from inside
    m.add(rattle(r, 0.5, 36, fall=0.13, lo=0.05, hi=0.7), -13, 0.02)
    m.add(grains(r, N(0.35), lambda t: 90 * np.exp(-t / 0.07), "glass", 0.2, 0, 0.6), -21, 0.01)
    m.add(arc(r, 0.25, 110), -17, r.u(0.03, 0.08))
    n = N(0.16)
    m.add(norm(np.tanh(3 * np.sin(phase(np.full(n, 392.0)))) * seg(n, (0, 0), (0.01, 1), (0.12, 1), (0.16, 0))), -28, 0.14)
    return wide(r, tail(r, m.x, 0.12, 2400, 150, 0.002, 0.25), 0.4)


@sound("repair", n=1, role="soft", stereo=True, tone="field")
def repair(r, v, s):
    m = Mix(1.5)
    for k, at in enumerate((0, 0.09, 0.18, 0.27, 0.36)):
        m.add(clicks(r, (0, 0, 1 + 0.06 * k), f=1000, ring=0.03), -8, at)
    m.add(servo(r, 0.6, 240, 660, 0.1), -15, 0.05)
    m.add(hiss(r, 0.4, 2000, 8000, 0.05), -17, 0.5)
    m.add(thump(r, 160, 76, 0.014, 0.18, 2.5), -4, 0.56)
    m.add(clang(r, 440, 16, 0.12, 0.12, dur=0.3), -9, 0.56)
    n = N(0.9)
    for f, a in ((146.8, 0), (220, -3), (293.7, -5)):
        m.add(norm(lp(field(r, n, np.full(n, f), 0.2), 1500) * bump(n, 0.2, 1, 2)), -13 + a, 0.58)
    return wide(r, m.x, 0.45)


@sound("death", n=1, role="big", stereo=True, tone="field")
def death(r, v, s):
    m = Mix(3.6)
    m.add(shock(r, 2, 0.05), -1)
    m.add(thump(r, 160, 34, 0.05, 0.9, 4), 0)
    m.add(clang(r, 190, 26, 0.35, 0.15, dur=1.0), -5)
    m.add(boom(r, 0.8, 3500, 90, 0.08, 4), -5)
    n = N(2.6)                                                             # everything that was turning runs down
    f = segx(n, (0, 900), (0.3, 700), (1.4, 170), (2.6, 28))
    x = stack(phase(f), [1, .5, .6, .3, .3, .15, .15, .1], r) * seg(n, (0, 0), (0.1, 0.8), (1.2, 1), (2.6, 0))
    m.add(norm(lp(x, 2600)), -10, 0.1)
    x = field(r, n, segx(n, (0, 100), (0.8, 78), (2.6, 21)))
    m.add(norm(sweep_lp(x, curve((0, 3000), (2.6, 80)), 2) * seg(n, (0, 0.6), (1.8, 1), (2.6, 0))), -7, 0.1)
    m.add(arc(r, 1.4, 40), -15, 0.15)
    m.add(rattle(r, 1.2, 22, fall=0.4, lo=0.2, hi=0.9), -14, 0.1)
    heel(r, m, 5, 2.35, -4)
    m.add(clang(r, 150, 26, 0.3, 0.3, dur=0.9), -10, 2.35)
    m.add(hiss(r, 0.9, 900, 5000, 0.02), -17, 2.45)
    return wide(r, bass_up(m.x, 0.4), 0.45)


@sound("respawn", n=1, role="hit", stereo=True, tone="field")
def respawn(r, v, s):
    m = Mix(2.4)
    for k, at in enumerate((0, 0.11, 0.2, 0.34)):
        m.add(clicks(r, (0, 0, 0.8 + 0.1 * k), f=900, ring=0.05), -6, at)
        m.add(thump(r, 150, 70, 0.012, 0.09, 2), -8, at)
    n = N(1.7)
    f = segx(n, (0, 30), (1.0, 640), (1.7, 690))
    m.add(norm(lp(stack(phase(f), [1, .5, .5, .25, .2, .1], r), 3200) * seg(n, (0, 0), (0.6, 0.7), (1.0, 1), (1.7, 0))), -13, 0.2)
    x = field(r, n, segx(n, (0, 24), (0.9, 98), (1.7, 98)))
    m.add(norm(sweep_lp(x, curve((0, 90), (0.95, 2800), (1.7, 400)), 2) * seg(n, (0, 0.2), (0.95, 1), (1.7, 0))), -5, 0.25)
    m.add(thump(r, 150, 44, 0.03, 0.5, 3), 0, 1.2)
    m.add(clang(r, 330, 20, 0.16, 0.12, dur=0.5), -7, 1.2)
    m.add(hiss(r, 0.7, 1500, 9000, 0.01), -13, 1.24)
    return wide(r, m.x, 0.5)


# ---------------------------------------------------------------- things that go on

@sound("thrust_a", role="loop", loop=True, stereo=True)
def thrust_a(r, v, s):
    n = LN(5.0)
    x = jet(r, n, 330, 0.7, -4.0, True, 2.0, 6000)
    x = x + 0.5 * norm(noise(r, n, lo=30, hi=120, tilt=-3)) * drift(r, n, 9, 0.5, 1)
    return wide_loop(r, x, 0.4)


@sound("thrust_b", role="loop", loop=True, stereo=True)
def thrust_b(r, v, s):
    """The top of the flame: comes in with the throttle."""
    n = LN(4.0)
    x = jet(r, n, 1300, 0.5, -1.0, True, 1.6, 12000)
    return wide_loop(r, hp(x, 700, 2, True), 0.6)


@sound("grapple_reel", role="loop", loop=True, stereo=True)
def grapple_reel(r, v, s):
    n = LN(2.0)
    ph = phase(np.full(n, 46.0), True)                                     # a winch: pawl, gears, motor
    tick = np.maximum(0, np.sin(ph)) ** 40
    x = norm(modes(tick * (1 + 0.3 * noise(r, n, hi=30)), dense(r, 700, 4200, 12), 0.018, loop=True, n=n))
    x = x + 0.55 * servo(r, 2, 368, 368, 0.2, loop=True, n=n) + 0.35 * norm(stack(ph, [1, .8, .5, .3]))
    x = x + 0.10 * noise(r, n, lo=1500, hi=8000)
    return wide_loop(r, x, 0.25)


@sound("grapple_strain", role="loop", loop=True)
def grapple_strain(r, v, s):
    return strain(r, LN(6.0), 11)


def strain(r, n, slips):
    """A loaded steel cable: it creaks as strands shift, and hums under it."""
    x = groan(r, 0, slips, 14, 260, 3600, 0.16, 0.8, 1.6, 0.3, True, n)
    hum = stack(phase(np.full(n, 92.0) * drift(r, n, 1.2, 0.985, 1.015), True), [1, .7, .5, .35, .3, .2, .15, .1])
    return x + 0.35 * norm(hum) * drift(r, n, 3, 0.3, 1)


@sound("driver_charge", role="loop", loop=True, stereo=True, tone="engine")
def driver_charge(r, v, s):
    """Pressure building behind the piston: the pitch follows the level, so it winds itself up."""
    n = LN(2.0)
    ph = phase(np.full(n, 110.0), True)
    x = norm(stack(ph, [1, .8, .7, .45, .5, .3, .3, .2, .2, .15, .1], r)) * (1 + 0.35 * np.sin(np.round(n / SR * 24) * TAU * np.arange(n) / n))
    tick = np.maximum(0, np.sin(phase(np.full(n, 24.0), True))) ** 60
    x = x + 0.7 * norm(modes(tick, dense(r, 900, 3800, 10), 0.02, loop=True, n=n))
    x = x + 0.16 * noise(r, n, lo=900, hi=7000, tilt=-1)
    return wide_loop(r, lp(x, 5200, 2, True), 0.3)


@sound("plate_hold", role="loop", loop=True, stereo=True, tone="engine")
def plate_hold(r, v, s):
    n = LN(5.0)
    x = field(r, n, np.full(n, 82.0), 0.55, 1.2, True)
    x = sweep_lp(x, lambda t: 700 + 420 * np.sin(TAU * 2 * t / (n / SR)), 2, True)
    x = x / rms(x) + 0.10 * arc(r, 0, 26, 2200, 9000, n, True)
    return wide_loop(r, x, 0.5)


@sound("wind_a", role="loop", loop=True, stereo=True)
def wind_a(r, v, s):
    n = LN(8.0)
    mv = drift(r, n, 0.9, 0.7, 1.5)
    grid = T(n)
    x = sweep_bp(noise(r, n, lo=40, tilt=-4), lambda t: 210 * np.interp(t, grid, mv), 0.7, True, 2048)
    return wide_loop(r, x * drift(r, n, 2.2, 0.55, 1.0), 0.6, 120)


@sound("wind_b", role="loop", loop=True, stereo=True)
def wind_b(r, v, s):
    """The whistle round the helmet at speed."""
    n = LN(7.0)
    grid = T(n)
    a, b = drift(r, n, 1.1, 0.8, 1.35), drift(r, n, 1.4, 0.8, 1.3)
    x = sweep_bp(noise(r, n, lo=200, tilt=-1.5), lambda t: 1150 * np.interp(t, grid, a), 2.6, True, 2048)
    y = sweep_bp(noise(r, n, lo=200, tilt=-1.5), lambda t: 2700 * np.interp(t, grid, b), 2.2, True, 2048)
    x = x / rms(x) + 0.5 * y / rms(y)
    return wide_loop(r, x * drift(r, n, 3.0, 0.45, 1.0), 0.7, 300)


@sound("servo", role="loop", loop=True, stereo=True)
def servo_loop(r, v, s):
    n = LN(4.0)
    x = servo(r, 0, 236, 236, 0.22, loop=True, n=n, hi=2600) + 0.5 * servo(r, 0, 157, 157, 0.3, 5, True, n, 1800)
    return wide_loop(r, x * drift(r, n, 6, 0.6, 1.0), 0.3)


@sound("slide", role="loop", loop=True, stereo=True)
def slide(r, v, s):
    n = LN(4.0)
    x = noise(r, n, lo=260, hi=8000, tilt=-3) * np.maximum(0.15, 1 + 0.7 * noise(r, n, lo=12, hi=140))
    x = x / rms(x) + 0.7 * norm(groan(r, 0, 95, 14, 420, 3800, 0.10, 0.5, 1.4, 0.5, True, n)) * drift(r, n, 5, 0.2, 1)
    x = x + 0.6 * grains(r, n, 110, "stone", 0.12, 0, 0.6, loop=True)
    return wide_loop(r, x, 0.4)


@sound("hull_low", role="loop", loop=True, stereo=True)
def hull_low(r, v, s):
    """Two soft, low pulses every 1.4 seconds: worrying, not nagging."""
    n = LN(1.4)
    m = Mix(n=n, loop=True)
    k = N(0.2)
    for at, f, a in ((0.02, 294, 0), (0.25, 247, -2)):
        x = np.tanh(2.2 * np.sin(phase(np.full(k, float(f)))) + 0.8 * np.sin(phase(np.full(k, f * 2.0))))
        m.add(lp(x * seg(k, (0, 0), (0.012, 1), (0.13, 0.9), (0.2, 0)), 1900, 2), a, at)
    x = m.x + 0.02 * norm(noise(r, n, lo=80, hi=1200, tilt=-3))
    return wide_loop(r, x, 0.3)
