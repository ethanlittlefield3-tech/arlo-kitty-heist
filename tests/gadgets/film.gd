extends PlayRun
## Pictures of the gadgets in the real game: the exo in the city, its real buttons, and at set
## moments a picture through its own eye (`-eye`) or from beside it (`-side`).
##   bash tests/gadgets/film.sh palm puck       (each act in a Godot of its own)

const BUTTONS: Array[StringName] = [&"tether", &"puck", &"resonator", &"palm", &"plate", &"guard", &"pile", &"grapple"]

var act := ""
var n := 0
var cam: Camera3D
var home := Vector3.ZERO
## Which way the act plays: into the picture.
var ahead := Vector3.FORWARD


## --studio: a small place that stands at once, for close pictures (studio.gd).
func scene() -> String:
	return "res://tests/gadgets/studio.tscn" if Game.args.has("studio") else super()


func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().current_scene.add_child(cam)
	await wait(0.6)
	for a in str(Game.args.get("act", "palm")).split(","):
		act = a
		n = 0
		if not has_method(&"act_" + a):
			note("no such act: " + a)
			continue
		await call(&"act_" + a)
		for b in BUTTONS:
			Input.action_release(b)
		await wait(0.5)


# --- the hands of it ----------------------------------------------------------

func stand(at: Vector3, look_at_: Vector3) -> void:
	home = at
	put(at, 0.0)
	await ticks(3)
	ahead = ((look_at_ - at) * Vector3(1, 0, 1)).normalized()
	look(look_at_)
	await ticks(12)


func look(at: Vector3) -> void:
	var eye: Vector3 = Game.exo.eye.eye_now()
	var d := (at - eye).normalized()
	Game.exo.eye.yaw = atan2(-d.x, -d.z)
	Game.exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))


func hold(what: StringName, down := true) -> void:
	for a: StringName in ([&"plate", &"palm", &"guard"] if what == &"guard" else [what]):
		if down:
			Input.action_press(a)
		else:
			Input.action_release(a)


func click(what: StringName) -> void:
	hold(what)
	await ticks(3)
	hold(what, false)
	await ticks(1)


func eye(name_of: String) -> void:
	var c := get_viewport().get_camera_3d()
	if c == cam:
		cam.clear_current()
		var own := Game.exo.find_children("*", "Camera3D", true, false)
		if not own.is_empty():
			(own[0] as Camera3D).make_current()
	await shot("%s-%d-%s-eye" % [act, n, name_of])
	n += 1


## From beside the exo: `right`, `up`, `back` metres off, looking at a spot `front` metres ahead.
func side(name_of: String, right := 5.0, up := 2.5, back := 3.0, front := 8.0, high := 1.5) -> void:
	var r := ahead.cross(Vector3.UP)
	var at: Vector3 = Game.exo.global_position
	cam.global_position = at + r * right + Vector3.UP * up - ahead * back
	cam.look_at(at + ahead * front + Vector3.UP * high)
	cam.make_current()
	await shot("%s-%d-%s-side" % [act, n, name_of])
	n += 1
	cam.clear_current()
	for c in Game.exo.find_children("*", "Camera3D", true, false):
		(c as Camera3D).make_current()
		break


## Close to a thing, from the exo's side of it.
func near(name_of: String, at: Vector3, away := 2.5, turn := 0.6, up := 0.5) -> void:
	var from: Vector3 = (Game.exo.global_position - at) * Vector3(1, 0, 1)
	from = from.normalized().rotated(Vector3.UP, turn) * away + Vector3.UP * up
	cam.global_position = at + from
	cam.look_at(at)
	cam.make_current()
	await shot("%s-%d-%s-near" % [act, n, name_of])
	n += 1
	cam.clear_current()
	for c in Game.exo.find_children("*", "Camera3D", true, false):
		(c as Camera3D).make_current()
		break


func car(at: Vector3, turn := 0.0, kind := &"sedan") -> BigCar:
	var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, turn), at))
	Game.arena.add_child(c)
	return c


