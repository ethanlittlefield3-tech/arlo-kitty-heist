extends Node
## Every sound in the game. Autoload "Sfx".
##
##   Sfx.cue(name, at, power)      a thing that happens; power 1 is ordinary, 0.3 small, 3 huge (Fx.play calls this)
##   Sfx.play(name, at, db, pitch) the same without a size; at = null (in the cockpit), a place, or a node to follow
##   Sfx.loop(name, node)          a thing that goes on: set level 0..1 every frame, stop() fades it out
##   Sfx.hit(at, power, surface), Sfx.thud(at, kg, speed, surface): by what was struck; they limit themselves
##   Sfx.ui(name), Sfx.music(mood), Sfx.heat, Sfx.inside, Sfx.duck(amount, seconds), Sfx.hush()
##
## All files are made by audio/make/render.py and stand at equal loudness by role, so the numbers below are the mix.

const DIR := "res://audio/sfx/"
const VOICES := 40            ## sounds at once in the world
const VOICES_OWN := 14        ## sounds at once inside the cockpit
const PER_FRAME := 14         ## new sounds in one frame, at most
const OWN_REACH := 5.0        ## metres: nearer than this the exo's own sounds are played in the cockpit, in stereo

## name: [bus, dB, metres at full loudness, farthest metres, pitch spread, how many at once, shortest gap in s, rank]
## rank 1..10: a far tick never takes the place of a near blast.
const EX := &"Exo"
const ST := &"Street"
const RO := &"Robots"
const UI_ := &"UI"
const TABLE := {
	# the exo
	&"step": [EX, -10.5, 5.0, 60.0, 0.06, 3, 0.08, 4], &"step_heavy": [EX, -8.5, 6.0, 80.0, 0.05, 3, 0.10, 4],
	&"land": [EX, -5.5, 8.0, 120.0, 0.05, 2, 0.10, 8], &"jump": [EX, -8.0, 6.0, 80.0, 0.05, 2, 0.08, 6],
	&"double_jump": [EX, -7.5, 8.0, 120.0, 0.04, 2, 0.08, 7], &"wall_kick": [EX, -6.0, 8.0, 120.0, 0.05, 2, 0.08, 7],
	&"thrust_burst": [EX, -7.0, 8.0, 120.0, 0.06, 3, 0.05, 7], &"thrust_empty": [EX, -7.5, 5.0, 50.0, 0.04, 1, 0.20, 6],
	&"slide_start": [EX, -11.0, 6.0, 80.0, 0.05, 1, 0.20, 5], &"grapple_fire": [EX, -7.0, 8.0, 120.0, 0.05, 2, 0.06, 8],
	&"grapple_hit": [EX, -5.0, 24.0, 200.0, 0.06, 2, 0.05, 8], &"grapple_miss": [EX, -9.0, 8.0, 100.0, 0.05, 1, 0.10, 6],
	&"grapple_release": [EX, -8.0, 6.0, 60.0, 0.05, 2, 0.06, 6], &"grapple_snap": [EX, -5.0, 14.0, 200.0, 0.04, 1, 0.10, 9],
	&"driver_fire": [EX, -3.0, 12.0, 200.0, 0.03, 2, 0.05, 10], &"driver_hit": [EX, 0.0, 16.0, 300.0, 0.04, 2, 0.05, 10],
	&"driver_reload": [EX, -8.0, 6.0, 60.0, 0.03, 1, 0.10, 7], &"spike_set": [EX, -3.0, 16.0, 250.0, 0.04, 2, 0.05, 10],
	&"spike_blast": [ST, -1.0, 20.0, 350.0, 0.05, 3, 0.05, 10], &"plate_up": [EX, -9.0, 6.0, 60.0, 0.03, 1, 0.08, 7],
	&"plate_down": [EX, -7.5, 6.0, 60.0, 0.03, 1, 0.08, 6], &"plate_catch": [EX, -4.0, 8.0, 100.0, 0.06, 4, 0.035, 9],
	&"plate_full": [EX, -10.0, 6.0, 60.0, 0.0, 1, 0.50, 8], &"plate_release": [EX, 1.0, 18.0, 300.0, 0.03, 1, 0.10, 10],
	&"hurt": [EX, -3.5, 6.0, 60.0, 0.06, 3, 0.07, 10], &"repair": [EX, -8.0, 6.0, 60.0, 0.0, 1, 0.50, 7],
	&"death": [EX, -2.0, 10.0, 100.0, 0.0, 1, 1.0, 10], &"respawn": [EX, -7.5, 6.0, 60.0, 0.0, 1, 1.0, 9],
	# gadgets
	&"tether_fire": [EX, -6.5, 8.0, 120.0, 0.05, 2, 0.06, 8], &"tether_link": [ST, -7.0, 14.0, 200.0, 0.05, 2, 0.05, 8],
	&"tether_snap": [ST, -4.0, 16.0, 220.0, 0.04, 2, 0.08, 9], &"puck_throw": [EX, -7.5, 6.0, 60.0, 0.04, 2, 0.10, 6],
	&"puck_land": [ST, -6.5, 11.0, 150.0, 0.05, 2, 0.08, 7], &"puck_pull": [ST, -3.0, 22.0, 300.0, 0.03, 2, 0.10, 9],
	&"puck_push": [ST, -5.0, 26.0, 350.0, 0.03, 2, 0.10, 10], &"puck_end": [ST, -5.0, 12.0, 120.0, 0.03, 2, 0.10, 6],
	&"resonator_stick": [ST, -6.0, 11.0, 120.0, 0.04, 2, 0.08, 7], &"resonator_pulse": [ST, -9.0, 17.0, 200.0, 0.02, 3, 0.05, 7],
	&"resonator_break": [ST, -1.0, 26.0, 400.0, 0.03, 2, 0.10, 10], &"magnet_on": [EX, -8.5, 6.0, 50.0, 0.03, 1, 0.10, 6],
	&"magnet_catch": [EX, -7.0, 8.0, 80.0, 0.05, 3, 0.05, 8], &"magnet_throw": [EX, -4.0, 10.0, 150.0, 0.05, 2, 0.05, 9],
	&"magnet_drop": [EX, -10.0, 6.0, 60.0, 0.05, 1, 0.10, 5], &"gadget_switch": [EX, -10.5, 5.0, 40.0, 0.03, 2, 0.04, 5],
	&"gadget_empty": [EX, -10.5, 5.0, 40.0, 0.0, 1, 0.20, 6], &"gadget_ready": [EX, -11.5, 5.0, 40.0, 0.0, 2, 0.05, 5],
	# breaking things
	&"crack": [ST, -6.5, 15.0, 250.0, 0.08, 5, 0.04, 7], &"column_break": [ST, -3.5, 22.0, 400.0, 0.06, 4, 0.06, 8],
	&"wall_break": [ST, -5.5, 19.0, 350.0, 0.07, 5, 0.05, 8], &"floor_break": [ST, -6.5, 26.0, 500.0, 0.05, 3, 0.10, 9],
	&"glass_break": [ST, -7.5, 13.0, 220.0, 0.08, 5, 0.04, 6], &"collapse": [ST, -6.0, 36.0, 800.0, 0.04, 3, 0.30, 10],
	&"building_groan": [ST, -8.5, 28.0, 400.0, 0.05, 2, 0.80, 8], &"building_down": [ST, -2.0, 46.0, 1000.0, 0.03, 2, 0.50, 10],
	&"metal_groan": [ST, -10.5, 17.0, 250.0, 0.08, 3, 0.25, 6], &"metal_snap": [ST, -4.0, 16.0, 250.0, 0.07, 4, 0.05, 7],
	&"crane_fall": [ST, -2.5, 34.0, 800.0, 0.0, 1, 2.0, 10], &"car_crush": [ST, -5.5, 16.0, 250.0, 0.07, 3, 0.08, 8],
	&"car_blast": [ST, -2.5, 28.0, 700.0, 0.05, 3, 0.08, 10], &"tank_burst": [ST, -2.0, 28.0, 600.0, 0.0, 1, 1.0, 10],
	&"splash": [ST, -7.0, 10.0, 150.0, 0.08, 4, 0.05, 5], &"blast": [ST, -4.5, 25.0, 900.0, 0.06, 5, 0.05, 10],
	&"blast_far": [ST, -2.0, 60.0, 900.0, 0.08, 3, 0.10, 6], &"dust_fall": [ST, -6.0, 7.0, 60.0, 0.08, 3, 0.15, 3],
	# the city
	&"train_horn": [ST, -6.0, 34.0, 700.0, 0.0, 1, 1.0, 8], &"field_touch": [ST, -6.0, 12.0, 150.0, 0.06, 3, 0.10, 7],
	# robots, all
	&"robot_hit": [RO, -7.0, 11.0, 160.0, 0.07, 5, 0.04, 6], &"robot_weak_hit": [RO, -3.5, 16.0, 220.0, 0.05, 3, 0.05, 9],
	&"robot_blocked": [RO, -3.0, 11.0, 160.0, 0.06, 3, 0.05, 7], &"robot_stagger": [RO, -8.0, 16.0, 220.0, 0.06, 3, 0.20, 8],
	&"robot_part_off": [RO, -5.0, 15.0, 220.0, 0.06, 3, 0.08, 8], &"robot_die_small": [RO, -5.0, 13.0, 220.0, 0.08, 4, 0.05, 7],
	&"robot_die": [RO, -5.5, 24.0, 500.0, 0.05, 3, 0.10, 9], &"robot_die_big": [RO, -1.0, 38.0, 900.0, 0.0, 1, 1.0, 10],
	&"robot_alert": [RO, -8.5, 17.0, 220.0, 0.07, 3, 0.15, 7], &"robot_step": [RO, -3.0, 11.0, 180.0, 0.07, 6, 0.05, 5],
	&"bullet_shot": [RO, -3.0, 15.0, 300.0, 0.05, 4, 0.045, 7], &"bullet_hit": [ST, -7.0, 8.0, 100.0, 0.10, 6, 0.03, 3],
	&"bullet_pass": [ST, -5.0, 3.0, 30.0, 0.10, 4, 0.04, 6], &"rocket_fire": [RO, -5.0, 18.0, 350.0, 0.05, 4, 0.05, 8],
	&"rocket_blast": [ST, -7.0, 24.0, 700.0, 0.07, 4, 0.05, 9], &"crash": [ST, -6.5, 22.0, 450.0, 0.06, 3, 0.10, 9],
	# robots, each
	&"bulwark_charge": [RO, -9.5, 18.0, 250.0, 0.04, 2, 0.50, 8], &"bulwark_slam": [RO, -1.0, 24.0, 400.0, 0.05, 2, 0.10, 9],
	&"bulwark_trip": [RO, -5.0, 24.0, 400.0, 0.04, 2, 0.50, 9], &"bulwark_shell": [RO, -4.5, 20.0, 400.0, 0.04, 3, 0.10, 8],
	&"bulwark_guard": [RO, -7.5, 18.0, 250.0, 0.04, 2, 0.20, 9],
	&"paver_lay": [RO, -6.5, 22.0, 350.0, 0.05, 2, 0.20, 9], &"paver_wall_up": [RO, -8.5, 22.0, 350.0, 0.05, 3, 0.10, 9],
	&"paver_jam": [RO, -9.0, 18.0, 250.0, 0.03, 1, 0.50, 9], &"paver_burst": [RO, -4.5, 28.0, 600.0, 0.0, 1, 0.50, 10],
	&"truck_door": [RO, -5.0, 17.0, 220.0, 0.0, 1, 0.50, 7], &"truck_jam": [RO, -7.5, 18.0, 250.0, 0.04, 1, 0.50, 9],
	&"truck_burst": [RO, -3.0, 32.0, 800.0, 0.0, 1, 0.50, 10], &"truck_ram": [RO, -4.5, 20.0, 300.0, 0.04, 2, 0.30, 9],
	&"crawler_bite": [RO, -4.0, 8.0, 80.0, 0.08, 4, 0.05, 7], &"crawler_leap": [RO, -9.5, 8.0, 90.0, 0.09, 4, 0.05, 6],
	&"crawler_die": [RO, -7.0, 9.0, 120.0, 0.09, 5, 0.04, 6],
	&"landlord_step": [RO, -3.5, 30.0, 600.0, 0.05, 4, 0.10, 8], &"landlord_call": [RO, -7.0, 50.0, 1200.0, 0.02, 1, 1.0, 10],
	&"landlord_support": [RO, -2.0, 30.0, 600.0, 0.04, 2, 0.10, 10], &"landlord_support_off": [RO, -2.0, 42.0, 1000.0, 0.03, 2, 0.30, 10],
	&"landlord_tilt": [RO, -5.0, 32.0, 500.0, 0.04, 1, 1.0, 8], &"landlord_stagger": [RO, -7.5, 40.0, 900.0, 0.03, 1, 1.0, 10],
	&"landlord_slam": [RO, -1.0, 40.0, 1000.0, 0.04, 2, 0.20, 10], &"landlord_fall": [RO, 2.0, 60.0, 1500.0, 0.0, 1, 2.0, 10],
	&"landlord_mortar": [RO, -3.0, 34.0, 800.0, 0.05, 3, 0.10, 9],
	&"kite_dive": [RO, -8.5, 15.0, 220.0, 0.08, 3, 0.10, 7], &"kite_zap": [RO, -6.0, 13.0, 180.0, 0.07, 3, 0.06, 7],
	&"kite_snag": [RO, -6.5, 14.0, 200.0, 0.06, 2, 0.10, 8],
	&"hornet_spin": [RO, -5.0, 17.0, 220.0, 0.03, 2, 0.20, 8], &"hornet_shot": [RO, -2.5, 18.0, 400.0, 0.04, 5, 0.045, 7],
	&"hornet_crash": [RO, -4.0, 26.0, 600.0, 0.03, 2, 0.30, 10],
	&"balloon_drop": [RO, -7.0, 18.0, 250.0, 0.06, 4, 0.08, 7], &"balloon_cut": [RO, -6.0, 18.0, 250.0, 0.05, 2, 0.10, 9],
	&"balloon_pop": [RO, -2.0, 26.0, 500.0, 0.04, 2, 0.10, 10],
	&"magpie_grab": [RO, -7.0, 14.0, 200.0, 0.06, 2, 0.10, 7], &"magpie_drop": [RO, -10.5, 14.0, 200.0, 0.06, 2, 0.10, 7],
	&"magpie_call": [RO, -7.0, 20.0, 300.0, 0.07, 2, 0.30, 7],
	# struck surfaces and landing things (hit and thud choose)
	&"hit_concrete": [ST, -7.0, 9.0, 140.0, 0.09, 5, 0.035, 5], &"hit_brick": [ST, -7.0, 9.0, 140.0, 0.09, 5, 0.035, 5],
	&"hit_metal": [ST, -6.0, 9.0, 140.0, 0.09, 5, 0.035, 5], &"hit_glass": [ST, -8.0, 9.0, 120.0, 0.09, 4, 0.035, 5],
	&"hit_asphalt": [ST, -6.5, 8.0, 120.0, 0.09, 4, 0.035, 5], &"hit_dirt": [ST, -8.0, 8.0, 100.0, 0.09, 4, 0.035, 4],
	&"hit_wood": [ST, -7.0, 8.0, 100.0, 0.09, 4, 0.035, 4], &"hit_plaster": [ST, -8.0, 8.0, 100.0, 0.09, 4, 0.035, 4],
	&"hit_robot": [RO, -7.0, 10.0, 160.0, 0.08, 5, 0.035, 6], &"hit_field": [ST, -7.0, 10.0, 120.0, 0.07, 3, 0.06, 5],
	&"thud_stone": [ST, -8.0, 9.0, 160.0, 0.14, 8, 0.030, 2], &"thud_metal": [ST, -9.0, 9.0, 160.0, 0.14, 6, 0.030, 2],
	&"thud_glass": [ST, -9.5, 8.0, 110.0, 0.12, 4, 0.040, 2], &"thud_soft": [ST, -10.0, 8.0, 110.0, 0.12, 5, 0.030, 2],
	&"thud_wood": [ST, -9.0, 8.0, 110.0, 0.14, 4, 0.030, 2],
	# menus and messages
	&"ui_move": [UI_, -4.5, 5.0, 50.0, 0.04, 3, 0.02, 5], &"ui_pick": [UI_, -0.5, 5.0, 50.0, 0.0, 2, 0.03, 6],
	&"ui_back": [UI_, -1.5, 5.0, 50.0, 0.0, 2, 0.03, 6], &"ui_slide": [UI_, -7.5, 5.0, 50.0, 0.02, 3, 0.02, 4],
	&"ui_start": [UI_, -4.0, 5.0, 50.0, 0.0, 1, 0.20, 9], &"ui_say": [UI_, -5.5, 5.0, 50.0, 0.03, 1, 0.10, 5],
	&"task_new": [UI_, -5.0, 5.0, 50.0, 0.0, 1, 0.20, 7], &"task_done": [UI_, -7.5, 5.0, 50.0, 0.0, 1, 0.20, 8],
	&"wave_start": [UI_, -5.0, 5.0, 50.0, 0.0, 1, 0.50, 9], &"boss_start": [UI_, -3.0, 5.0, 50.0, 0.0, 1, 1.0, 10],
	&"win": [UI_, -6.0, 5.0, 50.0, 0.0, 1, 1.0, 10], &"lose": [UI_, -4.0, 5.0, 50.0, 0.0, 1, 1.0, 10],
	&"ears_ring": [UI_, -24.0, 5.0, 50.0, 0.0, 1, 1.0, 9],
}

