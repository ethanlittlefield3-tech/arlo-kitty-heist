"""Taken over from the first set (../make/render.py) until a recipe of our own is better.

It is read last: a name that already has a recipe keeps it.
"""
import glob
import os
import re
from maker import SOUNDS, sound
import real

#   our name            first set's name   LUFS   loop
ROWS = """
gadgets/tether_fire     tether_fire        -16
gadgets/tether_link     tether_link        -16
gadgets/tether_snap     tether_snap        -14
gadgets/tether_strain   tether_strain      -22   loop
gadgets/puck_throw      puck_throw         -20
gadgets/puck_land       puck_land          -17
gadgets/puck_pull       puck_pull          -13
gadgets/puck_push       puck_push          -11
gadgets/puck_end        puck_end           -19
gadgets/puck_field      puck_field         -20   loop
gadgets/reso_stick      resonator_stick    -18
gadgets/reso_pulse_s    resonator_pulse_s  -18
gadgets/reso_pulse_m    resonator_pulse_m  -16
gadgets/reso_pulse_l    resonator_pulse_l  -14
gadgets/reso_break      resonator_break    -10
gadgets/reso_hum        resonator_hum      -22   loop
gadgets/magnet_on       magnet_on          -21
gadgets/magnet_catch    magnet_catch       -17
gadgets/magnet_throw    magnet_throw       -14
gadgets/magnet_drop     magnet_drop        -21
gadgets/magnet_hold     magnet_hold        -25   loop
gadgets/haul            haul               -20   loop
gadgets/switch          gadget_switch      -23
gadgets/empty           gadget_empty       -23
gadgets/ready           gadget_ready       -24
ui/move                 ui_move            -27
ui/pick                 ui_pick            -20
ui/back                 ui_back            -21
ui/slide                ui_slide           -28
ui/start                ui_start           -17
ui/say                  ui_say             -25
ui/ears                 ears_ring          -30
"""

for _row in ROWS.strip().splitlines():
    _w = _row.split()
    ROWS_LAST = _w
    _name, _src, _lufs, _loop = _w[0], _w[1], float(_w[2]), len(_w) > 3
    if _name in SOUNDS:
        continue
    _files = sorted(f for f in glob.glob(os.path.join(real.FIRST, _src + "*.*")) if re.fullmatch(_src + r"(_\d+)?\.(ogg|wav)", os.path.basename(f)))
    _takes = [os.path.splitext(os.path.basename(f))[0] for f in _files]
    if not _takes:
        continue
    sound(_name, n=len(_takes), lufs=_lufs, loop=_loop, push=6)(lambda i=0, t=tuple(_takes): real._raw("first/" + t[i]))
