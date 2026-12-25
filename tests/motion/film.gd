extends Node3D
## Films a move from inside the suit and lays the pictures out on one sheet, so motion can be
## judged on a machine that draws a frame a second.
##   bash tests/motion/film.sh jab jab.png --from=0.0 --every=2 --count=12
## `every` is in frames (60 a second). `--curve=file.csv` writes what the eye and the hands do in
## every frame. `--size=640x360`, `--cols=4`.

const GRID := """
shader_type spatial;
uniform vec3 tint : source_color = vec3(0.42, 0.41, 0.4);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = abs(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
	vec2 p = n.y > 0.6 ? w.xz : (n.x > n.z ? w.zy : w.xy);
	vec2 d = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - clamp(min(d.x, d.y), 0.0, 1.0);
	vec2 c = floor(p);
	float check = mod(c.x + c.y, 2.0);
	ALBEDO = tint * mix(0.86, 1.0, check) * mix(1.0, 0.55, line);
	ROUGHNESS = 0.9;
}
"""

var exo: Exo
var yard: Node3D
var take := ""
var clock := 0.0
var keys := {}                      ## action -> array of [from, to]
var move := func(_t: float) -> Vector2: return Vector2.ZERO
var turn := func(_t: float) -> Vector2: return Vector2.ZERO   ## radians a second
var events: Array = []              ## [time, Callable]
var lead := 0.5                     ## seconds before time 0, so everything has settled

func _ready() -> void:
	var a: Dictionary = Game.args
	take = str(a.get("take", "idle"))
	yard = (load("res://core/standins/yard.gd") as GDScript).new()
	yard.set(&"with_exo", false)
	add_child(yard)
	_grid(yard)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	Takes.new().call("take_" + take, self)
	yard.add_child(exo)
	exo.eye.yaw = float(a.get("yaw", exo.get_meta(&"yaw", 0.0)))
	exo.eye.pitch = float(a.get("pitch", exo.get_meta(&"pitch", 0.0)))
	exo.brain = _drive
	clock = -lead
	if a.has("shake"):
		exo.eye.set(&"_feel", float(a.shake))
	if a.has("bare"):                       # without the arms, to see what is behind them
		exo.arms.r.visible = false
		exo.arms.l.visible = false
	await _film(a)

func _drive(i: ExoInput, dt: float) -> void:
	clock += dt
	i.clear()
	i.move = move.call(clock)
	i.turn = turn.call(clock) * dt
	for what: StringName in keys:
		for span: Array in keys[what]:
			if clock >= span[0] and clock < span[1]:
				i.set(what, true)
	for e: Array in events:
		if e.size() == 2 and clock >= e[0]:
			e.append(true)
			(e[1] as Callable).call()

func press(what: StringName, from: float, to: float) -> void:
	if not keys.has(what):
		keys[what] = []
	keys[what].append([from, to])

func at(when: float, what: Callable) -> void:
	events.append([when, what])

func _film(a: Dictionary) -> void:
	RenderingServer.render_loop_enabled = false
	var from := float(a.get("from", "0"))
	var every := int(a.get("every", "3"))
	var count := int(a.get("count", "12"))
	var cols := int(a.get("cols", "4"))
	var shots: Array[Image] = []
	var curve := PackedStringArray()
	var next := from
	while shots.size() < count:
		await get_tree().process_frame
		if a.has("curve"):
			curve.append(_row())
		if clock + 0.0001 < next:
			continue
		next += every / 60.0
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		shots.append(get_viewport().get_texture().get_image())
	if a.has("curve"):
		var f := FileAccess.open(str(a.curve), FileAccess.WRITE)
		f.store_string("t,cam_x,cam_y,cam_z,pitch,yaw,roll,fov,rx,ry,rz,lx,ly,lz\n" + "\n".join(curve))
		f.close()
	if not shots.is_empty() and a.has("out"):
		var w := shots[0].get_width()
		var h := shots[0].get_height()
		var sheet := Image.create(w * cols, h * ceili(count / float(cols)), false, shots[0].get_format())
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(w * (i % cols), h * (i / cols)))
		sheet.save_png(str(a.out))
		print("saved ", a.out)
	get_tree().quit()

## Where the eye and the hands are against where a camera with no life in it would be.
func _row() -> String:
	var k := Engine.get_physics_interpolation_fraction()
	var plain := Transform3D(exo.eye.basis_now(), exo.feet_was.lerp(exo.feet_now, k) + Vector3.UP * exo.tune.eye)
	var d := plain.affine_inverse() * exo.cam.global_transform
	var e := d.basis.get_euler()
	var r := exo.hand_r.position
	var l := exo.hand_l.position
	return "%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f" % [clock, d.origin.x, d.origin.y, d.origin.z,
		e.x, e.y, e.z, exo.cam.fov, r.x, r.y, r.z, l.x, l.y, l.z]

# --- things to touch --------------------------------------------------------

static var _paint := {}

static func grid(tint: Color) -> ShaderMaterial:
	if not _paint.has(tint):
		var s := Shader.new()
		s.code = GRID
		var m := ShaderMaterial.new()
		m.shader = s
		m.set_shader_parameter(&"tint", tint)
		_paint[tint] = m
	return _paint[tint]

func _grid(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = grid(Color(0.36, 0.35, 0.35))
		_grid(c)

func block(at_: Vector3, size: Vector3, tint := Color(0.62, 0.6, 0.57)) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	b.set_meta(&"surface", &"concrete")
	_dress(b, size, tint)
	b.position = at_
	yard.add_child(b)
	return b

func crate(at_: Vector3, size: Vector3, kg: float, tint := Color(0.5, 0.2, 0.12)) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	b.set_meta(&"surface", &"metal")
	_dress(b, size, tint)
	b.position = at_
	yard.add_child(b)
	return b

func _dress(b: Node3D, size: Vector3, tint: Color) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = grid(tint)
	b.add_child(m)

func robot(at_: Vector3) -> Node3D:
	var r: Node3D = (load("res://core/standins/dummy_robot.gd") as GDScript).new()
	r.position = at_
	yard.add_child(r)
	return r

func hit(points: float, from: Vector3, push := 0.0) -> void:
	exo.take_hit(Hit.make(Hit.SHOT, points, exo.chest(), exo.chest() - from, null, null, push))