## Loops. idle: how loud at level 0 (null = silent there). layers: [file, dB just above 0, dB at 1, pitch at 0, pitch at 1, level it comes in at]
const LOOPS := {
	&"thrust": {bus = EX, own = true, up = 0.03, down = 0.10, layers = [[&"thrust_a", -20.0, -5.0, 0.80, 1.12, 0.0], [&"thrust_b", -28.0, -11.0, 0.85, 1.22, 0.2]]},
	&"grapple_reel": {bus = EX, own = true, up = 0.04, down = 0.08, layers = [[&"grapple_reel", -20.5, -10.5, 0.70, 1.35, 0.0]]},
	&"grapple_strain": {bus = EX, own = true, up = 0.06, down = 0.15, layers = [[&"grapple_strain", -29.0, -13.0, 0.80, 1.25, 0.0]]},
	&"driver_charge": {bus = EX, own = true, up = 0.02, down = 0.05, layers = [[&"driver_charge", -20.5, -5.5, 0.60, 1.75, 0.0]]},
	&"plate_hold": {bus = EX, own = true, up = 0.05, down = 0.10, layers = [[&"plate_hold", -18.0, -9.0, 0.90, 1.28, 0.0]]},
	&"wind": {bus = EX, own = true, up = 0.15, down = 0.25, layers = [[&"wind_a", -35.0, -9.0, 0.80, 1.30, 0.0], [&"wind_b", -39.0, -15.0, 0.70, 1.35, 0.35]]},
	&"servo": {bus = EX, own = true, up = 0.05, down = 0.12, layers = [[&"servo", -33.5, -16.5, 0.70, 1.45, 0.0]]},
	&"slide": {bus = EX, own = true, up = 0.03, down = 0.10, layers = [[&"slide", -24.5, -8.5, 0.80, 1.20, 0.0]]},
	&"hull_low": {bus = EX, own = true, up = 0.3, down = 0.4, layers = [[&"hull_low", -26.0, -17.0, 1.0, 1.06, 0.0]]},
	&"magnet_hold": {bus = EX, own = true, up = 0.05, down = 0.12, layers = [[&"magnet_hold", -23.0, -14.0, 0.90, 1.18, 0.0]]},
	&"tether_strain": {bus = ST, unit = 10.0, far = 90.0, up = 0.06, down = 0.2, layers = [[&"tether_strain", -26.5, -8.5, 0.75, 1.30, 0.0]]},
	&"puck_field": {bus = ST, unit = 16.0, far = 140.0, up = 0.05, down = 0.2, layers = [[&"puck_field", -14.0, -4.0, 0.90, 1.12, 0.0]]},
	&"resonator_hum": {bus = ST, unit = 14.0, far = 140.0, up = 0.05, down = 0.1, layers = [[&"resonator_hum", -18.0, -5.0, 0.70, 1.80, 0.0]]},
	&"haul": {bus = ST, unit = 16.0, far = 140.0, up = 0.10, down = 0.2, layers = [[&"haul", -34.0, -8.0, 0.70, 1.35, 0.0]]},
	&"water_pour": {bus = ST, unit = 15.0, far = 140.0, up = 0.2, down = 0.5, layers = [[&"water_pour", -22.0, -5.0, 0.90, 1.05, 0.0]]},
	&"fire": {bus = ST, unit = 9.0, far = 90.0, up = 0.3, down = 0.6, layers = [[&"fire", -20.0, -6.0, 0.90, 1.05, 0.0]]},
	&"smoke": {bus = ST, unit = 6.0, far = 45.0, up = 0.4, down = 0.8, layers = [[&"smoke", -17.5, -6.5, 0.90, 1.05, 0.0]]},
	&"dust_haze": {bus = ST, unit = 20.0, far = 130.0, up = 0.6, down = 1.5, layers = [[&"dust_haze", -25.0, -8.0, 0.92, 1.04, 0.0]]},
	&"car_alarm": {bus = ST, unit = 13.0, far = 170.0, up = 0.02, down = 0.05, layers = [[&"car_alarm", -24.5, -11.5, 1.0, 1.0, 0.0]]},
	&"train_roll": {bus = ST, unit = 26.0, far = 400.0, up = 0.3, down = 0.6, layers = [[&"train_roll", -33.0, -8.0, 0.55, 1.15, 0.0]]},
	&"train_brake": {bus = ST, unit = 20.0, far = 300.0, up = 0.15, down = 0.3, layers = [[&"train_brake", -29.0, -8.0, 0.80, 1.05, 0.0]]},
	&"debris_slide": {bus = ST, unit = 15.0, far = 160.0, up = 0.05, down = 0.3, layers = [[&"debris_slide", -25.5, -4.5, 0.85, 1.10, 0.0]]},
	&"city_air": {bus = &"Ambience", own = true, indoors = &"city_inside", up = 1.0, down = 1.0, layers = [[&"city_air", -28.0, -19.0, 1.0, 1.0, 0.0]]},
	&"field_hum": {bus = &"Ambience", unit = 9.0, far = 60.0, up = 0.4, down = 0.4, layers = [[&"field_hum", -21.0, -8.0, 0.95, 1.05, 0.0]]},
	&"wires": {bus = &"Ambience", unit = 12.0, far = 80.0, up = 0.5, down = 0.5, layers = [[&"wires", -21.5, -8.5, 0.95, 1.05, 0.0]]},
	&"birds": {bus = &"Ambience", unit = 22.0, far = 140.0, up = 0.5, down = 1.0, layers = [[&"birds", -31.0, -17.0, 1.0, 1.0, 0.0]]},
	&"robot_servo": {bus = RO, unit = 9.0, far = 80.0, up = 0.05, down = 0.15, layers = [[&"robot_servo", -27.5, -11.5, 0.75, 1.30, 0.0]]},
	&"rocket_fly": {bus = RO, unit = 14.0, far = 200.0, up = 0.02, down = 0.05, doppler = true, layers = [[&"rocket_fly", -14.0, -5.0, 0.90, 1.12, 0.0]]},
	&"robot_burn": {bus = RO, unit = 11.0, far = 140.0, up = 0.05, down = 0.5, layers = [[&"robot_burn", -19.0, -7.0, 0.85, 1.12, 0.0]]},
	&"paver_loop": {bus = RO, unit = 16.0, far = 220.0, idle = -13.0, up = 0.3, down = 0.5, layers = [[&"paver_loop", -13.0, -6.0, 0.78, 1.25, 0.0]]},
	&"truck_loop": {bus = RO, unit = 16.0, far = 220.0, idle = -13.5, up = 0.3, down = 0.5, layers = [[&"truck_loop", -13.5, -6.5, 0.75, 1.35, 0.0]]},
	&"crawler_loop": {bus = RO, unit = 9.0, far = 90.0, up = 0.15, down = 0.3, layers = [[&"crawler_loop", -23.0, -4.0, 0.92, 1.12, 0.0]]},
	&"landlord_loop": {bus = RO, unit = 30.0, far = 400.0, idle = -16.0, up = 0.4, down = 0.6, layers = [[&"landlord_loop", -16.0, -9.0, 0.85, 1.12, 0.0]]},
	&"kite_loop": {bus = RO, unit = 15.0, far = 200.0, idle = -14.0, up = 0.1, down = 0.2, doppler = true, layers = [[&"kite_loop", -14.0, -7.0, 0.80, 1.40, 0.0]]},
	&"hornet_loop": {bus = RO, unit = 18.0, far = 260.0, idle = -13.5, up = 0.12, down = 0.2, doppler = true, layers = [[&"hornet_loop", -13.5, -7.5, 0.84, 1.22, 0.0]]},
	&"balloon_loop": {bus = RO, unit = 16.0, far = 180.0, idle = -11.0, up = 0.3, down = 0.4, layers = [[&"balloon_loop", -11.0, -5.0, 0.90, 1.15, 0.0]]},
	&"magpie_loop": {bus = RO, unit = 15.0, far = 200.0, idle = -13.0, up = 0.1, down = 0.2, doppler = true, layers = [[&"magpie_loop", -13.0, -6.0, 0.80, 1.40, 0.0]]},
}

