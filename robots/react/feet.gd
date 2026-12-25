class_name RobotFeet
extends RefCounted
## What keeps a robot of the street up, and what happens when nothing does. The floor goes, a car
## comes flying, water lifts it: it is off its feet, falls with all its weight, through whatever
## is too weak to stop it, lies where it lands until it has gathered itself, and gets up.

enum {STANDS, FALLS, LIES, RISES}

## Off its feet, whatever did it.
signal fell
## Down on something, that fast (m/s).
signal landed(at: Vector3, speed: float)
signal got_up

var robot: Robot
var react: RobotReact
var state := STANDS
## Metres from the middle of its core down to the street when it stands well. It learns that by
## itself in its first second.
var height := 0.0

var _t := 0.0
var _n := 0
var _calm := 0.0
var _lie := 0.0                ## seconds it stays down
var _fast := 0.0               ## the fastest it fell
var _left := Vector3.ZERO      ## the speed it left itself with in the last tick
var _blow := Vector3.ZERO      ## what the world gave it on top, soon forgotten
var _own: Array[RID] = []


func _init(r: Robot, a: RobotReact) -> void:
	robot = r
	react = a
	_n = randi() % 8


## True while it is not standing.
func off() -> bool:
	return state != STANDS


## Takes it off its feet.
func throw_off() -> void:
	if robot.dead or not react.falls or state == FALLS:
		return
	state = FALLS
	_t = 0.0
	_calm = 0.0
	_fast = 0.0
	robot.flung = true
	fell.emit()


## Before it thinks.
func tick(dt: float) -> void:
	_n += 1
	_t += dt
	var v := robot.core.linear_velocity
	if state == FALLS or state == LIES:
		_down(v, dt)
		return
	if robot.is_hauled or robot.flung:
		# Somebody else has it: the hook, a puck, its own leap. It is ours when they let go.
		if robot.is_hauled:
			state = FALLS
			_t = 0.0
		_blow = Vector3.ZERO
		return
	if state == RISES:
		_rise(dt)
	if _n % 4 == 0:
		_feel_the_floor()
	var got := v - _left
	# Being stopped by a wall is not a blow: what only takes its own speed away does not count.
	var own := _left.length()
	if own > 0.1:
		var way := _left / own
		var along := got.dot(way)
		if along < 0.0:
			got += way * minf(-along, own)
	got.y = maxf(got.y - 0.5, 0.0)
	_blow = _blow * exp(-12.0 * dt) + got
	if _blow.length() > react.tips_at:
		_blow = Vector3.ZERO
		throw_off()


## After it has moved itself.
func after() -> void:
	_left = robot.core.linear_velocity


# ------------------------------------------------------------ the floor

## How far down the nearest thing to stand on is, from its core. INF: nothing for a long way.
func _floor_under(at: Vector3, deep: float) -> float:
	var r := Phys.ray(robot, at, at + Vector3.DOWN * deep, Layers.WORLD | Layers.LOOSE, _mine())
	return at.y - (r.position as Vector3).y if not r.is_empty() else INF


func _mine() -> Array[RID]:
	if _own.size() != robot.parts.size():
		_own = react._bodies()
	return _own


func _feel_the_floor() -> void:
	var xf := robot.core.global_transform
	var mid := xf.origin
	var deep := maxf(height, react.top() + 4.0) + 6.0
	var h := _floor_under(mid, deep)
	if height <= 0.0 or _t < 1.0 and state == STANDS and height == 0.0:
		if h < INF:
			height = h
		return
	if absf(h - height) < 0.6:
		height = lerpf(height, h, 0.05)
		return
	if h < height + _step():
		return
	# Nothing under its middle: does it still have both feet on something?
	var holds := 0
	for o: Vector3 in [Vector3(react._half.x, 0, 0), Vector3(-react._half.x, 0, 0), Vector3(0, 0, react._half.z), Vector3(0, 0, -react._half.z)]:
		var side := xf.basis * (o * 0.75)
		side.y = 0.0
		if _floor_under(mid + side, deep) < height + _step():
			holds += 1
	if holds < 2:
		throw_off()


## A drop this deep is a step for it, not a fall.
func _step() -> float:
	return maxf(0.9, react._half.y * 0.7)


# ------------------------------------------------------------ down and up

func _down(v: Vector3, dt: float) -> void:
	robot.flung = true
	if robot.is_hauled:
		_calm = 0.0
		_t = 0.0
		return
	if state == FALLS:
		_fast = maxf(_fast, v.length())
		if v.length() < 2.2 and _floor_under(robot.center(), react._half.length() + 1.4) < INF:
			_calm += dt
		else:
			_calm = maxf(_calm - dt, 0.0)
		if _calm > 0.15:
			state = LIES
			_t = 0.0
			_lie = clampf(0.35 + _fast * 0.09, 0.5, 2.0) * react.gets_up
			landed.emit(react.foot(), _fast)
			Fx.play(&"robot_step", react.foot(), clampf(robot.mass_total * _fast / 12000.0, 0.4, 4.0), Vector3.UP)
		return
	if v.length() > 5.0:
		state = FALLS
		return
	if _t >= _lie and robot.stun_left <= 0.0:
		state = RISES
		_t = 0.0
		robot.flung = false


## It straightens itself and pushes itself up. What it does by itself on top of that helps.
func _rise(dt: float) -> void:
	react.pace = minf(react.pace, 0.15)
	var core := robot.core
	core.angular_velocity += core.global_basis.y.cross(Vector3.UP) * 26.0 * dt
	if core.global_basis.y.y < -0.8:
		core.angular_velocity += core.global_basis.x * 14.0 * dt
	core.angular_velocity *= exp(-2.5 * dt)
	var h := _floor_under(core.global_position, height + 2.0)
	if h < height - 0.1:
		core.linear_velocity.y = maxf(core.linear_velocity.y, minf((height - h) * 5.0, 3.5))
	if (core.global_basis.y.y > 0.93 and absf(h - height) < 0.5) or _t > 3.0:
		state = STANDS
		got_up.emit()
