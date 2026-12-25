class_name MagpieMotion
extends FlyerMotion
## The Magpie has springs of its own in every feather. Dead they go on: the wind of its fall folds
## its wings up over its back, its legs and its head hang.

var bird: Magpie
var _gone := 0.0


func _setup() -> void:
	super()
	bird = robot as Magpie
	for id: StringName in [&"wing_l", &"wing_r"]:
		var j := joint(id)
		j.swings = 0.35
		j.gives = 0.8
		j.most = 0.5
		j.hangs = 0.0
		j.tune(3.6, 0.36)


func dying(dt: float) -> void:
	_gone += dt
	bird.stun_left = 1.0
	bird.since += dt
	bird._pose(dt)
