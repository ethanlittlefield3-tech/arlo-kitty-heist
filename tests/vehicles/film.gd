extends Node3D
## The Paver or the Hive Truck in the yard or in the real city: filmed onto one sheet of pictures,
## or only told in words.
##   bash tests/vehicles/film.sh out.png --kind=paver --do=charge --cam=side --every=6 --count=12
##   godot --headless --path . --fixed-fps 60 res://tests/vehicles/film.tscn -- --kind=paver --city --secs=60
## --do=<what it does> is begun at time 0; --lead=<seconds before that>; --from=<seconds> first picture.
## --cam=side|front|back|top|low|eyes, or --cam=x,y,z with --look=x,y,z (from the robot, its own axes;
## --still leaves the camera where the robot was at time 0). --exo=x,y,z where the player stands,
## --run makes him run round it, --tour through the streets of the city. --size=640x360 --cols=4 --hull=300.
## --city --real --stand: the real exo stands still and takes it. Tells every hit and when it goes down.
## --seed=3 plays the same again.

const CAMS := {
	&"side": [Vector3(15, 4.5, -3), Vector3(0, 1.4, -1)],
	&"front": [Vector3(8, 3.6, -14), Vector3(0, 1.6, 0)],
	&"back": [Vector3(-8, 4.6, 13), Vector3(0, 1.8, 0)],
	&"top": [Vector3(6, 22, 8), Vector3(0, 0, -3)],
	&"low": [Vector3(5.5, 1.3, -9.5), Vector3(0, 1.7, 0)],
	&"high": [Vector3(11, 9, -11), Vector3(0, 1.0, 0)],
}

var a: Dictionary
var bot: Vehicle
var exo: Node3D
var cam: Camera3D
var clock := 0.0
var _at0 := Transform3D.IDENTITY
var _far := 0.0


func _ready() -> void:
	a = Game.args
	if a.has("seed"):
		seed(int(a.seed))
	if a.has("city"):
		add_child((load("res://city/city.tscn") as PackedScene).instantiate())
		exo = (load("res://exo/exo.tscn") as PackedScene).instantiate() if a.has("real") else (load("res://core/standins/dummy_exo.gd") as GDScript).new()
		add_child(exo)
	else:
		var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
		add_child(y)
		exo = y.exo
	await get_tree().physics_frame
	await get_tree().physics_frame
	var stand := Vector3(0, 0, 0)
	if a.has("city"):
		stand = (Game.city.call(&"spawn_point", StringName(str(a.get("point", "start")))) as Transform3D).origin
	if a.has("exo"):
		stand = _v(a.exo)
	exo.global_position = stand
	if &"no_harm" in exo:
		exo.set(&"no_harm", not a.has("stand"))
	if a.has("stand"):
		exo.connect(&"hurt", func(h: Hit) -> void:
			_took += 1
			print("          %5.2f takes %3.0f %s while it does %s, %.0f left" % [clock, h.amount, h.kind, bot.call(&"act_name") if is_instance_valid(bot) else &"-", exo.get(&"hull")]))
		exo.connect(&"died", func() -> void:
			print("DOWN after %.1f s and %d hits" % [clock, _took])
			_took = -1)
	var from := stand + Vector3(0, 0, -30)
	if a.has("city"):
		from = (Game.city.call(&"spawn_point", StringName(str(a.get("from_point", "ground_1")))) as Transform3D).origin
	if a.has("bot"):
		from = _v(a.bot)
	bot = Game.spawn(StringName(str(a.get("kind", "paver"))), from) as Vehicle
	bot.acted.connect(func(w: StringName) -> void: if a.has("log"): print("          %.2f %s" % [clock, w]))
	if a.has("log"):
		bot.hurt_taken.connect(func(h: Hit) -> void:
			if h.amount > 15.0:
				print("          %.2f hurt %.0f %s by %s via %s, hull %.0f, on %s" % [clock, h.amount, h.kind, h.by.name if is_instance_valid(h.by) else &"-", h.via.name if is_instance_valid(h.via) else &"-", bot.hull, bot.part_near(h.at).id]))
		bot.part_broken.connect(func(p: RobotPart) -> void: print("          %.2f lost %s" % [clock, p.id]))
		bot.react.ran_into.connect(func(_at: Vector3, _d: Vector3, t: bool) -> void: print("          %.2f ran into something, %s" % [clock, "through" if t else "stopped"]))
	if a.has("hull"):
		bot.hull = float(a.hull)
	cam = Camera3D.new()
	cam.fov = float(a.get("fov", "55"))
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	clock = -float(a.get("lead", "1.0"))
	if a.has("out"):
		await _film()
	else:
		await _tell()
	get_tree().quit()