# --- the acts -------------------------------------------------------------------

## A car taken with the hook, wound over the head and let go into the Exchange.
func act_ball() -> void:
	await stand(Vector3(0, 0.1, 14), Vector3(0, 6, -16))
	var c := car(Vector3(-5, 0.1, 4), 0.7)
	await ticks(20)
	look(c.global_position + Vector3.UP * 0.8)
	hold(&"grapple")
	await wait(0.25)
	await eye("bite")
	look(Vector3(0, 7, -16))
	await wait(0.5)
	hold(&"pile")
	await wait(0.9)
	await eye("whirl")
	await side("whirl", 9.0, 3.5, 6.0, 0.0, 3.0)
	await wait(1.2)
	hold(&"pile", false)
	await wait(0.25)
	hold(&"grapple", false)
	await wait(0.3)
	await eye("flies")
	await wait(0.7)
	await eye("hits")


func act_tether() -> void:
	await stand(Vector3(3, 0.1, 6), Vector3(0, 3, -16))
	var c := car(Vector3(-4, 0.1, -4), 0.4)
	await ticks(20)
	look(c.global_position + Vector3.UP * 0.8)
	await click(&"tether")
	await ticks(4)
	await eye("flies")
	look(Vector3(0, 4.0, -15.2))
	await click(&"tether")
	await wait(0.4)
	await eye("reels")
	await near("clamp", c.global_position + Vector3.UP * 0.8, 3.2, 0.9, 1.0)
	await side("reels", 7.0, 3.0, 2.0, 12.0, 2.0)
	await wait(0.7)
	await eye("home")


func act_puck() -> void:
	await stand(Vector3(0, 0.1, 6), Vector3(0, 2, -16))
	for i in 3:
		CityThings.put([&"barrel", &"brick_block", &"barrier"][i], Transform3D(Basis.IDENTITY, Vector3(-4 + 4 * i, 0.4, -7)), Game.arena)
	var c := car(Vector3(5, 0.1, -9), 1.1)
	await ticks(20)
	look(Vector3(0, 1.2, -9))
	await click(&"puck")
	await ticks(8)
	await eye("flies")
	await wait(0.7)
	await eye("pulls")
	await side("pulls", 8.0, 3.0, -2.0, 14.0, 2.5)
	var p := _puck()
	if p:
		await near("puck", p.global_position, 2.2, 0.5, 0.5)
	await wait(1.0)
	await eye("lump")
	await click(&"puck")
	await ticks(8)
	await eye("burst")
	if is_instance_valid(c):
		c.queue_free()


func _puck() -> Node3D:
	var b: Object = Game.exo.belt
	for g: Variant in b.puck.get(&"out") if b.puck.get(&"out") is Array else []:
		if g is Node3D:
			return g
	return null


func act_fork() -> void:
	await stand(Vector3(0, 0.1, -6), Vector3(0, 3, -15.3))
	look(Vector3(0, 2.6, -15.3))
	await click(&"resonator")
	await wait(0.35)
	await eye("bites")
	await near("fork", Vector3(0, 2.6, -15.1), 2.4, 0.8, 0.4)
	await wait(1.4)
	await eye("hums")
	await wait(1.4)
	await eye("falls")


func act_palm() -> void:
	await stand(Vector3(-3.5, 0.1, -7), Vector3(-3.5, 2.5, -15.3))
	look(Vector3(-3.5, 2.5, -15.3))
	hold(&"guard")
	await wait(0.35)
	await eye("pulls")
	await wait(0.9)
	await eye("holds")
	await side("holds", 4.0, 2.2, -4.0, 0.0, 1.6)
	look(Vector3(6, 5, -15))
	await wait(0.2)
	await click(&"pile")
	await ticks(6)
	await eye("throws")
	hold(&"guard", false)


