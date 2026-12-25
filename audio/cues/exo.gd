class_name SfxCuesExo
extends RefCounted
## The suit. Heard from inside it: `ear` layers sit in the helmet, the rest stands where it happens.
## The fields are Cue and Layer in ../sfx.gd.

const E := &"Exo"

const CUES := {
	# ------------------------------------------------ feet. How the suit moves is the first set, the owner's pick.
	&"step": {"gap": 0.08, "most": 3, "layers": [
		{"s": "moves/step", "db": -10.5, "grow": 3.2, "deep": 0.11, "ear": true, "bus": E, "vary": 0.06}]},
	&"step_heavy": {"gap": 0.10, "most": 3, "layers": [
		{"s": "moves/step_heavy", "db": -8.5, "grow": 3.2, "deep": 0.11, "ear": true, "bus": E}]},
	&"land": {"gap": 0.10, "most": 2, "layers": [
		{"s": "moves/land_s", "to": 0.6, "db": -5.5, "grow": 3.2, "deep": 0.0, "ear": true, "bus": E},
		{"s": "moves/land_m", "from": 0.6, "to": 1.8, "db": -5.5, "grow": 2.5, "deep": 0.0, "ear": true, "bus": E},
		{"s": "moves/land_l", "from": 1.8, "db": -5.5, "grow": 1.8, "deep": 0.0, "ear": true, "bus": E}]},
	&"slide_start": {"gap": 0.20, "most": 1, "layers": [
		{"s": "moves/slide_start", "db": -11.0, "ear": true, "bus": E}]},

	# ------------------------------------------------ leaving the ground
	&"jump": {"gap": 0.08, "most": 2, "layers": [
		{"s": "moves/jump", "db": -8.0, "ear": true, "bus": E}]},
	&"double_jump": {"gap": 0.08, "most": 2, "layers": [
		{"s": "moves/double_jump", "db": -7.5, "ear": true, "bus": E, "vary": 0.04}]},
	&"wall_kick": {"gap": 0.08, "most": 2, "layers": [
		{"s": "moves/wall_kick", "db": -6.0, "ear": true, "bus": E}]},
	&"thrust_burst": {"gap": 0.05, "most": 3, "stir": 0.05, "layers": [
		{"s": "moves/burst", "db": -7.0, "grow": 3.0, "deep": 0.10, "ear": true, "bus": E, "vary": 0.06}]},
	&"thrust_empty": {"gap": 0.2, "most": 1, "layers": [
		{"s": "moves/empty", "db": -7.5, "ear": true, "bus": E, "vary": 0.04}]},
	&"thrust": {"rise": 0.03, "fall": 0.10, "layers": [
		{"s": "moves/thrust_a", "db": -5.0, "q": -15.0, "p0": 0.80, "p1": 1.12, "ear": true, "bus": E},
		{"s": "moves/thrust_b", "db": -11.0, "q": -17.0, "p0": 0.85, "p1": 1.22, "lo": 0.2, "ear": true, "bus": E}]},

	# ------------------------------------------------ the hook
	&"grapple_fire": {"gap": 0.06, "most": 2, "layers": [
		{"s": "exo/hook_fire", "db": -5.0, "ear": true, "bus": E}]},
	&"grapple_hit": {"gap": 0.05, "most": 3, "layers": [
		{"s": "exo/hook_bite", "db": -2.0, "reach": 26.0, "bus": &"Street"},
		{"s": "ground/%s_big", "db": -4.0, "reach": 16.0},
		{"s": "exo/hook_bite", "db": -17.0, "ear": true, "bus": E, "wait": 0.02}]},
	&"grapple_miss": {"gap": 0.1, "most": 1, "layers": [
		{"s": "exo/hook_miss", "db": 1.0, "ear": true, "bus": E}]},
	&"grapple_release": {"gap": 0.06, "most": 2, "layers": [
		{"s": "exo/hook_let", "db": -2.0, "grow": 3.0, "ear": true, "bus": E}]},
	&"grapple_snap": {"gap": 0.1, "most": 1, "duck": -3.0, "layers": [
		{"s": "exo/hook_snap", "db": -3.0, "ear": true, "bus": E}]},
	&"grapple_reel": {"rise": 0.04, "fall": 0.08, "layers": [
		{"s": "exo/reel", "db": -8.0, "q": -14.0, "p0": 0.80, "p1": 1.25, "ear": true, "bus": E}]},
	&"grapple_strain": {"rise": 0.08, "fall": 0.2, "layers": [
		{"s": "exo/strain", "db": -7.0, "q": -24.0, "p0": 0.78, "p1": 1.30, "ear": true, "bus": E}]},

	# ------------------------------------------------ the piledriver
	&"driver_charge": {"rise": 0.02, "fall": 0.05, "layers": [
		{"s": "exo/pile_charge", "db": -4.0, "q": -16.0, "p0": 0.62, "p1": 1.80, "ear": true, "bus": E}]},
	&"driver_stage": {"gap": 0.05, "most": 3, "layers": [
		{"s": "exo/pile_latch", "db": -3.0, "grow": 2.0, "deep": -0.30, "ear": true, "bus": E, "vary": 0.02}]},
	&"driver_fire": {"gap": 0.05, "most": 2, "stir": 0.10, "duck": -2.0, "layers": [
		{"s": "exo/pile_fire", "db": -4.0, "grow": 4.0, "deep": 0.10, "ear": true, "bus": E, "vary": 0.03}]},
	&"driver_hit": {"gap": 0.05, "most": 2, "stir": 0.8, "duck": -5.0, "layers": [
		{"s": "exo/pile_hit", "db": -3.0, "grow": 3.0, "deep": 0.10, "ear": true, "bus": E, "vary": 0.04},
		{"s": "exo/pile_ram", "from": 1.4, "db": -5.0, "grow": 4.0, "deep": 0.08, "ear": true, "bus": E, "vary": 0.03},
		{"s": "exo/pile_tail", "from": 0.8, "db": -4.0, "grow": 4.0, "ear": true, "bus": E, "wait": 0.02}]},
	&"driver_reload": {"gap": 0.1, "most": 1, "layers": [
		{"s": "exo/pile_back", "db": -2.0, "ear": true, "bus": E}]},
	&"spike_set": {"gap": 0.05, "most": 2, "stir": 0.4, "duck": -3.0, "layers": [
		{"s": "exo/spike_set", "db": -3.0, "grow": 3.0, "reach": 18.0, "bus": E, "ear": true}]},
	&"spike_blast": {"gap": 0.05, "most": 2, "stir": 1.5, "duck": -8.0, "mass": 0.8, "layers": [
		{"s": "exo/spike_blast", "db": -2.0, "grow": 2.0, "deep": 0.05, "reach": 26.0},
		{"s": "breaking/blast_far", "near": 60.0, "db": -3.0, "reach": 90.0}]},

	# ------------------------------------------------ the plate
	&"plate_up": {"gap": 0.08, "most": 1, "layers": [
		{"s": "exo/plate_up", "db": -4.0, "ear": true, "bus": E}]},
	&"plate_down": {"gap": 0.08, "most": 1, "layers": [
		{"s": "exo/plate_down", "db": -2.0, "ear": true, "bus": E}]},
	&"plate_catch": {"gap": 0.035, "most": 4, "stir": 0.3, "duck": -2.0, "layers": [
		{"s": "exo/plate_catch", "to": 1.45, "db": -4.0, "grow": 4.0, "ear": true, "bus": E, "vary": 0.06},
		{"s": "exo/plate_perfect", "from": 1.45, "db": -3.0, "grow": 2.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"plate_full": {"gap": 0.5, "most": 1, "layers": [
		{"s": "exo/plate_full", "db": -6.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"plate_hold": {"rise": 0.05, "fall": 0.10, "layers": [
		{"s": "exo/plate_hold", "db": -3.0, "q": -10.0, "p0": 0.94, "p1": 1.26, "ear": true, "bus": E}]},
	&"plate_release": {"gap": 0.1, "most": 1, "stir": 1.0, "duck": -8.0, "layers": [
		{"s": "exo/plate_release", "db": -3.0, "grow": 3.5, "deep": 0.12, "ear": true, "bus": E, "vary": 0.02}]},

	# ------------------------------------------------ the body
	&"wind": {"rise": 0.15, "fall": 0.25, "layers": [
		{"s": "moves/wind_a", "db": -9.0, "q": -26.0, "p0": 0.80, "p1": 1.30, "ear": true, "bus": E},
		{"s": "moves/wind_b", "db": -15.0, "q": -24.0, "p0": 0.70, "p1": 1.35, "lo": 0.35, "ear": true, "bus": E}]},
	&"servo": {"rise": 0.05, "fall": 0.12, "layers": [
		{"s": "moves/servo", "db": -16.5, "q": -17.0, "p0": 0.70, "p1": 1.45, "ear": true, "bus": E}]},
	&"slide": {"rise": 0.03, "fall": 0.10, "layers": [
		{"s": "moves/slide", "db": -8.5, "q": -16.0, "p0": 0.80, "p1": 1.20, "ear": true, "bus": E}]},
	&"hull_low": {"rise": 0.3, "fall": 0.4, "layers": [
		{"s": "exo/low", "db": -7.0, "q": -12.0, "p0": 1.0, "p1": 1.12, "ear": true, "bus": E}]},
	&"hurt": {"gap": 0.07, "most": 3, "stir": 0.5, "duck": -3.0, "layers": [
		{"s": "exo/hurt", "db": -4.0, "grow": 4.0, "deep": 0.10, "ear": true, "bus": E, "vary": 0.07}]},
	&"repair": {"gap": 0.5, "most": 1, "layers": [
		{"s": "exo/repair", "db": -3.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"death": {"gap": 1.0, "most": 1, "duck": -10.0, "layers": [
		{"s": "exo/death", "db": -3.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"respawn": {"gap": 1.0, "most": 1, "layers": [
		{"s": "exo/back", "db": -3.0, "ear": true, "bus": E, "vary": 0.0}]},
}
