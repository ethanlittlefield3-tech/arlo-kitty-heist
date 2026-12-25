class_name FreePlay
extends Mode
## The block to yourself. The panel (Tab, View) calls in robots and drops things where you look,
## and bends the rules: nothing hurts, endless thrust, robots asleep, slow time, light gravity.
## The panel's look is ui/menu/; it draws `groups()` and says what was picked by `Menu.pick`.

const AIR: Array[StringName] = [&"kites", &"balloonist", &"hornet", &"magpie"]
const NAMES := {
	&"bulwark": "Bulwark", &"paver": "Paver", &"hive_truck": "Hive Truck", &"landlord": "Landlord",
	&"kites": "Kites", &"balloonist": "Balloonist", &"hornet": "Hornet", &"magpie": "Magpie",
}
const HIGH := {&"kites": 13.0, &"balloonist": 24.0, &"hornet": 15.0, &"magpie": 17.0}
const TOYS := {&"cars": "Cars", &"barrels": "Barrels", &"ball": "Iron ball", &"container": "Container", &"wall": "Brick wall", &"train": "Train"}
const RULES := {&"no_harm": "Nothing hurts", &"thrust": "Endless thrust", &"asleep": "Robots asleep", &"slow": "Slow time", &"light": "Light gravity"}

const NEAR := 11.0             ## Nothing comes down closer than this.
const FAR := 55.0
const DROP := 9.0              ## Metres things fall.
const MOST_TOYS := 90          ## The first ones go when there are more.

## The rules that are bent. They stay as they are when the block is built again.
static var bent := {}

var began := 0
var toys: Array[Node3D] = []

var _boss: Node3D

var _tune: ExoTune             ## the exo's own numbers, before the gravity was made light
var _space: RID
var _weight := 12.0

func start(_arg: StringName) -> void:
	began = Time.get_ticks_msec()
	Game.stage = &"freeplay"
	Sfx.music(&"calm")
	_space = exo.get_world_3d().space
	_weight = PhysicsServer3D.area_get_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	if Menu.has_signal(&"pick"):
		Menu.connect(&"pick", _on_pick)
	for id: StringName in RULES:
		if bent.get(id, false):
			_bend(id, true)
	for k in str(Game.args.get("spawn", "")).split(",", false):
		call_in(StringName(k), true)
	Hud.say("%s: robots and toys" % Controls.key(&"sandbox"), 6.0)

func stop() -> void:
	super()
	if _space.is_valid():
		PhysicsServer3D.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, _weight)

func _exit_tree() -> void:
	stop()

func panel() -> void:
	if not Menu.has_method(&"sandbox"):
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Menu.call(&"sandbox", groups())

