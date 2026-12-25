class_name PlayClock
extends Node
## Splits a tick into the scripts' share and the physics step, and keeps every value, so a report
## can name the usual tick and the worst one. Godot's own monitor only has the worst of a second.
##   scripts  = from the first _physics_process of a tick to the last
##   physics  = from there to the next frame's first call (Jolt's step and the queued calls)
##   frame    = every _process together

var scripts := PackedFloat32Array()
var physics := PackedFloat32Array()
var frame := PackedFloat32Array()
var awake := PackedInt32Array()
var on := true
var slowest: Array[Dictionary] = []   ## the five slowest script ticks: {ms, secs}

var slowest_frames: Array[Dictionary] = []   ## the same for what runs once a picture

var _t0 := 0
var _t1 := 0
var _p0 := 0
var _late: Late

class Late extends Node:
	var clock: PlayClock
	func _init() -> void:
		process_physics_priority = 1 << 20
		process_priority = 1 << 20
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _physics_process(_dt: float) -> void:
		clock._ticked()
	func _process(_dt: float) -> void:
		clock._drawn()

func _init() -> void:
	process_physics_priority = -(1 << 20)
	process_priority = -(1 << 20)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_late = Late.new()
	_late.clock = self
	add_child(_late)

func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_t0 = now

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_p0 = now

func _close(now: int) -> void:
	if _t1 > 0 and on:
		physics.append((now - _t1) / 1000.0)
	_t1 = 0

func _ticked() -> void:
	var now := Time.get_ticks_usec()
	if on:
		var ms := (now - _t0) / 1000.0
		scripts.append(ms)
		_note(slowest, ms)
		if scripts.size() % 10 == 0:
			awake.append(moving())
	_t1 = Time.get_ticks_usec()          # the count above belongs to neither share

## Keeps the five slowest, slowest first.
func _note(list: Array[Dictionary], ms: float) -> void:
	if list.size() == 5 and ms <= float(list[-1].ms):
		return
	list.append({"ms": snappedf(ms, 0.1), "secs": snappedf(scripts.size() / 60.0, 0.1)})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms > b.ms)
	list.resize(mini(list.size(), 5))

## Loose bodies that move right now. (Godot's own monitor stays 0 with Jolt.)
func moving() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and not b.sleeping and not b.freeze:
			n += 1
	return n

func _drawn() -> void:
	if on:
		var ms := (Time.get_ticks_usec() - _p0) / 1000.0
		frame.append(ms)
		_note(slowest_frames, ms)

func clear() -> void:
	scripts.clear()
	physics.clear()
	frame.clear()
	awake.clear()
	slowest.clear()
	slowest_frames.clear()

func numbers() -> Dictionary:
	var most := 0
	for n in awake:
		most = maxi(most, n)
	return {"scripts": spread(scripts), "physics": spread(physics), "frame": spread(frame), "awake_most": most, "ticks": scripts.size(), "slowest": slowest, "slowest_frames": slowest_frames}

## Milliseconds: the usual one, the one in a hundred, the worst.
static func spread(of: PackedFloat32Array) -> Dictionary:
	if of.is_empty():
		return {"mid": 0.0, "p99": 0.0, "worst": 0.0}
	var s := of.duplicate()
	s.sort()
	return {"mid": snappedf(s[s.size() / 2], 0.01), "p99": snappedf(s[int(s.size() * 0.99)], 0.01), "worst": snappedf(s[-1], 0.01)}