func _physics_process(dt: float) -> void:
	if bot == null:
		return
	var was := clock
	clock += dt
	if a.has("run"):
		var t := clock * 0.7
		var mid := Vector3.ZERO if not a.has("exo") else _v(a.exo)
		exo.global_position = Vector3(mid.x + cos(t) * 9.0, exo.global_position.y, mid.z + sin(t) * 9.0)
	if a.has("tour"):
		_walk(dt)
	_mind_held()
	if was < 0.0 and clock >= 0.0 and is_instance_valid(bot):
		_at0 = Transform3D(Basis(Vector3.UP, bot.core.global_rotation.y), bot.core.global_position)
		if a.has("do"):
			_do(str(a.do))


var _stop := 0
var _legs := PackedVector3Array()
var _held := 0
var _ticks := 0
var _took := 0

## From one place of the city to the next, at 7 m/s.
func _walk(dt: float) -> void:
	var map := DriveMap.of(bot if is_instance_valid(bot) else self)
	if not map.ready_:
		return
	if _legs.is_empty():
		_stop = _stop % 6 + 1
		var to := (Game.city.call(&"spawn_point", StringName("ground_%d" % _stop)) as Transform3D).origin
		_legs = map.way(exo.global_position, to)
		return
	var p := exo.global_position
	var to := Vector3(_legs[0].x, p.y, _legs[0].z)
	if p.distance_to(to) < 0.5:
		_legs.remove_at(0)
		return
	var r := Phys.ray(self, p.move_toward(to, 7.0 * dt) + Vector3.UP * 3.0, p + Vector3.DOWN * 60.0, Layers.WORLD)
	exo.global_position = p.move_toward(to, 7.0 * dt)
	exo.global_position.y = (r.position as Vector3).y if not r.is_empty() else p.y
	if &"velocity" in exo:
		exo.set(&"velocity", Vector3.ZERO)


## How much of its time it stands there although it wants to go.
func _mind_held() -> void:
	if is_instance_valid(bot) and not bot.dead and bot.stun_left <= 0.0 and not bot.parked:
		_ticks += 1
		if absf(bot.gas) > 1.0 and absf(bot.pace_now) < 0.5 or not bot.can_act():
			_held += 1
			if a.has("log") and _held % 90 == 60:
				_what_holds_it()


## What touches it while it wants to go and can not: part, place on the robot, and what that is.
func _what_holds_it() -> void:
	var inv := bot.core.global_transform.affine_inverse()
	var said := PackedStringArray()
	for f in bot.feet:
		said.append("%s%s%.2f" % ["+" if f.touches else "-", "s" if is_instance_valid(f.on) and f.on is StaticBody3D else "r", f.gap])
	print("          %.2f held, gas %.1f turn %.1f, busy %s, feet %s" % [clock, bot.gas, bot.turn, bot.react.busy, " ".join(said)])
	for p in bot.parts:
		if p.loose:
			continue
		var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
		for i in st.get_contact_count():
			var b := st.get_contact_collider_object(i) as Node3D
			if b == null:
				continue
			var at := inv * st.get_contact_collider_position(i)
			var n := bot.core.global_basis.inverse() * st.get_contact_local_normal(i)
			var kg := (b as Debris).kg if b is Debris else (b as RigidBody3D).mass if b is RigidBody3D else 0.0
			var house: Variant = b.get(&"house")
			print("              %s at (%.1f %.1f %.1f) n (%.1f %.1f %.1f) by %s %s %.0f kg" % [p.id, at.x, at.y, at.z, n.x, n.y, n.z, b.name, (house as Object).get(&"name") if is_instance_valid(house) else "", kg])


