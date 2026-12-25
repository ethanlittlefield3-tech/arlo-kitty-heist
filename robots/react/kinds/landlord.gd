class_name LandlordReact
extends RobotReact
## The Landlord carries a house: the plain way of walking through walls would break that first.
## Its legs and deck have their own way through things (`landlord.gd`, `_smash`), and rubble on
## its deck is weather.


func _ready() -> void:
	smash = 0.0
	carries = 1000.0
	arms = 0.0
	top_speed = 3.8
	super()