## Longer loops made with the music (audio/ambience/, as loud as the short ones here). Where one is there it takes the place
## of the short one of that name; city_inside is what is heard of the city from a room.
const LONG := [
	&"city_air", &"city_inside", &"birds", &"wires", &"field_hum", &"fire", &"train_roll", &"water_pour", &"balloon_loop", &"dust_haze", &"debris_slide",
]

## Where a sound with sizes changes from small to middle, and from middle to big (default 0.65 and 2.0).
const SIZES := {&"collapse": [2.0, 6.0], &"land": [0.6, 1.8], &"plate_release": [0.6, 0.75], &"robot_step": [0.75, 2.2]}

## Heard this far away, a blast has no crack left, only the roll.
const ROLLS := {&"blast": 110.0, &"rocket_blast": 110.0, &"car_blast": 120.0, &"spike_blast": 120.0}

## Loud enough close by to leave your ears ringing: metres.
const STUNS := {&"blast": 9.0, &"car_blast": 12.0, &"rocket_blast": 5.0, &"building_down": 26.0, &"landlord_slam": 16.0, &"landlord_fall": 30.0, &"truck_burst": 14.0, &"robot_die_big": 14.0}

const HITS := {
	&"concrete": &"hit_concrete", &"brick": &"hit_brick", &"metal": &"hit_metal", &"steel": &"hit_metal", &"glass": &"hit_glass",
	&"asphalt": &"hit_asphalt", &"dirt": &"hit_dirt", &"wood": &"hit_wood", &"plaster": &"hit_plaster", &"robot": &"hit_robot",
	&"field": &"hit_field", &"water": &"splash", &"car": &"hit_metal",
}
const THUDS := {
	&"concrete": &"thud_stone", &"brick": &"thud_stone", &"plaster": &"thud_stone", &"asphalt": &"thud_stone", &"metal": &"thud_metal",
	&"steel": &"thud_metal", &"robot": &"thud_metal", &"car": &"thud_metal", &"glass": &"thud_glass", &"dirt": &"thud_soft",
	&"wood": &"thud_wood", &"water": &"splash", &"field": &"hit_field",
}


