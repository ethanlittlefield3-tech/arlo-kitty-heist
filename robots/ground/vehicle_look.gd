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
	return _mine.has(id)


func mesh(id: StringName) -> Mesh:
	return _mine.get(id)


## What to hang on a part: its mesh, or plain shapes in that colour.
func of(id: StringName, shapes: Array, color := DARK, lit := false) -> Array:
	if _mine.has(id):
		return [_mine[id]]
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
