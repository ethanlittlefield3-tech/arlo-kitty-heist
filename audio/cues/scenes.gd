class_name SfxCuesScenes
extends RefCounted
## The title, the opening, the Landlord's entrance and the ending. Their recipes are in ../studio/scenes.py.

const E := &"Exo"

const CUES := {
	# ------------------------------------------------ the title: a wall of concrete (ui/menu/wall.gd)
	&"wall_saw": {"rise": 0.05, "fall": 0.15, "layers": [
		{"s": "scenes/saw", "db": -4.0, "q": -20.0, "p0": 0.72, "p1": 1.0, "ear": true, "bus": E}]},
	&"wall_letter": {"gap": 0.04, "most": 6, "layers": [
		{"s": "scenes/letter", "db": -3.0, "ear": true, "bus": E, "vary": 0.02}]},
	&"wall_crack": {"duck": -4.0, "layers": [
		{"s": "scenes/crack", "db": -1.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"wall_open": {"duck": -8.0, "layers": [
		{"s": "scenes/open", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"wall_down": {"duck": -6.0, "layers": [
		{"s": "scenes/down", "db": -1.0, "ear": true, "bus": E, "vary": 0.02}]},

	# ------------------------------------------------ the suit is put on (flow/scenes/opening_shot.gd)
	&"suit_eyes": {"layers": [
		{"s": "scenes/eyes", "db": -2.0, "reach": 8.0, "vary": 0.0}]},
	&"suit_open": {"layers": [
		{"s": "scenes/suit_open", "db": 0.0, "reach": 14.0, "bus": E, "vary": 0.0}]},
	&"suit_plate": {"gap": 0.1, "most": 3, "layers": [
		{"s": "scenes/plate", "db": -1.0, "grow": 3.0, "deep": 0.05, "reach": 12.0, "bus": E, "vary": 0.03}]},
	&"suit_shut": {"duck": -6.0, "layers": [
		{"s": "scenes/suit_shut", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"pilot_breath": {"layers": [
		{"s": "scenes/breath", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"visor_boot": {"layers": [
		{"s": "scenes/boot", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"arm_wake": {"layers": [
		{"s": "scenes/arm", "db": -2.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"clamp_off": {"gap": 0.08, "most": 4, "layers": [
		{"s": "scenes/clamp", "db": -1.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"suit_drop": {"duck": -5.0, "layers": [
		{"s": "scenes/drop", "db": -1.0, "ear": true, "bus": E, "vary": 0.0}]},

	# ------------------------------------------------ a house climbs out of the street, and dies
	&"ground_swell": {"duck": -5.0, "big": true, "layers": [
		{"s": "scenes/swell", "db": 1.0, "reach": 45.0, "vary": 0.0}]},
	&"house_rise": {"duck": -7.0, "stir": 3.0, "layers": [
		{"s": "scenes/rise", "db": 1.0, "reach": 55.0, "vary": 0.0}]},
	&"landlord_dies": {"duck": -8.0, "layers": [
		{"s": "scenes/dies", "db": 0.0, "reach": 70.0, "vary": 0.0}]},

	# ------------------------------------------------ the ending (flow/scenes/ending_shot.gd)
	&"field_off": {"layers": [
		{"s": "scenes/field_off", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"visor_shut": {"layers": [
		{"s": "scenes/visor", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
}
