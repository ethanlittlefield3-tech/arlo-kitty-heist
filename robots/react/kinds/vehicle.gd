class_name VehicleReact
extends RobotReact
## What all that drives has in common: nobody turns or pushes it to where it goes, it steers there
## itself; a cable on what turns is wound up; a rail spike through a wheel or a track blocks it.

const BLOCKS := 5.0            ## seconds until it has torn a spike out of what turns

var winder: RobotWinder

var _bent := {}                # RailSpike -> seconds it has blocked something


func _ready() -> void:
	drives = true
	arms = 0.0
	temper = 0.0
	stumbles = false
	super()
	winder = RobotWinder.new(robot, self)
	winder.arrived.connect(_on_arrived)


## What was on the cable has come all the way in.
func _on_arrived(_link: Tether.Link, _mine: Grip, _other: Grip, _metres: float) -> void:
	pass


func _more(dt: float) -> void:
	winder.tick(dt)
	_mind_spikes(dt)


## Calls something that only this machine can do, if it can.
func _call(what: StringName, args: Array) -> void:
	if robot.has_method(what):
		robot.callv(what, args)


## A spike through something that turns.
func _mind_spikes(dt: float) -> void:
	for s in _spikes():
		var p := s.on as RobotPart
		if p == null or p.robot != robot or not _turns(p.id):
			continue
		_call(&"block", [p.id, 0.2])
		_bent[s] = float(_bent.get(s, 0.0)) + dt
		if _bent[s] > BLOCKS:
			_bent.erase(s)
			Fx.play(&"robot_blocked", s.head(), 1.0, Vector3.UP)
			s.drop()
	for s: Variant in _bent.keys():
		if not is_instance_valid(s) or not (s as RailSpike).set_in:
			_bent.erase(s)


## Is that one of its wheels or tracks?
func _turns(id: StringName) -> bool:
	return id.begins_with("wheel") or id.begins_with("track")


## It has no hands: it goes on driving against the cable, and takes a run at it now and then.
func _drive_against(seconds: float, dt: float) -> bool:
	_fight_cable(seconds, dt)
	pace = maxf(pace, 0.8)
	return false
