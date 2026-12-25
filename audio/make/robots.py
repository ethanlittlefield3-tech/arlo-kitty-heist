"""The robots. Each has one voice made of torn low tones and steel; none of them is cute."""
from synth import *
from exo import cable_break, field
from breaking import split, slab, crumple, explosion, thud_of
from gadgets import pluck


def armour(r, k):
    """A blow on thick plate: more body than ring."""
    big = 1 + 0.8 * k
    m = Mix(0.4 + 0.2 * k)
    m.add(clang(r, r.near(270, 0.15) / big ** 0.5, 28, 0.13 * big ** 0.4, 0.12, 0.5, dur=0.35 + 0.2 * k), -1)
    m.add(thump(r, 230 - 30 * k, 72 - 12 * k, 0.017, 0.18 + 0.1 * k, 4), 0)
    m.add(thump(r, 410, 160, 0.01, 0.07, 4), -6)
    m.add(snap(r, 4, 1800, 8500), -7)
    m.add(rattle(r, 0.25, 48, fall=0.07, lo=0.0, hi=0.6), -15, 0.012)
    return m.x


@sound("robot_hit", n=4, role="hit", sets=("s", "m", "l"), tone="steel")
def robot_hit(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    m = Mix(0.5)
    m.add(armour(r, k), 0)
    m.add(arc(r, 0.14 + 0.06 * k, 130), -17, 0.012)
    return m.x


@sound("robot_weak_hit", n=4, role="big", tone="steel")
def robot_weak_hit(r, v, s):
    """The one you want to hear: the shell gives, the light inside shrieks."""
    m = Mix(1.1)
    m.add(shock(r, 1.0, 0.025), -2)
    m.add(thump(r, 190, 46, 0.028, 0.5, 4), 0)
    m.add(thump(r, 420, 150, 0.012, 0.1, 4), -5)
    m.add(crumple(r, 0.45), -4, 0.004)
    f = np.array([1, 1.48, 2.02, 2.71, 3.6, 4.9]) * r.near(1180, 0.06)     # a cracked glass bell
    y = modes(strike(r, 0.06, 0.4), f, lambda q: 0.55 * (1200 / q) ** 0.5, [1, .8, .7, .5, .35, .2], N(0.9))
    m.add(warp(norm(y), 1 - 0.18 * (1 - np.exp(-T(N(0.9)) / 0.25))), -8, 0.006)
    n = N(0.6)
    m.add(growl(r, n, segx(n, (0, 310), (0.12, 190), (0.6, 70)), 0.5, 4, 0.8) * ad(n, 0.003, 0.55), -9, 0.02)
    m.add(arc(r, 0.45, 150) * np.linspace(1, 0, N(0.45)), -10, 0.01)
    return bass_up(m.x, 0.35)


@sound("robot_blocked", n=4, role="hit", tone="steel")
def robot_blocked(r, v, s):
    """Nothing gives. A flat, thick, insolent TANK, and your blow goes past your ear."""
    m = Mix(0.7)
    m.add(clang(r, r.near(415, 0.08), 12, 0.10, 0.05, 0.4, dur=0.3, ratio=1.2), 0)
    m.add(clang(r, r.near(190, 0.08), 16, 0.13, 0.15, 0.5, dur=0.35), -4)
    m.add(thump(r, 260, 105, 0.01, 0.1, 4), -2)
    m.add(snap(r, 3, 2500, 10000), -7)
    n = N(0.45)
    f = segx(n, (0, r.near(2600)), (0.45, r.near(1100)))                  # the ricochet
    m.add(np.sin(phase(f) + 1.2 * np.sin(phase(f * 0.5))) * ad(n, 0.004, 0.42), -20, 0.012)
    return m.x


@sound("robot_stagger", n=2, role="voice")
def robot_stagger(r, v, s):
    m = Mix(1.5)
    n = N(1.2)
    f = segx(n, (0, 150), (0.18, 210), (0.5, 96), (1.2, 52))
    m.add(growl(r, n, f, 0.5, 5, 1.0, [(curve((0, 500), (0.2, 900), (1.2, 260)), 200, 1), (1500, 500, 0.6), (2900, 800, 0.25)]) * bump(n, 0.12, 1, 1.4), 0)
    m.add(groan(r, 1.2, 48, 18, 140, 2200, 0.35) * bump(n, 0.3), -6)
    for at in (0.12, 0.42, 0.62):
        m.add(armour(r, 1), -8, at * r.u(0.9, 1.1))
    m.add(servo(r, 0.9, 900, 240, 0.3), -14)
    return bass_up(m.x, 0.3)


@sound("robot_part_off", n=3, role="big", tone="steel")
def robot_part_off(r, v, s):
    m = Mix(1.6)
    n = N(0.32)
    tear = groan(r, 0.32, segx(n, (0, 90), (0.32, 420)), 22, 260, 4200, 0.14, 0.4, 2.6) * seg(n, (0, 0.3), (0.28, 1), (0.32, 0))
    m.add(tear, -5)
    m.add(shock(r, 1, 0.03), -8)
    at = 0.26
    m.add(shock(r, 1.2, 0.03), -2, at)
    m.add(clang(r, r.near(230), 28, 0.35, 0.08, dur=0.9), -3, at)
    m.add(thump(r, 200, 52, 0.022, 0.35, 4), 0, at)
    m.add(arc(r, 0.6, 130) * np.linspace(1, 0, N(0.6)), -10, at)
    m.add(norm(grains(r, N(0.7), lambda t: 160 * np.exp(-t / 0.12), "metal", 0.25, 0, 0.8)), -9, at)
    m.add(hiss(r, 0.6, 1500, 8500, 0.01), -15, at + 0.03)
    m.add(thud_of(r, "metal", 1), -8, at + r.u(0.45, 0.6))
    return bass_up(m.x, 0.3)


def rundown(r, d, f0, f1):
    """A motor losing its power."""
    n = N(d)
    x = stack(phase(segx(n, (0, f0), (d, f1))), [1, .5, .7, .3, .35, .15, .2, .1], r)
    return norm(lp(x, 3000) * seg(n, (0, 1), (d * 0.7, 0.8), (d, 0)))


@sound("robot_die_small", n=3, role="hit", tone="steel")
def robot_die_small(r, v, s):
    m = Mix(1.2)
    m.add(explosion(r, 0), 0)
    m.add(crumple(r, 0.5), -5, 0.01)
    n = N(0.5)
    m.add(growl(r, n, segx(n, (0, 420), (0.5, 90)), 0.75, 5, 1.0) * ad(n, 0.003, 0.45), -10)
    m.add(arc(r, 0.5, 120) * np.linspace(1, 0, N(0.5)), -11, 0.03)
    m.add(norm(grains(r, N(0.8), lambda t: 90 * np.exp(-t / 0.2), "metal", 0.3)), -8, 0.12)
    return m.x


@sound("robot_die", n=2, role="huge")
def robot_die(r, v, s):
    m = Mix(3.2)
    n = N(1.8)
    m.add(explosion(r, 1), 0)
    m.add(growl(r, n, segx(n, (0, 190), (0.3, 130), (1.8, 34)), 0.5, 5, 1.0, [(curve((0, 900), (1.8, 220)), 250, 1), (1600, 600, 0.5)]) * bump(n, 0.1, 1, 1.2), -6, 0.05)
    m.add(rundown(r, 1.9, 760, 40), -13, 0.05)
    m.add(crumple(r, 1.1, 0.5), -7, 0.05)
    at = r.u(0.75, 0.95)
    m.add(explosion(r, 0), -5, at)
    m.add(thud_of(r, "metal", 2), -2, at + 0.45)
    m.add(norm(grains(r, N(1.8), lambda t: 110 * np.exp(-t / 0.5), "metal", 0.4)), -10, 0.3)
    m.add(arc(r, 1.0, 60) * np.linspace(1, 0, N(1.0)), -15, 0.4)
    return bass_up(m.x, 0.4)


@sound("robot_die_big", n=1, role="huge")
def robot_die_big(r, v, s):
    m = Mix(6.6)
    n = N(3.4)
    m.add(explosion(r, 1), -3)
    m.add(growl(r, n, segx(n, (0, 88), (0.8, 118), (3.4, 24)), 0.5, 5, 1.0, [(curve((0, 340), (0.8, 720), (3.4, 170)), 200, 1), (1200, 500, 0.6), (2600, 800, 0.2)]) * bump(n, 0.7, 1, 1.1), -3, 0.1)
    m.add(groan(r, 3.0, segx(N(3.0), (0, 30), (1.5, 62), (3, 18)), 24, 80, 1800, 0.6) * bump(N(3.0), 1.2), -4, 0.2)
    for at, k, a in ((0.55, 0, -7), (1.05, 1, -4), (1.4, 0, -7), (1.95, 1, -3), (2.6, 2, 0)):
        m.add(explosion(r, k), a, at * r.u(0.95, 1.05))
    m.add(slab(r, 4), -1, 3.05)
    m.add(thud_of(r, "metal", 2), -2, 3.1)
    m.add(clang(r, 74, 30, 0.8, 0.5, 0.55, dur=2.2), -5, 3.06)
    m.add(norm(grains(r, N(3.0), lambda t: 160 * np.exp(-t / 0.7), "metal", 0.45)), -8, 2.6)
    m.add(rundown(r, 2.6, 420, 24), -14, 0.6)
    return street(r, bass_up(m.x, 0.4), 0.14)


@sound("robot_alert", n=3, role="voice")
def robot_alert(r, v, s):
    """It has seen you: two low blasts of a torn horn."""
    m = Mix(1.1)
    base = r.near(98, 0.08)
    for at, k, d in ((0, 1.0, 0.24), (0.27, 1.335, 0.62)):
        n = N(d)
        f = base * k * (1 - 0.12 * np.exp(-T(n) / 0.03))
        tr = [(curve((0, 380), (0.1, 980), (d, 620)), 260, 1.0), (1900, 500, 0.6), (3100, 700, 0.25)]
        m.add(growl(r, n, f, 1.0, 3.5, 0.5, tr, 0.12) * seg(n, (0, 0), (0.015, 1), (d * 0.6, 0.85), (d, 0)), 0, at)
    m.add(clicks(r, (0, 0, 0.7), f=800, ring=0.05), -10)
    return tail(r, m.x, 0.5, 2600, 150, 0.03, 0.2)


def tread(r, k):
    """A robot's foot: 0 a crawler's, 1 a Bulwark's, 2 the Landlord's."""
    m = Mix([0.3, 0.9, 2.4][k])
    if k == 0:
        m.add(clang(r, r.near(620, 0.1), 14, 0.05, 0.15, dur=0.14), -4)
        m.add(thump(r, 210, 88, 0.012, 0.1, 3), 0)
        m.add(grit(r, 0.05), -17)
    elif k == 1:
        m.add(thump(r, r.near(130), 40, 0.026, 0.42, 3.5), 0)
        m.add(thump(r, 330, 118, 0.014, 0.14, 4), -5)
        m.add(clang(r, r.near(185, 0.1), 26, 0.14, 0.3, dur=0.4), -8)
        m.add(rubble(r, 0.5, 300, 0.2, 0.12, hi=0.75), -12, 0.006)
        m.add(servo(r, 0.42, r.near(150), r.near(92), 0.3, 5), -16, 0.05)
        m.add(rattle(r, 0.4, 24, fall=0.12, lo=0.3, hi=0.9), -17, 0.03)
        m.add(hiss(r, 0.3, 700, 4500, 0.02), -20, 0.1)
    else:
        m.add(shock(r, 2.6, 0.07), -4)
        m.add(thump(r, r.near(92), 25, 0.07, 1.5, 3), 0)
        m.add(thump(r, 230, 74, 0.035, 0.5, 4), -4)
        m.add(boom(r, 0.9, 1700, 55, 0.12, 4), -5)
        m.add(slab(r, 3), -6, 0.012)
        m.add(rubble(r, 1.8, 520, 0.36, 0.35), -10, 0.03)
        m.add(norm(grains(r, N(1.6), lambda t: 70 * np.exp(-t / 0.4), "glass", 0.3)), -21, 0.05)   # its windows
        m.add(rattle(r, 1.2, 15, fall=0.4, lo=0.4, hi=1.0), -16, 0.06)                              # its pipes
        m.add(groan(r, 1.5, 22, 18, 70, 900, 0.6) * bump(N(1.5), 0.4), -12, 0.12)
    return m.x


@sound("robot_step", n=5, role={"s": "step", "m": "hit", "l": "big"}, sets=("s", "m", "l"))
def robot_step(r, v, s):
    k = {"s": 0, "m": 1, "l": 2}[s]
    x = tread(r, k)
    return bass_up(x, 0.45) if k else x


@sound("landlord_step", n=4, role="huge")
def landlord_step(r, v, s):
    return street(r, bass_up(drive(tread(r, 2), 1.3), 0.55), 0.12)


# ---------------------------------------------------------------- shots, rockets, falling machines

def shot(r, big=1.0, dry=False):
    m = Mix(0.55)
    m.add(shock(r, 0.8 * big, 0.02), 0)
    m.add(snap(r, 7 * big, 900, 9000), -3)
    m.add(thump(r, 260 / big ** 0.4, 72 / big ** 0.4, 0.016, 0.17 * big ** 0.5, 4.5), -1)
    m.add(boom(r, 0.18 * big ** 0.5, 5200, 220, 0.03, 4), -3)
    m.add(clang(r, r.near(900) / big ** 0.4, 12, 0.05, 0.06, dur=0.12), -14, 0.006)
    return m.x


@sound("bullet_shot", n=5, role="hit", tone="shot")
def bullet_shot(r, v, s):
    return street(r, shot(r), 0.12)[:N(0.6)]


@sound("hornet_shot", n=5, role="hit", tone="shot")
def hornet_shot(r, v, s):
    """A heavy gun on a light airframe: the shot and the frame's flinch."""
    m = Mix(0.5)
    m.add(shot(r, 1.6), 0)
    m.add(clang(r, r.near(330), 18, 0.09, 0.15, dur=0.2), -10, 0.012)
    m.add(clicks(r, (0, 0, 1.3), f=1500, ring=0.025), -15, 0.05)
    return street(r, bass_up(m.x, 0.3), 0.12)[:N(0.6)]


@sound("bullet_hit", n=5, role="hit", wav=True, tone="shot")
def bullet_hit(r, v, s):
    m = Mix(0.35)
    m.add(split(r, 0.4, 2), 0)
    m.add(thump(r, 280, 120, 0.01, 0.07, 3), -5)
    m.add(rubble(r, 0.22, 260, 0.06, 0.05, hi=0.5), -9, 0.004)
    if v % 2:
        n = N(0.3)
        f = segx(n, (0, r.lu(2400, 4200)), (0.3, r.lu(900, 1700)))
        m.add(np.sin(phase(f) + 1.5 * np.sin(phase(f * 0.51))) * ad(n, 0.003, 0.28), -15, 0.008)
    return m.x


@sound("bullet_pass", n=5, role="tick")
def bullet_pass(r, v, s):
    """A crack at the ear, then the tear in the air."""
    m = Mix(0.3)
    m.add(shock(r, 0.25, 0.006), 0)
    m.add(snap(r, 2.5, 2500, 12000), -4)
    m.add(whoosh(r, 0.2, ((0, 5200), (0.2, 3000), (1, 900)), 2.2, 0.08, 1, 1.6), -8, 0.002)
    return m.x


@sound("rocket_fire", n=3, role="big", tone="gust")
def rocket_fire(r, v, s):
    m = Mix(1.3)
    m.add(shock(r, 1.4, 0.04), -1)
    m.add(thump(r, 180, 52, 0.03, 0.4, 4), 0)
    n = N(1.2)
    m.add(jet(r, n, 520, 0.7, g=2.2) * seg(n, (0, 0), (0.012, 1), (0.2, 0.75), (1.2, 0)), -1)
    m.add(whoosh(r, 1.1, ((0, 900), (0.15, 3400), (1, 500)), 1.2, 0.12, 1, 1.5), -6)
    m.add(clang(r, 340, 16, 0.08, 0.2, dur=0.2), -12)
    return street(r, bass_up(m.x, 0.3), 0.14)[:N(1.6)]


@sound("rocket_blast", n=3, role="huge")
def rocket_blast(r, v, s):
    m = Mix(2.0)
    m.add(explosion(r, 0 if v == 0 else 1), 0)
    m.add(snap(r, 14, 1200, 9500), -4)
    return street(r, bass_up(drive(m.x, 1.5), 0.45), 0.15)


@sound("crash", n=3, role="huge", tone="steel")
def crash(r, v, s):
    m = Mix(2.6)
    m.add(shock(r, 1.8, 0.05), 0)
    m.add(thump(r, 160, 40, 0.035, 0.7, 4), 0)
    m.add(thud_of(r, "metal", 2), -1)
    m.add(crumple(r, 1.3, 0.55), -3, 0.01)
    m.add(boom(r, 0.6, 3000, 90, 0.07, 4), -5)
    for k in range(5):                                                     # it skips and drags
        m.add(clang(r, r.lu(150, 520), 24, r.u(0.15, 0.4), 0.15, dur=0.6), -6 - 1.5 * k, 0.16 + 0.2 * k * r.u(0.7, 1.3))
    m.add(rubble(r, 1.8, 420, 0.3, 0.4), -9, 0.03)
    m.add(arc(r, 0.8, 90) * np.linspace(1, 0, N(0.8)), -15, 0.1)
    return street(r, bass_up(m.x, 0.35), 0.12)


@sound("robot_servo", role="loop", loop=True)
def robot_servo(r, v, s):
    n = LN(3.0)
    x = servo(r, 0, 118, 118, 0.35, 5, True, n, 1900) + 0.6 * servo(r, 0, 76, 76, 0.3, 4, True, n, 1200)
    y = grains(r, n, 14, "metal", 0.3, 0.2, 0.9, loop=True)
    return x * drift(r, n, 5, 0.55, 1.0) + 0.25 * y / rms(y)


@sound("rocket_fly", role="loop", loop=True)
def rocket_fly(r, v, s):
    n = LN(2.5)
    x = jet(r, n, 620, 0.9, -2.5, True, 2.2)
    ph = phase(np.full(n, 88.0), True)
    return x + 0.35 * norm(saw(ph, 1.1, 30))


@sound("robot_burn", role="loop", loop=True)
def robot_burn(r, v, s):
    n = LN(5.0)
    x = jet(r, n, 260, 0.6, -4, True, 1.6, 5000) * drift(r, n, 8, 0.35, 1.0)
    a = arc(r, 0, 14, 1800, 9000, n, True)
    ph = phase(np.full(n, 150.0) * drift(r, n, 4, 0.94, 1.06), True)
    w = lp(stack(ph, [1, .6, .7, .3, .4, .2, .2]), 1800, 2, True) * drift(r, n, 6, 0.0, 1.0)
    return x / rms(x) + 0.35 * a / rms(a) + 0.4 * w / rms(w)


# ---------------------------------------------------------------- Bulwark: a wall that walks

@sound("bulwark_charge", n=2, role="big")
def bulwark_charge(r, v, s):
    d = 1.7
    m = Mix(d)
    n = N(d)
    tr = [(curve((0, 260), (d, 720)), 200, 1.0), (curve((0, 900), (d, 1500)), 400, 0.6), (2600, 700, 0.25)]
    m.add(growl(r, n, segx(n, (0, 44), (0.4, 62), (d, 96)), 0.5, 5, 0.9, tr) * seg(n, (0, 0), (0.1, 0.8), (d * 0.85, 1), (d, 0)), 0)
    t, gap = 0.18, 0.36
    while t < d - 0.1:                                                     # it gets up to speed
        m.add(tread(r, 1), -6 + 3 * t, t)
        t += gap
        gap *= 0.82
    m.add(servo(r, d, 160, 520, 0.3, 5), -12)
    return bass_up(m.x, 0.4)


@sound("bulwark_slam", n=3, role="huge")
def bulwark_slam(r, v, s):
    m = Mix(1.9)
    m.add(shock(r, 2.0, 0.05), 0)
    m.add(thump(r, 135, 34, 0.045, 0.9, 4), 0)
    m.add(thump(r, 360, 112, 0.02, 0.22, 4.5), -4)
    m.add(clang(r, r.near(112, 0.06), 30, 0.4, 0.3, 0.6, dur=1.2), -3)
    m.add(boom(r, 0.6, 2600, 80, 0.07, 4), -4)
    m.add(split(r, 1.8, 5), -7, 0.01)
    m.add(rubble(r, 1.3, 520, 0.35, 0.28), -8, 0.02)
    return street(r, bass_up(m.x, 0.45), 0.12)


@sound("bulwark_trip", n=2, role="huge", tone="stone")
def bulwark_trip(r, v, s):
    m = Mix(2.6)
    n = N(1.0)
    m.add(growl(r, n, segx(n, (0, 90), (0.3, 170), (1.0, 60)), 0.5, 5, 1.0) * bump(n, 0.3), -3)
    m.add(groan(r, 0.9, segx(N(0.9), (0, 40), (0.9, 130)), 20, 130, 2400, 0.35) * bump(N(0.9), 0.5), -5)
    m.add(tread(r, 1), -5, 0.08)
    m.add(tread(r, 1), -3, 0.34)
    at = 0.86
    m.add(clang(r, 96, 30, 0.5, 0.4, 0.6, dur=1.4), -2, at)
    m.add(slab(r, 3.2), 0, at)
    m.add(shock(r, 2, 0.05), -2, at)
    m.add(boom(r, 0.8, 2400, 70, 0.09, 4), -4, at)
    m.add(rubble(r, 1.5, 520, 0.36, 0.3), -7, at)
    m.add(rattle(r, 1.0, 18, fall=0.3, lo=0.4, hi=1.0), -10, at + 0.05)
    return bass_up(m.x, 0.4)


@sound("bulwark_shell", n=2, role="big", tone="shot")
def bulwark_shell(r, v, s):
    """A slow, fat mortar: THOONK."""
    m = Mix(1.2)
    n = N(0.8)
    m.add(thump(r, 120, 62, 0.03, 0.5, 3.5), 0)
    tube = modes(strike(r, 2.0, 0.6), np.array([94, 188, 283, 471, 660]), [0.32, 0.22, 0.16, 0.1, 0.07], [1, .8, .6, .35, .2], n)
    m.add(norm(tube), -2)
    m.add(boom(r, 0.35, 1800, 90, 0.05, 4), -5)
    m.add(hiss(r, 0.5, 500, 4000, 0.02), -13, 0.03)
    m.add(whoosh(r, 0.9, ((0, 300), (0.3, 800), (1, 420)), 2, 0.3), -13, 0.05)
    return street(r, bass_up(m.x, 0.4), 0.14)[:N(1.4)]


@sound("bulwark_guard", n=2, role="big", tone="steel")
def bulwark_guard(r, v, s):
    m = Mix(1.7)
    m.add(shock(r, 1.2, 0.03), -2)
    m.add(clang(r, r.near(140), 30, 0.6, 0.15, 0.6, dur=1.5), 0)
    m.add(beam(r, 118, 1.0, 0.15, 9, 1.4), -8)
    m.add(thump(r, 210, 56, 0.022, 0.35, 4), 0)
    m.add(servo(r, 0.8, 200, 720, 0.4, 5), -9, 0.04)
    n = N(0.7)
    m.add(growl(r, n, segx(n, (0, 130), (0.7, 74)), 0.5, 4, 0.9) * bump(n, 0.12), -9, 0.08)
    return bass_up(m.x, 0.35)


# ---------------------------------------------------------------- Paver: a road machine that builds walls

def diesel(r, n, hz, load=0.6, loop=False, knock=0.6):
    """A big slow engine. hz = firings a second."""
    ph = phase(np.full(n, float(hz)) if not isinstance(hz, np.ndarray) else hz, loop)
    c = np.floor((ph - ph[0]) / TAU + 1e-9).astype(int)
    hits = np.concatenate([[1], np.diff(c)]) > 0
    lvl = np.array([1.0, 0.72, 0.9, 0.66, 0.95, 0.78])
    exc = np.zeros(n)
    exc[hits] = lvl[c[hits] % 6 if not loop else c[hits] % (6 if (c[-1] + 1) % 6 == 0 else 1)]
    exc *= 1 + 0.12 * r.white(n)
    body = modes(exc, [48, 74, 112, 168, 240, 355], [0.10, 0.09, 0.07, 0.05, 0.04, 0.03], [1, 1, .9, .7, .5, .35], n, loop)
    body = drive(body, 2 + 2 * load)
    tick = modes(exc * (0.6 + 0.4 * r.g.uniform(0, 1, n)), dense(r, 900, 4200, 9), 0.012, None, n, loop)
    air = noise(r, n, lo=80, hi=2600, tilt=-3) * (0.4 + 0.6 * lp(np.abs(body), 40, 1, loop))
    return body + knock * 0.35 * norm(tick) + 0.10 * air


@sound("paver_loop", role="loop", loop=True, tone="engine")
def paver_loop(r, v, s):
    n = LN(3.0)
    x = diesel(r, n, 22, 0.8, True)
    ph = phase(np.full(n, 5.0), True)                                      # track links over the wheels
    tr = np.maximum(0, np.sin(ph)) ** 30
    y = modes(tr * (1 + 0.4 * noise(r, n, hi=20)), dense(r, 210, 2600, 14), 0.09, None, n, True)
    z = noise(r, n, lo=30, hi=500, tilt=-3) * (0.5 + 0.5 * np.sin(ph) ** 2)
    return x / rms(x) + 0.6 * y / rms(y) + 0.4 * z / rms(z) + 0.2 * servo(r, 0, 196, 196, 0.2, loop=True, n=n)


@sound("paver_lay", n=2, role="huge", tone="stone")
def paver_lay(r, v, s):
    m = Mix(2.0)
    m.add(servo(r, 0.5, 260, 120, 0.4, 5), -10)
    m.add(hiss(r, 0.4, 600, 5000, 0.01), -10)
    at = 0.16
    m.add(slab(r, 3.2), 0, at)
    m.add(shock(r, 2, 0.05), -3, at)
    m.add(boom(r, 0.7, 2200, 70, 0.08, 4), -4, at)
    m.add(clang(r, 150, 24, 0.2, 0.3, dur=0.5), -9, at)
    m.add(rubble(r, 1.5, 460, 0.32, 0.35), -8, at)
    m.add(hiss(r, 0.7, 800, 6000, 0.03), -14, at + 0.25)
    return bass_up(m.x, 0.4)


@sound("paver_wall_up", n=2, role="huge", tone="stone")
def paver_wall_up(r, v, s):
    """A slab grinding up out of the street until it stops dead."""
    d = 1.5
    m = Mix(d + 1.0)
    n = N(d)
    x = noise(r, n, lo=30, hi=900, tilt=-3) * np.maximum(0.1, 1 + 0.7 * noise(r, n, lo=8, hi=60))
    m.add(drive(np.clip(x / 3, -1, 1), 2) * seg(n, (0, 0), (0.1, 1), (d - 0.03, 0.9), (d, 0)), -2)
    m.add(drive(grains(r, n, lambda t: 900, "stone", 0.4), 2) * seg(n, (0, 0.6), (0.1, 1), (d, 0.8)), -3)
    m.add(groan(r, d, segx(n, (0, 26), (d, 58)), 18, 90, 1300, 0.35) * seg(n, (0, 0), (0.2, 1), (d, 0.6)), -6)
    m.add(split(r, 2.0, 6), -4)
    m.add(thump(r, 130, 46, 0.03, 0.5, 3.5), -3)
    m.add(slab(r, 3.0), 0, d)
    m.add(boom(r, 0.6, 1600, 60, 0.1, 4), -5, d)
    m.add(rubble(r, 0.9, 380, 0.25, 0.22), -9, d)
    return bass_up(m.x, 0.4)


@sound("paver_jam", n=1, role="big", tone="steel")
def paver_jam(r, v, s):
    d = 1.9
    m = Mix(d)
    n = N(d)
    f = segx(n, (0, 30), (0.4, 15), (0.8, 22), (1.2, 11), (d, 6))
    m.add(diesel(r, n, f, 1.0) * seg(n, (0, 1), (d * 0.8, 1), (d, 0)), 0)
    m.add(groan(r, d, segx(n, (0, 70), (0.6, 30), (1.0, 90), (d, 24)), 22, 140, 3000, 0.25, 0.6, 2.6) * seg(n, (0, 0.2), (0.3, 1), (d, 0)), -2)
    for at in (0.32, 0.6, 0.95, 1.4):
        m.add(thud_of(r, "metal", 1), -5, at)
        m.add(split(r, 1.5, 4), -7, at)
    return bass_up(m.x, 0.3)


@sound("paver_burst", n=1, role="huge")
def paver_burst(r, v, s):
    m = Mix(3.4)
    m.add(explosion(r, 1), 0)
    m.add(clang(r, 105, 30, 0.6, 0.3, 0.6, dur=1.6), -4)
    m.add(rubble(r, 2.8, 900, 0.45, 0.6), -4, 0.05)
    for k in range(4):
        m.add(slab(r, r.u(1, 2.4)), -5 - k, 0.3 + 0.3 * k * r.u(0.7, 1.2))
    m.add(hiss(r, 2.2, 700, 7000, 0.05), -12, 0.15)
    n = N(1.6)
    m.add(diesel(r, n, segx(n, (0, 26), (1.6, 5)), 1) * seg(n, (0, 1), (1.6, 0)), -8, 0.1)
    return bass_up(m.x, 0.4)


# ---------------------------------------------------------------- Hive Truck and its crawlers

@sound("truck_loop", role="loop", loop=True, tone="engine")
def truck_loop(r, v, s):
    n = LN(3.0)
    x = diesel(r, n, 34, 0.7, True, 0.8)
    turbo = np.sin(phase(np.full(n, 1870.0) * drift(r, n, 3, 0.99, 1.01), True)) * 0.03
    low = noise(r, n, lo=40, hi=420, tilt=-3)
    hive = lp(field(r, n, np.full(n, 58.0), 0.6, 3, True), 700, 2, True)   # what it carries, humming
    return x / rms(x) + turbo + 0.3 * low + 0.3 * hive


@sound("truck_door", n=1, role="big", tone="steel")
def truck_door(r, v, s):
    d = 1.9
    m = Mix(d + 0.6)
    n = N(d)
    m.add(clicks(r, (0, 0, 0.5), (0.1, -2, 0.6), f=700, ring=0.09), -2)
    m.add(hiss(r, 0.6, 700, 7000, 0.006), -6, 0.08)
    m.add(servo(r, d, 90, 150, 0.5, 5), -6, 0.15)
    m.add(groan(r, d, segx(n, (0, 34), (d, 66)), 20, 120, 2000, 0.35) * bump(n, 0.9), -6, 0.15)
    m.add(rattle(r, d, 17, fall=2.0, lo=0.3, hi=1.0), -12, 0.15)
    m.add(thud_of(r, "metal", 2), 0, d)
    m.add(growl(r, N(0.9), segx(N(0.9), (0, 60), (0.9, 92)), 0.5, 6, 1.0) * bump(N(0.9), 0.5), -9, d - 0.4)
    return bass_up(m.x, 0.3)


@sound("truck_jam", n=2, role="big", tone="steel")
def truck_jam(r, v, s):
    m = Mix(1.7)
    for k, at in enumerate((0, 0.42, 0.84, 1.2)):
        m.add(thud_of(r, "metal", 2), -2 - k, at)
        q = N(0.36)
        m.add(growl(r, q, segx(q, (0, 120), (0.36, 64)), 0.5, 4, 0.9) * bump(q, 0.06), -10, at + 0.04)
        m.add(servo(r, 0.32, 300, 130, 0.5, 5), -9, at + 0.05)
    m.add(groan(r, 1.5, 58, 18, 150, 2300, 0.25) * bump(N(1.5), 0.8), -8)
    return bass_up(m.x, 0.3)


@sound("truck_burst", n=1, role="huge")
def truck_burst(r, v, s):
    m = Mix(4.6)
    n = N(0.75)
    m.add(groan(r, 0.75, segx(n, (0, 30), (0.75, 190)), 24, 90, 2600, 0.4, 0.3, 2.6) * seg(n, (0, 0.1), (0.72, 1), (0.75, 0)), -3)   # its sides swell
    for k in range(5):
        m.add(clang(r, r.lu(120, 300), 24, 0.2, 0.2, dur=0.4), -9 + k, 0.1 + 0.13 * k)
    at = 0.74
    m.add(explosion(r, 2), 0, at)
    m.add(crumple(r, 1.8, 0.6), -4, at)
    m.add(clang(r, 82, 30, 0.7, 0.3, 0.6, dur=1.8), -5, at)
    q = N(1.0)
    m.add(growl(r, q, segx(q, (0, 420), (0.2, 620), (1.0, 120)), 0.75, 7, 1.4) * ad(q, 0.01, 0.9), -9, at + 0.02)      # everything inside it
    m.add(norm(grains(r, N(2.8), lambda t: 220 * np.exp(-t / 0.7), "metal", 0.4)), -8, at + 0.1)
    return street(r, bass_up(m.x, 0.4), 0.14)


@sound("truck_ram", n=2, role="big", tone="steel")
def truck_ram(r, v, s):
    m = Mix(2.0)
    n = N(0.75)
    m.add(diesel(r, n, segx(n, (0, 34), (0.75, 88)), 1) * seg(n, (0, 0.5), (0.7, 1), (0.75, 0.3)), -3)
    at = 0.62
    m.add(shock(r, 1.8, 0.05), -1, at)
    m.add(thud_of(r, "metal", 2), 0, at)
    m.add(crumple(r, 0.9, 0.5), -5, at)
    m.add(thump(r, 150, 42, 0.03, 0.6, 4), 0, at)
    m.add(rubble(r, 0.9, 360, 0.3, 0.2), -9, at)
    return bass_up(m.x, 0.35)


@sound("crawler_loop", role="loop", loop=True)
def crawler_loop(r, v, s):
    """A great many small steel feet, and something under them that chews."""
    n = LN(4.0)
    x = grains(r, n, lambda t: 95 + 55 * np.sin(TAU * 3 * t / (n / SR)), "metal", 0.10, 0.0, 0.55, loop=True, spread=6)
    y = grains(r, n, 60, "stone", 0.05, 0, 0.35, loop=True)
    ph = phase(np.full(n, 74.0) * drift(r, n, 5, 0.85, 1.2), True)
    tear = lp(noise(r, n), 90, 2, True) * 0.9
    z = drive(np.sin(ph + 5 * np.sin(np.round(0.5 * ph[-1] / TAU) * TAU * np.arange(n) / n) + tear), 3)
    z = formants(z, [(420, 160, 1), (1250, 350, 0.7), (2600, 700, 0.3)], True) * drift(r, n, 9, 0.0, 1.0) ** 2
    return hp(x / rms(x), 300, 1, True) + 0.4 * y / rms(y) + 0.5 * z / rms(z)


@sound("crawler_bite", n=4, role="hit", tone="steel")
def crawler_bite(r, v, s):
    m = Mix(0.4)
    m.add(clang(r, r.near(760, 0.15), 16, 0.05, 0.05, dur=0.14), -2)
    m.add(clang(r, r.near(1020, 0.15), 14, 0.04, 0.05, dur=0.12), -4, 0.022)
    m.add(thump(r, 290, 110, 0.012, 0.09, 4), 0)
    m.add(crumple(r, 0.2, 0.2), -8, 0.01)
    n = N(0.25)
    m.add(growl(r, n, segx(n, (0, 300), (0.25, 130)), 0.75, 5, 1.0) * ad(n, 0.004, 0.24), -9)
    return m.x


@sound("crawler_leap", n=3, role="hit", tone=None)
def crawler_leap(r, v, s):
    m = Mix(0.6)
    m.add(clang(r, r.near(540), 14, 0.06, 0.1, dur=0.14), -6)
    n = N(0.45)
    tr = [(curve((0, 700), (0.2, 1700), (0.45, 900)), 300, 1), (2900, 700, 0.5)]
    m.add(growl(r, n, segx(n, (0, 130), (0.16, 330), (0.45, 210)), 0.75, 6, 1.2, tr) * bump(n, 0.12, 1, 1), 0)
    m.add(whoosh(r, 0.4, ((0, 500), (0.5, 1500), (1, 600)), 1.6, 0.4), -8, 0.03)
    return m.x


@sound("crawler_die", n=4, role="hit", tone="steel")
def crawler_die(r, v, s):
    m = Mix(0.7)
    m.add(shock(r, 0.7, 0.02), -4)
    m.add(crumple(r, 0.35, 0.3), 0)
    m.add(thump(r, 260, 78, 0.016, 0.16, 4), 0)
    n = N(0.32)
    m.add(growl(r, n, segx(n, (0, 520), (0.32, 90)), 0.75, 6, 1.2) * ad(n, 0.002, 0.3), -8)
    m.add(arc(r, 0.35, 140) * np.linspace(1, 0, N(0.35)), -10, 0.01)
    m.add(norm(grains(r, N(0.5), lambda t: 90 * np.exp(-t / 0.12), "metal", 0.2, 0, 0.7)), -9, 0.05)
    return m.x


# ---------------------------------------------------------------- the Landlord: a building with a ship's horn in it

def ship(r, d, root=41.2, open_=1.0):
    n = N(d)
    env = seg(n, (0, 0), (0.22, 0.8), (0.6, 1), (d - 0.7, 0.9), (d, 0))
    x = horn(r, n, [root, root * 1.189, root * 2.003], 1.0, 0.10, 0.06, 0.005,
             ((curve((0, 120), (0.5, 210 * open_), (d, 150)), 120, 1.0), (curve((0, 300), (0.6, 520 * open_), (d, 340)), 240, 0.9), (1150, 500, 0.5), (2300, 900, 0.22)), 0.2)
    tear = growl(r, n, np.full(n, root) * drift(r, n, 3, 0.97, 1.03), 0.5, 5, 1.1, [(180, 120, 1), (460, 260, 0.8), (1300, 600, 0.4)])
    return norm(x * env + 0.5 * tear * env ** 2)


@sound("landlord_call", n=2, role="huge", tone=None)
def landlord_call(r, v, s):
    d = 3.8
    m = Mix(d + 1.4)
    m.add(ship(r, d, r.pick([41.2, 38.9])), 0)
    n = N(d)
    m.add(norm(noise(r, n, lo=26, hi=100, tilt=-2)) * bump(n, 1.2, 1, 1), -7)
    m.add(rattle(r, d, 13, fall=5, lo=0.4, hi=1.0), -17, 0.2)
    m.add(norm(grains(r, N(3), 30, "glass", 0.2)), -24, 0.5)
    m.add(clang(r, 70, 26, 0.8, 0.8, 0.5, dur=1.6), -10)
    return tail(r, bass_up(m.x, 0.4), 2.2, 1500, 60, 0.05, 0.4, dur=1.9)


@sound("landlord_loop", role="loop", loop=True, tone="engine")
def landlord_loop(r, v, s):
    """Standing near it: plant rooms, lift shafts, pipes, and a very slow engine."""
    n = LN(8.0)
    ph = phase(np.full(n, 27.5), True)
    x = drive(stack(ph, [1, .9, .7, .6, .4, .35, .25, .2, .12, .1], r) * (1 + 0.3 * np.sin(phase(np.full(n, 0.75), True))), 2)
    g = groan(r, 0, 9, 22, 80, 1300, 0.6, 0.9, 2.0, 0.3, True, n) * drift(r, n, 0.8, 0.0, 1.0) ** 1.5
    fan = noise(r, n, lo=90, hi=900, tilt=-3) * (1 + 0.25 * np.sin(phase(np.full(n, 11.0), True)))
    p = grains(r, n, 5, "metal", 0.5, 0.3, 1.0, loop=True, spread=8)
    return x / rms(x) + 0.7 * g / rms(g) + 0.35 * fan / rms(fan) + 0.4 * p / rms(p)


@sound("landlord_support", n=3, role="huge")
def landlord_support(r, v, s):
    """A strut takes your hit and starts to go."""
    m = Mix(2.4)
    m.add(shock(r, 1.6, 0.04), -1)
    m.add(split(r, 2.0, 6), -4)
    m.add(thump(r, 160, 42, 0.035, 0.7, 4), 0)
    m.add(beam(r, r.near(92), 1.3, 0.2, 10, 1.8), -4)
    m.add(clang(r, r.near(170), 28, 0.4, 0.12, dur=1.0), -5)
    n = N(1.7)
    m.add(groan(r, 1.7, segx(n, (0, 24), (0.6, 52), (1.7, 20)), 22, 80, 1500, 0.6) * bump(n, 0.5), -5, 0.08)
    m.add(rubble(r, 1.8, 480, 0.36, 0.4), -8, 0.04)
    return street(r, bass_up(m.x, 0.4), 0.12)


@sound("landlord_support_off", n=2, role="huge")
def landlord_support_off(r, v, s):
    m = Mix(5.4)
    n = N(0.8)
    m.add(groan(r, 0.8, segx(n, (0, 26), (0.8, 150)), 24, 80, 2200, 0.5, 0.3, 2.6) * seg(n, (0, 0.2), (0.75, 1), (0.8, 0)), -3)
    at = 0.72
    m.add(shock(r, 2.6, 0.07), 0, at)
    m.add(split(r, 2.6, 7), -3, at)
    m.add(beam(r, 64, 2.0, 0.2, 12, 2.6), -2, at)
    m.add(clang(r, 118, 30, 0.6, 0.12, dur=1.6), -4, at)
    m.add(thump(r, 130, 29, 0.07, 1.5, 3.5), 0, at)
    m.add(boom(r, 1.4, 3600, 60, 0.14, 4), -3, at)
    m.add(ship(r, 2.2, 49, 1.3), -7, at + 0.35)                           # and it feels it
    m.add(rubble(r, 3.4, 760, 0.42, 0.8), -6, at)
    m.add(norm(grains(r, N(2.4), lambda t: 200 * np.exp(-t / 0.6), "glass", 0.3)), -15, at + 0.2)
    m.add(slab(r, 4), -3, at + 0.95)
    return street(r, bass_up(m.x, 0.45), 0.14)


@sound("landlord_tilt", n=2, role="voice")
def landlord_tilt(r, v, s):
    """A whole building leaning: beams, then everything loose on every floor."""
    d = 3.0
    m = Mix(d + 0.5)
    n = N(d)
    m.add(groan(r, d, segx(n, (0, 14), (1.2, 36), (d, 17)), 26, 60, 1200, 0.8, 0.4, 2.4) * bump(n, 1.2, 1, 1), 0)
    m.add(groan(r, d, segx(n, (0, 60), (1.4, 110), (d, 40)), 16, 260, 2600, 0.3) * bump(n, 1.5), -9)
    m.add(norm(noise(r, n, lo=26, hi=120, tilt=-2)) * bump(n, 1.3, 1, 1), -6)
    m.add(norm(grains(r, n, lambda t: 90 * np.exp(-((t - 1.5) / 0.7) ** 2), "metal", 0.35)), -13)
    m.add(norm(grains(r, n, lambda t: 260 * np.exp(-((t - 1.7) / 0.7) ** 2), "stone", 0.35)), -10)
    m.add(norm(grains(r, n, lambda t: 70 * np.exp(-((t - 1.7) / 0.5) ** 2), "glass", 0.3)), -18)
    return tail(r, bass_up(m.x, 0.4), 1.2, 1500, 60, 0.03, 0.25)


@sound("landlord_stagger", n=2, role="huge")
def landlord_stagger(r, v, s):
    m = Mix(4.0)
    m.add(ship(r, 2.4, 52, 1.35), -1)
    n = N(2.2)
    m.add(groan(r, 2.2, segx(n, (0, 40), (0.8, 74), (2.2, 22)), 24, 70, 1700, 0.6) * bump(n, 0.7), -4, 0.1)
    for at in (0.25, 1.0, 1.55):
        m.add(tread(r, 2), -5, at * r.u(0.95, 1.05))
    m.add(rubble(r, 2.6, 420, 0.38, 1.0), -9, 0.3)
    return street(r, bass_up(m.x, 0.4), 0.12)


@sound("landlord_slam", n=2, role="huge")
def landlord_slam(r, v, s):
    m = Mix(4.2)
    m.add(shock(r, 3.0, 0.08), 0)
    m.add(slab(r, 6.5), 0)
    m.add(thump(r, 98, 24, 0.10, 1.9, 3.2), 0)
    m.add(thump(r, 250, 78, 0.04, 0.5, 4.5), -3)
    m.add(boom(r, 1.7, 3800, 55, 0.18, 4.5), -2)
    m.add(clang(r, 66, 28, 0.7, 0.5, 0.55, dur=1.8), -8)
    m.add(rubble(r, 3.2, 900, 0.44, 0.6), -5, 0.03)
    m.add(norm(grains(r, N(2.4), lambda t: 200 * np.exp(-t / 0.45), "glass", 0.3)), -17, 0.08)
    return street(r, bass_up(m.x, 0.5), 0.14)


@sound("landlord_fall", n=1, role="huge")
def landlord_fall(r, v, s):
    """The boss goes down: the horn sags, the building folds, the street jumps."""
    d = 10.0
    m = Mix(d)
    n = N(3.4)
    y = ship(r, 3.4, 44, 1.2)
    m.add(warp(np.concatenate([y, np.zeros(N(1))]), segx(n, (0, 1.05), (1.2, 1.0), (3.4, 0.55))), -2)
    m.add(groan(r, 3.6, segx(N(3.6), (0, 16), (2.0, 52), (3.6, 90)), 26, 60, 1700, 0.7, 0.4, 2.5) * seg(N(3.6), (0, 0), (0.6, 0.7), (3.4, 1), (3.6, 0)), -3, 0.2)
    for at in (0.9, 1.7, 2.35, 2.8, 3.15):
        m.add(slab(r, r.u(1.5, 3)), -7 + at, at)
        m.add(split(r, 2.2, 6), -9 + at, at - 0.04)
    at = 3.65
    m.add(shock(r, 3.4, 0.1), 0, at)
    m.add(slab(r, 8), 0, at)
    m.add(thump(r, 92, 22, 0.14, 2.6, 3), 0, at)
    m.add(thump(r, 230, 70, 0.05, 0.7, 4.5), -3, at)
    m.add(boom(r, 3.2, 4200, 48, 0.35, 4.5), -1, at)
    for k in range(10):
        m.add(slab(r, r.u(1, 4)), -4 - r.u(0, 6) - 0.5 * k, at + 0.25 * k * r.u(0.7, 1.3) + 0.12)
    q = N(d - 0.4)
    m.add(drive(grains(r, q, lambda t: 1500 * float(np.interp(t, (0, 1, 3.6, 4.4, 6.5, 9.5), (0.02, 0.15, 1, 0.7, 0.15, 0))), "stone", 0.45), 2), -3, 0.2)
    m.add(norm(grains(r, N(5), lambda t: 130 * np.exp(-t / 1.1), "metal", 0.45)), -9, at)
    m.add(norm(grains(r, N(3), lambda t: 420 * np.exp(-t / 0.5), "glass", 0.3)), -14, at + 0.1)
    m.add(norm(noise(r, N(5.6), lo=26, hi=320, tilt=-3)) * seg(N(5.6), (0, 1), (1.5, 0.6), (5.6, 0)), -5, at)
    m.add(norm(noise(r, N(5.4), lo=150, hi=1800, tilt=-3) * seg(N(5.4), (0, 0.1), (1, 1), (5.4, 0))), -15, at)
    return street(r, bass_up(m.x, 0.45), 0.14)


@sound("landlord_mortar", n=2, role="huge")
def landlord_mortar(r, v, s):
    """It throws a piece of a floor: a deep cough, then the thing tumbling away."""
    m = Mix(2.4)
    m.add(shock(r, 2.2, 0.06), -2)
    m.add(thump(r, 105, 40, 0.06, 1.0, 3.5), 0)
    m.add(norm(modes(strike(r, 3, 0.6), np.array([61, 122, 185, 247, 372]), [0.5, 0.4, 0.3, 0.2, 0.12], [1, .9, .7, .5, .3], N(1.0))), -2)
    m.add(boom(r, 0.7, 2000, 60, 0.09, 4), -4)
    m.add(rubble(r, 1.0, 320, 0.35, 0.2), -9, 0.02)
    n = N(1.8)
    w = 0.5 + 0.5 * np.cos(TAU * 3.4 * T(n))
    m.add(whoosh(r, 1.8, ((0, 420), (0.25, 700), (1, 210)), 1.4, 0.2, 1, 1.2) * (0.35 + 0.65 * w), -7, 0.08)
    return street(r, bass_up(m.x, 0.45), 0.16)


# ---------------------------------------------------------------- the air robots

@sound("kite_loop", role="loop", loop=True)
def kite_loop(r, v, s):
    """Ducted fans at the edge of a scream, and cables humming between them."""
    n = LN(3.0)
    x = np.zeros(n)
    for f, a in ((233, 1), (241, .9), (352, .5)):
        x += a * stack(phase(np.full(n, float(f)) * drift(r, n, 3, 0.985, 1.015), True), [1, .5, .8, .3, .5, .2, .3, .1, .2])
    x = lp(x, 4200, 1, True)
    a = noise(r, n, lo=500, hi=6000, tilt=-2) * (1 + 0.4 * np.sin(phase(np.full(n, 26.0), True)))
    c = stack(phase(np.full(n, 110.0) * drift(r, n, 1.2, 0.98, 1.02), True), [1, .8, .5, .5, .3, .2]) * drift(r, n, 2.5, 0.0, 1.0)
    return x / rms(x) + 0.5 * a / rms(a) + 0.45 * c / rms(c)


@sound("kite_dive", n=3, role="voice")
def kite_dive(r, v, s):
    d = 1.15
    m = Mix(d)
    n = N(d)
    f = segx(n, (0, 330), (0.6, 900), (0.8, 980), (d, 420))
    x = fm(phase(f), 0.5, 2.5, 0.5 * lp(noise(r, n), 200)) + 0.6 * fm(phase(f * 1.03), 1.0, 1.5)
    x = formants(drive(x, 2.5), [(curve((0, 700), (0.7, 2100), (d, 900)), 700, 1), (3400, 1200, 0.35)])
    m.add(norm(x) * bump(n, 0.75, 1.6, 0.8), 0)
    m.add(whoosh(r, d, ((0, 500), (0.65, 2800), (1, 500)), 1.4, 0.68, 2, 0.8), -3)
    return m.x


@sound("kite_zap", n=3, role="hit", tone="shot")
def kite_zap(r, v, s):
    m = Mix(0.8)
    m.add(shock(r, 0.5, 0.02), -3)
    m.add(arc(r, 0.55, 190) * np.linspace(1, 0, N(0.55)), 0)
    n = N(0.5)
    x = saw(phase(np.full(n, 120.0)), 0.6, 60) * (1 + 0.8 * noise(r, n, lo=20, hi=130))
    m.add(norm(hp(drive(x, 3), 200)) * ad(n, 0.001, 0.45), -4)
    m.add(thump(r, 210, 70, 0.02, 0.2, 4), -3)
    return m.x


@sound("kite_snag", n=2, role="hit", tone="steel")
def kite_snag(r, v, s):
    m = Mix(1.2)
    m.add(clang(r, r.near(620), 16, 0.08, 0.08, dur=0.2), -5)
    y = pluck(r, r.near(118), 0.8)
    m.add(warp(y, 1 + 0.35 * np.exp(-T(N(0.9)) / 0.12)), 0)
    m.add(zing(r, 0.7, 350, 9000, 0.022, 5, 0.04, 0.65), -7)
    n = N(0.9)
    f = segx(n, (0, 520), (0.2, 300), (0.9, 640))
    m.add(norm(lp(stack(phase(f), [1, .5, .8, .3, .4, .2]), 3200) * bump(n, 0.3)), -6, 0.05)      # its motors fight you
    m.add(thump(r, 190, 70, 0.02, 0.2, 3), -4)
    return m.x


@sound("hornet_loop", role="loop", loop=True)
def hornet_loop(r, v, s):
    """Four big rotors that never quite agree: the beating is the threat."""
    n = LN(4.0)
    out = np.zeros(n)
    for f in (62.0, 64.5, 66.0, 69.0):
        ph = phase(np.full(n, f) * drift(r, n, 1.5, 0.99, 1.01), True)
        blade = np.maximum(0, np.sin(ph)) ** 5                              # the slap of a blade
        out += blade - blade.mean() + 0.25 * np.sin(2 * ph) + 0.12 * np.sin(5 * ph)
    out = drive(out, 2.2)
    air = noise(r, n, lo=200, hi=5000, tilt=-3) * np.maximum(0.1, 0.6 + 0.8 * out)
    whine = np.zeros(n)
    for f in (1310, 1352, 1395):
        whine += np.sin(phase(np.full(n, float(f)) * drift(r, n, 2, 0.99, 1.01), True))
    return out / rms(out) + 0.55 * air / rms(air) + 0.10 * whine


@sound("hornet_spin", n=1, role="voice")
def hornet_spin(r, v, s):
    """The turret's barrels coming up to speed: your warning."""
    d = 0.95
    n = N(d)
    f = segx(n, (0, 40), (0.7, 330), (d, 350))
    ph = phase(f)
    x = stack(ph, [1, .6, .8, .4, .4, .3, .2, .15], r) + 0.6 * modes(np.maximum(0, np.sin(ph / 2)) ** 30, dense(r, 900, 4200, 9), 0.012, None, n) / 3
    m = Mix(d)
    m.add(norm(x) * seg(n, (0, 0.1), (0.7, 1), (0.9, 0.9), (d, 0)), 0)
    m.add(clicks(r, (0, 0, 0.8), f=1000, ring=0.05), -4)
    m.add(norm(noise(r, n, lo=800, hi=6000, tilt=-1)) * seg(n, (0, 0), (0.8, 1), (d, 0)), -13)
    return m.x


@sound("hornet_crash", n=2, role="huge", tone="steel")
def hornet_crash(r, v, s):
    m = Mix(3.2)
    n = N(1.0)
    f = segx(n, (0, 74), (0.5, 60), (1.0, 34))                             # rotors out of true, then the street
    ph = phase(f)
    x = np.maximum(0, np.sin(ph)) ** 4 * (1 + 0.8 * np.sin(ph / 4)) + 0.2 * np.sin(17 * ph)
    m.add(drive(x - x.mean(), 3) * seg(n, (0, 0.5), (0.95, 1), (1.0, 0)), -4)
    m.add(growl(r, n, segx(n, (0, 420), (1.0, 180)), 0.75, 5, 1.0) * bump(n, 0.7), -11)
    at = 0.95
    m.add(crash(r, v, s), 0, at)
    for k in range(6):                                                     # blades chewing the ground
        m.add(clang(r, r.lu(320, 800), 16, 0.12, 0.08, dur=0.3), -7 - 1.5 * k, at + 0.05 + 0.07 * k * (1 + 0.15 * k))
    return bass_up(m.x, 0.3)


@sound("balloon_loop", role="loop", loop=True)
def balloon_loop(r, v, s):
    """Gas, canvas and rope, and a slow propeller."""
    n = LN(6.0)
    rope = groan(r, 0, 13, 10, 320, 1900, 0.07, 0.8, 1.5, 0.2, True, n) * drift(r, n, 0.9, 0, 1) ** 1.5
    ph = phase(np.full(n, 11.5), True)
    prop = sweep_bp(noise(r, n, lo=60, tilt=-3), lambda t: 260 + 0 * t, 0.9, True) * (0.3 + 0.7 * np.maximum(0, np.sin(ph)) ** 2)
    gas = noise(r, n, lo=1400, hi=7000, tilt=-2) * drift(r, n, 1.2, 0.1, 1.0)
    motor = lp(stack(phase(np.full(n, 58.0), True), [1, .7, .6, .3, .3, .2]), 900, 2, True)
    return prop / rms(prop) + 0.45 * motor / rms(motor) + 0.28 * gas / rms(gas) + 0.35 * rope / rms(rope)


@sound("balloon_drop", n=2, role="voice", tone=None)
def balloon_drop(r, v, s):
    """A bomb let go: the latch, then the fall."""
    d = 1.7
    m = Mix(d)
    m.add(clicks(r, (0, 0, 0.6), (0.07, -2, 0.5), f=900, ring=0.09), -2)
    m.add(thump(r, 190, 80, 0.015, 0.14, 3), -4)
    n = N(1.55)
    f = segx(n, (0, 1050), (1.55, 430))
    x = np.sin(phase(f * (1 + 0.004 * np.sin(TAU * 9 * T(n))))) + 0.3 * np.sin(phase(2.01 * f)) + 0.2 * noise(r, n, lo=600, hi=2500)
    m.add(norm(x) * seg(n, (0, 0), (0.3, 0.5), (1.4, 1), (1.55, 0)), -5, 0.12)
    m.add(whoosh(r, 1.5, ((0, 300), (1, 800)), 1.2, 0.9, 1.5, 0.4), -6, 0.12)
    return m.x


@sound("balloon_cut", n=2, role="hit", tone="gust")
def balloon_cut(r, v, s):
    m = Mix(1.4)
    y = pluck(r, r.near(150), 0.4, 0.002, 0.7, 0.6)
    m.add(warp(y, segx(N(0.6), (0, 1.3), (0.6, 0.6))), 0)
    m.add(snap(r, 8, 800, 6500), -3)
    m.add(whoosh(r, 0.7, ((0, 500), (0.3, 1500), (1, 400)), 1.4, 0.3), -5, 0.03)
    n = N(1.0)
    fl = noise(r, n, lo=250, hi=3500, tilt=-2) * np.maximum(0, np.sin(phase(segx(n, (0, 24), (1.0, 9))))) ** 2   # canvas
    m.add(norm(fl) * seg(n, (0, 0), (0.1, 1), (1.0, 0)), -7, 0.15)
    m.add(thump(r, 170, 74, 0.02, 0.18, 3), -5)
    return m.x


@sound("balloon_pop", n=2, role="huge")
def balloon_pop(r, v, s):
    m = Mix(2.6)
    m.add(shock(r, 2.4, 0.06), 0)
    m.add(boom(r, 0.7, 5200, 110, 0.06, 4), -2)
    m.add(thump(r, 170, 48, 0.035, 0.6, 4), 0)
    n = N(1.9)
    fl = noise(r, n, lo=200, hi=6500, tilt=-2.5) * (0.35 + 0.65 * np.maximum(0, np.sin(phase(segx(n, (0, 38), (1.9, 11))))) ** 2)
    m.add(norm(fl) * seg(n, (0, 0), (0.05, 1), (0.6, 0.5), (1.9, 0)), -4, 0.03)                    # the bag thrashing itself empty
    m.add(whoosh(r, 1.6, ((0, 3000), (0.5, 1200), (1, 300)), 0.9, 0.1, 1, 1.2), -7, 0.02)
    return street(r, bass_up(m.x, 0.35), 0.14)


@sound("magpie_loop", role="loop", loop=True)
def magpie_loop(r, v, s):
    """A thief's engine: a turbine with things loose in it."""
    n = LN(4.0)
    x = jet(r, n, 760, 0.5, -2.5, True, 1.8, 8000)
    f = np.full(n, 412.0) * drift(r, n, 2, 0.98, 1.02)
    w = stack(phase(f, True), [1, .3, .7, .2, .5, .1, .3])
    k = grains(r, n, 22, "metal", 0.2, 0.1, 0.8, loop=True, spread=5)
    return x / rms(x) + 0.5 * w / rms(w) + 0.4 * k / rms(k)


@sound("magpie_grab", n=2, role="hit", tone="steel")
def magpie_grab(r, v, s):
    m = Mix(0.9)
    m.add(servo(r, 0.22, 380, 760, 0.3), -9)
    for k, at in enumerate((0.13, 0.155, 0.19)):
        m.add(clang(r, r.near(420, 0.2), 18, 0.12, 0.08, dur=0.3), -1 - 2 * k, at)
    m.add(thump(r, 220, 72, 0.016, 0.2, 4), 0, 0.14)
    m.add(rubble(r, 0.5, 260, 0.3, 0.12), -6, 0.15)
    return m.x


@sound("magpie_drop", n=2, role="hit", tone="gust")
def magpie_drop(r, v, s):
    m = Mix(1.0)
    m.add(clicks(r, (0, 0, 0.7), (0.05, -1, 0.9), f=950, ring=0.07), -1)
    m.add(hiss(r, 0.3, 1200, 7000), -9)
    m.add(whoosh(r, 0.95, ((0, 260), (0.75, 900), (1, 500)), 1.3, 0.68, 1.6, 0.5), -2, 0.05)
    m.add(rubble(r, 0.6, 110, 0.35, 0.3), -9, 0.03)
    return m.x


@sound("magpie_call", n=3, role="voice")
def magpie_call(r, v, s):
    """A rattle in a steel throat. It means it has something of yours."""
    m = Mix(1.1)
    t = 0.0
    for k in range(r.i(4, 6)):
        n = N(0.10)
        f = segx(n, (0, r.near(250)), (0.03, r.near(330)), (0.10, r.near(170)))
        tr = [(r.near(1150), 350, 1.0), (r.near(2500), 600, 0.8), (3900, 900, 0.3)]
        x = growl(r, n, f, 0.75, 7, 1.6, tr, 0.3) * seg(n, (0, 0), (0.006, 1), (0.07, 0.7), (0.10, 0))
        m.add(x, -1.2 * k, t)
        m.add(clang(r, r.near(700), 12, 0.05, 0.08, dur=0.1), -11, t)
        t += r.u(0.10, 0.125)
    return tail(r, m.x, 0.4, 3000, 200, 0.03, 0.2)