## What the panel shows: what can be called in, what can be dropped, what can be bent.
## `every`: also the robots that have no scene yet.
static func groups(every := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Array in [["Robots", NAMES], ["Block", {&"clear": "Clear robots", &"again": "Build it again"}], ["Things", TOYS], ["Rules", RULES]]:
		var items: Array[Dictionary] = []
		for id: StringName in g[1]:
			if g[1] == NAMES and not every and not ResourceLoader.exists(Game.ROBOTS[id]):
				continue                          # not built yet
			var it := {"id": id, "title": g[1][id], "kind": &"switch" if g[1] == RULES else &"button"}
			if g[1] == RULES:
				it.on = bent.get(id, false)
			items.append(it)
		if not items.is_empty():
			out.append({"title": g[0], "items": items})
	return out

func _on_pick(id: StringName, on: bool) -> void:
	if RULES.has(id):
		_bend(id, on)
	elif id == &"clear":
		clear()
	elif id == &"again":
		if Menu.has_method(&"close"):
			Menu.call(&"close")
		Menu.emit_signal(&"reset_block")
	else:
		# Back to the block at once: it comes down where the player looks.
		if Menu.has_method(&"back"):
			Menu.call(&"back")
		if NAMES.has(id):
			call_in(id)
		else:
			drop(id)

# ---------------------------------------------------------------- robots

## Puts a robot where the player looks. `anywhere`: at the block's own spots instead.
func call_in(kind: StringName, anywhere := false) -> Node3D:
	var at := Vector3.INF
	if kind == &"landlord":
		if is_instance_valid(_boss) and not _boss.get(&"dead"):
			Hud.say("One at a time", 2.0)      # there is one place in the block that holds it
			return _boss
		at = Story.spot("boss")
	elif not anywhere:
		at = _air_spot(HIGH[kind]) if kind in AIR else _spot(3.2)
	if not at.is_finite():
		at = Story.spot("air" if kind in AIR else "ground")
	var r := Game.spawn(kind, at)
	if kind == &"landlord":
		_boss = r
	Fx.play(&"robot_alert", at + Vector3.UP * 2.0, 1.0)
	Sfx.ui(&"wave_start")
	return r

## They are gone with a puff; nobody gets the credit.
func clear() -> void:
	for r in Game.robots():
		Fx.play(&"robot_die_small", (r as Node3D).global_position + Vector3.UP * 1.5, 1.0)
		r.queue_free()

# ---------------------------------------------------------------- things

## Lets things fall where the player looks.
func drop(what: StringName) -> void:
	if what == &"train":
		var t := get_tree().get_first_node_in_group(&"train")
		if t and t.has_method(&"call_now"):
			t.call(&"call_now")
		return
	var at := _spot(2.6)
	if not at.is_finite():
		at = Story.spot("ground")
	var way := exo.global_position - at
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.BACK
	var side := way.cross(Vector3.UP)
	match what:
		&"cars":
			for i in 3:
				var kind: StringName = [&"sedan", &"hatch", &"pickup", &"van"][randi() % 4]
				var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, randf() * TAU), at + side * (i - 1) * 4.8 + Vector3.UP * (DROP + i * 2.4)), CarLook.COLORS[randi() % CarLook.COLORS.size()])
				_let_fall(c)
		&"barrels":
			for row in 4:
				for i in 4 - row:
					var fuel := (row == 0 and i == 1) or (row == 1 and i == 1) or row == 3
					_thing(&"fuel_barrel" if fuel else &"barrel", at + side * (i - (3 - row) * 0.5) * 0.74 + Vector3.UP * (0.1 + row * 0.94), 0.0)
		&"ball":
			_thing(&"iron_ball", at + Vector3.UP * DROP, 0.0)
		&"container":
			_thing([&"container_red", &"container_blue", &"container_ochre"][randi() % 3], at + Vector3.UP * DROP, atan2(side.x, side.z) + PI * 0.5)
		&"wall":
			var p := CityPlan.new()
			p.id = &"toy_wall"
			p.title = "The wall"
			p.xf = Transform3D(Basis.looking_at(-way, Vector3.UP), at)
			var low := PackedInt32Array()
			for i in 3:
				low.append(p.add(YardParts.wall(i == 1), Transform3D(Basis.IDENTITY, Vector3((i - 1) * YardParts.BAY, 0, 0)), CityPart.WALL))
			for i in 3:
				p.add(YardParts.wall(false), Transform3D(Basis.IDENTITY, Vector3((i - 1) * YardParts.BAY, 2.9, 0)), CityPart.WALL, 1, PackedInt32Array([low[i]]))
			p.measure()
			toys.append(Breakable.build(p, Game.home()))
			Fx.play(&"wall_break", at + Vector3.UP, 0.5, Vector3.UP)
	while toys.size() > MOST_TOYS:
		var old: Variant = toys.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()

func _thing(kind: StringName, at: Vector3, turn: float) -> void:
	_let_fall(CityThings.put(kind, Transform3D(Basis(Vector3.UP, turn), at), Game.home()))

func _let_fall(b: RigidBody3D) -> void:
	if b.get_parent() == null:
		Game.home().add_child(b)
	b.reset_physics_interpolation()
	b.sleeping = false
	b.linear_velocity = Vector3.DOWN * 3.0
	toys.append(b)

# ---------------------------------------------------------------- where

