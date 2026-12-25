class_name Litter
extends RefCounted
## What dead robots leave lying about. One wreck is up to 29 drawings and 45,000 triangles, and nobody
## ever took one away. So only so many drawings stay: beyond that goes the oldest piece that lies
## still where you do not look. (Rubble has a limit of its own, `Wreck._sweep`.)

const MOST := [70, 120, 180]     ## Drawings that may lie about, by quality.
const CROWD := 1.5               ## So many times that, and they go in view too, the furthest first,
const LEAST := 25.0              ## but none nearer than this many metres.
const EVERY := 12                ## Ticks from one to the next.
const STILL := 3.0               ## Seconds that it has not moved,
const SLOW := 0.7                ## or no faster than this (a drum rolls for ever).
const DEEP := -30.0              ## Metres. Down there it has fallen out of the world.
const NEAR := 8.0                ## Metres. Nearer, a piece behind you may still show at the edge.
const FAR := 80.0                ## From here on nobody sees it go.
const FADE := 0.5

var most: int = MOST[1]
var _pieces: Array[RigidBody3D] = []         # the oldest first
var _drawings := PackedInt32Array()
var _since := PackedFloat32Array()
var _many := 0

## How many drawings lie about.
func many() -> int:
	return _many

func add(b: RigidBody3D, now: float) -> void:
	if _pieces.has(b):
		return
	var n := b.find_children("*", "MeshInstance3D", true, false).size()
	_pieces.append(b)
	_drawings.append(n)
	_since.append(now)
	_many += n

func drop(b: RigidBody3D) -> void:
	var i := _pieces.find(b)
	if i < 0:
		return
	_many -= _drawings[i]
	_pieces.remove_at(i)
	_drawings.remove_at(i)
	_since.remove_at(i)

## Once a tick.
func look(now: float) -> void:
	if _many <= most or Engine.get_physics_frames() % EVERY != 0:
		return
	var cam := Game.get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.INF
	var ahead := -cam.global_basis.z if cam else Vector3.ZERO
	var far: RigidBody3D = null
	var far_d := LEAST if _many > most * CROWD else INF
	for i in _pieces.size():
		var b := _pieces[i]
		if not b.sleeping and b.linear_velocity.length_squared() > SLOW * SLOW and b.position.y > DEEP:
			_since[i] = now
		if now - _since[i] < STILL or not b.is_inside_tree() or Wreck.is_kept(b) or _lives(b):
			continue
		var way := b.global_position - eye
		var d := way.length()
		if cam == null or d > FAR or (d > NEAR and way.dot(ahead) < d * 0.3):
			_go(b, false)
			return
		if d > far_d:
			far = b
			far_d = d
	if far:
		_go(far, true)

## A robot that is still going may want its piece back, and one that is still falling moves what is
## left of it: not before it is all in pieces.
func _lives(b: RigidBody3D) -> bool:
	var r: Variant = b.get(&"robot")
	return is_instance_valid(r) and ((r as Node).get(&"dead") == false or ((r as Node).get(&"parts") as Array).any(_holds))

func _holds(part: Variant) -> bool:
	return is_instance_valid(part) and not part.loose

func _go(b: RigidBody3D, seen: bool) -> void:
	Wreck.forget_body(b)
	# Whoever goes through it must not remember a body that is gone.
	var r: Variant = b.get(&"robot")
	if is_instance_valid(r):
		for q: Variant in (r as Node).get(&"parts"):
			if is_instance_valid(q) and q != b:
				(q as PhysicsBody3D).remove_collision_exception_with(b)
	if Game.exo is PhysicsBody3D:
		(Game.exo as PhysicsBody3D).remove_collision_exception_with(b)
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze = true
	Wreck.wake(AABB(b.global_position, Vector3.ZERO).grow(1.5))       # something may lie on it
	if not seen:
		b.queue_free()
		return
	var tw := b.create_tween().set_parallel()                        # it shrinks, as rubble does
	for c in b.get_children():
		if c is VisualInstance3D:
			tw.tween_property(c, "scale", Vector3.ONE * 0.01, FADE)
	tw.chain().tween_callback(b.queue_free)
