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
breaking/crack_s        crack_s            -18
breaking/crack_m        crack_m            -15
breaking/crack_l        crack_l            -13
breaking/column         column_break       -12
breaking/wall_s         wall_break_s       -17
breaking/wall_m         wall_break_m       -14
breaking/wall_l         wall_break_l       -12
breaking/floor          floor_break        -12
breaking/ring           floor_break        -12
breaking/glass_s        glass_break_s      -18
breaking/glass_m        glass_break_m      -15
breaking/glass_l        glass_break_l      -13
breaking/collapse_s     collapse_s         -14
breaking/collapse_m     collapse_m         -12
breaking/collapse_l     collapse_l         -10
breaking/groan          building_groan     -17
breaking/down           building_down      -9
breaking/metal_groan    metal_groan        -18
breaking/metal_snap     metal_snap         -14
breaking/crane          crane_fall         -10
breaking/car_crush      car_crush          -13
breaking/car_blast      car_blast          -10
breaking/tank           tank_burst         -10
breaking/splash_s       splash_s           -20
breaking/splash_m       splash_m           -17
breaking/splash_l       splash_l           -13
breaking/blast_s        blast_s            -14
breaking/blast_m        blast_m            -11
breaking/blast_l        blast_l            -9
breaking/blast_far      blast_far          -14
breaking/dust           dust_fall          -23
breaking/trim           wall_break_s       -19
breaking/crate          hit_wood_l         -16
breaking/roar           debris_slide       -16   loop
breaking/slide          debris_slide       -20   loop
breaking/water          water_pour         -21   loop
breaking/fire           fire               -23   loop
breaking/smoke          smoke              -30   loop
breaking/haze           dust_haze          -28   loop
hits/strike_water_s     splash_s           -20
hits/strike_water_m     splash_m           -17
hits/strike_water_l     splash_l           -14
hits/thud_water_s       splash_s           -21
hits/thud_water_m       splash_m           -18
hits/thud_water_l       splash_l           -14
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

for _kind, _loud in (("hit", -16), ("thud", -18)):
    for _stuff, _src in (("concrete", {"hit": "concrete", "thud": "stone"}), ("metal", {"hit": "metal", "thud": "metal"}), ("glass", {"hit": "glass", "thud": "glass"}),
                         ("wood", {"hit": "wood", "thud": "wood"}), ("dirt", {"hit": "dirt", "thud": "soft"})):
        for _k, _size in enumerate("sml"):
            _name = "hits/%s_%s_%s" % ("strike" if _kind == "hit" else "thud", _stuff, _size)
            if _name in SOUNDS:
                continue
            _takes = [os.path.splitext(os.path.basename(f))[0] for f in sorted(glob.glob(os.path.join(real.FIRST, "%s_%s_%s_*.*" % (_kind, _src[_kind], _size)))) if not f.endswith(".import")]
            sound(_name, n=len(_takes), lufs=_loud + 2.5 * _k - 2, push=6)(lambda i=0, t=tuple(_takes): real._raw("first/" + t[i]))
