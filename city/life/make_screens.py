"""Draws the eight pictures of the light screens (city/life/screens.png): 160 x 80 lamps each, two in
a row. Own drawings, in the game's own lettering. Run: python3 city/life/make_screens.py"""
import math, os
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); FONT = os.path.join(HERE, '../../ui/type/breach_heavy.ttf')
W, H, S = 160, 80, 6
def new(c): im = Image.new('RGB', (W * S, H * S), c); return im, ImageDraw.Draw(im)
def P(*q): return [(x * S, y * S) for x, y in q]
def box(d, x0, y0, x1, y1, c): d.rectangle([x0 * S, y0 * S, x1 * S - 1, y1 * S - 1], fill=c)
def disc(d, x, y, r, c): d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=c)
def text(im, s, cx, cy, high, c, most=150):
    f = ImageFont.truetype(FONT, 100 * S // 4); b = f.getbbox(s); m = Image.new('L', (b[2] - b[0], b[3] - b[1])); ImageDraw.Draw(m).text((-b[0], -b[1]), s, font=f, fill=255)
    k = high * S / m.height; w = min(m.width * k, most * S); m = m.resize((round(w), round(high * S)), Image.LANCZOS); im.paste(c, (round(cx * S - m.width / 2), round(cy * S - m.height / 2)), m)
WHITE, AMBER, RED, CREAM = (255, 250, 240), (255, 150, 20), (225, 22, 12), (255, 226, 180)

def leave():
    im, d = new((150, 8, 4))
    for i in range(-2, 14): d.polygon(P((i * 14, 66), (i * 14 + 8, 66), (i * 14 + 14, 73), (i * 14 + 8, 80), (i * 14, 80), (i * 14 + 6, 73)), fill=(255, 176, 30))
    text(im, 'LEAVE', 80, 20, 25, WHITE); text(im, 'THE BLOCK', 80, 48, 22, WHITE); return im
def noodles():
    im, d = new((8, 52, 58)); disc(d, 40, 40, 36, (12, 78, 82))
    for i in range(3):
        x = 27 + i * 12; d.line(P(*[(x + 2.5 * math.sin(t * 0.5 + i), 30 - t) for t in range(0, 22)]), fill=(170, 215, 210), width=2 * S)
    d.pieslice([12 * S, 12 * S, 68 * S, 74 * S], 0, 180, fill=CREAM); box(d, 12, 41, 68, 46, RED); box(d, 29, 70, 51, 76, CREAM)
    for i in range(7): d.arc([(16 + i * 7) * S, 34 * S, (24 + i * 7) * S, 48 * S], 180, 360, fill=(255, 196, 70), width=2 * S)
    for k in (0, 5): d.line(P((46 + k, 40), (76 + k, 8 + k)), fill=(150, 60, 24), width=2 * S)
    text(im, 'NOODLES', 117, 30, 17, WHITE, 74); text(im, 'OPEN LATE', 117, 54, 12, AMBER, 70); return im
def closed():
    im, d = new((10, 9, 8)); disc(d, 34, 40, 27, RED); box(d, 15, 34, 53, 46, WHITE)
    text(im, 'STREET', 110, 26, 21, AMBER, 86); text(im, 'CLOSED', 110, 54, 21, AMBER, 86); return im
def bird(d, x, y, k, c):
    q = [(-30, 6), (-14, -3), (-6, -14), (6, -30), (9, -13), (18, -8), (27, -9), (21, -2), (12, 4), (4, 11), (-8, 12), (-20, 13)]
    d.polygon(P(*[(x + a * k, y + b * k) for a, b in q]), fill=c)
def kestrel():
    im, d = new((250, 214, 160)); disc(d, 44, 42, 33, (240, 96, 24)); disc(d, 44, 42, 25, (250, 150, 40))
    bird(d, 46, 44, 1.05, (90, 22, 10))
    for i, c in enumerate([(200, 44, 14), (240, 120, 30), (60, 120, 118)]): box(d, 0, 68 + i * 4, 160, 72 + i * 4, c)
    text(im, 'KESTREL', 118, 28, 17, (140, 28, 8), 74); text(im, 'FUEL', 118, 50, 13, (30, 76, 80), 50); return im
def offices():
    im, d = new((0, 0, 0))
    for y in range(H * S): t = y / (H * S); d.line([(0, y), (W * S, y)], fill=(int(60 + 190 * t), int(24 + 110 * t), int(90 - 40 * t)))
    for i, h in enumerate([18, 27, 22, 36, 41, 31, 22, 39, 27, 34, 20, 30, 26, 16]): x = i * 11.6; box(d, x, 80 - h, x + 10.6, 80, (26, 14, 44)); [box(d, x + 2 + 3 * a, 80 - h + 4 + 5 * b, x + 3.5 + 3 * a, 80 - h + 6.5 + 5 * b, (255, 200, 90)) for a in range(3) for b in range(h // 5) if (a * 7 + b * 3 + i) % 4 == 0]
    text(im, 'MERIDIAN', 80, 14, 16, WHITE); text(im, 'OFFICES TO LET', 80, 31, 8, (255, 224, 150)); return im
def trains():
    im, d = new((6, 24, 60)); box(d, 0, 56, 160, 60, (230, 190, 60)); box(d, 0, 70, 160, 73, (230, 190, 60))
    for i in range(20): box(d, i * 8.4, 60, i * 8.4 + 3, 70, (110, 90, 50))
    text(im, 'TRAINS', 80, 14, 17, WHITE); text(im, 'DO NOT STOP HERE', 80, 39, 13, (255, 206, 90)); return im
def clock():
    im, d = new((250, 128, 40)); disc(d, 34, 44, 20, (255, 226, 120))
    for i in range(12): a = math.tau * i / 12; d.line(P((34 + 25 * math.cos(a), 44 + 25 * math.sin(a)), (34 + 32 * math.cos(a), 44 + 32 * math.sin(a))), fill=(255, 226, 120), width=3 * S)
    box(d, 0, 58, 160, 80, (36, 60, 110)); text(im, '7:42', 112, 30, 30, WHITE, 80); text(im, '64 F', 112, 68, 12, WHITE, 40); return im
def scrap():
    im, d = new((236, 190, 20)); k = (24, 20, 16)
    for q in [(20, 26, 56, 52), (28, 12, 48, 24), (8, 28, 17, 50), (59, 28, 68, 50), (24, 54, 34, 74), (42, 54, 52, 74)]: box(d, *q, k)
    box(d, 32, 16, 44, 20, (255, 60, 30)); text(im, 'SCRAP', 116, 26, 22, k, 76); text(im, 'ANY SIZE', 116, 54, 13, k, 72); return im
out = Image.new('RGB', (W * 2, H * 4))
for i, f in enumerate([leave, noodles, closed, kestrel, trains, offices, scrap, clock]): out.paste(f().resize((W, H), Image.LANCZOS), (i % 2 * W, i // 2 * H))
out.save(os.path.join(HERE, 'screens.png')); print(out.size)
