class_name HiveTruckMotion
extends VehicleMotion
## The Hive Truck: nine tonnes on six wheels with a nest on its back. The box rocks on its frame, the
## door claps about its hinge and bounces when it lands on the street, the nest in the doorway
## breathes and swings. It digs its nose in before it rams, and its jacks lift it to let them out.
##
## It reads what the truck does from the truck itself, so nothing here is asked of its code.

var _door := 0.0
var _brood := 0


func _parts_of_it() -> void:
	fast = 15.0
	rolls_out = 0.011
	for id: StringName in [&"jack_l", &"jack_r"]:
		joint(id).still = true
	_is(&"hive", 2.1, 0.22, 0.35, 0.35, 0.05)
	_is(&"plow", 5.0, 0.30, 0.22, 0.18, 0.045)
	_is(&"grille", 6.5, 0.14, 0.9, 0.5, 0.09)
	_is(&"engine", 6.0, 0.20, 0.4, 0.2, 0.035)
	_is(&"eye", 3.2, 0.20, 1.5, 1.2, 0.36).hangs = 0.6
	_is(&"nest", 1.9, 0.16, 1.2, 1.4, 0.36).hangs = 0.35
	_is(&"door", 4.2, 0.13, 0.8, 0.5, 0.20).hinge = Vector3.RIGHT


func _is(id: StringName, stiff: float, damping: float, gives_: float, swings_: float, most_: float) -> Joint:
	var j := joint(id).tune(stiff, damping)
	j.gives = gives_
	j.swings = swings_
	j.most = most_
	j.hangs = 0.0
	return j


func _more(dt: float) -> void:
	super(dt)
	_gate()
	if robot.dead or robot.stun_left > 0.0:
		return
	var what: StringName = robot.call(&"act_name")
	var since: float = robot.get(&"t")
	match what:
		&"ram":
			if since < 0.75:
				# On its brakes with the back wheels screaming: the nose goes down, the tail fights.
				poise(-0.05 * smoothstep(0.0, 0.35, since), -0.03, 0.022 * sin(since * 27.0), 2.6)
				rev(1.0)
			else:
				rev(0.8)
		&"unload":
			if since > 0.7:
				poise(0.016, 0.05, 0.0, 1.3)
		&"jam":
			rev(0.4 + 0.6 * float(robot.get(&"swell")))
	# What lives in it: slow while it waits, wild when it wants out.
	var wild := maxf(float(robot.get(&"swell")), 0.35 if what == &"unload" else 0.0)
	var nest := joint(&"nest")
	nest.aims = Vector3(sin(_t * lerpf(2.2, 11.0, wild)), 0.0, sin(_t * lerpf(1.7, 9.0, wild) + 1.0)) * lerpf(0.045, 0.13, wild)
	var left: int = robot.get(&"brood")
	if left < _brood:
		# One has jumped out over the sill: the whole truck rocks after it.
		_st_v.x -= 0.16
		nest.rv.x += 3.0
	_brood = left


## The door is shut against its frame, or lies on the street: it claps to one side only.
func _gate() -> void:
	var gate := joint(&"door")
	var down: float = robot.get(&"door")
	if down >= 0.98 and _door < 0.98:
		gate.rv.x = -3.4
	elif down < 0.02 and _door >= 0.02:
		gate.rv.x = 1.6
		joint(&"hive").rv.x -= 0.5
	_door = down
	if down < 0.02 and gate.r.x < 0.0 or down >= 0.98 and gate.r.x > 0.0:
		gate.r.x = 0.0
		gate.rv.x *= -0.35


func _stroke(power: float) -> void:
	joint(&"grille").rv += Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * 1.4 * power
	joint(&"eye").rv += Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * 0.7 * power