## A sound that goes on. Set `level` (0..1) and `pitch` whenever you like; `stop()` lets it fade.
## Names that borrow another sound until they have their own: [sound, dB, pitch].
const BORROWED := {
	&"pick": [&"ui_pick", 0.0, 1.0], &"move": [&"ui_move", 0.0, 1.0], &"back": [&"ui_back", 0.0, 1.0],
	&"trim_break": [&"wall_break", -5.0, 1.2], &"crush_ring": [&"floor_break", -2.0, 0.85], &"spark": [&"kite_zap", -9.0, 1.2],
	&"ring_pass": [&"gadget_ready", 3.0, 1.0], &"suit_plate": [&"plate_up", 0.0, 0.8], &"steam": [&"splash", -2.0, 1.3],
	&"robot_servo_big": [&"landlord_tilt", -8.0, 1.3], &"train_brake": [&"metal_groan", 3.0, 0.8],
	&"visor_boot": [&"respawn", 0.0, 1.0], &"suit_open": [&"plate_up", 2.0, 0.6], &"suit_shut": [&"plate_down", 3.0, 0.7],
	&"arm_wake": [&"driver_reload", 2.0, 0.7], &"clamp_off": [&"spike_set", -7.0, 1.2], &"suit_drop": [&"land", 2.0, 0.8],
	&"live_wire": [&"wires", 6.0, 1.2],
	# the title's wall (ui/menu/wall.gd)
	&"wall_saw": [&"train_brake", -7.0, 1.5], &"wall_letter": [&"thud_stone", 5.0, 0.7], &"wall_down": [&"landlord_slam", -5.0, 1.15],
	&"wall_crack": [&"spike_set", 0.0, 0.85], &"wall_open": [&"building_down", -5.0, 1.3],
}

