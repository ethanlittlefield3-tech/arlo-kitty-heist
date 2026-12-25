class_name SfxCuesBreaking
extends RefCounted
## Concrete, glass, steel, whole floors, cars, water, fire, and what strikes or lands on what.
## `mass` feeds the roar: when very much breaks at once, single sounds turn into one.
## The fields are Cue and Layer in ../sfx.gd.

const CUES := {
	&"crack": {"gap": 0.05, "most": 4, "stir": 0.05, "layers": [
		{"s": "breaking/crack_s", "to": 0.45, "db": 0.0, "grow": 3.0, "reach": 14.0, "vary": 0.10},
		{"s": "breaking/crack_m", "from": 0.45, "to": 0.9, "db": -2.0, "grow": 3.0, "reach": 20.0, "vary": 0.08},
		{"s": "breaking/crack_l", "from": 0.9, "db": -3.0, "grow": 3.0, "reach": 26.0, "vary": 0.06}]},
	&"column_break": {"gap": 0.06, "most": 4, "stir": 0.4, "duck": -4.0, "mass": 0.8, "layers": [
		{"s": "breaking/column", "db": -3.0, "grow": 3.0, "deep": 0.10, "reach": 26.0, "far": 120.0}]},
	&"wall_break": {"gap": 0.05, "most": 5, "stir": 0.25, "duck": -2.0, "mass": 0.7, "layers": [
		{"s": "breaking/wall_s", "to": 0.7, "db": -1.0, "grow": 4.0, "reach": 15.0, "vary": 0.09},
		{"s": "breaking/wall_m", "from": 0.7, "to": 2.0, "db": -3.0, "grow": 3.5, "deep": 0.12, "reach": 21.0, "vary": 0.08},
		{"s": "breaking/wall_l", "from": 2.0, "db": -5.0, "grow": 3.0, "deep": 0.10, "reach": 28.0, "vary": 0.06}]},
	&"floor_break": {"gap": 0.08, "most": 4, "stir": 0.4, "duck": -4.0, "mass": 1.2, "big": true, "layers": [
		{"s": "breaking/floor", "db": -4.0, "grow": 3.0, "deep": 0.10, "reach": 30.0, "vary": 0.07}]},
	&"crush_ring": {"gap": 0.2, "most": 2, "stir": 0.8, "duck": -6.0, "mass": 2.0, "layers": [
		{"s": "breaking/ring", "db": -2.0, "grow": 2.0, "deep": 0.10, "reach": 30.0}]},
	&"glass_break": {"gap": 0.04, "most": 6, "stir": 0.1, "layers": [
		{"s": "breaking/glass_s", "to": 0.55, "db": -1.0, "grow": 4.0, "reach": 12.0, "vary": 0.10},
		{"s": "breaking/glass_m", "from": 0.55, "to": 1.3, "db": -3.0, "grow": 3.0, "reach": 17.0, "vary": 0.08},
		{"s": "breaking/glass_l", "from": 1.3, "db": -4.0, "grow": 3.0, "reach": 24.0, "vary": 0.06}]},
	&"collapse": {"gap": 0.3, "most": 3, "stir": 1.2, "duck": -6.0, "mass": 3.0, "big": true, "layers": [
		{"s": "breaking/collapse_s", "to": 1.8, "db": -3.0, "grow": 3.0, "deep": 0.10, "reach": 30.0},
		{"s": "breaking/collapse_m", "from": 1.8, "to": 4.5, "db": -5.0, "grow": 2.5, "deep": 0.10, "reach": 42.0},
		{"s": "breaking/collapse_l", "from": 4.5, "db": -6.0, "grow": 1.5, "deep": 0.06, "reach": 60.0}]},
	&"building_groan": {"gap": 0.7, "most": 2, "stir": 0.3, "layers": [
		{"s": "breaking/groan", "db": -4.0, "grow": 2.5, "deep": 0.10, "reach": 34.0, "vary": 0.07}]},
	&"building_down": {"gap": 0.6, "most": 2, "stir": 4.0, "duck": -12.0, "mass": 6.0, "big": true, "daze": 26.0, "layers": [
		{"s": "breaking/down", "db": -3.0, "grow": 1.5, "deep": 0.05, "reach": 70.0, "vary": 0.03}]},
	&"dust_fall": {"gap": 0.15, "most": 3, "layers": [
		{"s": "breaking/dust", "db": 0.0, "grow": 4.0, "reach": 9.0, "vary": 0.10}]},
	&"trim_break": {"gap": 0.05, "most": 4, "mass": 0.1, "layers": [
		{"s": "breaking/trim", "db": 0.0, "grow": 4.0, "reach": 12.0, "vary": 0.14}]},
	&"debris_break": {"gap": 0.05, "most": 4, "layers": [
		{"s": "breaking/crate", "db": -2.0, "grow": 4.0, "reach": 14.0, "vary": 0.10}]},

	# ------------------------------------------------ steel, cars, water
	&"metal_groan": {"gap": 0.25, "most": 3, "stir": 0.1, "layers": [
		{"s": "breaking/metal_groan", "db": -2.0, "grow": 3.0, "deep": 0.14, "reach": 22.0, "vary": 0.08}]},
	&"metal_snap": {"gap": 0.05, "most": 4, "stir": 0.3, "duck": -2.0, "layers": [
		{"s": "breaking/metal_snap", "db": -3.0, "grow": 3.0, "deep": 0.12, "reach": 20.0, "vary": 0.08}]},
	&"crane_fall": {"gap": 2.0, "most": 1, "stir": 5.0, "duck": -10.0, "mass": 3.0, "big": true, "layers": [
		{"s": "breaking/crane", "db": -3.0, "grow": 1.0, "deep": 0.0, "reach": 60.0, "vary": 0.02}]},
	&"car_crush": {"gap": 0.08, "most": 3, "stir": 0.5, "duck": -3.0, "layers": [
		{"s": "breaking/car_crush", "db": -4.0, "grow": 3.0, "deep": 0.10, "reach": 19.0, "vary": 0.08}]},
	&"car_blast": {"gap": 0.08, "most": 3, "stir": 1.5, "duck": -9.0, "mass": 1.0, "big": true, "daze": 12.0, "layers": [
		{"s": "breaking/car_blast", "db": -3.0, "grow": 2.0, "reach": 32.0, "far": 130.0, "vary": 0.05},
		{"s": "breaking/blast_far", "near": 60.0, "db": -2.0, "grow": 2.0, "reach": 90.0}]},
	&"tank_burst": {"gap": 1.0, "most": 1, "stir": 2.5, "duck": -8.0, "big": true, "layers": [
		{"s": "breaking/tank", "db": -4.0, "grow": 1.0, "deep": 0.0, "reach": 40.0, "vary": 0.0}]},
	&"splash": {"gap": 0.06, "most": 4, "layers": [
		{"s": "breaking/splash_s", "to": 0.65, "db": 0.0, "grow": 4.0, "reach": 11.0, "vary": 0.09},
		{"s": "breaking/splash_m", "from": 0.65, "to": 1.8, "db": -2.0, "grow": 3.0, "reach": 15.0, "vary": 0.08},
		{"s": "breaking/splash_l", "from": 1.8, "db": -4.0, "grow": 2.0, "reach": 22.0, "vary": 0.05}]},
	&"blast": {"gap": 0.05, "most": 5, "stir": 1.0, "duck": -8.0, "mass": 0.8, "big": true, "daze": 9.0, "layers": [
		{"s": "breaking/blast_s", "to": 0.75, "db": -3.0, "grow": 4.0, "reach": 20.0, "far": 90.0, "vary": 0.07},
		{"s": "breaking/blast_m", "from": 0.75, "to": 2.2, "db": -4.0, "grow": 3.0, "reach": 30.0, "far": 120.0, "vary": 0.06},
		{"s": "breaking/blast_l", "from": 2.2, "db": -3.0, "grow": 2.0, "reach": 42.0, "far": 150.0, "vary": 0.05},
		{"s": "breaking/blast_far", "near": 60.0, "db": -2.0, "grow": 3.0, "reach": 90.0, "vary": 0.08}]},

	# ------------------------------------------------ what goes on
	&"roar": {"rise": 0.05, "fall": 0.5, "layers": [
		{"s": "breaking/roar", "db": -3.0, "q": -20.0, "p0": 1.10, "p1": 0.82, "reach": 34.0}]},
	&"debris_slide": {"rise": 0.05, "fall": 0.3, "layers": [
		{"s": "breaking/slide", "db": -4.0, "q": -20.0, "p0": 0.85, "p1": 1.10, "reach": 16.0}]},
	&"water_pour": {"rise": 0.2, "fall": 0.5, "layers": [
		{"s": "breaking/water", "db": -4.0, "q": -16.0, "p0": 0.90, "p1": 1.05, "reach": 13.0}]},
	&"fire": {"rise": 0.3, "fall": 0.6, "layers": [
		{"s": "breaking/fire", "db": -4.0, "q": -14.0, "p0": 0.90, "p1": 1.05, "reach": 9.0}]},
	&"smoke": {"rise": 0.4, "fall": 0.8, "layers": [
		{"s": "breaking/smoke", "db": -3.0, "q": -12.0, "p0": 0.90, "p1": 1.05, "reach": 6.0}]},
	&"dust_haze": {"rise": 0.6, "fall": 1.5, "layers": [
		{"s": "breaking/haze", "db": -4.0, "q": -16.0, "p0": 0.92, "p1": 1.04, "reach": 18.0}]},
	&"steam": {"gap": 0.2, "most": 2, "layers": [
		{"s": "breaking/splash_m", "db": -6.0, "reach": 10.0, "vary": 0.05}]},
	# Something heavy goes past your head (../passing.gd calls it a moment before it is nearest).
	&"fly_by": {"gap": 0.08, "most": 4, "layers": [
		{"s": "breaking/fly_s", "to": 0.55, "db": 0.0, "grow": 3.0, "reach": 5.0, "vary": 0.10},
		{"s": "breaking/fly_m", "from": 0.55, "to": 1.5, "db": -1.0, "grow": 3.0, "reach": 7.0, "vary": 0.08},
		{"s": "breaking/fly_l", "from": 1.5, "db": -1.0, "grow": 2.0, "reach": 10.0, "vary": 0.06}]},
	&"live_wire": {"rise": 0.1, "fall": 0.3, "layers": [
		{"s": "city/wires", "db": 3.0, "p0": 1.2, "p1": 1.4, "reach": 8.0}]},
	&"spark": {"gap": 0.06, "most": 3, "layers": [
		{"s": "robots/kite_zap", "db": -9.0, "grow": 4.0, "reach": 8.0, "vary": 0.16}]},

	# ------------------------------------------------ struck, landed (Fx.hit and Fx.thud)
	&"strike": {"gap": 0.035, "most": 6, "stir": 0.05, "layers": [
		{"s": "hits/strike_%s_s", "to": 0.65, "db": 0.0, "grow": 4.0, "reach": 10.0, "vary": 0.10},
		{"s": "hits/strike_%s_m", "from": 0.65, "to": 2.0, "db": -2.0, "grow": 4.0, "reach": 13.0, "vary": 0.09},
		{"s": "hits/strike_%s_l", "from": 2.0, "db": -4.0, "grow": 3.0, "deep": 0.10, "reach": 18.0, "vary": 0.07}]},
	&"thud_s": {"layers": [{"s": "hits/thud_%s_s", "db": 12.0, "reach": 9.0}]},
	&"thud_m": {"layers": [{"s": "hits/thud_%s_m", "db": 9.0, "reach": 13.0}]},
	&"thud_l": {"layers": [{"s": "hits/thud_%s_l", "db": 5.0, "reach": 20.0}]},
}
