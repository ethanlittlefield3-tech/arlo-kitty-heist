extends Node
## Autoload `Game`: who is in play, how to put a robot in, and the one place that bends time.

signal exo_changed(exo: Node3D)
signal robot_spawned(robot: Node3D)
signal robot_died(robot: Node3D, hit: Hit)
signal stage_changed(stage: StringName)

## Scenes by name. A robot that has no scene yet comes as a grey stand-in.
const ROBOTS := {
	&"bulwark": "res://robots/ground/bulwark.tscn",
	&"paver": "res://robots/ground/paver.tscn",
	&"hive_truck": "res://robots/ground/hive_truck.tscn",
	&"crawler": "res://robots/ground/crawler.tscn",
	&"landlord": "res://robots/landlord/landlord.tscn",
	&"kites": "res://robots/air/kites.tscn",
	&"balloonist": "res://robots/air/balloonist.tscn",
	&"hornet": "res://robots/air/hornet.tscn",
	&"magpie": "res://robots/air/magpie.tscn",
}

var exo: Node3D = null:            ## The player. Set by the exo itself in _enter_tree.
	set(v):
		exo = v
		exo_changed.emit(v)
var city: Node3D = null            ## The block. Set by the city itself.
var arena: Node3D = null           ## Parent for things made during play. Never null in play.
var stage: StringName = &"title":  ## title, warmup, fight1, fight2, landlord, won, freeplay
	set(v):
		if v != stage:
			stage = v
			stage_changed.emit(v)
var next_mode: StringName = &""   ## What flow/main starts after the scene is loaded again.
var headless := false
var args := {}                     ## Words after `--` on the command line: --key=value or --key.

func _enter_tree() -> void:
	headless = DisplayServer.get_name() == "headless"
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "1"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().physics_frame.connect(_begin)
	get_tree().process_frame.connect(func() -> void:
		_begin()
		_begun = false
		real = get_process_delta_time() / maxf(_speed, 0.001))

## Where to put things made during play.
func home() -> Node3D:
	if is_instance_valid(arena):
		return arena
	var s := get_tree().current_scene
	if s is Node3D:
		return s
	arena = Node3D.new()
	arena.name = &"Arena"
	get_tree().root.add_child.call_deferred(arena)
	return arena

## Puts a robot in at `at`, looking toward `face` (a point; leave it out to look at the exo).
func spawn(kind: StringName, at: Vector3, face := Vector3.INF) -> Node3D:
	var path: String = ROBOTS.get(kind, "")
	var r: Node3D
	if path != "" and ResourceLoader.exists(path):
		r = (load(path) as PackedScene).instantiate()
	else:
		push_warning("No scene for robot '%s' yet" % kind)
		r = (load("res://core/standins/dummy_robot.gd") as GDScript).new()
	var look := face if face.is_finite() else (exo.global_position if is_instance_valid(exo) else at + Vector3.FORWARD)
	look.y = at.y
	var t := Transform3D(Basis.IDENTITY, at)
	if look.distance_to(at) > 0.1:
		t = t.looking_at(look, Vector3.UP)
	r.transform = t
	home().add_child(r)
	r.reset_physics_interpolation()
	if r.has_method(&"set_target") and is_instance_valid(exo):
		r.call(&"set_target", exo)
	if r.has_signal(&"died"):
		r.connect(&"died", func(hit: Hit = null) -> void: robot_died.emit(r, hit))
	robot_spawned.emit(r)
	return r

## Every robot that is still going.
func robots() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"robots").filter(func(n: Node) -> bool:
		return is_instance_valid(n) and not n.is_queued_for_deletion() and not (n.get(&"dead") == true))

# ---------------------------------------------------------------- time

const STEPS := 60                   ## Physics steps a second at full speed.
const BACK := 6.0                   ## Speed that time gets back in a second after a moment with fewer steps.

## Seconds on the player's clock since the picture before, however slow time is. Use this and not
## dt / Engine.time_scale: with a hit stop in between that is 25 times too much.
var real := 0.0

var _slow: Array[Dictionary] = []   # {scale, left (seconds on the player's clock), fewer, new}
var _bent := false                  # time is slow, or on its way back
var _speed := 1.0                   # the speed this picture was begun with
var _begun := false

func _begin() -> void:
	if not _begun:
		_begun = true
		_speed = Engine.time_scale

## A few hundredths of a second in which everything stops: 0.03 light, 0.06 solid, 0.12 huge.
func hitstop(seconds: float) -> void:
	slowmo(0.04, seconds)

## Slow motion for `seconds` on the player's clock. The slowest wish wins.
## `fewer`: only as many physics steps run as the slow time needs, each still a sixtieth of a
## second of it, so a heavy moment costs less while it lasts. That is for a moment which is asked
## for again with every picture and eased in and out; a blow keeps all its steps.
func slowmo(time_scale: float, seconds: float, fewer := false) -> void:
	if headless:
		return
	_slow.append({"scale": clampf(time_scale, 0.02, 1.0), "left": seconds, "fewer": fewer, "new": Engine.is_in_physics_frame()})
	_bend(0.0)

func _process(_dt: float) -> void:
	if _bent:
		for s in _slow:
			if s.new:                                # wished for in this very picture
				s.new = false
			else:
				s.left -= real
		_slow = _slow.filter(func(s: Dictionary) -> bool: return s.left > 0.0001)
		_bend(real)

## `since`: seconds since the last picture, 0 when only a wish has come in.
func _bend(since: float) -> void:
	var k := 1.0
	var calm := 1.0                                  # the slowest of the moments with fewer steps
	for s in _slow:
		k = minf(k, s.scale)
		if s.fewer:
			calm = minf(calm, s.scale)
	# The steps change over a few pictures. All at once, what flies would be drawn back a little
	# when time slows, and far ahead when it comes back.
	var steps := Engine.physics_ticks_per_second
	var want := ceili(STEPS * calm - 0.01)
	if want < steps and since > 0.0:
		steps = maxi(want, ceili(steps / (1.0 + 0.6 * minf(since, 0.008) * steps)))
	elif want > steps:
		steps = mini(want, ceili(steps + STEPS * BACK * since))
	Engine.physics_ticks_per_second = steps
	Engine.time_scale = minf(k, steps / float(STEPS))         # no step is ever longer than a sixtieth
	_bent = not _slow.is_empty() or steps < STEPS

## At once and whatever was wished for: before everything is built again.
func full_speed() -> void:
	_slow.clear()
	_bent = false
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = STEPS