class Loop extends RefCounted:
	var level := 1.0
	var pitch := 1.0
	var name: StringName
	var stopping := false
	var _now := 0.0                       # the level as heard, a little behind
	var _node: Node3D                     # what it follows
	var _follows := false
	var _players: Array[Node] = []
	var _room: AudioStreamPlayer          # what is heard instead when you are inside
	var _def: Dictionary

	func stop() -> void:
		stopping = true

	func playing() -> bool:
		return not _players.is_empty()


class Voice:
	var p: Node                           # AudioStreamPlayer3D or AudioStreamPlayer
	var name: StringName
	var score := -INF
	var since := 0.0
	var node: Node3D
	var follows := false


var inside := 0.0: set = set_inside       ## 0 in the street, 1 in a room. Driven by areas in group "inside" if there are any.
var heat := 0.0: set = set_heat           ## how fierce the fight is, for the music

var _streams := {}                        # name -> {set: [streams]}
var _world: Array[Voice] = []
var _own: Array[Voice] = []
var _menu: Array[Voice] = []
var _loops: Array[Loop] = []
var _last := {}                           # name -> [time, dB] of its last start
var _turn := {}                           # name -> the variation played last
var _late: Array = []                     # [when, name, at, dB, pitch, power set]
var _queued := {}                         # name -> when one was last put there
var _warned := {}
var _music: Node
var _frame := -1
var _started := 0
var _ear := Vector3.ZERO
var _heard_at := -1
var _has_ear := false
var _inside_now := 0.0
var _duck := 0.0
var _duck_for := 0.0
var _duck_len := 1.0
var _look := 0.0
var _rng := RandomNumberGenerator.new()
var _fx := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_make_buses()
	for i in VOICES:
		_world.append(_voice(true, Node.PROCESS_MODE_PAUSABLE))
	for i in VOICES_OWN:
		_own.append(_voice(false, Node.PROCESS_MODE_PAUSABLE))
	for i in 6:
		_menu.append(_voice(false, Node.PROCESS_MODE_ALWAYS))
	_load_all()
	if ResourceLoader.exists("res://audio/music.gd"):
		var m: Variant = load("res://audio/music.gd").new()
		if m is Node:
			_music = m
			_music.name = "Music"
			add_child(_music)
			if float(_music.get("room_for_blasts") if &"room_for_blasts" in _music else 0.0) > 0.0:
				AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Music"), 1, false)      # it makes room for big hits by itself
	var s := get_node_or_null("/root/Settings")
	if s and not s.has_method("bus_db"):          # the real Settings moves the buses itself
		if s.has_signal("changed"):
			s.connect("changed", func(what: StringName, _v: Variant) -> void:
				if String(what).begins_with("volume_"):
					_read_volumes())
		_read_volumes()


# ---------------------------------------------------------------- the calls

## A thing that happens, by name and size. Picks the file set, pitch and loudness by power.
func cue(what: StringName, at: Variant = null, power := 1.0, _surface: Variant = null) -> void:
	if not TABLE.has(what):
		if BORROWED.has(what):
			var b: Array = BORROWED[what]
			play(b[0], at, float(b[1]) + clampf(log(maxf(power, 0.05)) / log(2.0) * 2.0, -12.0, 4.0), b[2])
			return
		_unknown(what)
		return
	power = clampf(power, 0.05, 20.0)
	var steps := log(power) / log(2.0)
	var db := maxf(steps * 3.2, -16.0) if steps < 0.0 else minf(steps * 1.8, 4.0)
	var sets: Dictionary = SfxFiles.FILES[what]
	var size := ""
	var bend := steps
	if sets.size() > 1:
		var cut: Array = SIZES.get(what, [0.65, 2.0])
		if power < cut[0]:
			size = "s"
			bend = log(power / (cut[0] * 0.6)) / log(2.0)
		elif power < cut[1]:
			size = "m"
			bend = log(power / sqrt(cut[0] * cut[1])) / log(2.0)
		else:
			size = "l"
			bend = log(power / (cut[1] * 1.7)) / log(2.0)
		if not sets.has(size):
			size = "m" if sets.has("m") else sets.keys()[0]
	var pitch := pow(2.0, clampf(-bend * 0.11, -0.3, 0.25))
	if STUNS.has(what) and power >= 0.8 and _far(at) < float(STUNS[what]) * minf(1.8, sqrt(power)):
		duck(0.75, 1.6)
	_start(what, at, db, pitch, size)


