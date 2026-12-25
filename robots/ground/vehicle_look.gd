class_name VehicleLook
extends RefCounted
## The meshes of a vehicle by part name, out of its model file. Until that file is there: painted
## boxes and cylinders of the size of the part.

const DARK := Color(0.16, 0.17, 0.19)
const RED := Color(0.52, 0.16, 0.09)
const STEEL := Color(0.42, 0.42, 0.41)
const BLACK := Color(0.07, 0.07, 0.075)

static var _files := {}        # path -> {name: Mesh}
static var _paint := {}

var _mine := {}


func _init(model: String, skin: String) -> void:
	if not _files.has(model):
		var out := {}
		if ResourceLoader.exists(model):
			var root: Node = (load(model) as PackedScene).instantiate()
			var mat: Material = load(skin)
			for n in root.find_children("*", "MeshInstance3D", true, false):
				var m: Mesh = n.mesh
				for i in m.get_surface_count():
					m.surface_set_material(i, mat)
				out[StringName(n.name)] = m
			root.free()
		_files[model] = out
	_mine = _files[model]


func has(id: StringName) -> bool:
	return mesh(id) != null


## Left and right may share one: `stack` is the mesh of `stack_l` and of `stack_r`.
func mesh(id: StringName) -> Mesh:
	return _mine.get(id, _mine.get(StringName(String(id).get_slice("_", 0))))


## Many of one mesh in one draw: wheels, rollers, the shoes of a belt. The skin turns them, all by the
## same `turn`. `numbered` gives each its place in the row, 0..1, for belt_skin.gdshader.
func many(id: StringName, places: Array[Transform3D], numbered := false, skin: Material = null) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = numbered
	mm.mesh = mesh(id)
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if numbered:
			mm.set_instance_custom_data(i, Color(float(i) / places.size(), 0, 0, 0))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = skin
	return out


## How high over the street a piece is decides how much it is splashed. `even`: it turns, so all round.
static func dirt(g: GeometryInstance3D, high: float, even := false) -> void:
	g.set_instance_shader_parameter(&"stands", high)
	g.set_instance_shader_parameter(&"even", 1.0 if even else 0.0)


## What to hang on a part: its mesh, or plain shapes in that colour.
func of(id: StringName, shapes: Array, color := DARK, lit := false) -> Array:
	if has(id):
		return [mesh(id)]
	var out := []
	for s: Array in shapes:
		var m := MeshInstance3D.new()
		m.mesh = plain(s[0], color, lit)
		m.transform = s[1]
		out.append(m)
	return out


static func plain(s: Shape3D, color: Color, lit := false) -> Mesh:
	var mesh: PrimitiveMesh
	if s is BoxShape3D:
		mesh = BoxMesh.new()
		mesh.size = (s as BoxShape3D).size
	elif s is CylinderShape3D:
		mesh = CylinderMesh.new()
		mesh.top_radius = (s as CylinderShape3D).radius
		mesh.bottom_radius = (s as CylinderShape3D).radius
		mesh.height = (s as CylinderShape3D).height
		mesh.radial_segments = 24
	else:
		mesh = SphereMesh.new()
		mesh.radius = (s as SphereShape3D).radius
		mesh.height = (s as SphereShape3D).radius * 2.0
	mesh.material = paint(color, lit)
	return mesh


static func paint(color: Color, lit := false) -> Material:
	var key := [color, lit]
	if not _paint.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = 0.35
		m.roughness = 0.6
		if lit:
			m.emission_enabled = true
			m.emission = Color(0.435, 0.953, 1.0)
			m.emission_energy_multiplier = 2.5
		_paint[key] = LookPaint.like(m)
	return _paint[key]


# ------------------------------------------------------------ shapes, as [shape, place on the part]


static func box(size: Vector3, at := Vector3.ZERO) -> Array:
	var b := BoxShape3D.new()
	b.size = size
	return [b, Transform3D(Basis.IDENTITY, at)]


## A cylinder that lies across, like an axle.
static func axle(radius: float, wide: float, at := Vector3.ZERO) -> Array:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = wide
	return [c, Transform3D(Basis(Vector3.BACK, PI * 0.5), at)]


static func post(radius: float, high: float, at := Vector3.ZERO) -> Array:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = high
	return [c, Transform3D(Basis.IDENTITY, at)]


static func ball(radius: float, at := Vector3.ZERO) -> Array:
	var s := SphereShape3D.new()
	s.radius = radius
	return [s, Transform3D(Basis.IDENTITY, at)]
