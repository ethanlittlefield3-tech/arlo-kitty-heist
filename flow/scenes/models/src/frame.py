"""The frame on the garage roof that holds the suit: a deck, two pylons, four clamps, steps behind.
The clamps are parts of their own: their joint is where they turn on the pylon, they reach to -X
(left side: +X). Forward is +Y, up is +Z, the suit stands over 0, 0 with its soles at LIFT."""
from kit import Part

LIFT = 0.54
PYLON = 1.06


def deck():
    d = Part("deck", None, (0, 0, 0), group="frame")
    d.prism([(-1.20, -0.86), (-1.02, -1.04), (1.02, -1.04), (1.20, -0.86), (1.20, 0.78), (0.86, 1.04), (-0.86, 1.04), (-1.20, 0.78)], 0.070, (0, 0, 0.075), "Z", "zinc", 0.014, 2)
    d.prism([(-1.12, -0.80), (-0.96, -0.96), (0.96, -0.96), (1.12, -0.80), (1.12, 0.74), (0.80, 0.96), (-0.80, 0.96), (-1.12, 0.74)], 0.012, (0, 0, 0.113), "Z", "dark", 0.003, 1)
    # treads, and two soles painted where the suit comes down
    for i in range(13):
        d.box((1.30, 0.020, 0.010), (0, -0.72 + 0.125 * i, 0.1215), "gun", 0.003, 1)
    for s in (-1, 1):
        d.box((0.250, 0.560, 0.012), (0.245 * s, 0.030, 0.1225), "stripe", 0.003, 1)
        d.box((0.200, 0.500, 0.013), (0.245 * s, 0.030, 0.1235), "dark", 0.003, 1)
        d.box((0.150, 1.56, 0.014), (0.80 * s, -0.05, 0.1210), "stripe", 0.004, 1)
        for y in (-0.80, 0.70):
            d.cyl(0.100, 0.050, (0.98 * s, y, 0.026), "Z", "rubber", 0.012, 2, 24)
            d.cyl(0.050, 0.080, (0.98 * s, y, 0.130), "Z", "steel", 0.008, 2, 20)
    d.words("07", 0.24, (0, 0.800, 0.1195), (0, 0, 0), "white", 0.0010)
    # steps up to the open back
    for i in range(3):
        y, z = -1.52 + 0.215 * i, 0.150 + 0.150 * i
        d.box((0.700, 0.200, 0.030), (0, y, z), "zinc", 0.006, 2)
        d.box((0.704, 0.024, 0.034), (0, y - 0.096, z), "orange", 0.005, 1)
        for k in range(5):
            d.box((0.640, 0.010, 0.006), (0, y - 0.055 + 0.032 * k, z + 0.017), "dark", 0.001, 1)
    for s in (-1, 1):
        d.box((0.034, 0.660, 0.070), (0.365 * s, -1.300, 0.265), "dark", 0.008, 2, rot=(35, 0, 0))
        d.box((0.050, 0.060, 0.060), (0.365 * s, -1.585, 0.040), "gun", 0.008, 2)
        d.cyl(0.014, 0.80, (0.365 * s, -1.075, 0.840), "Z", "orange", 0.003, 1, 14)
        d.cyl(0.014, 0.44, (0.365 * s, -1.505, 0.390), "Z", "orange", 0.003, 1, 14)
        d.hose([(0.365 * s, -1.505, 0.610), (0.365 * s, -1.40, 0.690), (0.365 * s, -1.20, 1.130), (0.365 * s, -1.075, 1.240)], 0.014, "orange", 10, 8)


