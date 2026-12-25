class_name ExoArms
extends Node3D
## What the pilot sees of the suit. Stand-in: two forearms, a hook and a cable.

var exo: Exo
var _r: MeshInstance3D
var _l: MeshInstance3D
var _hook: MeshInstance3D
var _cable: MeshInstance3D
var _lag := ExoSpring.new(3.0, 0.6)

func _ready() -> void:
	_r = _arm(Vector3(0.36, -0.34, -0.62))
	_l = _arm(Vector3(-0.36, -0.34, -0.62))
	_hook = MeshInstance3D.new()
	_hook.mesh = ExoParts.mesh(&"hook")
	_hook.top_level = true
	add_child(_hook)
	_cable = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.018
	c.bottom_radius = 0.018
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.1, 0.11)
	c.material = m
	_cable.mesh = c
	_cable.top_level = true
	add_child(_cable)

func _arm(at: Vector3) -> MeshInstance3D:
	var a := MeshInstance3D.new()
	a.mesh = ExoParts.mesh(&"forearm")
	a.position = at
	add_child(a)
	return a

func _process(dt: float) -> void:
	_lag.goal = Vector3(-exo.eye.turn_rate.x, exo.eye.turn_rate.y, 0.0) * -0.02
	_lag.step(dt)
	var p := exo.pile
	var out := 0.0
	match p.state:
		PileDriver.State.COCK: out = 0.28 * p.level
		PileDriver.State.STRIKE: out = -0.55
		PileDriver.State.BACK: out = lerpf(-0.55, 0.0, clampf(p.t / p.back_time, 0.0, 1.0))
	_r.position = Vector3(0.36, -0.34, -0.62 + out) + _lag.x
	_l.position = Vector3(-0.36, -0.34, -0.62).lerp(Vector3(-0.1, -0.22, -0.6), exo.plate.open) + _lag.x
	_l.rotation.y = -1.2 * exo.plate.open
	var g := exo.grapple
	_hook.visible = g.out()
	_cable.visible = g.out()
	if not g.out():
		return
	var a := exo.hand_l.global_position
	var b := g.hook_at
	var d := a.distance_to(b)
	if d < 0.05:
		return
	var way := (b - a) / d
	var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
	_hook.global_transform = Transform3D(Basis.looking_at(way, up), b)
	var bs := Basis.looking_at(way, up) * Basis(Vector3.RIGHT, PI * 0.5)
	_cable.global_transform = Transform3D(bs.scaled_local(Vector3(1.0, d, 1.0)), (a + b) * 0.5)
