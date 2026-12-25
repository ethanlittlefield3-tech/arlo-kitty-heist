class_name Warm
extends Node3D
## Behind the loading cover: reads every scene the game can bring in later and draws each one
## once, so nothing is read from the disk and no shader is made while somebody plays.
##
##   await Warm.up(self)        flow/main.gd, with the city standing and the cover on
##
## Every robot in Game.ROBOTS is in it by itself. Something else that only appears during play
## (a wave, a burning car, a cable): give its script a static `warm_list() -> Array` of scenes,
## meshes, materials or nodes, and put the script's path in LISTS.
## `bash tests/speed/late.sh` says whether something was forgotten.

const LISTS: Array[String] = ["res://gadgets/kit.gd", "res://destruction/big/big_things.gd", "res://robots/common/robot.gd", "res://robots/finish/hands.gd", "res://city/inside/inside.gd", "res://fx/fx.gd",
	"res://ui/hud.gd", "res://ui/menu/wall.gd"]
const EXO := "res://exo/exo.tscn"
const HIGH_UP := Vector3(0, 90, 0)      ## Above the roofs, in the sun, nothing in between.
const PICTURES := 4                     ## Sparks and smoke are only seen some pictures after they begin.

static var _kept: Array[Resource] = []  # what is held is not read again
static var _paints := {}                # and a shader lives only as long as a material that uses it

static func up(under: Node) -> void:
	var w := Warm.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED     # nobody walks, falls or shoots in there
	under.add_child(w)
	await w._all()
	w.queue_free()
	await under.get_tree().process_frame

## Everything it reads: `Loading.ask` for it early, and it is there when its turn comes.
static func paths() -> Array:
	return [EXO] + Game.ROBOTS.values() + LISTS

func _all() -> void:
	var things: Array = []
	for p: String in paths():
		var s := await Loading.have(p)
		if s is PackedScene:
			_kept.append(s)
			things.append(s)
	for p in LISTS:
		if ResourceLoader.exists(p):
			var s := load(p) as GDScript
			if s and s.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "warm_list"):
				things.append_array(s.call(&"warm_list"))
	if Game.headless:
		return
	var city := Game.city as Node3D       # it would be drawn thirty times for nothing
	var shown := is_instance_valid(city) and city.visible
	if shown:
		city.hide()
	var had := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.global_position = HIGH_UP
	cam.rotation.x = -0.25
	var mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	var exo: Variant = Game.exo          # after starting over it is one that is gone already
	var flat := CanvasLayer.new()
	flat.layer = -100
	flat.add_child(Flat.new())
	add_child(flat)
	# Side by side, some more with each picture. The first start of a new version makes hundreds of
	# shaders here: all in one picture would stand still for eight seconds.
	var all: Array[Node] = []
	var each := 4
	var left := each
	for t: Variant in things:
		var n := _node(t)
		if n == null:
			continue
		add_child(n)
		if n is Node3D:
			(n as Node3D).global_position = HIGH_UP + Vector3(0, -8, -26)
		cam.make_current()
		all.append(n)
		Loading.go_on()
		left -= 1
		if left <= 0:
			var from := Time.get_ticks_msec()
			await get_tree().process_frame
			each = clampi(each * 2 if Time.get_ticks_msec() - from < 60 else each / 2, 1, 16)
			left = each
	for i in PICTURES:
		await get_tree().process_frame
	for n in all:
		if is_instance_valid(n):
			_keep(n)
			n.queue_free()
	await get_tree().process_frame
	if shown and is_instance_valid(city):
		city.show()
	Game.exo = exo if is_instance_valid(exo) else null
	AudioServer.set_bus_mute(0, mute)
	if is_instance_valid(had):
		had.make_current()

## Holds the paint of everything in `n`, also of what is hidden: with the last material its shader
## would go too, and be made again when the next one comes.
func _keep(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		_hold(g.material_override)
		_hold(g.material_overlay)
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
			for i in (n as MeshInstance3D).get_surface_override_material_count():
				_hold((n as MeshInstance3D).get_surface_override_material(i))
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		elif n is GPUParticles3D:
			_hold((n as GPUParticles3D).process_material)
			for i in (n as GPUParticles3D).draw_passes:
				_hold_mesh((n as GPUParticles3D).get_draw_pass_mesh(i))
		_hold_mesh(mesh)
	elif n is CanvasItem:
		_hold((n as CanvasItem).material)
	for c in n.get_children(true):
		_keep(c)

func _hold_mesh(m: Mesh) -> void:
	if m:
		for i in m.get_surface_count():
			_hold(m.surface_get_material(i))

func _hold(m: Material) -> void:
	while m and not _paints.has(m):
		_paints[m] = true
		m = m.next_pass

## Every way to draw something flat, once: each is a shader of its own the first time.
class Flat extends Control:
	func _draw() -> void:
		var c := Color(1, 1, 1, 0.01)
		var tri := PackedVector2Array([Vector2(2, 2), Vector2(9, 2), Vector2(5, 9)])
		draw_rect(Rect2(1, 1, 4, 4), c)
		draw_rect(Rect2(1, 1, 4, 4), c, false, 1.0)
		draw_rect(Rect2(1, 1, 4, 4), c, false)
		draw_line(Vector2(1, 1), Vector2(9, 9), c)
		draw_line(Vector2(1, 1), Vector2(9, 9), c, 2.0)
		draw_line(Vector2(1, 1), Vector2(9, 9), c, 2.0, true)
		draw_dashed_line(Vector2(1, 1), Vector2(9, 9), c, 2.0)
		draw_polyline(tri, c)
		draw_polyline(tri, c, 2.0)
		draw_polyline(tri, c, 2.0, true)
		draw_multiline(tri + tri.slice(0, 1), c)
		draw_multiline(tri + tri.slice(0, 1), c, 2.0)
		draw_arc(Vector2(5, 5), 3.0, 0.0, 3.0, 8, c)
		draw_arc(Vector2(5, 5), 3.0, 0.0, 3.0, 8, c, 2.0)
		draw_arc(Vector2(5, 5), 3.0, 0.0, 3.0, 8, c, 2.0, true)
		draw_circle(Vector2(5, 5), 3.0, c)
		draw_circle(Vector2(5, 5), 3.0, c, false, 1.0)
		draw_circle(Vector2(5, 5), 3.0, c, true, -1.0, true)
		draw_colored_polygon(tri, c)
		draw_polygon(tri, PackedColorArray([c, c, c]))
		draw_polygon(tri, PackedColorArray([c, c, c]), tri)
		for n in [1, 2, 3, 4]:
			var pts := PackedVector2Array([Vector2(2, 2), Vector2(9, 2), Vector2(9, 9), Vector2(2, 9)]).slice(0, n)
			var cols := PackedColorArray()
			cols.resize(n)
			cols.fill(c)
			draw_primitive(pts, cols, pts)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(2, 12), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
		draw_string_outline(f, Vector2(2, 12), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, c)
		var box := StyleBoxFlat.new()
		box.bg_color = c
		box.set_corner_radius_all(3)
		box.set_border_width_all(1)
		box.shadow_size = 2
		box.shadow_color = c
		draw_style_box(box, Rect2(1, 1, 12, 12))

func _node(t: Variant) -> Node:
	if t is PackedScene:
		return (t as PackedScene).instantiate()
	if t is Node:
		return t
	var mi := MeshInstance3D.new()
	if t is Mesh:
		mi.mesh = t
	elif t is Material:
		var ball := SphereMesh.new()
		ball.material = t
		mi.mesh = ball
	else:
		return null
	return mi