## Rubble in the street, taken up and thrown.
func act_street() -> void:
	await stand(Vector3(0, 0.1, 8), Vector3(0, 1.2, -2))
	for i in 6:
		CityThings.put([&"barrel", &"brick_block", &"bricks", &"pipe", &"barrel", &"drum"][i], Transform3D(Basis.IDENTITY, Vector3(-3 + 1.2 * i, 0.4, -1 - (i % 3))), Game.arena)
	await ticks(30)
	look(Vector3(0, 0.6, -2))
	hold(&"guard")
	await wait(0.3)
	await eye("pulls")
	await wait(0.8)
	await eye("holds")
	await side("holds", 3.5, 2.2, -5.0, 0.0, 1.6)
	look(Vector3(0, 4, -16))
	await wait(0.2)
	await click(&"pile")
	await ticks(5)
	await eye("throws")
	hold(&"guard", false)


## The load that hangs from the crane, taken with the hook, whirled and let go at a robot.
func act_crane() -> void:
	var c := get_tree().current_scene.find_children("*", "BigCrane", true, false)[0] as BigCrane
	c.motor = false
	var load_ := func() -> Vector3: return c.hung.global_transform * c.hung.center_of_mass
	var at: Vector3 = load_.call()
	await stand(Vector3(at.x, 0.1, at.z + 15.0), at)
	var r := Game.spawn(&"bulwark", Vector3(at.x + 2.0, 0.2, at.z - 22.0))
	await wait(0.5)
	look(load_.call())
	await eye("there")
	hold(&"grapple")
	await wait(1.1)
	await eye("comes")
	hold(&"pile")
	await wait(1.3)
	look(GadgetKit.middle(r))
	await eye("whirl")
	await side("whirl", 14.0, 4.0, 8.0, 0.0, 3.0)
	hold(&"pile", false)
	await ticks(10)
	await eye("flies")
	for i in 3:
		await ticks(14)
		if is_instance_valid(r):
			look(GadgetKit.middle(r))
		await eye("hits")
	hold(&"grapple", false)


## A car whirled over the head and thrown at a Bulwark across the street.
func act_fight() -> void:
	await stand(Vector3(0, 0.1, 16), Vector3(0, 2, -12))
	var c := car(Vector3(-4, 0.1, 6), 0.7)
	var r := Game.spawn(&"bulwark", Vector3(3, 0.2, -12))
	await wait(0.4)
	look(c.global_position + Vector3.UP * 0.8)
	hold(&"grapple")
	await wait(0.6)
	hold(&"pile")
	look(GadgetKit.middle(r))
	await wait(1.1)
	for i in 4:
		look(GadgetKit.middle(r))
		await ticks(7)
		await eye("whirl")
	hold(&"pile", false)
	for i in 5:
		await ticks(6)
		await eye("flies")
	hold(&"grapple", false)


## A robot tied to a pillar, a puck on it, a fork in it: what one sees of it.
func act_tie() -> void:
	await stand(Vector3(0, 0.1, 6), Vector3(0, 2, -12))
	var r := Game.spawn(&"bulwark", Vector3(-3, 0.2, -8))
	await wait(0.4)
	look(GadgetKit.middle(r))
	await click(&"tether")
	await ticks(8)
	look(Vector3(7, 3.0, -15.3))
	await click(&"tether")
	await wait(0.3)
	look(Vector3(1, 2.2, -12))
	await eye("reels")
	await wait(0.8)
	await eye("tied")
	if is_instance_valid(r):
		look(GadgetKit.middle(r))
		await click(&"puck")
		await wait(0.6)
		await eye("puck")
		look(GadgetKit.middle(r) if is_instance_valid(r) else Vector3(0, 2, -12))
		await click(&"resonator")
		await wait(0.8)
		await eye("fork")
		await side("all", 6.0, 3.0, 0.0, 12.0, 2.0)


# --- close up, in the studio (--studio) -------------------------------------------

