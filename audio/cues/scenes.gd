class_name SfxCuesScenes
extends RefCounted
## The opening, the Landlord's entrance and the ending. Heard from the seat.

const E := &"Exo"

const CUES := {
	&"suit_open": {"layers": [{"s": "exo/plate_up", "db": 0.0, "ear": true, "bus": E}]},
	&"suit_shut": {"layers": [{"s": "exo/plate_down", "db": 3.0, "ear": true, "bus": E}]},
	&"suit_plate": {"layers": [{"s": "exo/plate_down", "db": 0.0, "ear": true, "bus": E}]},
	&"pilot_breath": {"layers": [{"s": "ui/say", "db": -20.0, "ear": true, "bus": E}]},
	&"visor_shut": {"layers": [{"s": "exo/plate_down", "db": 0.0, "ear": true, "bus": E}]},
	&"visor_boot": {"layers": [{"s": "exo/back", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"arm_wake": {"layers": [{"s": "exo/pile_back", "db": 0.0, "ear": true, "bus": E}]},
	&"clamp_off": {"layers": [{"s": "exo/pile_latch", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"suit_drop": {"duck": -4.0, "layers": [{"s": "exo/land", "db": 0.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"ground_swell": {"duck": -4.0, "layers": [{"s": "breaking/groan", "db": 0.0, "reach": 60.0}]},
	&"house_rise": {"duck": -6.0, "layers": [{"s": "breaking/collapse_l", "db": -3.0, "reach": 60.0}]},
	&"landlord_dies": {"duck": -8.0, "layers": [{"s": "robots/landlord_die", "db": 0.0, "reach": 70.0}]},
	# The title: a wall of concrete (ui/menu/wall.gd).
	&"wall_saw": {"rise": 0.05, "fall": 0.15, "layers": [{"s": "breaking/slide", "db": 0.0, "q": -20.0, "p0": 1.4, "p1": 1.7, "ear": true, "bus": E}]},
	&"wall_letter": {"gap": 0.04, "most": 6, "layers": [{"s": "hits/thud_concrete_l", "db": 0.0, "ear": true, "bus": E}]},
	&"wall_crack": {"layers": [{"s": "exo/spike_set", "db": 0.0, "ear": true, "bus": E}, {"s": "breaking/crack_l", "db": -2.0, "wait": 0.05, "ear": true, "bus": E}]},
	&"wall_open": {"duck": -4.0, "layers": [{"s": "breaking/down", "db": -2.0, "ear": true, "bus": E, "vary": 0.0}]},
	&"wall_down": {"duck": -3.0, "layers": [{"s": "robots/landlord_slam", "db": -2.0, "ear": true, "bus": E}]},
	&"field_off": {"layers": [{"s": "gadgets/puck_end", "db": 0.0, "ear": true, "bus": E}]},
}
