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

var _slow: Array[Dictionary] = []   # {scale, until (real ms)}

## A few hundredths of a second in which everything stops: 0.03 light, 0.06 solid, 0.12 huge.
func hitstop(seconds: float) -> void:
	slowmo(0.04, seconds)

## Slow motion for `seconds` of real time. The slowest wish wins.
func slowmo(time_scale: float, seconds: float) -> void:
	if headless:
		return
	_slow.append({"scale": clampf(time_scale, 0.02, 1.0), "until": Time.get_ticks_msec() + seconds * 1000.0})
	_apply_time()

func _process(_dt: float) -> void:
	if not _slow.is_empty():
		_apply_time()

func _apply_time() -> void:
	var now := Time.get_ticks_msec()
	_slow = _slow.filter(func(s: Dictionary) -> bool: return s.until > now)
	var k := 1.0
	for s in _slow:
		k = minf(k, s.scale)
	Engine.time_scale = k
