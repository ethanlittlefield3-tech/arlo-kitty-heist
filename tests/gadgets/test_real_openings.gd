extends GadgetReal
## Tied, dazed, jammed: every robot of the game stands open for a moment when a gadget has thrown it
## out of step, and that is long enough to run there and strike.

const FLIES: Array[StringName] = [&"hornet", &"kites", &"balloonist", &"magpie"]
const ALL: Array[StringName] = [&"paver", &"hive_truck", &"landlord", &"hornet", &"kites", &"balloonist", &"magpie"]


func run() -> void:
	for kind in ALL:
		await _tied(kind)
	for kind in ALL:
		if kind != &"magpie":                      # that one snatches the puck and is off with it
			await _dazed(kind)
	for kind: StringName in [&"paver", &"hive_truck", &"landlord", &"balloonist"]:
		await _jammed(kind)
	await _time_enough()


## A robot in an empty yard, hard to kill, with a tower to its side. It has no eye for the player.
func _robot(kind: StringName) -> Robot:
	await start()
	exo.set(&"no_harm", true)
	_tower(Vector3(17, 15, -22), Vector3(2, 30, 14))
	var at := Vector3(0, 11.0 if kind in FLIES else 0.0, -30.0 if kind == &"landlord" else -22.0)
	var r := Game.spawn(kind, at) as Robot
	r.set_target(null)
	r.max_hull = 9000.0
	r.hull = 9000.0
	await ticks(40)
	return r


func _hear(r: Robot) -> Array:
	var said: Array = []
	r.opened.connect(func(why: StringName, seconds: float) -> void: said.append([why, seconds]))
	return said


## By whatever name: some robots stumble over a cable by themselves, and call it something else.
func _opened(said: Array) -> bool:
	return not said.is_empty() and said[0][1] >= 1.2 and said[0][1] <= 2.5


func _tower(at: Vector3, size: Vector3) -> StaticBody3D:
	var s := StaticBody3D.new()
	s.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	s.add_child(c)
	s.position = at
	place.add_child(s)
	return s


## Its body, as seen from here: a door or the Paver's roller has its own answer to a cable.
func _body(r: Robot) -> Vector3:
	var eye := exo.eye.eye_now()
	for up: float in [0.0, 0.8, 1.6, 2.4, 3.2]:
		for side: float in [0.0, -1.2, 1.2]:
			var at := r.center() + Vector3(side, up, 0)
			var hit := Phys.ray(exo, eye, eye + (at - eye) * 1.4, Layers.ROBOTS)
			var part := hit.get("collider") as RobotPart
			if part and not part.id in Tether.OWN_WAY:
				return hit.position
	return r.center()


func _tie_to_the_tower(r: Robot) -> void:
	look(_body(r))
	await click(&"tether")
	await ticks(6)
	look(Vector3(16, 8, -20))
	await click(&"tether")


func _tied(kind: StringName) -> void:
	var r := await _robot(kind)
	var said := _hear(r)
	await _tie_to_the_tower(r)
	await ticks(75)
	check(_opened(said), "%s: tied to a tower it is open (%s)" % [r.hud_name, said])
	await all_done()


## The puck set on it by hand: a fast flyer is not to be hit twice the same way.
func _dazed(kind: StringName) -> void:
	var r := await _robot(kind)
	var said := _hear(r)
	belt.puck._throw()
	belt.puck._settle(Grip.on(r.core, r.center() + Vector3(0, 0, 1.0), Vector3.BACK), Vector3.BACK)
	await ticks(60)
	await click(&"puck")
	check(_opened(said), "%s: flipped off by the puck it is open (%s)" % [r.hud_name, said])
	await all_done()


## (The Hornet rolls a fork off, the Magpie and a kite do not outlive one.)
func _jammed(kind: StringName) -> void:
	var r := await _robot(kind)
	r.react.arms = 0.0
	var said := _hear(r)
	look(r.center())
	await click(&"resonator")
	await ticks(340)
	check(_opened(said), "%s: shaken by the fork it is open (%s)" % [r.hud_name, said])
	await all_done()


## From across the street: tie it up, see it stand open, charge and go.
func _time_enough() -> void:
	var r := await _robot(&"paver")
	var blows: Array[Hit] = []
	r.hurt_taken.connect(func(h: Hit) -> void: if h.kind == Hit.PILE: blows.append(h))
	await _tie_to_the_tower(r)
	var t := 0
	while not r.is_open() and t < 60:
		await ticks(1)
		t += 1
	await ticks(18)                                # a person has to see it first
	press(&"pile")
	want.move = Vector2(0, 1)
	press(&"thrust")
	await ticks(3)
	press(&"thrust", false)
	for i in 80:
		look(r.center())
		if exo.pile.level >= 1.0:
			break
		await ticks(1)
	press(&"pile", false)
	t = 0
	while blows.is_empty() and t < 60:
		look(r.center())
		await ticks(1)
		t += 1
	check(not blows.is_empty() and blows[0].in_opening, "Seen from 20 m away there is time to run there and land a full ram (%s, open %.1f s more)" % [blows[0].amount if not blows.is_empty() else "no blow", r.open_left])
	await all_done()
