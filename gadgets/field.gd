class_name GadgetField
extends Node3D
## How a gadget's force looks: air that bends, dust that falls in, rings that run over the walls.
## Three small meshes, drawn only while something is on. Sparks, dust, flashes and sound are Fx's.
##
##   var f := GadgetField.make(self, [&"lens", &"streaks", &"rings", &"light"])
##   f.global_position = at;  f.show_force(0.8, -7.0, delta)      # every frame; below 0 it falls in
##   f.burst()                                        # flies apart and is gone

const PARTS := {
	&"lens": "res://gadgets/lens.gdshader",
	&"streaks": "res://gadgets/streaks.gdshader",
	&"rings": "res://gadgets/rings.gdshader",
}
const LENS := 1.7              ## metres, the ball of bent air
const BURST := 0.42            ## seconds

static var _mats := {}
static var _meshes := {}

var reach := 9.0
var tint := GadgetModels.PULL
var run := 0.0                 ## how far the rings have come

var _lens: MeshInstance3D
var _streaks: MeshInstance3D
var _rings: MeshInstance3D
var _light: OmniLight3D
var _gone := -1.0


static func make(parent: Node, what: Array[StringName], far := 9.0, color := GadgetModels.PULL) -> GadgetField:
	var f := GadgetField.new()
	f.reach = far
	f.tint = color
	f.top_level = true
	f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if &"lens" in what:
		f._lens = f._piece(&"lens")
	if &"streaks" in what:
		f._streaks = f._piece(&"streaks")
	if &"rings" in what:
		f._rings = f._piece(&"rings")
	if &"light" in what:
		f._light = OmniLight3D.new()
		f._light.light_color = color
		f._light.omni_range = 7.0
		f._light.omni_attenuation = 1.4
		f._light.light_specular = 0.4
		f._light.shadow_enabled = false
		f.add_child(f._light)
	parent.add_child(f)
	return f


## Every frame while it pulls or hums. `power` 0..1, `speed` of the rings in metres a second
## (below 0 they run inwards), `middle` when the rings start somewhere else than here.
func show_force(power: float, speed: float, delta: float, gap := 1.5) -> void:
	run = fposmod(run + speed * delta, gap)
	if _lens:
		_lens.scale = Vector3.ONE * LENS * (0.55 + 0.45 * power)
		_lens.set_instance_shader_parameter(&"power", power)
		_lens.set_instance_shader_parameter(&"shell", 0.0)
	if _streaks:
		_streaks.set_instance_shader_parameter(&"power", power)
		_streaks.set_instance_shader_parameter(&"burst", -1.0)
	if _rings:
		_ring(power, gap, 1.0 if speed < 0.0 else 0.0, 0.35)
	if _light:
		_light.light_energy = 5.0 * power


## The other way round, once, and then it is gone.
func burst(color := GadgetModels.PUSH, far := 13.0) -> void:
	_gone = 0.0
	tint = color
	reach = far
	for m in [_lens, _streaks, _rings]:
		if m:
			_dress(m)
	if _light:
		_light.light_color = color
		_light.omni_range = 12.0
	_apart()


func _process(delta: float) -> void:
	if _gone < 0.0:
		return
	_gone += delta / BURST
	if _gone >= 1.0:
		queue_free()
		return
	_apart()


func _apart() -> void:
	var out := 1.0 - pow(1.0 - _gone, 2.4)
	var fade := pow(1.0 - _gone, 1.3)
	if _lens:
		_lens.scale = Vector3.ONE * (0.8 + reach * 0.75 * out)
		_lens.set_instance_shader_parameter(&"shell", 1.0)
		_lens.set_instance_shader_parameter(&"power", fade)
	if _streaks:
		_streaks.set_instance_shader_parameter(&"burst", _gone)
		_streaks.set_instance_shader_parameter(&"power", 1.0)
	if _rings:
		run = out * reach
		_ring(fade * 1.5, reach * 2.0, 0.0, 0.08)
	if _light:
		_light.light_energy = 26.0 * fade * fade


func _ring(power: float, gap: float, inward: float, tail: float) -> void:
	_rings.set_instance_shader_parameter(&"middle", global_position)
	_rings.set_instance_shader_parameter(&"run", run)
	_rings.set_instance_shader_parameter(&"gap", gap)
	_rings.set_instance_shader_parameter(&"inward", inward)
	_rings.set_instance_shader_parameter(&"power", power)
	_rings.set_instance_shader_parameter(&"tail", tail)


func _piece(what: StringName) -> MeshInstance3D:
	if not _mats.has(what):
		var mat := ShaderMaterial.new()
		mat.shader = load(PARTS[what])
		_mats[what] = mat
		_meshes[what] = _ribbons() if what == &"streaks" else _ball(24 if what == &"lens" else 10)
	var m := MeshInstance3D.new()
	m.mesh = _meshes[what]
	m.material_override = _mats[what]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.set_meta(&"what", what)
	# The bent air comes first: it shows the picture from before everything see-through.
	m.sorting_offset = -40.0 if what == &"lens" else 0.0
	add_child(m)
	_dress(m)
	return m


func _dress(m: MeshInstance3D) -> void:
	m.set_instance_shader_parameter(&"tint", tint)
	match m.get_meta(&"what"):
		&"streaks":
			m.set_instance_shader_parameter(&"reach", reach)
			m.custom_aabb = AABB(Vector3.ONE * -reach * 1.4, Vector3.ONE * reach * 2.8)
		&"rings":
			m.set_instance_shader_parameter(&"reach", reach)
			m.scale = Vector3.ONE * reach * 1.06


static func _ball(fine: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = fine
	s.rings = fine / 2
	return s


static func _ribbons() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 90:
		var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var own := Vector2(rng.randf(), rng.randf())
		var n := verts.size()
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			verts.append(way * 0.1)
			cols.append(Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, way.z * 0.5 + 0.5))
			uvs.append(c)
			uv2.append(own)
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
