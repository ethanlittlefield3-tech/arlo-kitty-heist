class_name SuitCradle
extends Node3D
## The frame at the start place that holds the exo by four clamps, and the exo itself as seen from
## outside, with a back that opens. Once the player has walked off it, the frame is a thing like any
## other: it can be hooked, rammed and thrown.
##
## The frame's own axes: feet at x 0, z 0, looking along -Z, y 0 on the ground.

const LIFT := 0.54               ## Soles above the ground while the clamps hold.
const DECK := 0.125              ## Top of the frame's deck.
const CLAMPS: Array[StringName] = [&"clamp_low_l", &"clamp_low_r", &"clamp_high_l", &"clamp_high_r"]
const KG := 900.0
const FREE_AT := 2.6             ## The exo this far away: the frame becomes a loose thing.

var body: Node3D                 ## the exo from outside
var step: StaticBody3D           ## what the exo stands on until the clamps let go
var ground := 0.0
var frame: PhysicsBody3D

var _back: Array[Node3D] = []    ## door left, door right, helmet
var _clamps: Array[Node3D] = []
var _clamp_home: Array[Transform3D] = []
var _look: Node3D
var _lamp: StandardMaterial3D    ## the suit's own lamps, apart from those on the pilot's arms
var _waits := false              ## the opening is over: watch the exo walk away

func _init() -> void:
	name = &"SuitCradle"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func place(start: Transform3D, ground_y: float) -> void:
	ground = ground_y
	global_transform = Transform3D(Basis(Vector3.UP, start.basis.get_euler().y), Vector3(start.origin.x, ground_y, start.origin.z))
	frame = StaticBody3D.new()
	frame.name = &"Frame"
	frame.collision_layer = Layers.WORLD
	frame.collision_mask = 0
	frame.set_meta(&"surface", &"steel")
	add_child(frame)
	_boxes(frame)
	_look = SuitModel.frame()
	frame.add_child(_look)
	for n in CLAMPS:
		var c := _look.find_child(n, true, false) as Node3D
		if c == null:
			c = Node3D.new()
			_look.add_child(c)
		_clamps.append(c)
		_clamp_home.append(c.transform)
	body = SuitModel.suit()
	body.position.y += LIFT
	add_child(body)
	for n: String in ["door_l", "door_r", "helmet_back"]:
		_back.append(body.find_child(n, true, false) as Node3D)
	_lamp = ExoParts.light().duplicate() as StandardMaterial3D
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i) == ExoParts.light():
				m.set_surface_override_material(i, _lamp)
	pose(0.0)
	set_physics_process(false)

static func _boxes(on: PhysicsBody3D) -> void:
	for b: Array in [
			[Vector3(2.36, 0.125, 2.06), Vector3(0, 0.0625, 0)],
			[Vector3(0.24, 1.82, 0.36), Vector3(-1.07, 1.03, 0.02)], [Vector3(0.24, 1.82, 0.36), Vector3(1.07, 1.03, 0.02)],
			[Vector3(0.74, 0.30, 0.62), Vector3(0, 0.15, 1.30)]]:
		var s := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = b[0]
		s.shape = x
		s.position = b[1]
		on.add_child(s)

## Puts the exo where the clamps hold it.
func hold(exo: Node3D) -> void:
	if step == null:
		step = StaticBody3D.new()
		step.collision_layer = Layers.WORLD
		step.collision_mask = 0
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.4, 0.3, 1.4)
		s.shape = b
		s.position.y = LIFT - 0.15
		step.add_child(s)
		add_child(step)
	_put(exo, LIFT + 0.01)
	for i in CLAMPS.size():
		_clamp_at(i, 0.0)

func let_go() -> void:
	if step:
		step.queue_free()
		step = null

## Everything as after the opening: clamps open, nothing under the feet, only the frame stays.
func done(exo: Node3D, moved: bool) -> void:
	let_go()
	body.visible = false
	for i in CLAMPS.size():
		_clamp_at(i, 1.0)
	if moved:
		_put(exo, DECK + 0.02)
	_waits = true
	set_physics_process(true)

func _put(exo: Node3D, height: float) -> void:
	var at := global_transform * Vector3(0, height, 0)
	if exo.has_method(&"respawn"):
		exo.call(&"respawn", Transform3D(global_basis, at))
	else:
		exo.global_transform = Transform3D(global_basis, at)
	exo.reset_physics_interpolation()

## 0: the back is shut, 1: open. The helmet goes first, then the doors, one a little after the other.
func pose(open: float) -> void:
	var turns: Array[Vector3] = [Vector3(0, -112, 0), Vector3(0, 112, 0), Vector3(-98, 0, 0)]
	var starts: Array[float] = [0.18, 0.26, 0.0]
	for i in _back.size():
		if _back[i]:
			var k := clampf((open - starts[i]) / 0.70, 0.0, 1.0)
			_back[i].rotation_degrees = turns[i] * smoothstep(0.0, 1.0, k)

## How bright the suit's lamps burn: 1 is awake.
func lamps(level: float) -> void:
	_lamp.emission_energy_multiplier = ExoParts.light().emission_energy_multiplier * level

func unclamp(i: int) -> void:
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _clamp_at(i, k), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A clamp slides back off the suit, then swings away behind it.
func _clamp_at(i: int, k: float) -> void:
	var side := -1.0 if i % 2 == 0 else 1.0
	var slide := clampf(k * 3.0, 0.0, 1.0) * 0.14
	_clamps[i].transform = _clamp_home[i] * Transform3D(Basis(Vector3.UP, side * deg_to_rad(78.0) * k), Vector3(side * slide, 0, 0))

# ---------------------------------------------------------------- after the opening

func _physics_process(_dt: float) -> void:
	if not _waits or not is_instance_valid(Game.exo):
		return
	if (Game.exo as Node3D).global_position.distance_to(global_position) > FREE_AT:
		_waits = false
		set_physics_process(false)
		_set_free()

func _set_free() -> void:
	var r := RigidBody3D.new()
	r.name = &"Frame"
	r.mass = KG
	r.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	r.center_of_mass = Vector3(0, 0.55, 0.1)
	r.sleeping = true
	var home := Game.home()
	home.add_child(r)
	r.global_transform = global_transform
	_boxes(r)
	_look.reparent(r)
	frame.queue_free()
	frame = r
	r.reset_physics_interpolation()
	Wreck.adopt(r, &"steel")
	r.set_meta(&"stay", true)
