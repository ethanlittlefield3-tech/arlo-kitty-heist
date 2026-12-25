"""The block itself: air, wires, birds, the force field, a train."""
from synth import *
from exo import field


@sound("city_air", role="bed", loop=True, stereo=True)
def city_air(r, v, s):
    """An evicted city at golden hour: far traffic, wind between fronts, nothing close."""
    n = LN(16.0)
    a = noise(r, n, lo=32, hi=260, tilt=-4) * drift(r, n, 0.35, 0.6, 1.0)
    b = sweep_bp(noise(r, n, lo=120, tilt=-3), lambda t: 340 + 160 * np.sin(TAU * 2 * t / (n / SR)), 0.8, True, 2048) * drift(r, n, 0.5, 0.25, 1.0)
    c = noise(r, n, lo=1500, hi=6000, tilt=-4) * drift(r, n, 0.6, 0.1, 1.0)
    x = a / rms(a) + 0.5 * b / rms(b) + 0.10 * c / rms(c)
    far = Mix(n=n, loop=True)                                              # once or twice, something heavy far off
    far.add(lp(thump(r, 80, 34, 0.08, 1.6, 2), 260), -5, 5.2)
    far.add(lp(clang(r, 190, 20, 0.7, 0.4, dur=1.6), 700, 1), -21, 11.4)
    y = wide_loop(r, x, 0.75, 90)
    return y + np.stack([far.x * 0.9, far.x * 0.6])


@sound("field_hum", role="loop", loop=True, tone="engine")
def field_hum(r, v, s):
    n = LN(6.0)
    x = field(r, n, np.full(n, 55.0), 0.5, 0.7, True)
    x = sweep_lp(x, lambda t: 420 + 260 * np.sin(TAU * 1 * t / (n / SR)), 2, True)
    sh = np.zeros(n)
    for f in (880, 1108, 1320, 1761, 2217):
        sh += np.sin(phase(np.full(n, float(f)), True)) * drift(r, n, 1.4, 0, 1) ** 2
    a = arc(r, 0, 9, 2500, 9000, n, True)
    return x / rms(x) + 0.10 * sh + 0.10 * a / rms(a)


@sound("wires", role="bed", loop=True)
def wires(r, v, s):
    """Wind singing in cables."""
    n = LN(9.0)
    grid = T(n)
    out = np.zeros(n)
    for f, a in ((232, 1), (349, .7), (523, .45), (701, .25)):
        w = drift(r, n, 0.5, 0.94, 1.07)
        y = sweep_bp(noise(r, n, lo=100), lambda t, f=f, w=w: f * np.interp(t, grid, w), 22, True, 4096)
        out += a * y / rms(y) * drift(r, n, 0.45, 0.0, 1.0) ** 1.5
    air = noise(r, n, lo=150, hi=1500, tilt=-4)
    return out + 0.35 * air


@sound("birds", role="bed", loop=True)
def birds(r, v, s):
    """Swifts and sparrows that have not been told. Sparse on purpose."""
    n = LN(14.0)
    m = Mix(n=n, loop=True)
    t = 0.5
    while t < 13.2:
        kind = r.i(0, 2)
        k = r.i(3, 8)
        base = r.lu(3000, 4700)
        level = r.u(-16, -2)
        for j in range(k):
            d = r.u(0.03, 0.075) if kind else r.u(0.09, 0.16)
            q = N(d)
            up = r.u(0.75, 1.3)
            f = segx(q, (0, base * r.near(1, 0.05)), (d * 0.5, base * up), (d, base * r.u(0.7, 1.05)))
            y = np.sin(phase(f)) * np.sin(np.linspace(0, np.pi, q)) ** 1.5
            y = lp(np.concatenate([y, np.zeros(N(0.01))]), 6500, 1)
            m.add(y, level + r.u(-3, 0), t)
            m.add(y * 0.22, level - 3, t + 0.11)
            m.add(y * 0.12, level - 5, t + 0.21)
            t += d + r.u(0.02, 0.07)
        t += r.u(0.7, 2.4)
    return m.x


@sound("field_touch", n=3, role="hit", tone="field")
def field_touch(r, v, s):
    """The border says no: a sheet of current bending."""
    m = Mix(1.1)
    n = N(1.0)
    f = 96 * (1 + 0.5 * np.exp(-T(n) / 0.05)) * r.near(1, 0.05)
    x = field(r, n, f, 0.8, 9)
    x = sweep_lp(x, curve((0, 6500), (0.12, 1800), (1.0, 220)), 2) * (1 + 0.6 * np.sin(phase(segx(n, (0, 34), (1.0, 7)))))
    m.add(norm(x * ad(n, 0.002, 0.9)), -1)
    m.add(arc(r, 0.35, 200) * np.linspace(1, 0, N(0.35)) ** 2, -5)
    m.add(thump(r, 190, 62, 0.025, 0.3, 3), -2)
    m.add(shock(r, 0.7, 0.02), -7)
    return m.x


@sound("train_horn", n=2, role="big", tone=None)
def train_horn(r, v, s):
    """Five chimes through the canyon of the street."""
    d = [2.6, 1.3][v]
    n = N(d)
    x = horn(r, n, [311, 370, 415, 494, 622], 1.15, 0.05, 0.05, 0.002, ((640, 500, 1.0), (1500, 900, 0.7), (2900, 1200, 0.3)), 0.07)
    x = x * seg(n, (0, 0), (0.07, 1), (d - 0.18, 0.95), (d, 0))
    x = x + 0.25 * norm(horn(r, n, [155.5, 185], 1.1)) * seg(n, (0, 0), (0.1, 1), (d - 0.15, 0.9), (d, 0))
    return street(r, tail(r, x, 1.6, 2600, 150, 0.05, 0.3), 0.2)
