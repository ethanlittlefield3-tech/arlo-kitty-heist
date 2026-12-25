class_name LandlordLook
extends RefCounted
## The Landlord's meshes and collision shapes by part name. The meshes come from
## models/landlord.glb (made by models/src/landlord.py); without it, plain boxes of the same size.

const CHIMNEY := 6.0
const MODEL := "res://robots/landlord/models/landlord.glb"
const SKIN := "res://robots/landlord/landlord_skin.tres"

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _grey: Material
static var _cyan: Material
static var _wave: Mesh


func _init() -> void:
	if _meshes.is_empty() and ResourceLoader.exists(MODEL):
		var root: Node = (load(MODEL) as PackedScene).instantiate()
		var skin: Material = load(SKIN)
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = n.mesh
			for i in m.get_surface_count():
				m.surface_set_material(i, skin)
			_meshes[StringName(n.name)] = m
		root.free()


## What to hang on the part.
func of(id: StringName) -> Array:
	if _meshes.has(id):
		return [_meshes[id]]
	var out := []
	for s: Array in shapes(id):
		var m := MeshInstance3D.new()
		var mesh: PrimitiveMesh
		if s[0] is BoxShape3D:
			mesh = BoxMesh.new()
			mesh.size = s[0].size
		elif s[0] is CylinderShape3D:
			mesh = CylinderMesh.new()
			mesh.top_radius = s[0].radius
			mesh.bottom_radius = s[0].radius
			mesh.height = s[0].height
		else:
			mesh = SphereMesh.new()
			mesh.radius = s[0].radius
			mesh.height = s[0].radius * 2.0
		mesh.material = _plain(id in [&"support", &"heart"])
		m.mesh = mesh
		m.transform = s[1]
		out.append(m)
	return out


## The heart's four shutters, hinged at its foot.
func petals(on: RobotPart) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in 4:
		var turn := Node3D.new()
		turn.rotation.y = TAU * i / 4.0
		on.add_child(turn)
		var hinge := MeshInstance3D.new()
		if _meshes.has(&"petal"):
			hinge.mesh = _meshes[&"petal"]
		else:
			var b := BoxMesh.new()
			b.size = Vector3(1.9, 2.2, 0.16)
			b.material = _plain(false)
			hinge.mesh = b
		hinge.position = Vector3(0, 0.3, 1.35)
		turn.add_child(hinge)
		out.append(hinge)
	return out


## Loose bits by part: [mesh, where it hangs, turned by]. Each hangs down from its own origin.
const HANGS := {
	&"deck": [
		[&"swing_lamp", Vector3(-3.4, -1.1, -5.9), 0.0], [&"swing_lamp", Vector3(3.4, -1.1, -5.9), 0.6],
		[&"swing_lamp", Vector3(-3.4, -1.1, 5.9), 0.3], [&"swing_lamp", Vector3(3.4, -1.1, 5.9), 0.9],
		[&"swing_chain", Vector3(0.0, -1.4, 5.4), 0.4], [&"swing_chain", Vector3(-1.9, -1.35, -3.6), 1.1],
		[&"swing_hose", Vector3(2.6, -1.4, 1.2), 0.0], [&"swing_hose", Vector3(-2.6, -1.4, -0.6), 0.2],
		[&"swing_hose", Vector3(-0.2, -1.4, 3.0), 1.4],
	],
}


## Lamps, chains and hoses under a part. They only hang there: motion/ may swing them.
func hang(on: RobotPart, id: StringName) -> void:
	for h: Array in HANGS.get(id, []):
		if not _meshes.has(h[0]):
			continue
		var m := MeshInstance3D.new()
		m.name = h[0]
		m.mesh = _meshes[h[0]]
		m.position = h[1]
		m.rotation.y = h[2]
		m.visibility_range_end = 110.0
		on.add_child(m, true)


static func _plain(lit: bool) -> Material:
	if _grey == null:
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.17, 0.18, 0.2)
		g.metallic = 0.3
		g.roughness = 0.6
		_grey = g
		var c := StandardMaterial3D.new()
		c.albedo_color = Color(0.05, 0.12, 0.13)
		c.emission_enabled = true
		c.emission = Color(0.435, 0.953, 1.0)
		c.emission_energy_multiplier = 2.5
		_cyan = c
	return _cyan if lit else _grey


## Collision, as [shape, place] pairs in the part's space.
func shapes(id: StringName) -> Array:
	match id:
		&"deck":
			return [
				_box(Vector3(11.0, 2.2, 13.0), Vector3.ZERO),
				_box(Vector3(4.6, 2.6, 1.6), Vector3(0, -0.3, -7.1)),
			]
		&"thigh":
			return [_box(Vector3(1.8, 5.9, 2.0), Vector3(0, -2.75, 0))]
		&"shin":
			return [_box(Vector3(1.4, 6.2, 1.6), Vector3(0, -3.0, 0))]
		&"foot":
			return [_box(Vector3(3.0, 0.8, 3.4), Vector3(0, -0.8, 0)), _box(Vector3(1.8, 0.7, 2.0), Vector3(0, -0.2, 0))]
		&"tray":
			return [_box(Vector3(8.4, 0.55, 9.4), Vector3(0, 0.275, 0))]
		&"heart":
			var s := SphereShape3D.new()
			s.radius = 1.2
			return [[s, Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0))], _box(Vector3(2.4, 0.4, 2.4), Vector3(0, 0.2, 0))]
		&"support":
			var c := CylinderShape3D.new()
			c.radius = 0.42
			c.height = 2.9
			return [[c, Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))]]
		&"chimney":
			var c := CylinderShape3D.new()
			c.radius = 0.62
			c.height = CHIMNEY
			return [[c, Transform3D(Basis.IDENTITY, Vector3(0, CHIMNEY * 0.5, 0))]]
	return []


static func _box(size: Vector3, at: Vector3) -> Array:
	var b := BoxShape3D.new()
	b.size = size
	return [b, Transform3D(Basis.IDENTITY, at)]


## The wave of a slam: a low wall of dust that runs out through the street. Radius 1, height 1.
static func wave() -> MeshInstance3D:
	if _wave == null:
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 1.0
		c.radial_segments = 64
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		var mat := ShaderMaterial.new()
		mat.shader = load("res://robots/landlord/wave.gdshader")
		c.material = mat
		_wave = c
	var m := MeshInstance3D.new()
	m.mesh = _wave
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return m
