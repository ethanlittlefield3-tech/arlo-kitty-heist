"""Lays the flashes, rings and discs of light into one picture, fx/tex/glow.png: 4 x 2 cells of 256 px.
Cells: four flashes (from stills.py), a sharp ring, a soft disc, a thick ring, a star.
    python3 fx/make/glow.py <folder with flash.png> fx/tex/glow.png"""
import sys
import numpy as np
from PIL import Image

flash = Image.open(sys.argv[1] + '/flash.png').convert('RGBA')
atlas = np.zeros((512, 1024, 4), np.uint8)
y, x = (np.mgrid[0:256, 0:256] + .5) / 128 - 1
r, a = np.hypot(x, y), np.arctan2(y, x)
rng = np.random.default_rng(4)


def put(cell, im):
    atlas[(cell // 4) * 256:(cell // 4) * 256 + 256, (cell % 4) * 256:(cell % 4) * 256 + 256] = im


def white(v):
    im = np.full((256, 256, 4), 255, np.uint8)
    im[..., 3] = np.clip(v, 0, 1) * 255 + .5
    return im


for i in range(4):
    put(i, np.array(flash.crop(((i % 2) * 256, (i // 2) * 256, (i % 2) * 256 + 256, (i // 2) * 256 + 256))))
wobble = sum(rng.normal() * np.cos(k * a + rng.random() * 6.28) / k for k in range(3, 22))
streaks = .75 + .25 * np.clip(sum(np.cos(k * a + rng.random() * 6.28) for k in (17, 29, 43, 71)) / 2.2, -1, 1)
edge = .86 + .008 * wobble
put(4, white((np.exp(-((r - edge) / .018) ** 2) + .35 * np.exp(-np.clip(edge - r, 0, 9) / .09) * (r < edge) * streaks) * (r < .985)))
put(5, white(np.exp(-(r / .42) ** 2) * np.clip((1 - r) / .25, 0, 1)))
put(6, white(np.exp(-((r - .72) / .13) ** 2) * (.65 + .35 * streaks) * np.clip((1 - r) / .08, 0, 1)))
star = np.exp(-np.abs(x) / .16) * np.exp(-(y / .03) ** 2) + np.exp(-np.abs(y) / .16) * np.exp(-(x / .03) ** 2) + .8 * np.exp(-(r / .12) ** 2)
put(7, white(star * np.clip((1 - r) / .2, 0, 1)))
Image.fromarray(atlas).save(sys.argv[2])
