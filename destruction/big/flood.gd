class_name Flood
extends Node3D
## Water let loose: a wave that runs out along the ground from where a tank burst, round corners
## no, against walls yes. It shoves everything it meets, stuns robots and puts fires out, and
## leaves the street wet.

const SECTORS := 48
const REACH := 30.0           ## m, the way the water was moving; less to the other sides
const PUSH := 11.0            ## m/s it gives a light thing near the burst
const HEAVIEST := 3000.0      ## kg above which it only shoves with this much weight
const STUN := 3.0
const RUN := 2.6              ## Seconds the wave runs
const WET := 24.0             ## Seconds until the street is dry

var power := 1.0
var by: Node = null

var _t := 0.0
var _reach := PackedFloat32Array()
var _done := {}
var _mat: ShaderMaterial
var _splash := 0.0

static var _mesh: ArrayMesh


static var _ready_mat: ShaderMaterial

## While loading: the wheel it is drawn on, and its shader, shown once out of sight so that the card
## has it. Made in the moment of the burst they cost half of a slow tick.
static func warm(home: Node) -> void:
	if _ready_mat == null:
		_ready_mat = ShaderMaterial.new()
		_ready_mat.shader = preload("res://destruction/big/flood.gdshader")
	var m := MeshInstance3D.new()
	m.mesh = _disc()
	m.material_override = _ready_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3.DOWN * 60.0
	home.add_child(m)
	home.get_tree().create_timer(2.0, true).timeout.connect(m.queue_free)


static func start(at: Vector3, dir := Vector3.ZERO, a_power := 1.0, a_by: Node = null) -> Flood:
	var f := Flood.new()
	f.power = a_power
	f.by = a_by
	var flat := Vector3(dir.x, 0, dir.z)
	var lean := clampf(flat.length() / 8.0, 0.0, 1.0)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	Game.home().add_child(f)
	var down := Phys.ray(f, at, at + Vector3.DOWN * 80.0, Layers.WORLD)
	f.global_position = (down.position if down else Vector3(at.x, 0, at.z)) + Vector3.UP * 0.04
	f.reset_physics_interpolation()
	f._measure(flat, lean)
	Fx.play(&"splash", f.global_position, 3.0)
	return f


## How far it gets each way: walls stop it.
func _measure(flat: Vector3, lean: float) -> void:
	var from := global_position + Vector3.UP * 0.7
	for i in SECTORS:
		var a := TAU * i / SECTORS
		var d := Vector3(cos(a), 0, sin(a))
		var far := REACH * sqrt(power) * (1.0 - lean * 0.45 * (1.0 - d.dot(flat)))
		var r := Phys.ray(self, from, from + d * far, Layers.WORLD)
		_reach.append(maxf(from.distance_to(r.position) - 0.2, 0.5) if r else far)
	# Neighbours pull each other along, so that the edge has no teeth.
	var soft := _reach.duplicate()
	for i in SECTORS:
		soft[i] = minf(_reach[i], (_reach[i] + _reach[(i + 1) % SECTORS] + _reach[(i + SECTORS - 1) % SECTORS]) / 3.0 + 1.5)
	_reach = soft
	var m := MeshInstance3D.new()
	m.mesh = _disc()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://destruction/big/flood.gdshader")
	_mat.set_shader_parameter(&"reach", _reach)
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.custom_aabb = AABB(Vector3(-REACH * 1.5, -1, -REACH * 1.5), Vector3(REACH * 3, 8, REACH * 3))
	add_child(m)


## A flat wheel: x of UV = the way out (0..1), y = which way.
static func _disc() -> ArrayMesh:
	if _mesh:
		return _mesh
	var rings := 30
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		# Most rings are where the front is: that is what one looks at.
		var out := 1.0 - pow(1.0 - float(r) / rings, 1.8)
		for s in SECTORS * 4 + 1:
			var a := TAU * s / (SECTORS * 4.0)
			v.append(Vector3(cos(a), 0, sin(a)))
			uv.append(Vector2(out, float(s) / 4.0))
	var w := SECTORS * 4 + 1
	for r in rings:
		for s in SECTORS * 4:
			var i := r * w + s
			idx.append_array(PackedInt32Array([i, i + 1, i + w, i + 1, i + w + 1, i + w]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh


## Share of the whole way the front has come, 0..1.
func front(t: float) -> float:
	return (1.0 - exp(-t * 1.7)) / (1.0 - exp(-RUN * 1.7)) if t < RUN else 1.0


func _physics_process(dt: float) -> void:
	_t += dt
	if _t < RUN and Engine.get_physics_frames() % 2 == 0:
		_sweep()
	_splash -= dt
	if _t < RUN * 0.7 and _splash <= 0.0:
		_splash = 0.12
		var i := randi() % SECTORS
		var a := TAU * i / SECTORS
		Fx.play(&"splash", global_position + Vector3(cos(a), 0, sin(a)) * _reach[i] * front(_t), 0.8)
	if _t > WET:
		queue_free()


func _process(_dt: float) -> void:
	if _mat:
		_mat.set_shader_parameter(&"front", front(_t))
		_mat.set_shader_parameter(&"age", _t / RUN)
		_mat.set_shader_parameter(&"wet", clampf((WET - _t) / (WET * 0.5), 0.0, 1.0))


func _sweep() -> void:
	var f := front(_t)
	var most := REACH * sqrt(power) * f + 2.0
	for n in Phys.around(self, global_position, most, Layers.LOOSE | Layers.ROBOTS | Layers.PLAYER | Layers.SHOTS, 96):
		if _done.has(n.get_instance_id()):
			continue
		var d := n.global_position - global_position
		if d.y > 4.0 or d.y < -3.0:
			continue
		d.y = 0.0
		var way := d.length()
		var out := d / way if way > 0.05 else Vector3.RIGHT
		var i := int(roundf(fposmod(atan2(out.z, out.x), TAU) / TAU * SECTORS)) % SECTORS
		if way > _reach[i] * f + 1.0:
			continue
		_done[n.get_instance_id()] = true
		var k := (1.0 - 0.6 * way / maxf(_reach[i], 1.0)) * sqrt(power)
		_meet(n, out, k)


func _meet(n: Node3D, out: Vector3, k: float) -> void:
	var kick := (out + Vector3.UP * 0.28) * PUSH * k
	if n.has_method(&"douse"):
		n.call(&"douse")
	if n.is_in_group(&"player"):
		if n.has_method(&"kick"):
			n.call(&"kick", kick * 0.9)
		return
	if n.has_method(&"stun"):
		n.call(&"stun", STUN)
	elif Phys.owner_of(n).has_method(&"stun"):
		Phys.owner_of(n).call(&"stun", STUN)
	if by and n is RigidBody3D and n.is_in_group(&"loose"):
		n.set_meta(&"by", by)
	var part := n as RobotPart
	if part and not part.loose and is_instance_valid(part.robot) and not part.robot.dead:
		# A part on its robot weighs what the robot weighs: one push for all of it, on its body.
		var id := part.robot.get_instance_id()
		if not _done.has(id):
			_done[id] = true
			part.robot.push(kick * minf(part.robot.mass_total, HEAVIEST), part.robot.core.global_position + Vector3.UP * 0.4)
	else:
		Phys.push(n, kick * minf(Phys.mass(n), HEAVIEST), n.global_position + Vector3.UP * 0.4)
	Fx.play(&"splash", n.global_position, clampf(k, 0.4, 1.5), out)
