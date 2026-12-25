class_name ReactWalker
extends Robot
## A plain walking robot for the reaction tests: a body that hovers over its feet like the real
## ones, an arm on each side, a glowing eye. It walks where `walk` says while it can act.

var kg := 8000.0
var wide := Vector3(3.0, 2.4, 2.4)
var tall := 2.6
## Where it wants to go, m/s.
var walk := Vector3.ZERO
## Where it wants to look.
var face := Vector3.INF
## Ticks in which it could think for itself.
var thoughts := 0
var trips := 0


func _build() -> void:
	hud_name = "Walker"
	max_hull = 600.0
	var body := add_part(&"core", kg * 0.8, null, Transform3D(Basis.IDENTITY, Vector3(0, tall, 0)), _mesh(wide, Color(0.1, 0.11, 0.13)), [_shape(wide)])
	for side: float in [-1.0, 1.0]:
		var s := Vector3(0.5, 1.8, 0.6)
		add_part(StringName("arm%d" % int(side)), kg * 0.1, body, Transform3D(Basis.IDENTITY, Vector3(side * (wide.x * 0.5 + 0.35), -0.1, -0.3)), _mesh(s, Color(0.2, 0.2, 0.24)), [_shape(s)])
	var e := Vector3(0.7, 0.3, 0.3)
	var eye := add_part(&"eye", 40.0, body, Transform3D(Basis.IDENTITY, Vector3(0, wide.y * 0.5 + 0.2, -wide.z * 0.3)), _mesh(e, Color(1, 0.3, 0.1)), [_shape(e)])
	eye.weak = true
	eye.breaks = false


func _shape(s: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = s
	return b


func _mesh(s: Vector3, c: Color) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	m.material = mat
	return m


func _brain(_dt: float) -> void:
	thoughts += 1


func _move(dt: float) -> void:
	if flung:
		core.gravity_scale = 1.0
		return
	core.gravity_scale = 0.0
	var at := core.global_position
	var under := Phys.ray(self, at, at + Vector3.DOWN * 12.0, Layers.WORLD)
	var high: float = at.y - under.position.y - tall if not under.is_empty() else 1.0
	var want := (walk if can_act() else Vector3.ZERO) + Vector3.UP * clampf(-high * 8.0, -9.0, 4.0)
	core.linear_velocity += (want - core.linear_velocity).limit_length(22.0 * dt)
	core.angular_velocity *= exp(-6.0 * dt)
	core.angular_velocity += core.global_basis.y.cross(Vector3.UP) * 30.0 * dt
	if can_act() and face.is_finite():
		var l := core.global_transform.affine_inverse() * face
		core.angular_velocity.y += clampf(-atan2(l.x, -l.z) * 3.0, -1.5, 1.5) * 6.0 * dt


func trip(at: Vector3, dir: Vector3, power: float) -> void:
	trips += 1
	super.trip(at, dir, power)


## Off its feet, or just getting up.
func feet_off() -> bool:
	return react != null and react.feet.off()
