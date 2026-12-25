class_name LandlordReact
extends RobotReact
## The Landlord carries a house: the plain way of walking through walls would break that first.
## Its legs and deck have their own way through things (`landlord.gd`, `_smash`), and rubble on
## its deck is weather. What ties a leg, shakes a support or knocks it off balance is its own
## business too, so nothing here may keep it from thinking.


func _ready() -> void:
	smash = 0.0
	carries = 1000.0
	arms = 0.0
	top_speed = 3.8
	fireproof = true
	stumbles = false
	spiteful = false
	falls = false
	limps_at = 0.0
	super()


func _deal_with(_what: StringName, _seconds: float, _dt: float) -> bool:
	return false
