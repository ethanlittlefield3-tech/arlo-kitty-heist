class_name ExoParts
extends RefCounted
## The suit's parts, by name, out of one file (exo/model/exo_parts.glb, made by exo/model/src).
## Every moving piece is a mesh of its own with its joint at its origin and -Z along the piece.
## All of them share one painted picture, so the whole suit is two materials: `hull` and what
## glows, `light`. Until a part is modelled a plain shape stands in for it.

const FILE := "res://exo/model/exo_parts.glb"
const PAINT := "res://exo/model/exo_view_%s.png"
const GLOW := Color(1.0, 0.46, 0.14)

static var _meshes := {}
static var _places := {}
static var _read := false
static var _hull: StandardMaterial3D
static var _light: StandardMaterial3D

static func mesh(name: StringName) -> Mesh:
	_open()
	if not _meshes.has(name):
		_meshes[name] = _stand_in(name)
	return _meshes[name]

## Where a part sits in the part it hangs on (the claws on the hook, a finger on its hand).
static func place(name: StringName) -> Transform3D:
	_open()
	return _places.get(name, Transform3D.IDENTITY)

static func names() -> Array:
	_open()
	return _meshes.keys()

## A part as a node, with everything that hangs on it: `tree(&"hand_l")` has its fingers.
static func tree(name: StringName) -> MeshInstance3D:
	_open()
	var m := MeshInstance3D.new()
	m.name = String(name)
	m.mesh = mesh(name)
	for child: StringName in _children.get(name, []):
		var c := tree(child)
		c.transform = place(child)
		m.add_child(c)
	return m

static var _children := {}

## The painted suit. For the arms in front of the eye take `LookPaint.near(hull())`, so they never go
## into a wall; what stands in the world uses `LookPaint.like(hull())`: both are lit by their place.
static func hull() -> StandardMaterial3D:
	if _hull == null:
		_hull = StandardMaterial3D.new()
		_hull.resource_name = "ExoHull"
		_hull.albedo_color = Color.WHITE
		_hull.roughness = 0.6
		var color := _picture("color")
		var orm := _picture("orm")
		if color:
			_hull.albedo_texture = color
		else:
			_hull.albedo_color = Color(0.86, 0.84, 0.79)
		if orm:
			_hull.ao_enabled = true
			_hull.ao_texture = orm
			_hull.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			_hull.ao_light_affect = 0.35
			_hull.roughness = 1.0
			_hull.roughness_texture = orm
			_hull.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			_hull.metallic = 1.0
			_hull.metallic_texture = orm
			_hull.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		_hull.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _hull

## What glows. Take a copy to light one part alone (a gauge, a cell of the plate).
static func light() -> StandardMaterial3D:
	if _light == null:
		_light = StandardMaterial3D.new()
		_light.resource_name = "ExoLight"
		_light.albedo_color = Color(0.09, 0.05, 0.03)
		_light.roughness = 0.35
		_light.emission_enabled = true
		_light.emission = GLOW
		_light.emission_energy_multiplier = 3.0
	return _light

static func _picture(what: String) -> Texture2D:
	var p := PAINT % what
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func _open() -> void:
	if _read:
		return
	_read = true
	if not ResourceLoader.exists(FILE):
		return
	var root := (load(FILE) as PackedScene).instantiate()
	_collect(root, &"")
	root.free()

static func _collect(n: Node, over: StringName) -> void:
	var me := over
	if n is MeshInstance3D:
		me = StringName(String(n.name))
		var m: Mesh = n.mesh
		for i in m.get_surface_count():
			var was := m.surface_get_material(i)
			m.surface_set_material(i, light() if was != null and was.resource_name.begins_with("light") else LookPaint.like(hull()))
		_meshes[me] = m
		_places[me] = n.transform
		if over != &"":
			if not _children.has(over):
				_children[over] = [] as Array[StringName]
			_children[over].append(me)
	for c in n.get_children():
		_collect(c, me)

static func _stand_in(name: StringName) -> Mesh:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.84, 0.79)
	m.roughness = 0.55
	var b := BoxMesh.new()
	b.size = Vector3(0.18, 0.18, 0.5)
	match name:
		&"rail_spike":
			b.size = Vector3(0.07, 0.07, 0.95)
			m.albedo_color = Color(0.35, 0.33, 0.32)
			m.metallic = 0.8
		&"hook":
			b.size = Vector3(0.12, 0.12, 0.25)
			m.albedo_color = Color(1.0, 0.45, 0.12)
	b.material = m
	return b
