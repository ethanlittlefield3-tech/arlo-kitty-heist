class_name SfxCuesCity
extends RefCounted
## What the names mean: which files play, how loud, from how far. The fields are Cue and Layer in ../sfx.gd.

const A := &"Ambience"

const CUES := {
	&"city_air": {"rise": 2.0, "fall": 2.0, "layers": [
		{"s": "city/air", "db": -7.0, "q": -18.0, "ear": true, "bus": A}]},
	&"wires": {"rise": 1.0, "fall": 1.5, "layers": [
		{"s": "city/wires", "db": -9.0, "p0": 0.94, "p1": 1.05, "reach": 7.0, "bus": A}]},
	&"birds": {"rise": 1.0, "fall": 0.4, "layers": [
		{"s": "city/birds", "db": -11.0, "reach": 12.0, "bus": A}]},
	&"field_hum": {"rise": 0.3, "fall": 0.6, "layers": [
		{"s": "city/field_hum", "db": -7.0, "q": -20.0, "p0": 1.0, "p1": 1.0, "reach": 9.0, "bus": A}]},
	&"field_touch": {"gap": 0.12, "most": 3, "layers": [
		{"s": "city/field_touch", "db": -4.6, "grow": 3.0, "reach": 9.0, "vary": 0.0}]},

	# ------------------------------------------------ the goods train
	&"train_horn": {"gap": 1.0, "most": 1, "stir": 0.5, "duck": -4.0, "big": true, "layers": [
		{"s": "city/train_horn", "db": -4.0, "grow": 0.0, "deep": 0.0, "reach": 60.0, "vary": 0.0}]},
	&"train_roll": {"rise": 0.8, "fall": 1.2, "layers": [
		{"s": "city/train_roll", "db": -6.0, "q": -16.0, "p0": 0.55, "p1": 1.0, "reach": 24.0}]},
	&"train_brake": {"gap": 1.0, "most": 1, "stir": 2.0, "duck": -5.0, "layers": [
		{"s": "city/train_brake", "db": -4.5, "grow": 0.0, "deep": 0.0, "reach": 34.0, "vary": 0.02}]},

	# ------------------------------------------------ in the rooms, on the street
	&"strings": {"gap": 0.12, "most": 3, "stir": 0.5, "layers": [
		{"s": "city/strings", "db": -3.0, "grow": 3.0, "reach": 12.0, "vary": 0.05}]},
	&"extinguisher": {"rise": 0.02, "fall": 0.25, "layers": [
		{"s": "city/extinguisher", "db": -4.0, "q": -10.0, "p0": 0.8, "p1": 1.0, "reach": 11.0}]},
	&"thud_soft": {"gap": 0.08, "most": 3, "layers": [
		{"s": "city/canvas", "db": -3.0, "grow": 4.0, "reach": 10.0}]},
	&"skid": {"rise": 0.03, "fall": 0.18, "layers": [
		{"s": "city/skid", "db": -3.0, "q": -20.0, "p0": 0.62, "p1": 1.12, "reach": 15.0}]},

	&"car_alarm": {"rise": 0.02, "fall": 0.03, "layers": [
		{"s": "city/car_alarm", "db": -5.0, "vary": 0.0, "reach": 13.0}]},
}
