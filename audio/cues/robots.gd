class_name SfxCuesRobots
extends RefCounted
## What the names mean: which files play, how loud, from how far. The fields are Cue and Layer in ../sfx.gd.
##
## Close by, a sound is at most 3 dB over its level at `reach`. Every robot has its own voice, and what warns
## you (dive, spin, charge, the Landlord's calls) is the clearest thing in it.

const R := &"Robots"

const CUES := {
	# ------------------------------------------------ hits on any robot
	&"robot_hit": {"gap": 0.04, "most": 6, "stir": 0.35, "layers": [
		{"s": "robots/hit", "db": 0.5, "reach": 12.0, "grow": 4.0, "bus": R, "vary": 0.08},
		{"s": "robots/hit_big", "from": 1.6, "db": -2.0, "grow": 2.0, "reach": 18.0, "bus": R}]},
	&"robot_weak_hit": {"gap": 0.05, "most": 5, "stir": 0.8, "duck": -3.0, "layers": [
		{"s": "robots/weak", "db": 0.5, "grow": 3.0, "reach": 15.0, "bus": R},
		{"s": "robots/hit_big", "from": 1.6, "db": -5.0, "grow": 2.0, "reach": 18.0, "bus": R}]},
	&"robot_blocked": {"gap": 0.05, "most": 5, "stir": 0.25, "layers": [
		{"s": "robots/blocked", "db": 1.0, "grow": 3.0, "reach": 12.0, "bus": R, "vary": 0.08}]},
	&"robot_stagger": {"gap": 0.2, "most": 3, "stir": 0.8, "layers": [
		{"s": "robots/stagger", "db": -3.0, "grow": 3.0, "deep": 0.18, "reach": 16.0, "bus": R}]},
	# Its armour springs open: heard over everything, because it says now. While it stands open the second one goes on.
	&"robot_open": {"gap": 0.15, "most": 3, "stir": 1.2, "duck": -3.0, "layers": [
		{"s": "robots/open", "db": 1.0, "grow": 1.0, "deep": 0.10, "reach": 26.0, "bus": R, "vary": 0.015}]},
	&"robot_open_on": {"rise": 0.12, "fall": 0.10, "layers": [
		{"s": "robots/open_on", "db": 0.0, "reach": 14.0, "bus": R}]},
	&"robot_open_hit": {"gap": 0.15, "most": 2, "stir": 2.5, "duck": -7.0, "mass": 0.8, "big": true, "layers": [
		{"s": "robots/open_hit", "db": 0.5, "grow": 1.5, "deep": 0.08, "reach": 30.0, "bus": R, "vary": 0.03}]},
	&"robot_part_off": {"gap": 0.08, "most": 4, "stir": 1.0, "duck": -2.0, "layers": [
		{"s": "robots/part_off", "to": 2.0, "db": -1.5, "grow": 3.0, "deep": 0.14, "reach": 16.0, "bus": R},
		{"s": "robots/part_off_big", "from": 2.0, "db": -5.0, "grow": 2.0, "reach": 28.0, "bus": R}]},

	# ------------------------------------------------ how they end
	&"robot_die_small": {"gap": 0.05, "most": 6, "stir": 0.5, "layers": [
		{"s": "robots/die_small", "db": 1.0, "grow": 3.0, "deep": 0.12, "reach": 13.0, "bus": R, "vary": 0.10}]},
	&"robot_die": {"gap": 0.1, "most": 3, "stir": 2.0, "duck": -5.0, "big": true, "layers": [
		{"s": "robots/die", "db": -1.0, "grow": 2.0, "deep": 0.10, "reach": 24.0, "bus": R, "far": 80.0},
		{"s": "robots/die_far", "near": 50.0, "db": -2.0, "reach": 80.0, "bus": R}]},
	&"robot_die_big": {"gap": 0.3, "most": 2, "stir": 4.0, "duck": -8.0, "big": true, "layers": [
		{"s": "robots/die_big", "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 45.0, "bus": R, "vary": 0.02}]},
	&"robot_alert": {"gap": 0.25, "most": 3, "stir": 1.0, "layers": [
		{"s": "robots/alert", "db": -3.0, "grow": 3.0, "deep": 0.32, "reach": 16.0, "bus": R}]},

	# ------------------------------------------------ how they move
	&"robot_step": {"gap": 0.03, "most": 6, "layers": [
		{"s": "robots/step_small", "to": 0.75, "db": 5.0, "reach": 8.0, "bus": R, "vary": 0.08},
		{"s": "robots/step", "from": 0.75, "to": 2.8, "db": -6.0, "grow": 3.5, "reach": 18.0, "bus": R, "vary": 0.06},
		{"s": "ground/concrete_big", "from": 0.75, "to": 2.8, "db": -6.0, "grow": 3.0, "reach": 12.0, "bus": R, "vary": 0.10},
		{"s": "robots/landlord_step", "from": 2.8, "db": -6.0, "grow": 1.0, "reach": 45.0, "bus": R},
		{"s": "robots/landlord_step_far", "from": 2.8, "near": 60.0, "db": -4.0, "grow": 1.0, "reach": 80.0, "bus": R}]},
	&"robot_servo_big": {"gap": 0.4, "most": 2, "layers": [
		{"s": "robots/servo_big", "db": 0.0, "grow": 3.0, "reach": 28.0, "bus": R, "vary": 0.07}]},
	&"robot_servo": {"rise": 0.06, "fall": 0.2, "layers": [
		{"s": "robots/servo", "db": -6.0, "q": -20.0, "p0": 0.72, "p1": 1.35, "reach": 8.0, "bus": R}]},
	&"robot_burn": {"rise": 0.4, "fall": 0.8, "layers": [
		{"s": "robots/burn", "db": -7.0, "reach": 9.0, "bus": R}]},

	# ------------------------------------------------ shots
	&"bullet_shot": {"gap": 0.045, "most": 6, "stir": 0.10, "layers": [
		{"s": "robots/shot", "db": -1.5, "reach": 14.0, "bus": R, "far": 70.0, "vary": 0.07},
		{"s": "robots/gun_far", "near": 45.0, "db": -4.0, "reach": 50.0, "bus": R}]},
	&"bullet_hit": {"gap": 0.03, "most": 6, "stir": 0.05, "layers": [
		{"s": "robots/bullet_hit", "db": -1.0, "reach": 7.0, "vary": 0.14}]},
	&"bullet_pass": {"gap": 0.05, "most": 4, "stir": 0.15, "layers": [
		{"s": "robots/bullet_pass", "db": 0.0, "reach": 4.0, "vary": 0.12}]},
	&"rocket_fire": {"gap": 0.08, "most": 4, "stir": 0.4, "layers": [
		{"s": "robots/rocket_fire", "db": -4.0, "reach": 15.0, "bus": R}]},
	&"rocket_fly": {"rise": 0.05, "fall": 0.08, "layers": [
		{"s": "robots/rocket_fly", "db": -3.0, "q": -18.0, "p0": 0.9, "p1": 1.05, "reach": 11.0, "bus": R}]},
	&"rocket_blast": {"gap": 0.06, "most": 4, "stir": 0.7, "duck": -5.0, "mass": 0.8, "big": true, "layers": [
		{"s": "robots/rocket_blast", "db": -3.0, "grow": 4.0, "reach": 22.0, "far": 90.0},
		{"s": "robots/blast_far", "near": 45.0, "db": -2.0, "grow": 3.0, "reach": 70.0}]},
	&"crash": {"gap": 0.08, "most": 4, "stir": 0.8, "duck": -4.0, "mass": 1.0, "big": true, "layers": [
		{"s": "robots/crash", "db": -5.5, "grow": 3.0, "reach": 24.0, "far": 90.0},
		{"s": "robots/crash_far", "near": 45.0, "db": -4.0, "grow": 3.0, "reach": 70.0}]},

	# ------------------------------------------------ the Bulwark: a diesel under armour
	&"bulwark_loop": {"rise": 0.3, "fall": 0.5, "layers": [
		{"s": "robots/bulwark_loop", "db": -6.0, "q": -10.0, "p0": 0.92, "p1": 1.30, "reach": 15.0, "bus": R}]},
	&"bulwark_charge": {"gap": 0.4, "most": 2, "stir": 1.2, "duck": -4.0, "layers": [
		{"s": "robots/bulwark_charge", "db": -2.5, "grow": 2.0, "reach": 28.0, "bus": R, "vary": 0.02}]},
	&"bulwark_slam": {"gap": 0.1, "most": 3, "stir": 1.2, "duck": -4.0, "mass": 0.6, "big": true, "layers": [
		{"s": "robots/bulwark_slam", "db": -2.5, "grow": 3.0, "reach": 22.0, "bus": R, "far": 80.0},
		{"s": "robots/landlord_step_far", "near": 45.0, "db": -6.0, "reach": 60.0, "bus": R}]},
	&"bulwark_trip": {"gap": 0.5, "most": 2, "stir": 1.5, "duck": -5.0, "mass": 0.6, "layers": [
		{"s": "robots/bulwark_trip", "db": -3.0, "grow": 2.0, "reach": 24.0, "bus": R, "vary": 0.03}]},
	&"bulwark_shell": {"gap": 0.1, "most": 3, "stir": 0.5, "duck": -3.0, "layers": [
		{"s": "robots/bulwark_shell", "db": -1.0, "grow": 3.0, "reach": 20.0, "bus": R, "far": 80.0},
		{"s": "robots/gun_far", "near": 45.0, "db": -2.0, "reach": 60.0, "bus": R, "deep": 0.5}]},
	&"bulwark_guard": {"gap": 0.25, "most": 2, "stir": 0.3, "layers": [
		{"s": "robots/bulwark_guard", "db": -3.0, "grow": 3.0, "reach": 15.0, "bus": R}]},

	# ------------------------------------------------ the Paver: rollers, tar, a dying beeper
	&"paver_loop": {"rise": 0.3, "fall": 0.5, "layers": [
		{"s": "robots/paver_loop", "db": -7.0, "q": -9.0, "p0": 0.85, "p1": 1.12, "reach": 14.0, "bus": R}]},
	&"paver_lay": {"gap": 0.12, "most": 3, "layers": [
		{"s": "robots/paver_lay", "db": -4.0, "reach": 13.0, "bus": R, "vary": 0.07}]},
	&"paver_wall_up": {"gap": 0.2, "most": 3, "stir": 0.4, "mass": 0.4, "layers": [
		{"s": "robots/paver_wall_up", "db": -3.0, "grow": 3.0, "reach": 20.0, "bus": R, "vary": 0.04}]},
	&"paver_jam": {"gap": 0.4, "most": 2, "stir": 0.8, "layers": [
		{"s": "robots/paver_jam", "db": -3.0, "grow": 3.0, "reach": 17.0, "bus": R, "vary": 0.04}]},
	&"paver_burst": {"gap": 0.4, "most": 2, "stir": 2.0, "duck": -6.0, "mass": 1.0, "big": true, "layers": [
		{"s": "robots/paver_burst", "db": -1.5, "grow": 2.0, "reach": 26.0, "bus": R, "vary": 0.03},
		{"s": "robots/blast_far", "near": 50.0, "db": -3.0, "reach": 70.0, "bus": R}]},

	# ------------------------------------------------ the Hive Truck and its crawlers
	&"truck_loop": {"rise": 0.3, "fall": 0.5, "layers": [
		{"s": "robots/truck_loop", "db": -7.0, "q": -8.0, "p0": 0.88, "p1": 1.40, "reach": 17.0, "bus": R}]},
	&"truck_door": {"gap": 0.3, "most": 2, "stir": 0.6, "layers": [
		{"s": "robots/truck_door", "db": -3.0, "grow": 3.0, "reach": 18.0, "bus": R, "vary": 0.03}]},
	&"truck_jam": {"gap": 0.4, "most": 2, "stir": 0.6, "layers": [
		{"s": "robots/truck_jam", "db": -3.0, "grow": 3.0, "reach": 17.0, "bus": R, "vary": 0.04}]},
	&"truck_burst": {"gap": 0.5, "most": 1, "stir": 3.0, "duck": -7.0, "mass": 1.5, "big": true, "layers": [
		{"s": "robots/truck_burst", "db": -1.5, "grow": 2.0, "reach": 30.0, "bus": R, "vary": 0.02},
		{"s": "robots/blast_far", "near": 55.0, "db": -2.0, "reach": 80.0, "bus": R}]},
	&"truck_ram": {"gap": 0.3, "most": 2, "stir": 1.0, "duck": -4.0, "layers": [
		{"s": "robots/truck_ram", "db": -2.5, "grow": 3.0, "reach": 20.0, "bus": R, "vary": 0.04}]},
	&"crawler_loop": {"rise": 0.05, "fall": 0.12, "layers": [
		{"s": "robots/crawler_loop", "db": -8.0, "q": -16.0, "p0": 0.80, "p1": 1.25, "reach": 6.0, "bus": R}]},
	&"crawler_bite": {"gap": 0.05, "most": 4, "stir": 0.15, "layers": [
		{"s": "robots/crawler_bite", "db": 1.0, "reach": 6.0, "bus": R, "vary": 0.10}]},
	&"crawler_die": {"gap": 0.04, "most": 6, "stir": 0.25, "layers": [
		{"s": "robots/crawler_die", "db": -2.5, "grow": 3.0, "reach": 9.0, "bus": R, "vary": 0.12}]},
	&"crawler_leap": {"gap": 0.08, "most": 4, "stir": 0.10, "layers": [
		{"s": "robots/crawler_leap", "db": -2.0, "reach": 10.0, "bus": R, "vary": 0.10}]},

	# ------------------------------------------------ the Landlord: a house that walks.
	# Its call is the warning before each attack, and says which: 0.5 a leg goes up (stomp), 0.8 the chimneys
	# (shells), 1.0 it rears up (the wave), 1.2 the bell (tenants), 1.5 it will shake you off.
	&"landlord_call": {"gap": 0.4, "most": 2, "stir": 1.5, "duck": -6.0, "layers": [
		{"s": "robots/landlord_lift", "to": 0.65, "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 45.0, "bus": R, "vary": 0.03},
		{"s": "robots/landlord_cough", "from": 0.65, "to": 0.9, "db": -1.5, "grow": 0.0, "deep": 0.0, "reach": 50.0, "bus": R, "vary": 0.03},
		{"s": "robots/landlord_call", "from": 0.9, "to": 1.1, "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 65.0, "bus": R, "vary": 0.02},
		{"s": "robots/landlord_summon", "from": 1.1, "to": 1.35, "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 55.0, "bus": R, "vary": 0.02},
		{"s": "robots/landlord_roar", "from": 1.35, "db": -2.5, "grow": 0.0, "deep": 0.0, "reach": 70.0, "bus": R, "vary": 0.02}]},
	&"landlord_step": {"gap": 0.06, "most": 4, "stir": 0.25, "duck": -2.0, "mass": 0.25, "big": true, "layers": [
		{"s": "robots/landlord_step", "db": -4.0, "grow": 2.5, "deep": 0.08, "reach": 45.0, "bus": R, "far": 130.0},
		{"s": "robots/landlord_step_far", "near": 60.0, "db": -3.0, "grow": 2.0, "reach": 90.0, "bus": R}]},
	&"landlord_loop": {"rise": 0.6, "fall": 1.0, "layers": [
		{"s": "robots/landlord_loop", "db": -7.0, "q": -9.0, "p0": 0.95, "p1": 1.08, "reach": 26.0, "bus": R}]},
	&"landlord_slam": {"gap": 0.4, "most": 2, "stir": 2.0, "duck": -8.0, "mass": 2.0, "big": true, "layers": [
		{"s": "robots/landlord_slam", "db": -1.0, "grow": 0.0, "deep": 0.0, "reach": 60.0, "bus": R, "vary": 0.03, "far": 140.0},
		{"s": "robots/landlord_slam_far", "near": 80.0, "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 120.0, "bus": R}]},
	&"landlord_support": {"gap": 0.1, "most": 3, "stir": 1.0, "duck": -3.0, "layers": [
		{"s": "robots/landlord_support", "db": -2.0, "grow": 3.0, "reach": 22.0, "bus": R, "vary": 0.05}]},
	&"landlord_support_off": {"gap": 0.3, "most": 2, "stir": 3.0, "duck": -8.0, "mass": 1.5, "layers": [
		{"s": "robots/landlord_support_off", "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 45.0, "bus": R, "vary": 0.02}]},
	&"landlord_stagger": {"gap": 0.3, "most": 2, "stir": 2.0, "duck": -5.0, "layers": [
		{"s": "robots/landlord_stagger", "db": -2.0, "grow": 2.0, "deep": 0.04, "reach": 45.0, "bus": R, "vary": 0.04}]},
	&"landlord_tilt": {"gap": 0.15, "most": 3, "stir": 0.5, "layers": [
		{"s": "robots/landlord_tilt", "db": -3.0, "grow": 2.0, "reach": 32.0, "bus": R, "vary": 0.06}]},
	&"landlord_mortar": {"gap": 0.1, "most": 4, "stir": 0.5, "duck": -2.0, "big": true, "layers": [
		{"s": "robots/landlord_mortar", "db": -1.5, "grow": 3.0, "reach": 42.0, "bus": R, "vary": 0.05}]},
	&"landlord_fall": {"gap": 0.3, "most": 2, "stir": 5.0, "duck": -12.0, "mass": 3.0, "layers": [
		{"s": "robots/landlord_die", "to": 3.0, "db": -2.0, "grow": 0.0, "deep": 0.0, "reach": 70.0, "bus": R, "vary": 0.0},
		{"s": "robots/landlord_down", "from": 3.0, "db": -0.5, "grow": 0.0, "deep": 0.0, "reach": 90.0, "bus": R, "vary": 0.0}]},

	# ------------------------------------------------ the Kites: thin, nervous, three notes that rub
	&"kite_loop": {"rise": 0.05, "fall": 0.15, "layers": [
		{"s": "robots/kite_loop", "db": -2.0, "q": -14.0, "p0": 0.85, "p1": 1.32, "reach": 11.0, "bus": R}]},
	&"kite_dive": {"gap": 0.12, "most": 4, "stir": 0.4, "layers": [
		{"s": "robots/kite_dive", "db": -2.0, "grow": 3.0, "reach": 18.0, "bus": R, "vary": 0.06}]},
	&"kite_zap": {"gap": 0.05, "most": 4, "stir": 0.3, "layers": [
		{"s": "robots/kite_zap", "db": 0.7, "grow": 4.0, "reach": 10.0, "bus": R, "vary": 0.10}]},
	&"kite_snag": {"gap": 0.1, "most": 3, "stir": 0.5, "layers": [
		{"s": "robots/kite_snag", "db": -2.0, "grow": 3.0, "reach": 14.0, "bus": R, "vary": 0.07}]},

	# ------------------------------------------------ the Hornet: four heavy rotors and a gun
	&"hornet_loop": {"rise": 0.1, "fall": 0.25, "layers": [
		{"s": "robots/hornet_loop", "db": -7.0, "q": -10.0, "p0": 0.82, "p1": 1.22, "reach": 22.0, "bus": R}]},
	&"hornet_spin": {"gap": 0.3, "most": 2, "stir": 0.8, "layers": [
		{"s": "robots/hornet_spin", "db": -1.0, "grow": 2.0, "reach": 26.0, "bus": R, "vary": 0.02}]},
	&"hornet_dodge": {"gap": 0.3, "most": 2, "stir": 0.5, "layers": [
		{"s": "robots/hornet_dodge", "db": -1.0, "grow": 2.0, "reach": 20.0, "bus": R, "vary": 0.04}]},
	&"hornet_jam": {"gap": 0.2, "most": 3, "stir": 1.0, "duck": -2.0, "layers": [
		{"s": "robots/hornet_jam", "db": -1.0, "grow": 3.0, "reach": 20.0, "bus": R, "vary": 0.05}]},
	&"hornet_shot": {"gap": 0.045, "most": 6, "stir": 0.12, "layers": [
		{"s": "robots/hornet_shot", "db": -2.5, "grow": 3.0, "reach": 18.0, "bus": R, "far": 80.0, "vary": 0.05},
		{"s": "robots/gun_far", "near": 45.0, "db": -3.0, "reach": 60.0, "bus": R}]},
	&"hornet_crash": {"gap": 0.4, "most": 2, "stir": 2.5, "duck": -6.0, "mass": 1.0, "big": true, "layers": [
		{"s": "robots/hornet_crash", "db": -2.0, "grow": 2.0, "reach": 28.0, "bus": R, "vary": 0.03},
		{"s": "robots/blast_far", "near": 55.0, "db": -3.0, "reach": 80.0, "bus": R}]},

	# ------------------------------------------------ the Balloonist: gas, rope and cloth
	&"balloon_loop": {"rise": 0.3, "fall": 0.5, "layers": [
		{"s": "robots/balloon_loop", "db": -6.0, "q": -10.0, "p0": 0.92, "p1": 1.10, "reach": 20.0, "bus": R}]},
	&"balloon_leak": {"rise": 0.03, "fall": 0.35, "layers": [
		{"s": "robots/balloon_leak", "db": -7.0, "q": -14.0, "p0": 0.72, "p1": 1.12, "reach": 12.0, "bus": R}]},
	&"balloon_drop": {"gap": 0.12, "most": 3, "stir": 0.4, "layers": [
		{"s": "robots/balloon_drop", "db": -1.5, "grow": 3.0, "reach": 18.0, "bus": R, "vary": 0.05}]},
	&"balloon_cut": {"gap": 0.1, "most": 3, "stir": 0.6, "layers": [
		{"s": "robots/balloon_cut", "db": -0.7, "grow": 3.0, "reach": 16.0, "bus": R, "vary": 0.05}]},
	&"balloon_pop": {"gap": 0.4, "most": 2, "stir": 2.5, "duck": -6.0, "mass": 0.6, "big": true, "layers": [
		{"s": "robots/balloon_pop", "db": -1.5, "grow": 2.0, "reach": 30.0, "bus": R, "vary": 0.03}]},

	# ------------------------------------------------ the Magpie: relays, a magnet, laughter
	&"magpie_loop": {"rise": 0.08, "fall": 0.2, "layers": [
		{"s": "robots/magpie_loop", "db": -5.0, "q": -12.0, "p0": 0.88, "p1": 1.25, "reach": 12.0, "bus": R}]},
	&"magpie_grab": {"gap": 0.15, "most": 3, "stir": 0.2, "layers": [
		{"s": "robots/magpie_grab", "db": -3.0, "grow": 3.0, "reach": 14.0, "bus": R, "vary": 0.05}]},
	&"magpie_drop": {"gap": 0.12, "most": 3, "stir": 0.2, "layers": [
		{"s": "robots/magpie_drop", "db": -2.0, "grow": 3.0, "reach": 14.0, "bus": R, "vary": 0.06}]},
	&"magpie_call": {"gap": 0.4, "most": 2, "stir": 0.5, "layers": [
		{"s": "robots/magpie_call", "db": -0.5, "grow": 2.0, "reach": 24.0, "bus": R, "vary": 0.04}]},
}