## The same without a size. at = null (in the cockpit), a Vector3, or a Node3D to follow.
func play(what: StringName, at: Variant = null, db := 0.0, pitch := 1.0) -> void:
	if not TABLE.has(what):
		if BORROWED.has(what) and TABLE.has(BORROWED[what][0]):
			play(BORROWED[what][0], at, db + float(BORROWED[what][1]), pitch * float(BORROWED[what][2]))
			return
		_unknown(what)
		return
	var sets: Dictionary = SfxFiles.FILES[what]
	_start(what, at, db, pitch, "" if sets.has("") else ("m" if sets.has("m") else sets.keys()[0]))


## A menu sound or a message. Signals and endings are the music's own, on its beat, when there is music.
func ui(what: StringName) -> void:
	if _music and _music.has_method("sting") and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")):
		if what in [&"task_new", &"task_done", &"wave_start", &"boss_start"]:
			play(&"ui_pick", null, -4.0)
			_music.call("sting", what)
			return
		if what in [&"win", &"lose"]:
			music(what)
			return
	play(what)


## A thing that goes on. Follows the node and ends with it. The answer is never null.
func loop(what: StringName, node: Node3D = null, _offset := Vector3.ZERO) -> Loop:
	var l := Loop.new()
	if not LOOPS.has(what) and BORROWED.has(what) and LOOPS.has(BORROWED[what][0]):
		what = BORROWED[what][0]
	l.name = what
	if not LOOPS.has(what):
		_unknown(what)
		return l
	l._def = LOOPS[what]
	l._node = node
	l._follows = node != null
	var flat: bool = l._def.get("own", false) or node == null
	for layer: Array in l._def.layers:
		var p: Node
		if flat:
			p = AudioStreamPlayer.new()
		else:
			var q := AudioStreamPlayer3D.new()
			q.unit_size = l._def.unit
			q.max_distance = l._def.far
			q.max_db = 3.0
			q.attenuation_filter_cutoff_hz = 6500.0
			q.attenuation_filter_db = -20.0
			q.panning_strength = 0.9
			if l._def.get("doppler", false):
				q.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
			if node.is_inside_tree():
				q.position = node.global_position
			p = q
		p.set("bus", l._def.bus)
		p.set("stream", _stream(layer[0]))
		p.set("volume_db", -80.0)
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		l._players.append(p)
	if l._def.has("indoors") and _stream(l._def.indoors):
		l._room = AudioStreamPlayer.new()
		l._room.bus = &"World"
		l._room.stream = _stream(l._def.indoors)
		l._room.volume_db = -80.0
		l._room.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(l._room)
	_loops.append(l)
	return l