## The place on the ground the player looks at, with `room` metres free all round. INF: none.
func _spot(room: float) -> Vector3:
	var cam := exo.get(&"cam") as Camera3D
	if cam == null:
		return Vector3.INF
	var eye := cam.global_position
	var way := -cam.global_basis.z
	var flat := Vector3(way.x, 0, way.z)
	flat = flat.normalized() if flat.length() > 0.05 else -exo.global_basis.z
	var hit := Phys.ray(exo, eye, eye + way * FAR, Layers.WORLD)
	var far := FAR * 0.55
	if not hit.is_empty():
		far = Vector2(hit.position.x - eye.x, hit.position.z - eye.z).length() - (room if absf(hit.normal.y) < 0.5 else 0.0)
	far = clampf(far, NEAR, FAR)
	# There, or a little nearer, or to the side of it.
	for q: Vector2 in [Vector2(0, 0), Vector2(-4, 0), Vector2(0, 5), Vector2(0, -5), Vector2(-8, 4), Vector2(-8, -4), Vector2(6, 0), Vector2(0, 10), Vector2(0, -10)]:
		var p := eye + flat * maxf(far + q.x, NEAR) + flat.cross(Vector3.UP) * q.y
		var down := Phys.ray(exo, Vector3(p.x, eye.y + 1.0, p.z), Vector3(p.x, -2.0, p.z), Layers.WORLD)
		if down.is_empty() or (down.normal as Vector3).y < 0.8:
			continue
		if Phys.around(exo, (down.position as Vector3) + Vector3.UP * (room + 0.25), room, Layers.WORLD | Layers.ROBOTS, 1).is_empty():
			return down.position
	return Vector3.INF

## In the air before the player, so high over the ground, with nothing round it.
func _air_spot(high: float) -> Vector3:
	var cam := exo.get(&"cam") as Camera3D
	if cam == null:
		return Vector3.INF
	var flat := -cam.global_basis.z * Vector3(1, 0, 1)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
	for d: float in [32.0, 24.0, 42.0, 18.0]:
		for turn: float in [0.0, 0.4, -0.4, 0.9, -0.9]:
			var p := exo.global_position + flat.rotated(Vector3.UP, turn) * d
			p.y = maxf(exo.global_position.y + 4.0, high)
			if absf(p.x) < 108.0 and absf(p.z) < 108.0 and Phys.around(exo, p, 4.0, Layers.WORLD | Layers.ROBOTS, 1).is_empty():
				return p
	return Vector3.INF

# ---------------------------------------------------------------- rules

func _bend(id: StringName, on: bool) -> void:
	bent[id] = on
	match id:
		&"no_harm":
			exo.set(&"no_harm", on)
		&"light":
			PhysicsServer3D.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, _weight * 0.3 if on else _weight)
			for b in get_tree().get_nodes_in_group(&"loose"):
				if b is RigidBody3D and (b as RigidBody3D).sleeping and exo.global_position.distance_to((b as Node3D).global_position) < 40.0 and on:
					(b as RigidBody3D).apply_central_impulse(Vector3.UP * (b as RigidBody3D).mass * 1.2)
			if _tune == null:
				_tune = exo.get(&"tune")
			if on:
				var t := _tune.duplicate() as ExoTune
				t.gravity *= 0.42
				exo.set(&"tune", t)
			else:
				exo.set(&"tune", _tune)

func _process(_dt: float) -> void:
	if not is_instance_valid(exo):
		return
	if bent.get(&"slow", false):
		Game.slowmo(0.4, 0.12)
	if bent.get(&"thrust", false) and exo.get(&"charges") != null:
		exo.set(&"charges", float((exo.get(&"tune") as ExoTune).charges))
	if bent.get(&"asleep", false):
		for r in Game.robots():
			if r.get(&"stun_left") != null and not r.get(&"dead"):
				r.set(&"stun_left", maxf(r.get(&"stun_left"), 0.2))      # not `stun`: nothing hit it

func numbers() -> Dictionary:
	return {"seconds": (Time.get_ticks_msec() - began) / 1000.0, "robots": ways.beaten if ways else 0, "deaths": deaths}
