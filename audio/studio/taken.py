"""The sounds of the first set that the owner picked over the second: how the suit moves, the Paver, the Hornet and
the Landlord. They are played as they were made then, so these files are the source; nothing here changes them.
"""
import glob
import os
import re
import numpy as np
import soundfile as sf
from scipy.signal import resample, resample_poly
from dsp import SR
from maker import sound
import real

#   our name              first set's name     how loud it is (LUFS)   loop, or how much faster it is played
ROWS = """
ui/ears                    ears_ring              -30

# moving
moves/step                 step                   -12.9
moves/step_heavy           step_heavy             -13.8
moves/land_s               land_s                 -12.6
moves/land_m               land_m                 -13.4
moves/land_l               land_l                 -12.7
moves/jump                 jump                   -13.7
moves/double_jump          double_jump            -12.3
moves/wall_kick            wall_kick              -13.1
moves/burst                thrust_burst           -11.4
moves/empty                thrust_empty           -17.0
moves/slide_start          slide_start            -12.3
moves/thrust_a             thrust_a               -15.6  loop
moves/thrust_b             thrust_b               -15.3  loop
moves/wind_a               wind_a                 -13.4  loop
moves/wind_b               wind_b                 -12.8  loop
moves/servo                servo                  -15.3  loop
moves/slide                slide                  -15.5  loop

# the Paver
robots/paver_loop          paver_loop             -18.3  loop
robots/paver_lay           paver_lay              -11.7
robots/paver_wall_up       paver_wall_up           -7.9
robots/paver_jam           paver_jam              -10.0
robots/paver_burst         paver_burst            -10.0

# the Hornet
robots/hornet_loop         hornet_loop            -18.3  loop
robots/hornet_shot         hornet_shot            -17.4
robots/hornet_crash        hornet_crash           -10.9

# the Landlord
robots/landlord_loop       landlord_loop          -15.2  loop
robots/landlord_step       landlord_step          -10.6
robots/landlord_call       landlord_call           -7.7
robots/landlord_support    landlord_support       -10.2
robots/landlord_support_off landlord_support_off  -10.3
robots/landlord_stagger    landlord_stagger        -8.1
robots/landlord_tilt       landlord_tilt          -12.4
robots/landlord_servo      landlord_tilt          -12.4  x1.3
robots/landlord_slam       landlord_slam          -10.2
robots/landlord_mortar     landlord_mortar        -10.8
robots/landlord_fall       landlord_fall           -9.1
"""


def whole(file, loop, faster=1.0):
    """The file as it is, both ears of it. A loop is resampled as the ring it is, so that its seam stays closed."""
    x, sr = sf.read(file, always_2d=True)
    if loop:
        x = resample(x, round(len(x) * SR / sr / faster), axis=0)
    elif sr != SR or faster != 1.0:
        x = resample_poly(x, round(SR / faster / 100), round(sr / 100), axis=0)
    return x if x.shape[1] > 1 else x[:, 0]


for _row in ROWS.splitlines():
    _w = _row.split()
    if not _w or _w[0] == "#":
        continue
    _files = sorted(f for f in glob.glob(os.path.join(real.FIRST, _w[1] + "*.*")) if re.fullmatch(_w[1] + r"(_\d+)?\.(ogg|wav)", os.path.basename(f)))
    _loop = "loop" in _w
    _faster = float(_w[3][1:]) if len(_w) > 3 and _w[3][0] == "x" else 1.0
    sound(_w[0], n=len(_files), lufs=float(_w[2]), loop=_loop, push=6)(lambda i=0, f=tuple(_files), l=_loop, k=_faster: whole(f[i], l, k))
