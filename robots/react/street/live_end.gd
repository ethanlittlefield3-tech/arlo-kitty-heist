class_name LiveEnd
extends Node3D
## The stump of a power box: it spits sparks, and the current jumps to whatever comes too near, or
## stands in the same water. It shocks the player a little and a robot a lot, and throws both
## away from it, so nobody is stuck in it who is not tied there.

const LASTS := 26.0
const JUMPS := 1.7             ## metres, from the stump to the outside of a robot
const POINTS := 40.0
const TO_EXO := 8.0
const AGAIN := 1.5             ## seconds until it gets the same one again

var _t := 0.0
var _spit := 0.0
var _last := {}                ## who it got -> when
var _hum: RefCounted
var _glow: OmniLight3D


static func start(at: Vector3) -> LiveEnd:
	var e := LiveEnd.new()
	e.position = at
	Game.home().add_child(e)
	e.reset_physics_interpolation()
	return e


func _ready() -> void:
	add_to_group(&"live_end")
	_hum = Fx.loop(&"live_wire", self)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.55, 0.82, 1.0)
	_glow.omni_range = 7.0
	_glow.light_energy = 0.0
	_glow.position.y = 0.6
	add_child(_glow)
	# What is left of the box: its foot, burnt, with the ends of the wires in it.
	var foot := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.25, 0.14, 0.55)
	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = Color(0.035, 0.033, 0.03)
	burnt.roughness = 0.95
	b.material = burnt
	foot.mesh = b
	foot.position.y = -0.28
	add_child(foot)
	for i in 4:
		var w := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.02
		c.bottom_radius = 0.03
		c.height = 0.34 + 0.08 * (i % 2)
		c.radial_segments = 5
		c.rings = 1
		c.material = burnt
		w.mesh = c
		w.position = Vector3(-0.36 + 0.24 * i, -0.08, 0.05 * (i % 3) - 0.05)
		w.rotation = Vector3(0.35 * sin(i * 2.0), 0, 0.5 * cos(i * 2.6))
		add_child(w)


func _process(dt: float) -> void:
	_glow.light_energy = maxf(_glow.light_energy - dt * 30.0, 0.0)


func _physics_process(dt: float) -> void:
	_t += dt
	if _t > LASTS:
		_hum.call(&"stop")
		queue_free()
		return
	_spit -= dt
	if _spit <= 0.0:
		_spit = randf_range(0.1, 0.4) * (1.0 + _t / LASTS)
		for i in randi_range(1, 3):
			_flash(global_position + Vector3(randf_range(-1, 1), randf_range(-0.15, 1.0), randf_range(-1, 1)).normalized() * randf_range(0.8, 2.4))
	if Engine.get_physics_frames() % 5 == 0:
		_look_round()


func _flash(to: Vector3) -> void:
	Arc.between(global_position, to)
	_glow.light_energy = 6.0


func _look_round() -> void:
	var at := global_position
	var pool: WaterJet = null
	for j in WaterJet.all:
		if j.wets(at):
			pool = j
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r == null or r.dead or r.react == null or not _may(r):
			continue
		var near := Elements.beside(r.center(), at + Vector3.UP, r.react.reach() + JUMPS)
		if not near and not (pool and pool.wets(r.react.foot())):
			continue
		_last[r] = _t
		_flash(r.center())
		Elements.shock(r, POINTS if near else POINTS * 0.7, Elements.player(), at)
		if near:
			var out := r.center() - at
			out.y = 0.0
			# The deck of the house on legs is not joined to the rest of it like a robot's body: with the
			# weight of all of it, it would jump out from under its house.
			var kg := r.core.mass if r.mass_total > 60000.0 else r.mass_total
			r.core.push((out.normalized() + Vector3.UP * 0.3).limit_length(1.0) * kg * 3.5)
	var exo := Elements.player() as Exo
	if exo and exo.alive and _may(exo):
		var near := exo.chest().distance_to(at) < 2.6
		if near or (pool and exo.is_on_floor() and pool.wets(exo.global_position)):
			_last[exo] = _t
			_flash(exo.chest())
			var out := exo.chest() - at
			out.y = 0.0
			exo.take_hit(Hit.make(Hit.SHOCK, TO_EXO, at, out, null, null, 450.0 * 4.0))


func _may(who: Node) -> bool:
	return _t - float(_last.get(who, -9.0)) > AGAIN
