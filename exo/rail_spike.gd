class_name RailSpike
extends Node3D
## A rail spike standing in a robot or a wall. It goes with what it is in, keeps doing harm to a
## robot, and waits for the second blow. When what it stood in is gone, it drops.

const LENGTH := 0.95
const OUT := 0.42              ## metres that stand out of the target
const BLEED := 2.5             ## harm twice a second

var exo: Exo
var on: Node3D
var shape := -1
var set_in := false
var _t := 0.0
var _life := 0.0
var _way := Vector3.FORWARD
var _mesh: MeshInstance3D

func plant(target: Node3D, at: Vector3, way: Vector3, which := -1) -> void:
	on = target
	shape = which
	target.add_child(self)
	var up := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up), at)
	_way = way
	set_in = true
	# Rubble that is swept up goes into a drawer, and comes back as the next piece that breaks off.
	if target.has_signal(&"gone"):
		target.connect(&"gone", _left_behind, CONNECT_ONE_SHOT)
	_draw_it()
	reset_physics_interpolation()

## One hangs under the city for a moment while everything loads: the graphics card has built what
## it needs for a spike before the first one is struck.
static func warm(home: Node3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = ExoParts.mesh(&"rail_spike")
	m.top_level = true
	home.add_child(m)
	m.global_position = home.global_position + Vector3.DOWN * 30.0
	var tw := m.create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(m.queue_free)

func dir() -> Vector3:
	return -global_basis.orthonormalized().z

## Where the hammer meets it.
func head() -> Vector3:
	return global_position - dir() * OUT

func _draw_it() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = ExoParts.mesh(&"rail_spike")
	add_child(_mesh)
	# A target that is itself scaled must not stretch the spike.
	var s := global_basis.get_scale()
	_mesh.scale = Vector3(1.0 / maxf(s.x, 0.01), 1.0 / maxf(s.y, 0.01), 1.0 / maxf(s.z, 0.01))
	# It goes in with a shudder: starts far out, ends where it holds.
	_mesh.position.z = 0.5
	var tw := create_tween()
	tw.tween_property(_mesh, "position:z", -0.05, 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(_mesh, "position:z", 0.0, 0.12).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _physics_process(dt: float) -> void:
	if not set_in:
		return
	_t += dt
	_life += dt
	if on == null or not is_instance_valid(on):
		drop()
		return
	if _t < 0.5:
		return
	_t = 0.0
	if on.has_method(&"has_part") and shape >= 0 and not on.call(&"has_part", shape):
		drop()
		return
	var r := Phys.receiver(on)
	if r != null and r.is_in_group(&"robots"):
		if r.get(&"dead") == true:
			return
		r.call(&"take_hit", Hit.make(Hit.PILE, BLEED, head(), dir(), exo, self))
		Fx.play(&"robot_hit", head(), 0.25, -dir())
	elif _life > 90.0:
		drop()

## The second blow: it goes all the way in.
func drive_home() -> void:
	set_in = false
	if _mesh != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_mesh, "position:z", -LENGTH, 0.05)
		tw.tween_callback(queue_free)
	else:
		queue_free()

func _left_behind() -> void:
	if set_in:
		drop()
	else:
		queue_free()

## Its hold is gone: it clatters down as a loose thing and fades.
func drop() -> void:
	if not set_in and is_queued_for_deletion():
		return
	set_in = false
	if not is_inside_tree():
		queue_free()
		return
	var b := RigidBody3D.new()
	b.mass = 14.0
	b.collision_layer = Layers.SCRAPS
	b.collision_mask = Layers.WORLD
	b.set_meta(&"surface", &"metal")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.09, 0.09, LENGTH)
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = ExoParts.mesh(&"rail_spike")
	b.add_child(m)
	Game.home().add_child(b)
	b.global_transform = Transform3D(global_basis.orthonormalized(), global_position)
	b.reset_physics_interpolation()
	b.linear_velocity = -dir() * 2.0 + Vector3.UP
	b.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0
	var tw := b.create_tween()
	tw.tween_interval(6.0)
	tw.tween_callback(b.queue_free)
	queue_free()
