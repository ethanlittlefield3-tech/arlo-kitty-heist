extends Node3D
## Not a test: drives the real exo through the real city by script and takes pictures on the way.
##   bash tests/exo/drive.sh <course> /tmp/out [--size=960x540]
## Between the pictures nothing is drawn, so it is quick also on a machine with no graphics card.

var exo: Exo
var want := ExoInput.new()
var city: Node3D
var out := "/tmp/drive"
var pics := 0
var log_every := 0

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a: Dictionary = Game.args
	out = str(a.get("out", out))
	DirAccess.make_dir_recursive_absolute(out)
	Game.arena = self
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	add_child(city)
	for i in 6:
		await get_tree().process_frame
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.transform = city.call(&"spawn_point", StringName(str(a.get("from", "start"))))
	add_child(exo)
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		for p: StringName in [&"move", &"jump", &"thrust", &"grapple", &"pile", &"plate", &"turn"]:
			i.set(p, want.get(p))
	await ticks(30)
	var course := (load("res://tests/exo/courses/%s.gd" % str(a.get("course", "tour"))) as GDScript).new() as Node
	course.set(&"d", self)
	add_child(course)
	await course.call(&"run")
	say("done")
	get_tree().quit()

func say(what: String) -> void:
	print("DRIVE %6.2f  %-34s at %s  v %.1f  %s" % [Engine.get_physics_frames() / 60.0, what, str(exo.global_position.snapped(Vector3.ONE * 0.1)), exo.velocity.length(), "foot" if exo.on_foot else "air"])

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func tap(what: StringName, n := 2) -> void:
	want.set(what, true)
	await ticks(n)
	want.set(what, false)

func look_at_point(p: Vector3) -> void:
	var v := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-v.x, -v.z)
	exo.eye.pitch = asin(clampf(v.y, -1.0, 1.0))

func look(yaw_deg: float, pitch_deg := 0.0) -> void:
	exo.eye.yaw = deg_to_rad(yaw_deg)
	exo.eye.pitch = deg_to_rad(pitch_deg)

## Turns the head over some ticks, the way a hand would.
func turn(yaw_deg: float, pitch_deg: float, n: int) -> void:
	var y := exo.eye.yaw
	var p := exo.eye.pitch
	var to := y + wrapf(deg_to_rad(yaw_deg) - y, -PI, PI)
	for i in n:
		var k := smoothstep(0.0, 1.0, float(i + 1) / n)
		exo.eye.yaw = lerpf(y, to, k)
		exo.eye.pitch = lerpf(p, deg_to_rad(pitch_deg), k)
		await ticks(1)

func until(f: Callable, most := 300) -> int:
	for i in most:
		await ticks(1)
		if f.call():
			return i + 1
	return -1

func snap(name: String) -> void:
	say("picture " + name)
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out, pics, name], 0.9)
	pics += 1
	RenderingServer.render_loop_enabled = false
