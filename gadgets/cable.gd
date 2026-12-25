class_name Cable
extends Node3D
## A steel cable between two places. It draws itself, and when both ends are Grips it holds
## them together: pulled taut it lets neither end go further, and it can reel itself in.
## Cables (one node for all of them) works out the forces of every cable together, so a chain
## of cars and robots behaves like a chain.

signal went_taut(power: float)
signal snapped(at: Vector3)

const RING := 9
const PARTS := 40

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

var a: Grip
var b: Grip
## How long it is now (metres). Shorter than the distance between the ends: it pulls.
var rest := 10.0
## Reeling in: the length it is on its way to, and how fast (metres a second). 0 is off.
var reel_to := 0.0
var reel_speed := 0.0
## The most it can pull while reeling in (newtons), and what it holds before it snaps.
var pull_max := 60000.0
var strength := INF
var thickness := 0.035
## Drawn from here instead of from the first Grip (the exo's hand).
var muzzle: Node3D
## Holds nothing: somebody else moves what hangs on it.
var only_drawn := false

## What it feels like right now.
var tension := 0.0           ## newtons, smoothed
var taut := false
var sag := 0.0
var bow_most := 6.0          ## metres: a heavy load pulls the line nearly straight
var coil := 0.0              ## loose turns while it flies out
var shake := 0.0
var flow := 0.0              ## pulses of light that run along it (the Resonator, electricity)
var flow_tint := GadgetModels.PUSH
var fray := 0.0              ## 0..1: worn through in the middle

var _view: MeshInstance3D
var _raw := 0.0


func _init() -> void:
	top_level = true


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	_view = MeshInstance3D.new()
	_view.mesh = _tube()
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_view)
	_view.visible = false


func _enter_tree() -> void:
	Cables.of(self).list.append(self)


func _exit_tree() -> void:
	Cables.of(self).list.erase(self)


## Hold these two together. With no length given it starts exactly as long as the gap.
func link(first: Grip, second: Grip, length := -1.0) -> void:
	a = first
	b = second
	rest = length if length >= 0.0 else a.pos().distance_to(b.pos())


## Takes it away at once: from this moment it holds nothing, not even for the rest of the tick.
func cut() -> void:
	a = null
	b = null
	queue_free()


func holds() -> bool:
	return a != null and b != null and a.alive() and b.alive()


func gap() -> float:
	return a.pos().distance_to(b.pos())


## Called by Cables after each physics step's sums.
func felt(newtons: float, delta: float) -> void:
	var was := taut
	taut = newtons > 40.0
	if taut and not was and newtons > 6000.0:
		shake = maxf(shake, clampf(newtons / 400000.0, 0.02, 0.16))
		went_taut.emit(newtons)
	_raw = newtons
	tension = lerpf(tension, newtons, 1.0 - exp(-14.0 * delta))


func snap() -> void:
	snapped.emit((a.pos() + b.pos()) * 0.5 if holds() else global_position)


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 0.35)
	coil = move_toward(coil, 0.0, delta * 2.2)
	if holds():
		var p := muzzle.get_global_transform_interpolated().origin if muzzle else a.seen()
		var q := b.seen()
		var d := p.distance_to(q)
		# A slack cable hangs in a bow as long as the spare length.
		var spare := maxf(rest - d, 0.0)
		var want := sqrt(3.0 * d * spare / 8.0) if spare > 0.01 else d * d * 0.0004
		sag = lerpf(sag, minf(want, bow_most), 1.0 - exp(-12.0 * delta))
		show_between(p, q)


## Only the drawing: from here to there, with the bow it hangs in.
func show_between(from: Vector3, to: Vector3, slack := -1.0) -> void:
	if slack >= 0.0:
		sag = slack
	_view.visible = true
	_view.set_instance_shader_parameter(&"end_a", from)
	_view.set_instance_shader_parameter(&"end_b", to)
	_view.set_instance_shader_parameter(&"sag", sag)
	_view.set_instance_shader_parameter(&"radius", thickness)
	_view.set_instance_shader_parameter(&"shake", shake)
	_view.set_instance_shader_parameter(&"coil", coil)
	_view.set_instance_shader_parameter(&"heat", clampf(tension / 250000.0, 0.0, 1.0))
	_view.set_instance_shader_parameter(&"flow", flow)
	if flow > 0.0:
		_view.set_instance_shader_parameter(&"flow_tint", flow_tint)
	_view.set_instance_shader_parameter(&"fray", fray)
	var box := AABB(from, Vector3.ZERO).expand(to).expand((from + to) * 0.5 + Vector3.DOWN * sag)
	_view.custom_aabb = box.grow(0.6 + coil)


func hide_cable() -> void:
	if _view:
		_view.visible = false


## A tube of unit size: UV.x goes round it, UV.y along it. The shader puts it in place.
static func _tube() -> ArrayMesh:
	if _mesh:
		return _mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in PARTS + 1:
		for k in RING + 1:
			var ang := TAU * k / RING
			verts.append(Vector3(cos(ang), sin(ang), float(i) / PARTS))
			norms.append(Vector3(cos(ang), sin(ang), 0.0))
			uvs.append(Vector2(float(k) / RING, float(i) / PARTS))
	for i in PARTS:
		for k in RING:
			var p := i * (RING + 1) + k
			var q := p + RING + 1
			idx.append_array([p, p + 1, q, p + 1, q + 1, q])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://gadgets/cable.gdshader")
	_mesh.surface_set_material(0, _mat)
	return _mesh