def pylon(tag, s):
    p = Part("pylon_" + tag, "deck", (PYLON * s, 0, 0), group="frame")
    # foot and a mast of two tubes with braces; it stays lower than the suit's shoulders
    p.box((0.300, 0.560, 0.080), (0, -0.02, 0.150), "dark", 0.016, 2)
    p.bolts([(x, y, 0.190) for x in (-0.11, 0.11) for y in (-0.25, 0.21)], "Z", 0.018, "steel")
    p.prism([(-0.210, 0.185), (0.170, 0.185), (0.110, 0.560), (0.095, 1.900), (-0.115, 1.900), (-0.135, 0.560)], 0.130, (0.030 * s, 0, 0), "X", "white", 0.022, 3,
            cuts=[((0.3, 0.120, 0.30), (0, -0.012, 0.520 + 0.40 * i)) for i in range(4)])
    for i in range(4):
        z = 0.520 + 0.40 * i
        p.box((0.050, 0.030, 0.310), (0.030 * s, -0.012, z), "gun", 0.006, 1, rot=(24 if i % 2 else -24, 0, 0))
    p.box((0.150, 0.260, 0.070), (0.030 * s, -0.010, 1.925), "orange", 0.016, 2)
    p.box((0.138, 0.232, 0.120), (0.030 * s, -0.010, 1.360), "stripe", 0.010, 2)
    # rams that push the clamps, a reel of hose, a box with lamps
    for z in (0.80, 1.60):
        p.cyl(0.036, 0.260, (-0.045 * s, -0.125, z), "Z", "gun", 0.005, 2, 20)
        p.cyl(0.020, 0.180, (-0.045 * s, -0.125, z + 0.200), "Z", "steel", 0.003, 1, 16)
    p.cyl(0.190, 0.090, (0.155 * s, -0.030, 0.780), "X", "dark", 0.012, 2, 32)
    p.cyl(0.150, 0.110, (0.155 * s, -0.030, 0.780), "X", "rubber", 0.026, 3, 32)
    p.cyl(0.060, 0.124, (0.155 * s, -0.030, 0.780), "X", "orange", 0.010, 2, 24)
    p.box((0.110, 0.190, 0.260), (0.140 * s, -0.020, 1.130), "dark", 0.014, 2)
    p.box((0.012, 0.150, 0.030), (0.196 * s, -0.020, 1.205), "glow", 0.004, 1)
    for i in range(3):
        p.cyl(0.013, 0.014, (0.197 * s, -0.065 + 0.045 * i, 1.140), "X", ("steel", "orange", "steel")[i], 0.003, 1, 14)
    p.hose([(0.155 * s, 0.090, 0.700), (0.180 * s, 0.200, 0.420), (0.120 * s, 0.300, 0.170), (-0.060 * s, 0.380, 0.140), (-0.260 * s, 0.360, 0.140)], 0.022, "rubber", 10, 10, True)
    p.hose([(0.140 * s, -0.100, 1.010), (0.150 * s, -0.260, 0.900), (0.090 * s, -0.240, 1.300), (0.0, -0.130, 1.500)], 0.014, "orange", 8, 10)
    # a work lamp that shines on the suit's back
    p.box((0.030, 0.030, 0.170), (0.030 * s, -0.110, 2.030), "gun", 0.005, 1)
    p.box((0.150, 0.070, 0.090), (0.010 * s, -0.115, 2.140), "dark", 0.012, 2, rot=(-14, 0, 18 * s))
    p.box((0.126, 0.010, 0.066), (0.0, -0.152, 2.131), "glow", 0.004, 1, rot=(-14, 0, 18 * s))


def clamp(name, s, reach, z, y=0.0):
    """Reaches from the pylon to the suit: a beam, a ram, two fingers with rubber on them."""
    c = Part(name, "deck", ((PYLON - 0.10) * s, y, z), group="frame")
    k = -s
    c.cyl(0.050, 0.150, (0, 0, 0), "Z", "gun", 0.008, 2, 24)
    c.cyl(0.032, 0.176, (0, 0, 0), "Z", "orange", 0.005, 2, 20)
    c.box((reach - 0.02, 0.070, 0.090), (k * reach * 0.5, 0, 0), "white", 0.014, 3)
    c.box((reach * 0.5, 0.076, 0.030), (k * reach * 0.46, 0, 0), "dark", 0.004, 1)
    c.cyl(0.018, reach * 0.8, (k * reach * 0.5, -0.060, -0.020), "X", "steel", 0.003, 1, 16)
    c.box((0.050, 0.180, 0.130), (k * reach, 0, 0), "gun", 0.012, 2)
    c.box((0.020, 0.184, 0.036), (k * (reach - 0.018), 0, 0), "orange", 0.004, 1)
    for d in (-1, 1):
        c.box((0.130, 0.036, 0.110), (k * (reach + 0.060), 0.088 * d, 0), "gun", 0.010, 2, rot=(0, 0, -10 * d * k))
        c.box((0.100, 0.020, 0.090), (k * (reach + 0.064), 0.068 * d, 0), "rubber", 0.008, 2, rot=(0, 0, -10 * d * k))


def build():
    deck()
    for tag, s in (("l", -1), ("r", 1)):
        pylon(tag, s)
        clamp("clamp_low_" + tag, s, 0.50, LIFT + 1.110, 0.0)
        clamp("clamp_high_" + tag, s, 0.40, LIFT + 1.455, -0.02)
