class_name HeartCore
extends RigidBody3D
## What burns in the middle of the Landlord: a ball of light in a steel cage, torn cables under it.
## In the fist it beats; thrown it bursts (its meta `rip_blast`, see PieceFlight).

const R := 0.3
const LIGHT := Color(0.435, 0.953, 1.0)
const BLAST := 420.0
const WIDE := 10.0

static var _ball: SphereMesh
static var _ring: TorusMesh
static var _cap: CylinderMesh
static var _stub: CylinderMesh
static var _glow: ShaderMaterial

var _lamp: OmniLight3D
var _fire: MeshInstance3D
var _t := 0.0


func _init() -> void:
	mass = 140.0
	collision_layer = Layers.LOOSE
	collision_mask = Layers.LOOSE_MASK
	add_to_group(&"loose")
	set_meta(&"surface", &"robot")
	set_meta(&"rip_blast", BLAST)
	set_meta(&"rip_wide", WIDE)
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = R
	c.shape = s
	add_child(c)
	_make()


func _make() -> void:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = R * 0.8
		_ball.height = R * 1.6
		_ball.radial_segments = 20
		_ball.rings = 10
		_ring = TorusMesh.new()
		_ring.inner_radius = R * 0.86
		_ring.outer_radius = R * 1.06
		_ring.rings = 20
		_ring.ring_segments = 6
		_cap = CylinderMesh.new()
		_cap.top_radius = R * 0.42
		_cap.bottom_radius = R * 0.55
		_cap.height = R * 0.34
		_cap.radial_segments = 10
		_cap.rings = 1
		_stub = CylinderMesh.new()
		_stub.top_radius = 0.022
		_stub.bottom_radius = 0.014
		_stub.height = 0.2
		_stub.radial_segments = 6
		_stub.rings = 1
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.10, 0.105, 0.115)
	steel.metallic = 0.7
	steel.roughness = 0.42
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://robots/finish/heart_core.gdshader")
		_glow.set_shader_parameter(&"light", LIGHT)
	_fire = _part(_ball, _glow, Transform3D.IDENTITY)
	for i in 3:
		_part(_ring, steel, Transform3D(Basis(Vector3.UP, PI * i / 3.0) * Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	_part(_cap, steel, Transform3D(Basis.IDENTITY, Vector3.UP * R * 0.95))
	_part(_cap, steel, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.DOWN * R * 0.95))
	for i in 5:
		var turn := Basis(Vector3.UP, TAU * i / 5.0 + 0.4) * Basis(Vector3.RIGHT, PI - 0.5 - 0.15 * (i % 3))
		_part(_stub, RipCords.paint() if i % 2 else steel, Transform3D(turn, Vector3.DOWN * R * 1.05 + turn.y * 0.08))
	_lamp = OmniLight3D.new()
	_lamp.light_color = LIGHT
	_lamp.omni_range = 6.0
	_lamp.light_energy = 1.6
	_lamp.shadow_enabled = false
	add_child(_lamp)


func _part(m: Mesh, mat: Material, at: Transform3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.transform = at
	add_child(n)
	return n


## It beats, twice and a rest, a little faster than a man's.
func _process(dt: float) -> void:
	_t += dt * 1.7
	var k := fposmod(_t, 1.0)
	var beat := exp(-k * 9.0) + 0.7 * exp(-absf(k - 0.28) * 16.0)
	_fire.set_instance_shader_parameter(&"beat", beat)
	_lamp.light_energy = 1.0 + 2.4 * beat