func act_cables() -> void:
	await stand(Vector3(0, 0.1, 4), Vector3(0, 1.5, -10))
	var c := car(Vector3(-2.6, 0.1, -5), 0.5)
	var d := car(Vector3(4.4, 0.1, -9), 1.9, &"taxi")
	await ticks(15)
	look(c.global_position + Vector3.UP * 0.9)
	await click(&"tether")
	await ticks(3)
	await eye("flies")
	look(d.global_position + Vector3.UP * 0.9)
	await click(&"tether")
	await ticks(14)
	await eye("tied")
	await near("clamp", c.global_position + Vector3.UP * 0.9, 3.0, -0.7, 0.8)
	await wait(0.6)
	await eye("meet")


func act_hook() -> void:
	await stand(Vector3(0, 0.1, 6), Vector3(0, 1.5, -10))
	var c := car(Vector3(-2.6, 0.1, -9), 0.5)
	await ticks(15)
	look(c.global_position + Vector3.UP * 0.8)
	hold(&"grapple")
	await wait(0.22)
	await eye("bite")
	look(Vector3(0, 2.6, -14))
	await wait(1.0)
	await eye("hangs")
	await side("hangs", 7.0, 2.5, 1.0, 4.0, 1.5)
	hold(&"pile")
	for i in 5:
		await ticks(9)
		await eye("whirl")
	hold(&"pile", false)
	hold(&"grapple", false)


## The puck in the middle of loose things: how it pulls, and how it flips.
func act_pull() -> void:
	await stand(Vector3(0, 0.1, 4), Vector3(0, 1.5, -10))
	var kinds: Array[StringName] = [&"barrel", &"brick_block", &"drum", &"barrel", &"bricks", &"crate", &"brick_block"]
	for i in kinds.size():
		CityThings.put(kinds[i], Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(-5 + 1.7 * i, 0.5, -6 - (i % 3) * 1.6)), Game.arena)
	await ticks(20)
	look(Vector3(0, 0.1, -7.5))
	await click(&"puck")
	await ticks(8)
	await eye("flies")
	await wait(0.35)
	await eye("pulls")
	await wait(0.6)
	await eye("lump")
	await near("puck", _puck_at(), 4.0, 0.7, 1.2)
	await wait(0.5)
	look(Vector3(0, 1.5, -7.5))
	await ticks(2)
	hold(&"puck")
	await ticks(2)
	await eye("bursts")
	await eye("bursts")
	hold(&"puck", false)
	await ticks(4)
	await eye("bursts")


func _puck_at() -> Vector3:
	return Game.exo.belt.puck.at


func act_hum() -> void:
	await stand(Vector3(0, 0.1, -4), Vector3(0, 1.5, -10))
	await ticks(10)
	look(Vector3(0, 3.0, -13.6))
	await click(&"resonator")
	await wait(0.5)
	await eye("hums")
	await near("fork", Vector3(0, 2.9, -13.5), 2.2, 0.8, 0.5)
	await wait(0.6)
	await eye("hums")
	look(Vector3(2.2, 0.0, -9))
	await click(&"resonator")
	await wait(0.6)
	await eye("street")
	await side("street", 5.0, 2.5, -1.0, 7.0, 1.0)


func act_magnet() -> void:
	await stand(Vector3(0, 0.1, 2), Vector3(0, 1.5, -10))
	var kinds: Array[StringName] = [&"barrel", &"brick_block", &"brick_block", &"barrel", &"bricks", &"brick_block"]
	for i in kinds.size():
		CityThings.put(kinds[i], Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(-3 + 1.2 * i, 0.5, -4 - (i % 3) * 1.4)), Game.arena)
	await ticks(20)
	look(Vector3(0, 0.8, -5.5))
	hold(&"guard")
	await ticks(9)
	await eye("comes")
	await wait(0.8)
	look(Vector3(0, 1.8, -8))
	await wait(0.3)
	await eye("holds")
	await side("holds", 4.0, 2.2, -6.0, 0.0, 1.5)
	look(Vector3(0, 4, -18))
	await wait(0.2)
	hold(&"guard", false)
	await ticks(5)
	await eye("throws")
