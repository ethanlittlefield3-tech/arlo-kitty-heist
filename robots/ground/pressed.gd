class_name PressedFlat
extends Node3D
## What a machine of many tonnes drove over: a barrel, a barrier, a pallet of bricks. It is pressed
## into the street in a tenth of a second, lies there as flat as a plate, and sinks away later.
## It has no body any more: nobody trips over it, and nothing gets stuck on it.

const MOST := 24
const STAYS := 25.0
const THICK := 0.07
const TAKES := 0.11

static var _all: Array[PressedFlat] = []

var _k := 0.0
var _to := Vector3.ONE
var _age := 0.0


## Presses a loose thing flat where it lies. False: it is not one of those.
static func press(b: RigidBody3D, by: Node3D) -> bool:
	if b == null or not b.is_inside_tree() or b.is_queued_for_deletion():
		return false
	var looks: Array[MeshInstance3D] = []
	var box := AABB()
	for c in b.get_children():
		var m := c as MeshInstance3D
		if m == null or m.mesh == null or not m.visible or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var there := m.global_transform * m.get_aabb()
		box = there if looks.is_empty() else box.merge(there)
		looks.append(m)
	if looks.is_empty():
		return false
	var mid := box.get_center()
	var floor_ := Phys.ray(b, Vector3(mid.x, box.end.y + 0.2, mid.z), Vector3(mid.x, box.position.y - 2.0, mid.z), Layers.WORLD, [b.get_rid()])
	var p := PressedFlat.new()
	p.name = &"PressedFlat"
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.home().add_child(p)
	p.global_position = Vector3(mid.x, floor_.position.y if not floor_.is_empty() else box.position.y, mid.z)
	for m in looks:
		m.reparent(p, true)
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	var out := 1.0 + clampf(box.size.y * 0.16, 0.04, 0.3)
	p._to = Vector3(out, clampf(THICK / maxf(box.size.y, 0.05), 0.02, 1.0), out)
	var stuff: StringName = b.get_meta(&"surface", &"concrete")
	Fx.play(&"car_crush" if stuff == &"metal" else &"wall_break", mid, clampf(b.mass / 700.0, 0.35, 1.0), Vector3.UP)
	Fx.hit(p.global_position + Vector3.UP * 0.1, Vector3.UP, clampf(b.mass / 500.0, 0.4, 1.6), stuff)
	b.collision_layer = 0
	b.collision_mask = 0
	b.queue_free()
	_all.append(p)
	while _all.size() > MOST:
		var old: Variant = _all.pop_front()
		if is_instance_valid(old):
			(old as PressedFlat)._age = maxf((old as PressedFlat)._age, STAYS)
	return true


func _process(dt: float) -> void:
	_k = minf(_k + dt / TAKES, 1.0)
	_age += dt
	scale = Vector3.ONE.lerp(_to, 1.0 - (1.0 - _k) * (1.0 - _k))
	if _age < STAYS:
		if _k >= 1.0 and _age > 0.5:
			set_process(false)
			get_tree().create_timer(STAYS - _age, false).timeout.connect(_sink)
		return
	position.y -= dt * 0.1
	if _age > STAYS + 1.2:
		_all.erase(self)
		queue_free()


func _sink() -> void:
	_age = STAYS
	set_process(true)
