class_name SfxCuesGadgets
extends RefCounted
## Tether, gravity puck, resonator, magnet palm and what swings on the hook.
## The fields are Cue and Layer in ../sfx.gd.

const E := &"Exo"

const CUES := {
	&"tether_fire": {"gap": 0.06, "most": 2, "layers": [
		{"s": "gadgets/tether_fire", "db": -5.0, "ear": true, "bus": E}]},
	&"tether_link": {"gap": 0.05, "most": 3, "layers": [
		{"s": "gadgets/tether_link", "db": -3.0, "grow": 3.0, "reach": 18.0},
		{"s": "gadgets/tether_link", "db": -17.0, "ear": true, "bus": E}]},
	&"tether_snap": {"gap": 0.08, "most": 2, "stir": 0.4, "layers": [
		{"s": "gadgets/tether_snap", "db": -2.0, "grow": 3.0, "reach": 20.0}]},
	&"tether_strain": {"rise": 0.08, "fall": 0.2, "layers": [
		{"s": "gadgets/tether_strain", "db": -4.0, "q": -22.0, "p0": 0.75, "p1": 1.30, "reach": 11.0}]},

	&"puck_throw": {"gap": 0.1, "most": 2, "layers": [
		{"s": "gadgets/puck_throw", "db": -3.0, "ear": true, "bus": E}]},
	&"puck_land": {"gap": 0.08, "most": 2, "layers": [
		{"s": "gadgets/puck_land", "db": -3.0, "reach": 14.0}]},
	&"puck_pull": {"gap": 0.1, "most": 2, "stir": 0.6, "duck": -4.0, "layers": [
		{"s": "gadgets/puck_pull", "db": -3.0, "grow": 3.0, "reach": 24.0}]},
	&"puck_push": {"gap": 0.1, "most": 2, "stir": 1.0, "duck": -7.0, "daze": 7.0, "layers": [
		{"s": "gadgets/puck_push", "db": -3.0, "grow": 3.0, "deep": 0.10, "reach": 28.0}]},
	&"puck_field": {"rise": 0.05, "fall": 0.2, "layers": [
		{"s": "gadgets/puck_field", "db": -5.0, "q": -14.0, "p0": 0.90, "p1": 1.14, "reach": 16.0}]},
	&"puck_end": {"gap": 0.1, "most": 2, "layers": [
		{"s": "gadgets/puck_end", "db": -4.0, "reach": 14.0}]},

	&"resonator_stick": {"gap": 0.08, "most": 2, "layers": [
		{"s": "gadgets/reso_stick", "db": -2.0, "reach": 14.0}]},
	&"resonator_pulse": {"gap": 0.05, "most": 3, "stir": 0.05, "layers": [
		{"s": "gadgets/reso_pulse_s", "to": 0.75, "db": 1.0, "grow": 3.0, "reach": 16.0, "vary": 0.02},
		{"s": "gadgets/reso_pulse_m", "from": 0.75, "to": 1.1, "db": -1.0, "grow": 3.0, "reach": 18.0, "vary": 0.02},
		{"s": "gadgets/reso_pulse_l", "from": 1.1, "db": -2.0, "grow": 3.0, "reach": 20.0, "vary": 0.02}]},
	&"resonator_hum": {"rise": 0.05, "fall": 0.12, "layers": [
		{"s": "gadgets/reso_hum", "db": -2.0, "q": -16.0, "p0": 0.92, "p1": 1.12, "reach": 14.0}]},
	&"resonator_break": {"gap": 0.1, "most": 2, "stir": 1.2, "duck": -8.0, "daze": 8.0, "mass": 0.6, "layers": [
		{"s": "gadgets/reso_break", "db": 1.0, "grow": 3.0, "reach": 28.0},
		{"s": "breaking/blast_far", "near": 60.0, "db": -5.0, "reach": 80.0}]},

	&"magnet_on": {"gap": 0.1, "most": 1, "layers": [
		{"s": "gadgets/magnet_on", "db": -3.0, "ear": true, "bus": E}]},
	&"magnet_catch": {"gap": 0.05, "most": 3, "layers": [
		{"s": "gadgets/magnet_catch", "db": -4.0, "grow": 3.0, "deep": 0.10, "ear": true, "bus": E}]},
	&"magnet_hold": {"rise": 0.05, "fall": 0.12, "layers": [
		{"s": "gadgets/magnet_hold", "db": -5.0, "q": -14.0, "p0": 0.90, "p1": 1.18, "ear": true, "bus": E}]},
	&"magnet_throw": {"gap": 0.05, "most": 2, "stir": 0.2, "duck": -3.0, "layers": [
		{"s": "gadgets/magnet_throw", "db": -4.0, "grow": 3.0, "deep": 0.10, "ear": true, "bus": E}]},
	&"magnet_drop": {"gap": 0.1, "most": 1, "layers": [
		{"s": "gadgets/magnet_drop", "db": -3.0, "ear": true, "bus": E}]},
	&"haul": {"rise": 0.10, "fall": 0.25, "layers": [
		{"s": "gadgets/haul", "db": 2.0, "q": -30.0, "p0": 0.70, "p1": 1.35, "reach": 18.0}]},

	&"haul_throw": {"gap": 0.1, "most": 2, "stir": 0.3, "duck": -3.0, "layers": [
		{"s": "gadgets/haul_throw", "db": -2.0, "grow": 3.0, "deep": 0.10, "ear": true, "bus": E}]},

	&"gadget_switch": {"gap": 0.04, "most": 2, "layers": [
		{"s": "gadgets/switch", "db": -3.0, "ear": true, "bus": E}]},
	&"gadget_empty": {"gap": 0.2, "most": 1, "layers": [
		{"s": "gadgets/empty", "db": -2.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"gadget_ready": {"gap": 0.05, "most": 2, "layers": [
		{"s": "gadgets/ready", "db": -4.0, "ear": true, "bus": E, "vary": 0.0}]},
}
