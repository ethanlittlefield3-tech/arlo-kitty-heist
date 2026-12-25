extends Robot
## A robot for the gadget tests, made of parts like the real ones: a body, two legs, a head. It
## walks where it is told, can be tripped, swung and hurt.

const TALL := 2.5

var walk := Vector3.ZERO
var hits: Array[Hit] = []
var trips: Array = []
var shaken := 0.0
var lines := 0
var in_puck := false
var swings := INF            ## what it answers when the hook asks how long it can be swung
var limp: bool:
	get: return is_hauled


func _build() -> void:
	hud_name = "Dummy"
	max_hull = 300.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.09, 0.1, 0.12)
	skin.metallic = 0.5
	skin.roughness = 0.45
	var glow_ := StandardMaterial3D.new()
	glow_.emission_enabled = true
	glow_.emission = Color(1.0, 0.16, 0.06)
	glow_.emission_energy_multiplier = 5.0
	var body := add_part(&"core", 2000.0, null, Transform3D(Basis.IDENTITY, Vector3(0, TALL, 0)),
		_box(Vector3(2.2, 1.7, 1.6), skin), [_shape(Vector3(2.2, 1.7, 1.6))])
	for side: float in [-1.0, 1.0]:
		add_part(StringName("leg%d" % int(side)), 400.0, body, Transform3D(Basis.IDENTITY, Vector3(side * 0.7, -1.65, 0)),
			_box(Vector3(0.6, 1.5, 0.8), skin), [_shape(Vector3(0.6, 1.5, 0.8))])
	var head := add_part(&"head", 200.0, body, Transform3D(Basis.IDENTITY, Vector3(0, 1.15, -0.2)),
		_box(Vector3(1.0, 0.5, 0.8), glow_), [_shape(Vector3(1.0, 0.5, 0.8))])
	head.weak = true


func _box(size_: Vector3, mat: Material) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size_
	m.material = mat
	return m


func _shape(size_: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size_
	return s


func _move(dt: float) -> void:
	if flung:
		core.gravity_scale = 1.0
		return
	core.gravity_scale = 0.0
	var at := core.global_position
	var floor_ := Phys.ray(self, at, at + Vector3.DOWN * 12.0, Layers.WORLD)
	var high: float = at.y - floor_.position.y - TALL if not floor_.is_empty() else 1.0
	var v := core.linear_velocity
	var want := (walk if stun_left <= 0.0 else Vector3.ZERO) + Vector3.UP * clampf(-high * 8.0, -9.0, 4.0)
	core.linear_velocity += (want - v).limit_length(26.0 * dt)
	core.angular_velocity *= exp(-6.0 * dt)
	var up := core.global_basis.y
	core.angular_velocity += up.cross(Vector3.UP) * 30.0 * dt


func trip(at: Vector3, dir: Vector3, power: float) -> void:
	trips.append([at, dir, power])
	flung = true
	core.push(dir * core.mass * 2.5 * power, core.global_position + Vector3.UP)


func take_hit(h: Hit) -> float:
	return super.take_hit(h)


func _part_hurt(p: RobotPart, h: Hit) -> float:
	hits.append(h)
	return super._part_hurt(p, h)


func _shaken(p: RobotPart, at: Vector3, power: float, dt: float) -> void:
	shaken += power * dt
	super._shaken(p, at, power, dt)


func _tethered(_p: RobotPart, count: int) -> void:
	lines = count


func caught_by_puck(on: bool) -> void:
	in_puck = on


func swings_for() -> float:
	return swings
