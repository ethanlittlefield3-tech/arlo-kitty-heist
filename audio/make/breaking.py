"""Concrete, glass, steel, water and fire: the city as a tool."""
from synth import *
from exo import cable_break


def split(r, size=1.0, count=4):
    """Concrete giving way: a rifle crack in several steps, dry and close."""
    m = Mix(0.12)
    t = 0.0
    for k in range(count):
        m.add(snap(r, r.u(1.5, 5) * size ** 0.4, 900 / size ** 0.3, 8500), -1.5 * k - r.u(0, 2), t)
        f = dense(r, 420 / size ** 0.4, 5200, 10)
        m.add(norm(modes(strike(r, 0.12 * size, 0.6), f, lambda q: 0.03 * size ** 0.4 * (1000 / q) ** 0.4, (f / f[0]) ** -0.2, N(0.12))), -3 - 1.5 * k, t)
        t += r.u(0.004, 0.028) * size ** 0.4
    return norm(m.x)


def slab(r, size=1.0):
    """A slab landing flat."""
    m = Mix(0.3)
    m.add(thump(r, 160 / size ** 0.3, 52 / size ** 0.45, 0.024 * size ** 0.4, 0.3 * size ** 0.5, 3.5), 0)
    m.add(thump(r, 380 / size ** 0.2, 130 / size ** 0.2, 0.014, 0.12 * size ** 0.4, 4), -6)
    m.add(boom(r, 0.25 * size ** 0.5, 2600, 90, 0.035, 4), -6)
    m.add(split(r, size, 3), -8)
    return norm(m.x)