## Something struck a surface (`hit` is the same call).
func strike(at: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	hit(at, power, surface)

func hit(at: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	cue(HITS.get(surface_of(surface), &"hit_concrete"), at, power)


## A loose thing landed. Call it for every contact: light, slow, far or crowded ones make no sound.
func thud(at: Vector3, kg: float, speed: float, surface: Variant = &"concrete") -> void:
	if speed < 0.7 or kg <= 0.0:
		return
	var energy := 0.5 * kg * speed * speed
	if energy < 5.0:
		return
	var what: StringName = THUDS.get(surface_of(surface), &"thud_stone")
	var db := clampf(-20.0 + 6.5 * (log(energy) / log(10.0) - 1.0), -26.0, 5.0)
	var size := "s" if kg < 45.0 else ("m" if kg < 700.0 else "l")
	var typical := 8.0 if size == "s" else (180.0 if size == "m" else 2200.0)
	_start(what, at, db, clampf(pow(kg / typical, -0.10), 0.75, 1.3), size)


func music(mood: StringName) -> void:
	if _music and _music.has_method("set_mood"):
		_music.call("set_mood", mood)


func set_heat(v: float) -> void:
	heat = clampf(v, 0.0, 1.0)
	if _music:
		_music.set("heat", heat)


func set_inside(v: float) -> void:
	inside = clampf(v, 0.0, 1.0)


## Muffled ears after something far too loud: amount 0..1, coming back over some seconds.
func duck(amount := 0.7, seconds := 1.5) -> void:
	if amount < _duck * 0.9:
		return
	var fresh := _duck < 0.15
	_duck = clampf(amount, 0.0, 1.0)
	_duck_len = maxf(seconds, 0.1)
	_duck_for = _duck_len
	if fresh and amount > 0.6:
		play(&"ears_ring", null, (amount - 1.0) * 12.0)


## Silence in the world at once (a restart, back to the title). Menus and music go on.
func hush() -> void:
	for v in _world + _own:
		v.p.call("stop")
		v.score = -INF
	for l in _loops:
		_end(l)
	_loops.clear()
	_late.clear()
	_queued.clear()
	_duck = 0.0
	_duck_for = 0.0


## The game is closing: stop everything and give the mixer a moment to let go of it.
func _exit_tree() -> void:
	for p in find_children("*", "", true, false):
		if p is AudioStreamPlayer or p is AudioStreamPlayer3D:
			p.call("stop")
	OS.delay_msec(70)


## The material of a thing: a name, or a body that carries one as meta "surface".
static func surface_of(what: Variant) -> StringName:
	if what is StringName or what is String:
		return StringName(what)
	if what is Object and is_instance_valid(what):
		var o: Object = what
		if o.has_meta(&"surface"):
			return StringName(str(o.get_meta(&"surface")))
		if o is Node:
			var n: Node = o
			if n.is_in_group(&"robots") or n.is_in_group(&"robot"):
				return &"robot"
			if n.is_in_group(&"field"):
				return &"field"
	return &"concrete"


# ---------------------------------------------------------------- voices

func _start(what: StringName, at: Variant, db: float, pitch: float, size: String, on_time := false) -> void:
	var row: Array = TABLE[what]
	var bus: StringName = row[0]
	var now := Time.get_ticks_msec() / 1000.0
	var place := Vector3.ZERO
	var node: Node3D = null
	var flat := at == null or bus == UI_
	if at is Node3D:
		node = at
		if not is_instance_valid(node) or not node.is_inside_tree():
			return
		place = node.global_position
	elif at is Vector3:
		place = at
	_listen()
	var far := 0.0
	if not flat:
		far = place.distance_to(_ear) if _has_ear else 10.0
		if bus == EX and far < OWN_REACH:
			flat = true
	if not flat:
		if ROLLS.has(what) and far > float(ROLLS[what]) and size != "s":
			what = &"blast_far"
			size = ""
			row = TABLE[what]
		if far > float(row[3]):
			return
		# big things far off are seen before they are heard
		if not on_time and int(row[7]) >= 8 and far > 30.0:
			if _late.size() < 24 and now - float(_queued.get(what, -10.0)) >= float(row[6]):
				_queued[what] = now
				_late.append([now + minf(far / 343.0, 0.5), what, node if node else place, db, pitch, size])
			return
	var out: float = db + float(row[1])
	var heard := out if flat else out + minf(4.0, 20.0 * log(float(row[2]) / maxf(far, 0.5)) / log(10.0))
	if heard < -58.0:
		return
	# the same sound again too soon: only if it is clearly louder
	var before: Array = _last.get(what, [-10.0, -80.0])
	if now - float(before[0]) < float(row[6]) and heard < float(before[1]) + 5.0:
		return
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_started = 0
	if _started >= PER_FRAME and int(row[7]) < 8:
		return
	var pool := _menu if bus == UI_ else (_own if flat else _world)
	var score := heard + 6.0 * float(row[7])
	var v := _room(pool, what, int(row[5]), score, now)
	if v == null:
		return
	var stream := _choose(what, size)
	if stream == null:
		return
	_started += 1
	_last[what] = [now, heard]
	v.name = what
	v.score = score
	v.since = now
	v.node = node
	v.follows = node != null and not flat
	var bend := pitch * (1.0 + _rng.randf_range(-1.0, 1.0) * float(row[4]))
	if flat:
		var p: AudioStreamPlayer = v.p
		p.stream = stream
		p.bus = bus
		p.volume_db = out
		p.pitch_scale = clampf(bend, 0.4, 2.5)
		p.play()
	else:
		var p: AudioStreamPlayer3D = v.p
		p.stream = stream
		p.bus = bus
		p.unit_size = row[2]
		p.max_distance = row[3]
		p.volume_db = out
		p.max_db = minf(3.0, out + 4.0)
		p.pitch_scale = clampf(bend, 0.4, 2.5)
		p.position = place
		p.play()


## A free voice, or the least important one if this matters more.
func _room(pool: Array[Voice], what: StringName, most: int, score: float, now: float) -> Voice:
	var free: Voice = null
	var weakest: Voice = null
	var weak := INF
	var same := 0
	var oldest: Voice = null
	for v in pool:
		if not v.p.get("playing"):
			if free == null:
				free = v
			continue
		var s := v.score - (now - v.since) * 14.0      # what has rung for a while may go
		if s < weak:
			weak = s
			weakest = v
		if v.name == what:
			same += 1
			if oldest == null or v.since < oldest.since:
				oldest = v
	if same >= most:
		# its share is used up: the oldest one makes room if it is mostly over or quieter
		if oldest and (score >= oldest.score - 3.0 or now - oldest.since > 0.25):
			return oldest
		return null
	if free:
		return free
	if weakest and score > weak:
		return weakest
	return null


func _choose(what: StringName, size: String) -> AudioStream:
	var sets: Dictionary = _streams.get(what, {})
	var list: Array = sets.get(size, [])
	if list.is_empty():
		return null
	if list.size() == 1:
		return list[0]
	var i := _rng.randi() % list.size()
	if i == int(_turn.get(what, -1)):
		i = (i + 1) % list.size()
	_turn[what] = i
	return list[i]


func _process(dt: float) -> void:
	_listen()
	var now := Time.get_ticks_msec() / 1000.0
	var frozen := get_tree().paused
	var k := 0
	while k < _late.size():
		var w: Array = _late[k]
		if not frozen and now >= float(w[0]):
			_late.remove_at(k)
			if not (w[2] is Object and not is_instance_valid(w[2])):
				_start(w[1], w[2], w[3], w[4], w[5], true)
		else:
			k += 1
	for v in _world:
		if v.follows and is_instance_valid(v.node) and v.node.is_inside_tree():
			(v.p as AudioStreamPlayer3D).position = v.node.global_position
	if not frozen:
		_run_loops(dt)
	_rooms(dt)


func _run_loops(dt: float) -> void:
	var i := 0
	while i < _loops.size():
		var l := _loops[i]
		if l._follows:
			if not is_instance_valid(l._node) or not l._node.is_inside_tree():
				l.stopping = true
				l._node = null
				l._follows = false
		var d := l._def
		var target := 0.0 if l.stopping else clampf(l.level, 0.0, 1.0)
		var tau: float = d.up if target > l._now else d.down
		l._now += (target - l._now) * (1.0 - exp(-dt / maxf(tau, 0.001)))
		var idles := d.has("idle")
		if l.stopping:
			l.pitch = move_toward(l.pitch, 0.7, dt * 0.6)
			if l._now < 0.02:
				l._now = 0.0
		if l.stopping and l._now <= 0.0:
			_end(l)
			_loops.remove_at(i)
			continue
		if l._room:
			var in_db := float(d.layers[0][2]) + linear_to_db(clampf(l._now * _inside_now, 0.0001, 1.0))
			l._room.volume_db = in_db
			if (in_db > -60.0) != l._room.playing:
				if in_db > -60.0:
					l._room.play(_rng.randf() * l._room.stream.get_length())
				else:
					l._room.stop()
		for n in l._players.size():
			var p := l._players[n]
			var row: Array = d.layers[n]
			var from: float = row[5]
			var x := clampf((l._now - from) / (1.0 - from), 0.0, 1.0)
			var db := lerpf(row[1], row[2], pow(x, 0.7))
			if not idles or l.stopping:
				db += linear_to_db(clampf(x / 0.06, 0.0001, 1.0))      # silent at 0
			var heard := db
			if p is AudioStreamPlayer3D:
				if l._follows:
					(p as AudioStreamPlayer3D).position = l._node.global_position
				var far := (p as AudioStreamPlayer3D).position.distance_to(_ear) if _has_ear else 0.0
				if far > float(d.far):
					heard = -80.0
			var on: bool = p.get("playing")
			if heard < -60.0:
				if on:
					p.call("stop")
			else:
				p.set("volume_db", db)
				p.set("pitch_scale", clampf(lerpf(row[3], row[4], l._now) * l.pitch, 0.2, 3.0))
				if not on:
					var s: AudioStream = p.get("stream")
					p.call("play", _rng.randf() * s.get_length() if s else 0.0)
		i += 1


func _end(l: Loop) -> void:
	for p in l._players:
		p.queue_free()
	l._players.clear()
	if l._room:
		l._room.queue_free()
		l._room = null


func _listen() -> void:
	var now := Engine.get_process_frames()
	if now == _heard_at:
		return
	_heard_at = now
	var v := get_viewport()
	var c := v.get_camera_3d() if v else null
	_has_ear = c != null
	if c:
		_ear = c.global_position


func _far(at: Variant) -> float:
	_listen()
	if not _has_ear or at == null:
		return INF
	if at is Node3D and is_instance_valid(at):
		return (at as Node3D).global_position.distance_to(_ear)
	return (at as Vector3).distance_to(_ear) if at is Vector3 else INF


# ---------------------------------------------------------------- rooms, ears, buses

func _rooms(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		var areas := get_tree().get_nodes_in_group(&"inside")
		if not areas.is_empty() and _has_ear:
			var found := false
			for a in areas:
				if _holds(a, _ear):
					found = true
					break
			inside = 1.0 if found else 0.0
	if absf(_inside_now - inside) > 0.001:
		_inside_now = move_toward(_inside_now, inside, dt * 2.5)
		var x := _inside_now
		var slap: AudioEffectDelay = _fx.slap
		slap.tap1_level_db = lerpf(-15.0, -50.0, x)
		slap.tap2_level_db = lerpf(-19.5, -50.0, x)
		(_fx.open as AudioEffectReverb).wet = lerpf(0.07, 0.0, x)
		(_fx.room as AudioEffectReverb).wet = lerpf(0.0, 0.26, x)
		(_fx.room_own as AudioEffectReverb).wet = lerpf(0.025, 0.14, x)
		(_fx.air as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, 700.0, sqrt(x))
	if _duck_for > 0.0:
		_duck_for = maxf(0.0, _duck_for - dt)
		var y := _duck * pow(_duck_for / _duck_len, 0.8)
		var bus := AudioServer.get_bus_index(&"World")
		(_fx.ears as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(0.022, y)
		AudioServer.set_bus_effect_enabled(bus, 0, y > 0.01)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Music"), 0, y > 0.01)
		(_fx.ears_music as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(0.03, y)
		if _duck_for == 0.0:
			_duck = 0.0


func _holds(area: Node, at: Vector3) -> bool:
	for c in area.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var p: Vector3 = (c as CollisionShape3D).global_transform.affine_inverse() * at
			var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
			if absf(p.x) < h.x and absf(p.y) < h.y and absf(p.z) < h.z:
				return true
	return false


func _bus(what: StringName, into: StringName) -> int:
	var i := AudioServer.get_bus_index(what)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, what)
	AudioServer.set_bus_send(i, into)
	return i


## Master < Music, UI, World. World < Street (slap and echo off the fronts), Exo (close and dry), Ambience. Street < Robots.
func _make_buses() -> void:
	var music_bus := _bus(&"Music", &"Master")
	_bus(&"UI", &"Master")
	var world := _bus(&"World", &"Master")
	var street := _bus(&"Street", &"World")
	var exo := _bus(&"Exo", &"World")
	_bus(&"Robots", &"Street")
	var amb := _bus(&"Ambience", &"World")
	if AudioServer.get_bus_effect_count(world) > 0:
		return                               # already built (the autoload was loaded twice)

	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.6
	limit.release = 0.12
	AudioServer.add_bus_effect(0, limit)

	var ears := AudioEffectLowPassFilter.new()
	ears.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(world, ears)
	AudioServer.set_bus_effect_enabled(world, 0, false)
	var glue := AudioEffectCompressor.new()   # keeps ten things at once from tearing
	glue.threshold = -6.0
	glue.ratio = 2.5
	glue.attack_us = 6000.0
	glue.release_ms = 160.0
	AudioServer.add_bus_effect(world, glue)

	var slap := AudioEffectDelay.new()
	slap.dry = 1.0
	slap.tap1_active = true
	slap.tap1_delay_ms = 118.0
	slap.tap1_level_db = -15.0
	slap.tap1_pan = -0.5
	slap.tap2_active = true
	slap.tap2_delay_ms = 243.0
	slap.tap2_level_db = -19.5
	slap.tap2_pan = 0.55
	slap.feedback_active = false
	AudioServer.add_bus_effect(street, slap)
	var open := AudioEffectReverb.new()
	open.predelay_msec = 70.0
	open.room_size = 0.86
	open.damping = 0.8
	open.spread = 1.0
	open.hipass = 0.12
	open.dry = 1.0
	open.wet = 0.07
	AudioServer.add_bus_effect(street, open)
	var room := AudioEffectReverb.new()
	room.predelay_msec = 14.0
	room.room_size = 0.55
	room.damping = 0.38
	room.spread = 0.9
	room.hipass = 0.0
	room.dry = 1.0
	room.wet = 0.0
	AudioServer.add_bus_effect(street, room)

	var own := AudioEffectReverb.new()
	own.predelay_msec = 20.0
	own.room_size = 0.4
	own.damping = 0.5
	own.hipass = 0.05
	own.dry = 1.0
	own.wet = 0.025
	AudioServer.add_bus_effect(exo, own)

	var air := AudioEffectLowPassFilter.new()
	air.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(amb, air)

	var ears_music := AudioEffectLowPassFilter.new()
	ears_music.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(music_bus, ears_music)
	AudioServer.set_bus_effect_enabled(music_bus, 0, false)
	var bow := AudioEffectCompressor.new()    # the music bows to a big hit
	bow.threshold = -12.0
	bow.ratio = 1.9
	bow.attack_us = 4000.0
	bow.release_ms = 380.0
	bow.sidechain = &"World"
	AudioServer.add_bus_effect(music_bus, bow)
	_fx = {ears = ears, slap = slap, open = open, room = room, room_own = own, air = air, ears_music = ears_music}


func _read_volumes() -> void:
	var s := get_node_or_null("/root/Settings")
	if s == null or not s.has_method("get_value"):
		return
	for pair: Array in [[&"volume_all", &"Master"], [&"volume_world", &"World"], [&"volume_music", &"Music"], [&"volume_ui", &"UI"]]:
		var v: Variant = s.call("get_value", pair[0])
		if v == null:
			continue
		var x := clampf(float(v), 0.0, 1.0)
		var i := AudioServer.get_bus_index(pair[1])
		AudioServer.set_bus_mute(i, x <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(x, 1.6), 0.0001)))      # the curve of ui/settings.gd


# ---------------------------------------------------------------- files

func _voice(in_world: bool, mode: Node.ProcessMode) -> Voice:
	var v := Voice.new()
	if in_world:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 6500.0
		p.attenuation_filter_db = -20.0
		p.panning_strength = 0.9
		v.p = p
	else:
		v.p = AudioStreamPlayer.new()
	v.p.process_mode = mode
	add_child(v.p)
	return v


func _load_all() -> void:
	for what: StringName in SfxFiles.FILES:
		var sets := {}
		for size: String in SfxFiles.FILES[what]:
			var list: Array[AudioStream] = []
			for file: String in SfxFiles.FILES[what][size]:
				var s := _file(file)
				if s:
					_set_loop(s, SfxFiles.LOOPS.has(what))
					list.append(s)
			sets[size] = list
		_streams[what] = sets


	for what: StringName in LONG:
		var path := "res://audio/ambience/%s.ogg" % what
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			_set_loop(s, true)
			_streams[what] = {"": [s]}


func _stream(what: StringName) -> AudioStream:
	return _choose(what, "")


func _file(file: String) -> AudioStream:
	var path := DIR + file
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):          # not imported yet (a fresh checkout run without the editor)
		var real := ProjectSettings.globalize_path(path)
		return AudioStreamOggVorbis.load_from_file(real) if file.ends_with(".ogg") else AudioStreamWAV.load_from_file(real)
	push_warning("Sfx: missing file " + path)
	return null


func _set_loop(s: AudioStream, on: bool) -> void:
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = on
	elif s is AudioStreamWAV and on:
		var w: AudioStreamWAV = s
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)


func _unknown(what: StringName) -> void:
	if not _warned.has(what):
		_warned[what] = true
		push_warning("Sfx: no sound called \"%s\"" % what)