func _do(what: String) -> void:
	match what:
		"die": bot.die(Hit.make(Hit.PILE, 100.0, bot.center(), Vector3.FORWARD, exo))
		"stun": bot.stun(2.5)
		"guard":
			# Its blow is caught on the plate.
			bot.call(&"begin_wave" if bot is Paver else &"begin_ram")
			await get_tree().create_timer(1.0 if bot is Paver else 1.6).timeout
			bot.open_up(1.6, &"guard")
		"track": bot.part(&"track_l").break_off(-bot.core.global_basis.x * 9000.0)
		"tracks":
			for id: StringName in [&"track_l", &"track_r"]:
				bot.part(id).break_off(bot.core.global_basis.x * (-9000.0 if id == &"track_l" else 9000.0))
			bot.idle = false
		"jack":
			bot.call(&"begin_unload")
			await get_tree().create_timer(1.6).timeout
			bot.part(&"jack_l").break_off(-bot.core.global_basis.x * 500.0)
		"flip": bot.core.push(Vector3(1, 0.9, 0) * bot.core.mass * 9.0, bot.center() + Vector3.UP * 1.6)
		_: bot.call(&"begin_" + StringName(what))


func _tell() -> void:
	for i in int(float(a.get("secs", "60")) * 60.0):
		await get_tree().physics_frame
		if i % int(a.get("each", "60")) == 0:
			if not is_instance_valid(bot) or bot.dead or _took < 0:
				print("gone")
				break
			var p := bot.core.global_position
			print("%6.1f %-8s at %6.1f %5.1f %6.1f  %4.1f m/s  turn %5.2f  far %5.1f  hull %4.0f  stun %.1f  feet %d  up %.2f  press %.1f stuck %.1f %s" % [clock, bot.call(&"act_name"), p.x, p.y, p.z, bot.pace_now, bot.wheel, bot.far(exo.global_position), bot.hull, bot.stun_left, bot.stands_on, bot.core.global_basis.y.y, bot.react.pressed(), bot._stuck, bot.react.with])
	if a.has("tour") or a.has("stand"):
		print("held up %.0f%% of the time, loose %d, slabs %s" % [100.0 * _held / maxf(_ticks, 1.0), Wreck.live.size(), bot.get(&"walls").slabs.size() if is_instance_valid(bot) and bot.get(&"walls") else 0])


func _place_cam() -> void:
	var k := StringName(str(a.get("cam", "side")))
	var spot: Array = CAMS.get(k, [])
	if k == &"eyes":
		cam.global_position = exo.global_position + Vector3.UP * 2.12
		cam.look_at(bot.core.global_position + Vector3.DOWN * 0.3 if is_instance_valid(bot) and is_instance_valid(bot.core) else _at0.origin)
		return
	if spot.is_empty():
		spot = [_v(str(k)), _v(str(a.get("look", "0,1,0")))]
	var on := _at0
	if not a.has("still") and is_instance_valid(bot) and is_instance_valid(bot.core):
		on = Transform3D(Basis(Vector3.UP, bot.core.global_rotation.y), bot.core.global_position)
	on.origin.y = 0.0
	cam.global_position = on * (spot[0] as Vector3)
	cam.look_at(on * (spot[1] as Vector3))


func _film() -> void:
	RenderingServer.render_loop_enabled = false
	var next := float(a.get("from", "0"))
	var every := int(a.get("every", "6"))
	var count := int(a.get("count", "12"))
	var cols := int(a.get("cols", "4"))
	var shots: Array[Image] = []
	while shots.size() < count:
		await get_tree().process_frame
		if clock + 0.0001 < next:
			continue
		next += every / 60.0
		_place_cam()
		RenderingServer.render_loop_enabled = true
		if shots.is_empty():
			# The first picture builds its shaders and shadows.
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			_place_cam()
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		shots.append(get_viewport().get_texture().get_image())
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var sheet := Image.create(w * mini(cols, count), h * ceili(count / float(cols)), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(w * (i % cols), h * (i / cols)))
	sheet.save_png(str(a.out))
	print("saved ", a.out)


func _v(t: Variant) -> Vector3:
	var p := str(t).split_floats(",")
	return Vector3(p[0], p[1], p[2])