@sound("crack", n=3, role="hit", sets=("s", "m", "l"), tone="stone")
def crack(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    m = Mix(0.5 + 0.4 * k)
    m.add(split(r, 0.7 + 0.7 * k, 3 + k), 0)
    m.add(thump(r, 220 - 40 * k, 84 - 18 * k, 0.015, 0.12 + 0.08 * k, 3), -11 + 4 * k)
    m.add(rubble(r, 0.35 + 0.35 * k, 160 + 160 * k, 0.1 + 0.08 * k, 0.12 + 0.05 * k, hi=0.7 + 0.1 * k), -13 + 2 * k, 0.02)
    return m.x


@sound("column_break", n=3, role="big", tone="stone")
def column_break(r, v, s):
    m = Mix(2.0)
    m.add(split(r, 1.8, 6), 0)
    m.add(shock(r, 1.5, 0.04), -3)
    m.add(thump(r, 150, 42, 0.035, 0.6, 4), -1)
    m.add(boom(r, 0.5, 3200, 100, 0.05, 4), -6)
    m.add(beam(r, r.near(240), 0.7, 0.1, 8, 1.0), -14, 0.015)              # the steel inside it
    m.add(groan(r, 0.7, 34, 16, 150, 2200, 0.3) * bump(N(0.7), 0.15), -12, 0.05)
    m.add(slab(r, 1.4), -4, r.u(0.24, 0.33))
    m.add(rubble(r, 1.8, 700, 0.4, 0.45), -4, 0.04)
    return bass_up(m.x, 0.4)


@sound("wall_break", n=3, role="big", sets=("s", "m", "l"), tone="stone")
def wall_break(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    d = [1.0, 1.9, 2.8][k]
    m = Mix(d)
    m.add(split(r, 1 + 0.6 * k, 4 + k), -1)
    m.add(shock(r, 1.2 + 0.4 * k, 0.04), -4)
    m.add(thump(r, 190 - 25 * k, 60 - 12 * k, 0.028, 0.35 + 0.2 * k, 4), 0)
    m.add(boom(r, 0.35 + 0.25 * k, 3800, 100, 0.05, 4), -4)
    for q in range(1 + 2 * k):
        m.add(slab(r, r.u(0.6, 1.0 + 0.8 * k)), -5 - r.u(0, 5), 0.12 + r.u(0.05, 0.32) * (q + 1))
    m.add(rubble(r, d * 0.95, 500 + 260 * k, 0.33 + 0.06 * k, d * 0.24), -3, 0.02)
    m.add(hiss(r, d * 0.8, 500, 3500, 0.12, 0.7), -23, 0.1)                # dust
    return bass_up(m.x, 0.4)


@sound("floor_break", n=3, role="huge", tone="stone")
def floor_break(r, v, s):
    m = Mix(3.4)
    m.add(split(r, 2.2, 7), -2)
    m.add(thump(r, 140, 40, 0.04, 0.7, 4), -2)
    m.add(groan(r, 0.6, 26, 16, 110, 1500, 0.35) * bump(N(0.6), 0.3), -8, 0.03)
    at = r.u(0.42, 0.5)
    m.add(slab(r, 3.5), 0, at)
    m.add(shock(r, 2.2, 0.06), -4, at)
    m.add(boom(r, 1.1, 2600, 70, 0.12, 4), -4, at)
    for q in range(4):
        m.add(slab(r, r.u(0.8, 2.0)), -5 - r.u(0, 6), at + r.u(0.1, 0.9))
    n = N(3.0)
    x = grains(r, n, lambda t: 1100 * (min(t / 0.45, 1) if t < 0.45 else np.exp(-(t - 0.45) / 0.65)), "stone", 0.42)
    m.add(drive(x, 1.8), -3, 0.02)
    return street(r, bass_up(m.x, 0.45), 0.1)


@sound("glass_break", n=3, role="hit", sets=("s", "m", "l"), tone=None)
def glass_break(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    d = [0.7, 1.3, 2.2][k]
    n = N(d)
    m = Mix(d)
    m.add(snap(r, 5, 2200, 11000), -2)
    m.add(thump(r, 330, 150, 0.01, 0.08 + 0.04 * k, 3), -9 + 2 * k)
    f = dense(r, 900, 9000, 22)
    m.add(norm(modes(strike(r, 0.05, 0.7), f, lambda q: 0.10 * (2000 / q) ** 0.5, (f / f[0]) ** -0.3, N(0.4))), -4)
    x = grains(r, n, lambda t: (2600 + 1200 * k) * np.exp(-t / (0.035 + 0.02 * k)) + (60 + 90 * k) * np.exp(-t / (d * 0.3)), "glass", 0.3)
    m.add(drive(x, 1.4), 0)
    if k:                                                                  # the panes come down
        at = 0.32 + 0.15 * k
        y = grains(r, N(d - at), lambda t: (500 + 400 * k) * np.exp(-t / 0.16), "glass", 0.4)
        m.add(norm(y), -4, at)
        m.add(rubble(r, d - at, 160, 0.2, 0.12, hi=0.6), -14, at)
    return lp(m.x, 11500, 1)


def pancake(r, d, floors, first, heavy):
    """A building coming down on itself: every floor lands on the last, faster and faster."""
    m = Mix(d)
    n = N(d)
    end = first
    gap = 0.62
    for k in range(floors):
        size = heavy * (1.6 + 1.4 * k / max(1, floors - 1))
        m.add(slab(r, size), -7 + 5 * k / floors, end)
        m.add(boom(r, 0.6 + 0.08 * k, 1800, 60, 0.09, 4), -9 + 4 * k / floors, end)
        m.add(split(r, 2.0, 5), -11, end + r.u(-0.05, 0.02))
        end += gap * r.u(0.85, 1.1)
        gap *= 0.84
    return m, end


@sound("collapse", n=2, role="huge", sets=("s", "m", "l"))
def collapse(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    d = [3.2, 5.6, 8.4][k]
    m, end = pancake(r, d, [2, 4, 7][k], [0.12, 0.3, 0.35][k], [0.8, 1.2, 1.8][k])
    n = N(d)
    m.add(split(r, 2.0, 6), -4)
    last = min(end, d * 0.62)
    m.add(slab(r, 3 + 2 * k), 0, last)
    m.add(shock(r, 2.4, 0.08), -5, last)
    m.add(thump(r, 88, 27, 0.10, 1.2 + 0.4 * k, 3), -1, last)
    m.add(boom(r, 1.4 + 0.6 * k, 2400, 55, 0.2, 4), -3, last)
    env = seg(n, (0, 0.12), (last * 0.6, 0.7), (last, 1), (last + 0.5, 0.55), (d * 0.85, 0.08), (d, 0))
    roar = noise(r, n, lo=28, hi=420, tilt=-3.5)
    m.add(drive(np.clip(roar / 3, -1, 1), 2) * env, -3)
    x = grains(r, n, lambda t: 1500 * float(np.interp(t, (0, last * 0.5, last, last + 0.7, d * 0.8, d), (0.15, 0.6, 1, 0.45, 0.06, 0))), "stone", 0.42)
    m.add(drive(x, 2), -2)
    y = grains(r, n, lambda t: 60 * float(np.interp(t, (0, last, last + 1, d), (0.3, 1, 0.3, 0))), "metal", 0.35)
    m.add(norm(y), -12)
    dust = noise(r, n, lo=160, hi=2200, tilt=-3) * seg(n, (0, 0), (last, 0.35), (last + 0.6, 1), (d, 0))   # the cloud rolling out
    m.add(norm(dust), -14)
    m.add(groan(r, last, 17, 18, 80, 900, 0.5) * bump(N(last), last * 0.4), -11)
    return street(r, bass_up(m.x, 0.5), 0.12)


@sound("building_groan", n=3, role="voice")
def building_groan(r, v, s):
    """The moment before it goes. Slow, low, and it does not stop when you want it to."""
    d = r.u(3.2, 4.2)
    n = N(d)
    m = Mix(d)
    f = segx(n, (0, r.near(21)), (d * 0.4, r.near(34)), (d * 0.75, r.near(26)), (d, 13))
    m.add(groan(r, d, f, 24, 70, 1400, 0.7, 0.4, 2.4) * bump(n, d * 0.45, 1.2, 1.0), 0)
    f2 = segx(n, (0, 62), (d * 0.5, 88), (d, 40))
    m.add(groan(r, d, f2, 14, 240, 2600, 0.3, 0.3, 1.8) * bump(n, d * 0.6), -10)
    low = noise(r, n, lo=26, hi=110, tilt=-2)
    m.add(norm(low) * bump(n, d * 0.5, 1, 1), -6)
    for k in range(r.i(4, 7)):
        m.add(split(r, r.u(0.6, 2.0), r.i(1, 4)), -r.u(6, 15), r.u(0.2, d - 0.4))
    m.add(rubble(r, d, 34, 0.12, d, hi=0.6), -17)
    return tail(r, bass_up(m.x, 0.4), 1.0, 1600, 60, 0.02, 0.25)


@sound("building_down", n=2, role="huge")
def building_down(r, v, s):
    m = Mix(5.6)
    n = N(5.4)
    m.add(shock(r, 3.0, 0.09), 0)
    m.add(slab(r, 7), 0)
    m.add(thump(r, 96, 24, 0.12, 2.0, 3), 0)
    m.add(thump(r, 240, 74, 0.05, 0.6, 4), -4)
    m.add(boom(r, 2.6, 4200, 50, 0.28, 4.5), -2)
    for k in range(9):
        m.add(slab(r, r.u(1, 4)), -4 - r.u(0, 7) - k * 0.6, 0.1 + 0.22 * k * r.u(0.7, 1.3))
    m.add(drive(grains(r, n, lambda t: 1500 * np.exp(-t / 0.95), "stone", 0.45), 2), -3)
    m.add(norm(grains(r, n, lambda t: 80 * np.exp(-t / 0.8), "metal", 0.4)), -11)
    m.add(norm(grains(r, n, lambda t: 260 * np.exp(-t / 0.5), "glass", 0.3)), -17, 0.1)
    roar = noise(r, n, lo=26, hi=300, tilt=-3)
    m.add(norm(roar) * seg(n, (0, 1), (1.2, 0.7), (5.4, 0)), -5)
    m.add(norm(noise(r, n, lo=150, hi=1800, tilt=-3) * seg(n, (0, 0.2), (0.8, 1), (5.4, 0))), -15)
    return street(r, bass_up(m.x, 0.5), 0.15)


@sound("metal_groan", n=4, role="voice")
def metal_groan(r, v, s):
    d = r.u(1.7, 2.7)
    n = N(d)
    up = r.u(0, 1) < 0.5
    a, b = r.lu(32, 60), r.lu(70, 130)
    f = segx(n, (0, a if up else b), (d * 0.5, b if up else a), (d, r.near(a)))
    x = groan(r, d, f, 20, r.near(130), 3000, 0.45, 0.35, 2.2) * bump(n, d * r.u(0.35, 0.6), 1.3, 1.1)
    x = warp(np.concatenate([x, np.zeros(N(0.8))]), segx(n, (0, 0.9), (d * 0.5, 1.12), (d, 0.8)))
    return tail(r, x, 0.8, 2400, 80, 0.015, 0.25)


@sound("metal_snap", n=4, role="hit", tone="steel")
def metal_snap(r, v, s):
    m = Mix(1.5)
    m.add(shock(r, 0.8, 0.02), -1)
    m.add(snap(r, 5, 1800, 9500), -5)
    m.add(clang(r, r.near(330, 0.15), 26, 0.3, 0.05, 0.6, dur=0.9), -2)
    m.add(beam(r, r.near(180, 0.15), 0.9, 0.06, 10, 1.3), -6)
    m.add(thump(r, 220, 60, 0.02, 0.3, 4), -2)
    m.add(zing(r, 0.8, 300, 8000, 0.02, 4, 0.04, 0.6), -14, 0.01)
    return m.x


@sound("crane_fall", n=1, role="huge")
def crane_fall(r, v, s):
    d = 5.8
    m = Mix(d)
    n = N(1.7)
    m.add(groan(r, 1.7, segx(n, (0, 24), (1.7, 88)), 24, 90, 2600, 0.6, 0.3, 2.4) * seg(n, (0, 0), (0.3, 0.6), (1.6, 1), (1.7, 0)), -4)
    cable_break(r, m, 1.3, -6)
    m.add(whoosh(r, 1.6, ((0, 90), (0.8, 420), (1, 500)), 0.8, 0.9, 2, 0.4), -9, 0.1)
    at = 1.6
    for k in range(11):                                                    # the lattice folds up, bay by bay
        t = at + 0.11 * k * r.u(0.7, 1.35)
        m.add(clang(r, r.lu(110, 420), 26, r.u(0.3, 0.7), 0.1, 0.6, dur=1.2), -2 - 0.7 * k - r.u(0, 4), t)
        m.add(beam(r, r.lu(90, 260), 1.1, 0.12, 9, 1.4), -7 - 0.7 * k, t)
        m.add(thump(r, 170, r.near(48), 0.03, 0.4, 4), -3 - 0.8 * k, t)
    m.add(shock(r, 2, 0.05), -1, at)
    m.add(boom(r, 1.2, 3000, 70, 0.12, 4), -4, at)
    m.add(thump(r, 100, 30, 0.08, 1.2, 3.5), 0, at)
    m.add(norm(grains(r, N(3.0), lambda t: 240 * np.exp(-t / 0.7), "metal", 0.4)), -6, at)
    m.add(rubble(r, 3.0, 420, 0.35, 0.6), -8, at)
    m.add(groan(r, 1.6, 30, 18, 120, 1800, 0.5) * bump(N(1.6), 0.5), -14, at + 1.1)
    return street(r, bass_up(m.x, 0.4), 0.15)


def crumple(r, d, heavy=0.4):
    """Sheet steel folding: a hundred small buckles."""
    n = N(d)
    x = grains(r, n, lambda t: 420 * np.exp(-t / (d * 0.3)), "metal", heavy, 0.1, 1.0)
    y = groan(r, d, 70, 18, 180, 2800, 0.12, 0.8, 2.4) * bump(n, d * 0.2)
    return norm(drive(x, 2.4) + 0.7 * y)


@sound("car_crush", n=3, role="big", tone="steel")
def car_crush(r, v, s):
    m = Mix(1.7)
    m.add(thump(r, 180, 54, 0.025, 0.4, 4), 0)
    m.add(shock(r, 1.2, 0.03), -4)
    m.add(clang(r, r.near(150), 26, 0.16, 0.4, 0.6, dur=0.5), -3)
    m.add(crumple(r, 1.0), -2, 0.005)
    m.add(norm(grains(r, N(1.2), lambda t: 1500 * np.exp(-t / 0.05) + 90 * np.exp(-t / 0.35), "glass", 0.3)), -8, 0.03)
    m.add(hiss(r, 0.7, 1500, 7000, 0.03), -20, 0.2)
    m.add(clang(r, r.near(340), 18, 0.2, 0.2, dur=0.4), -10, r.u(0.45, 0.7))   # a hubcap, a door
    return bass_up(m.x, 0.35)


def explosion(r, k):
    """k: 0 a grenade, 1 a car, 2 a fuel tank."""
    d = [1.3, 2.4, 4.4][k]
    m = Mix(d)
    m.add(shock(r, [1.1, 1.9, 3.0][k], [0.03, 0.05, 0.09][k]), 0)
    m.add(snap(r, [6, 10, 16][k], 700, 9000), -4)
    m.add(boom(r, [0.7, 1.3, 2.4][k], [7000, 6000, 5200][k], [120, 80, 55][k], [0.05, 0.10, 0.20][k], 5), -1)
    m.add(boom(r, d * 0.75, 700, 60, 0.3, 3, att=0.03), -7 + k, 0.02)
    m.add(thump(r, [190, 140, 110][k], [48, 35, 27][k], [0.03, 0.06, 0.10][k], [0.5, 1.0, 1.7][k], 4), 0)
    m.add(thump(r, [430, 340, 260][k], [150, 115, 90][k], 0.03, [0.18, 0.3, 0.5][k], 5), -5)
    n = N(d)
    m.add(norm(noise(r, n, lo=60, hi=1400, tilt=-3) * seg(n, (0, 0), (0.08 + 0.1 * k, 1), (d, 0)) ** 1.5), -10)   # fire taking air
    m.add(rubble(r, d * 0.85, 300 + 200 * k, 0.28 + 0.06 * k, d * 0.22), -10, 0.06 + 0.05 * k)
    m.add(norm(grains(r, N(d * 0.8), lambda t: (60 + 40 * k) * np.exp(-t / (d * 0.2)), "metal", 0.3)), -14, 0.08)
    return m.x


@sound("blast", n=3, role="huge", sets=("s", "m", "l"))
def blast(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    return street(r, bass_up(drive(explosion(r, k), 1.4), 0.5), 0.14 + 0.05 * k)


@sound("blast_far", n=2, role="big")
def blast_far(r, v, s):
    """The same thing three streets away: no crack left, only the roll."""
    m = Mix(4.5)
    m.add(boom(r, 2.2, 700, 50, 0.4, 3, att=0.02), 0)
    m.add(thump(r, 85, 30, 0.10, 1.4, 3), -2)
    for k in range(5):
        m.add(boom(r, 1.6, 420, 45, 0.4, 2.5, att=0.05), -5 - 3 * k, 0.25 + 0.33 * k * r.u(0.8, 1.2))
    return bass_up(lp(m.x, 1100, 1), 0.5)


@sound("car_blast", n=2, role="huge")
def car_blast(r, v, s):
    m = Mix(2.8)
    m.add(explosion(r, 1), 0)
    m.add(crumple(r, 1.2, 0.5), -8, 0.02)
    m.add(norm(grains(r, N(1.6), lambda t: 1500 * np.exp(-t / 0.05) + 120 * np.exp(-t / 0.4), "glass", 0.3)), -11, 0.04)
    for k in range(3):
        m.add(clang(r, r.lu(160, 420), 22, r.u(0.2, 0.4), 0.2, dur=0.7), -8 - 2 * k, r.u(0.5, 1.6))
    return street(r, bass_up(drive(m.x, 1.3), 0.45), 0.16)


def rush(r, d, body=300, fall=None):
    """A lot of water going somewhere."""
    n = N(d)
    env = seg(n, (0, 0), (0.05, 1), (d * 0.4, 0.7), (d, 0))
    x = noise(r, n, lo=70, hi=7000, tilt=-3.5) * (1 + 0.35 * noise(r, n, lo=3, hi=22))
    x = eq(x, body, 6, 0.7)
    b = grains(r, n, 500, "water", 0.4)
    return norm((x / rms(x) + 0.7 * b / rms(b)) * env)


@sound("tank_burst", n=1, role="huge")
def tank_burst(r, v, s):
    m = Mix(5.2)
    m.add(shock(r, 1.8, 0.05), 0)
    m.add(clang(r, 88, 30, 0.7, 0.4, 0.55, dur=2.0), -2)
    m.add(clang(r, 210, 26, 0.35, 0.15, dur=0.9), -7)
    m.add(thump(r, 130, 38, 0.05, 0.9, 4), 0)
    m.add(groan(r, 0.9, segx(N(0.9), (0, 40), (0.9, 120)), 20, 120, 2200, 0.4) * bump(N(0.9), 0.3), -8, 0.05)
    m.add(rush(r, 4.6, 240), -2, 0.12)
    m.add(boom(r, 1.6, 900, 55, 0.3, 3, att=0.05), -5, 0.55)              # it hits the street
    m.add(rush(r, 3.6, 420), -5, 0.6)
    m.add(norm(grains(r, N(3), lambda t: 260 * np.exp(-t / 1.0), "water", 0.25, 0, 0.7)), -12, 1.4)
    return street(r, bass_up(m.x, 0.35), 0.1)


@sound("splash", n=3, role="hit", sets=("s", "m", "l"), tone=None)
def splash(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    d = [0.5, 1.0, 1.9][k]
    m = Mix(d)
    n = N(d)
    m.add(thump(r, 210 - 50 * k, 74 - 16 * k, 0.02, 0.15 + 0.12 * k, 3), -6 + 3 * k)
    x = noise(r, n, lo=300 - 90 * k, hi=9000, tilt=-2.5)
    m.add(norm(x * ad(n, 0.004 + 0.01 * k, d * 0.75)), 0)
    m.add(norm(grains(r, n, lambda t: (300 + 200 * k) * np.exp(-t / (d * 0.35)), "water", 0.3)), -5, 0.03)
    m.add(norm(grains(r, n, lambda t: 200 * min(1, t / (d * 0.3)) * np.exp(-t / (d * 0.4)), "water", 0.12, 0, 0.5)), -13, 0.05)
    return m.x


@sound("dust_fall", n=3, role="soft", tone="gust")
def dust_fall(r, v, s):
    d = 1.6
    n = N(d)
    x = grains(r, n, lambda t: 240 * np.exp(-((t - 0.35) / 0.4) ** 2), "stone", 0.12, 0, 0.6)
    y = noise(r, n, lo=900, hi=6000, tilt=-2) * bump(n, 0.4)
    return norm(x) + 0.16 * norm(y)


# ---------------------------------------------------------------- things that go on

@sound("water_pour", role="loop", loop=True)
def water_pour(r, v, s):
    n = LN(5.0)
    x = noise(r, n, lo=110, hi=8000, tilt=-3) * (1 + 0.3 * noise(r, n, lo=2, hi=16))
    x = eq(x, 420, 5, 0.7, True)
    b = grains(r, n, 420, "water", 0.35, loop=True)
    return x / rms(x) + 0.8 * b / rms(b)


@sound("fire", role="loop", loop=True)
def fire(r, v, s):
    n = LN(7.0)
    low = noise(r, n, lo=35, hi=260, tilt=-3) * drift(r, n, 5, 0.35, 1.0)
    mid = noise(r, n, lo=250, hi=3000, tilt=-3) * drift(r, n, 7, 0.3, 1.0)
    pops = grains(r, n, 26, "stone", 0.12, 0, 0.55, loop=True, spread=9)
    c = np.zeros(n)
    k = r.g.poisson(11 * n / SR)
    c[r.g.integers(0, n, k)] = r.g.lognormal(0, 0.8, k) * r.g.choice([-1, 1], k)
    c = bp(c, 1400, 9000, 1, True)
    return low / rms(low) + 0.55 * mid / rms(mid) + 0.6 * pops / rms(pops) + 0.4 * c / rms(c)


@sound("smoke", role="bed", loop=True)
def smoke(r, v, s):
    n = LN(6.0)
    x = noise(r, n, lo=120, hi=2600, tilt=-4) * drift(r, n, 3, 0.4, 1.0)
    p = grains(r, n, 8, "stone", 0.08, 0, 0.4, loop=True, spread=9)
    return x / rms(x) + 0.35 * p / rms(p)


@sound("dust_haze", role="bed", loop=True)
def dust_haze(r, v, s):
    """After a collapse: grit still raining down, somewhere a pebble."""
    n = LN(8.0)
    x = noise(r, n, lo=90, hi=1500, tilt=-4) * drift(r, n, 1.5, 0.5, 1.0)
    p = grains(r, n, lambda t: 34 + 26 * np.sin(TAU * t / (n / SR) * 2), "stone", 0.12, 0, 0.6, loop=True, spread=8)
    return x / rms(x) + 0.7 * p / rms(p)


@sound("car_alarm", role="loop", loop=True)
def car_alarm(r, v, s):
    n = LN(3.2)
    m = Mix(n=n, loop=True)
    for k in range(8):                                                     # horn, horn, horn
        q = N(0.24)
        x = saw(phase(np.full(q, 415.0)), 0.8, 22) + saw(phase(np.full(q, 494.0)), 0.8, 20)
        m.add(norm(x) * seg(q, (0, 0), (0.012, 1), (0.2, 1), (0.24, 0)), 0, 0.02 + 0.4 * k)
    x = formants(drive(m.x, 1.8), [(620, 300, 1.0), (1500, 500, 0.8), (2800, 700, 0.4)], True, 0.05)
    return x


@sound("train_roll", role="loop", loop=True, tone="engine")
def train_roll(r, v, s):
    """Two bogies over a joint, again and again, on steel that never stops humming."""
    d = LN(2.4)
    m = Mix(n=d, loop=True)
    beat = d / SR / 2
    for k in range(2):
        for at, a in ((0.0, 0), (0.125, -1.5), (0.52, -1), (0.645, -2.5)):
            t = k * beat + at
            m.add(thump(r, 150, r.near(56), 0.02, 0.2, 3.5), a, t)
            m.add(clang(r, r.near(420, 0.05), 18, 0.08, 0.15, dur=0.2), a - 9, t)
            m.add(beam(r, r.near(230, 0.04), 0.5, 0.15, 7, 0.6), a - 15, t)
    low = noise(r, d, lo=30, hi=240, tilt=-2.5)
    mid = noise(r, d, lo=250, hi=2400, tilt=-3.5) * drift(r, d, 8, 0.6, 1)
    ring = modes(noise(r, d), [1130, 1870, 2690, 3420], 0.25, None, loop=True, n=d)
    return m.x + 0.26 * low + 0.12 * mid + 0.02 * ring / rms(ring)


@sound("train_brake", role="loop", loop=True)
def train_brake(r, v, s):
    n = LN(3.0)
    w = drift(r, n, 6, 0.994, 1.006)
    x = np.zeros(n)
    for f, a in ((1370, 1), (2055, 0.7), (2790, 0.45), (690, 0.5), (3480, 0.2)):
        x += a * np.sin(phase(f * w, True) + 0.8 * np.sin(phase(np.full(n, 38.0), True))) * drift(r, n, 9, 0.2, 1)
    x = drive(x, 2)
    g = groan(r, 0, 88, 16, 220, 3200, 0.2, 0.3, 2, 0.6, True, n)
    y = noise(r, n, lo=60, hi=900, tilt=-3)
    return x + 0.8 * g + 0.25 * y


@sound("debris_slide", role="loop", loop=True)
def debris_slide(r, v, s):
    n = LN(5.0)
    x = grains(r, n, 520, "stone", 0.38, loop=True)
    y = noise(r, n, lo=60, hi=1600, tilt=-3.5) * drift(r, n, 4, 0.5, 1)
    return drive(x, 1.6) / 0.2 * 0.2 + 0.05 * y


# ---------------------------------------------------------------- hits and thuds, by what is hit

def hit_of(r, kind, k):
    m = Mix(0.3 + 0.2 * k)
    big = 1 + 0.9 * k
    if kind == "concrete":
        m.add(split(r, 0.6 * big, 2 + k), -2)
        m.add(thump(r, 240 - 40 * k, 92 - 18 * k, 0.013, 0.1 + 0.07 * k, 3), -2)
        m.add(rubble(r, 0.3 + 0.25 * k, 240 + 140 * k, 0.14 + 0.06 * k, 0.09 + 0.04 * k, hi=0.75), -9, 0.006)
    elif kind == "brick":
        m.add(split(r, 0.5 * big, 2 + k), -4)
        m.add(thump(r, 300 - 40 * k, 120 - 18 * k, 0.012, 0.09 + 0.05 * k, 3), -2)
        m.add(rubble(r, 0.35 + 0.25 * k, 320 + 160 * k, 0.2, 0.10 + 0.05 * k, hi=0.7), -5, 0.005)
    elif kind == "metal":
        m.add(clang(r, r.near(520, 0.2) / big ** 0.6, 24, 0.16 * big ** 0.4, 0.07, 0.55, dur=0.35 + 0.25 * k), 0)
        m.add(thump(r, 260 - 40 * k, 95 - 18 * k, 0.012, 0.1 + 0.07 * k, 3), -4)
        m.add(snap(r, 3, 2600, 9500), -11)
    elif kind == "glass":
        m.add(snap(r, 3, 3000, 11000), -4)
        f = dense(r, 1400 / big ** 0.4, 9000, 16)
        m.add(norm(modes(strike(r, 0.05, 0.6), f, 0.07, (f / f[0]) ** -0.3, N(0.25))), -2)
        m.add(norm(grains(r, N(0.35 + 0.2 * k), lambda t: 900 * np.exp(-t / 0.05), "glass", 0.25)), -4, 0.004)
    elif kind == "asphalt":
        m.add(thump(r, 210 - 35 * k, 74 - 14 * k, 0.014, 0.12 + 0.07 * k, 3), 0)
        m.add(snap(r, 4, 700, 4500), -7)
        m.add(rubble(r, 0.3 + 0.2 * k, 260 + 120 * k, 0.08, 0.08, hi=0.5), -8, 0.003)
    elif kind == "dirt":
        m.add(thump(r, 170 - 30 * k, 60 - 10 * k, 0.018, 0.14 + 0.07 * k, 2.5), 0)
        m.add(boom(r, 0.14 + 0.08 * k, 1300, 120, 0.02, 2.5), -5)
        m.add(grit(r, 0.16 + 0.08 * k, 700, 4200), -11, 0.004)
    elif kind == "wood":
        f = np.array([1, 1.7, 2.6, 3.9, 5.1, 7.0]) * r.near(230, 0.15) / big ** 0.4
        m.add(norm(modes(strike(r, 0.3, 0.5), f, lambda q: 0.07 * big ** 0.3 * (500 / q) ** 0.6, [1, .9, .7, .5, .4, .3], N(0.3))), 0)
        m.add(thump(r, 230 - 30 * k, 95 - 14 * k, 0.012, 0.1 + 0.05 * k, 2.5), -3)
        for q in range(2 + k):
            m.add(snap(r, 2.5, 900, 6000), -8 - 2 * q, r.u(0.002, 0.05))
    elif kind == "plaster":
        m.add(thump(r, 260, 120, 0.012, 0.08 + 0.04 * k, 2.5), -2)
        m.add(split(r, 0.5, 2), -6)
        m.add(rubble(r, 0.35 + 0.2 * k, 420, 0.1, 0.1, hi=0.5), -4, 0.004)
        m.add(hiss(r, 0.3, 900, 5000, 0.02), -17)
    elif kind == "robot":
        m.add(clang(r, r.near(300, 0.15) / big ** 0.5, 26, 0.11 * big ** 0.4, 0.12, 0.5, dur=0.3 + 0.2 * k), -1)
        m.add(thump(r, 220 - 30 * k, 74 - 12 * k, 0.016, 0.16 + 0.08 * k, 4), 0)
        m.add(snap(r, 4, 1800, 8000), -7)
        m.add(arc(r, 0.12 + 0.08 * k, 140), -15, 0.01)
    elif kind == "field":
        n = N(0.4 + 0.2 * k)
        x = np.sin(phase(segx(n, (0, 900 / big), (0.08, 240 / big), (n / SR, 150 / big))) + 2.5 * np.sin(phase(np.full(n, 63.0))))
        m.add(drive(x, 2) * ad(n, 0.001, n / SR), -2)
        m.add(arc(r, 0.25, 200), -6)
        m.add(thump(r, 190, 70, 0.02, 0.2, 3), -4)
    return m.x


def _hits():
    for kind in ("concrete", "brick", "metal", "glass", "asphalt", "dirt", "wood", "plaster", "robot", "field"):
        def fn(r, v, s, kind=kind):
            return hit_of(r, kind, {"s": 0, "m": 1, "l": 2}[s])
        tone = {"metal": "steel", "robot": "steel", "glass": None, "asphalt": "blow", "dirt": "blow", "field": "field"}.get(kind, "stone")
        sound("hit_" + kind, n=3, role="hit", sets=("s", "m", "l"), tone=tone)(fn)


_hits()


def thud_of(r, kind, k):
    """Something loose coming down: 0 a brick, 1 a door, 2 a car or a slab."""
    m = Mix([0.25, 0.6, 1.3][k])
    if kind == "stone":
        if k == 0:
            m.add(norm(modes(strike(r, 0.35, 0.6), dense(r, 260, 3600, 9), 0.028, None, N(0.12))), 0)
            m.add(thump(r, 250, 120, 0.01, 0.06, 2.5), -4)
            m.add(grit(r, 0.06, 1200, 7000), -14)
        elif k == 1:
            m.add(thump(r, 185, 66, 0.018, 0.2, 3.5), 0)
            m.add(norm(modes(strike(r, 0.8, 0.6), dense(r, 170, 2600, 12), 0.045, None, N(0.2))), -4)
            m.add(split(r, 0.8, 2), -10)
            m.add(rubble(r, 0.5, 260, 0.22, 0.1, hi=0.8), -10, 0.01)
        else:
            m.add(slab(r, 2.4), 0)
            m.add(rubble(r, 1.1, 480, 0.36, 0.2), -8, 0.01)
    elif kind == "metal":
        if k == 0:
            m.add(clang(r, r.near(900, 0.3), 14, 0.1, 0.06, dur=0.22), 0)
        elif k == 1:
            m.add(clang(r, r.near(300, 0.25), 24, 0.24, 0.12, dur=0.6), 0)
            m.add(thump(r, 200, 78, 0.015, 0.16, 3), -4)
        else:
            m.add(clang(r, r.near(120, 0.2), 28, 0.34, 0.35, 0.6, dur=1.1), 0)
            m.add(thump(r, 150, 46, 0.028, 0.42, 4), 0)
            m.add(crumple(r, 0.5), -8)
    elif kind == "glass":
        m.add(norm(grains(r, N([0.2, 0.5, 0.9][k]), lambda t: [500, 1200, 2000][k] * np.exp(-t / [0.03, 0.06, 0.1][k]), "glass", 0.3)), 0)
        m.add(thump(r, 240, 110, 0.01, 0.07, 2.5), -9)
    elif kind == "soft":                                                   # dirt, asphalt, water's edge
        m.add(thump(r, [200, 150, 115][k], [90, 56, 38][k], 0.02, [0.09, 0.2, 0.45][k], 3), 0)
        m.add(boom(r, [0.08, 0.2, 0.4][k], 1200, 90, 0.02, 3), -6)
        m.add(grit(r, [0.06, 0.12, 0.2][k], 600, 4000), -14)
    elif kind == "wood":
        f = np.array([1, 1.6, 2.5, 3.8, 5.3]) * r.near(260, 0.2) / (1 + 0.6 * k)
        m.add(norm(modes(strike(r, 0.4, 0.5), f, lambda q: 0.09 * (500 / q) ** 0.6, [1, .9, .7, .5, .3], N(0.3))), 0)
        m.add(thump(r, 200, 85, 0.013, 0.1 + 0.05 * k, 2.5), -4)
    return m.x


def _thuds():
    for kind, n in (("stone", 5), ("metal", 4), ("glass", 3), ("soft", 3), ("wood", 3)):
        def fn(r, v, s, kind=kind):
            return thud_of(r, kind, {"s": 0, "m": 1, "l": 2}[s])
        tone = {"metal": "steel", "glass": None, "soft": "blow"}.get(kind, "stone")
        sound("thud_" + kind, n=n, role="hit", sets=("s", "m", "l"), tone=tone)(fn)


_thuds()
