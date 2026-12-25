extends GadgetReal
## Every move of the player on every thing in the block, one line each: what it did. An empty line
## is a pair where nothing happens. Not a test, a list to read:
##   godot --headless --fixed-fps 60 res://tests/react/matrix.tscn -- --things=car,barrel --moves=jab,puck

const MOVES := [&"jab", &"ram", &"drive", &"hook", &"car", &"palm", &"plate", &"tie_car", &"tie_wall", &"puck", &"flip", &"fork", &"burst"]
## What the street does to a robot, and the player who drops on its head.
const STREET_DOES := [&"stomp", &"fire", &"water", &"current"]
const LOOSE := [&"barrel", &"fuel_barrel", &"gas", &"pump", &"container_red", &"skip", &"generator", &"crate", &"pipe", &"beams", &"iron_ball", &"drum", &"barrier", &"brick_block", &"bricks", &"plank"]
const STREET := [&"hydrant", &"cabinet", &"lamp", &"globe", &"signal", &"tree", &"kiosk", &"bench", &"planter", &"hoard", &"sign", &"shelter", &"bollard", &"cone", &"meter", &"bin", &"board", &"fence"]
const HOUSE := [&"wall", &"column", &"glass", &"floor"]

## Cues of the tools themselves: they say that a button was pressed, not that something came of it.
const OWN := [&"driver_fire", &"driver_hit", &"driver_reload", &"spike_set", &"tether_fire", &"tether_link", &"puck_throw", &"puck_land", &"puck_pull", &"puck_push", &"puck_end",
	&"resonator_stick", &"resonator_pulse", &"magnet_on", &"magnet_catch", &"magnet_throw", &"magnet_drop", &"gadget_empty", &"gadget_ready", &"grapple_fire", &"grapple_hit",
	&"grapple_release", &"grapple_miss", &"plate_up", &"plate_down", &"plate_release", &"step", &"step_heavy", &"land", &"jump", &"thrust_burst", &"grapple_snap", &"tether_snap"]

const LOG := preload("res://tests/react/fx_log.gd")

var node: Node3D              ## the thing itself
var body: Breakable           ## when it is a part of a plan
var spot := Vector3.ZERO      ## where to aim
var signs := {}               ## what a robot said about it


func _ready() -> void:
	Fx.set_script(LOG)
	Fx._ready()              # another script has none of what that one made
	run()


func run() -> void:
	var things: Array = Array(str(Game.args.get("things", "")).split(",", false)).map(func(s: String) -> StringName: return StringName(s))
	var moves: Array = Array(str(Game.args.get("moves", "")).split(",", false)).map(func(s: String) -> StringName: return StringName(s))
	if things.is_empty():
		things = _all_things()
	if moves.is_empty():
		moves = MOVES
	for t: StringName in things:
		for m: StringName in moves + (STREET_DOES if moves == MOVES and (t == &"walker" or Game.ROBOTS.has(t)) else []):
			var said := await one(t, m)
			print("MATRIX | %-13s | %-8s | %s" % [t, m, said if said != "" else "NOTHING"])
	get_tree().quit()


func _all_things() -> Array:
	var out: Array = [&"walker"]
	for k: StringName in Game.ROBOTS:
		if ResourceLoader.exists(Game.ROBOTS[k]):
			out.append(k)
	return out + [&"sedan", &"burning"] + LOOSE + STREET + HOUSE


# ------------------------------------------------------------ the things

func _put(what: StringName, far: float) -> void:
	node = null
	body = null
	signs = {}
	var at := Vector3(0, 0, -far)
	if what == &"walker":
		var r := ReactWalker.new()
		r.kg = 4000.0
		r.position = at
		r.rotation.y = PI
		place.add_child(r)
		node = r
	elif Game.ROBOTS.has(what):
		node = Game.spawn(what, at + Vector3.UP * (4.0 if String(what) in ["kites", "balloonist", "hornet", "magpie"] else 0.1), Vector3.ZERO)
	elif what == &"sedan" or what == &"burning":
		node = car(at, 1.2)
		if what == &"burning":
			(node as BigCar)._burn(60.0, null)
	elif what in LOOSE:
		if CityThings.kinds().has(what):
			node = CityThings.put(what, Transform3D(Basis(Vector3.UP, 0.5), at + Vector3.UP * 0.05), place)
	elif what in STREET:
		body = Breakable.build(_street_plan(what, at), place)
		Wreck.prepare()
	else:
		var plan: Object = ToyBuilding.plan(3, 2, 2, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -7)))
		body = Breakable.build(plan, place)
		Wreck.prepare()
	place.add_child(Mains.new())
	await ticks(12)
	if node is Robot:
		var r := node as Robot
		for s: StringName in [&"noticed", &"heaved", &"got_free"]:
			if r.react:
				r.react.connect(s, func(a: Variant, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void: signs["%s %s" % [s, a]] = true)
		if Game.args.has("why"):
			r.hurt_taken.connect(func(h: Hit) -> void: print("   hit %s %.0f at %s, stun %.1f push %.0f by %s, hull %.0f" % [h.kind, h.amount, h.at, h.stun, h.push, h.by, r.hull]))
		r.tripped.connect(func(_a: Vector3, _d: Vector3, _p: float) -> void: signs["tripped"] = true)
		r.opened.connect(func(why: StringName, _s: float) -> void: signs["open: %s" % why] = true)
		r.part_broken.connect(func(p: RobotPart) -> void:
			signs["lost %s" % p.id] = true
			if Game.args.has("why"):
				print("   lost %s: hp %.0f of %.0f, pulled with %.0f of %.0f N" % [p.id, p.hp, p.max_hp, p.pull.length(), p.tear_force]))
	_aim(what)


func _street_plan(what: StringName, at: Vector3) -> CityPlan:
	var piece: StringName
	match what:
		&"lamp": piece = CityStreet.lamp()
		&"globe": piece = CityStreet.globe()
		&"signal": piece = CityStreet.signal_()
		&"tree": piece = CityStreet.tree(1)
		&"kiosk": piece = CityStreet.kiosk(CityKit.TEAL)
		&"bench": piece = CityStreet.bench()
		&"planter": piece = CityStreet.planter()
		&"hoard": piece = CityStreet.hoard(CityKit.OCHRE)
		&"shelter": piece = CityStreet.shelter()
		&"fence": piece = CityStreet.fence()
		&"board": piece = CityStreet.board(0)
		_: piece = CityStreet.small(what)
	var plan := CityPlan.new()
	plan.id = &"street"
	plan.add(piece, Transform3D(Basis.IDENTITY, at), CityPart.PROP, 0, PackedInt32Array(), 1, Color.WHITE)
	plan.measure()
	return plan


func _aim(what: StringName) -> void:
	if body and what in STREET:
		var b := body.box[0]
		spot = b.get_center()
		spot.y = minf(spot.y, 1.4)
		if what in [&"signal", &"lamp", &"globe", &"tree", &"sign"]:
			spot = body.rest[0].origin + Vector3.UP * 1.3
		elif what == &"board":
			spot = _seen_in(b)
	elif body:
		var best := INF
		var role: int = {&"wall": Breakable.WALL, &"column": Breakable.COLUMN, &"glass": Breakable.GLASS, &"floor": Breakable.SLAB}[what]
		for i in body.count:
			var c := body.box[i].get_center()
			if body.role[i] == role and c.distance_to(Vector3(0, 1.6, 0)) < best:
				best = c.distance_to(Vector3(0, 1.6, 0))
				spot = c
	elif node is Robot:
		spot = (node as Robot).center()
	elif node:
		spot = GadgetKit.middle(node)


## A place on it that the eye really sees: a board on legs has nothing in its middle.
func _seen_in(b: AABB) -> Vector3:
	var eye := exo.eye.eye_now()
	var best := b.get_center()
	var most := INF
	for x in 9:
		for y in 9:
			var p := b.position + b.size * Vector3((x + 0.5) / 9.0, (y + 0.5) / 9.0, 0.5)
			var hit := Phys.ray(exo, eye, eye + (p - eye) * 1.2, Layers.WORLD, [exo.get_rid()])
			if not hit.is_empty() and hit.position.y > 0.4 and p.distance_to(b.get_center()) < most:
				most = p.distance_to(b.get_center())
				best = hit.position
	return best


func _now() -> Vector3:
	if not is_instance_valid(node):
		return spot
	if node is Robot:
		return (node as Robot).center() if not (node as Robot).dead else spot
	return GadgetKit.middle(node) if node is RigidBody3D else spot


# ------------------------------------------------------------ the moves

func one(what: StringName, move: StringName) -> String:
	await start()
	exo.no_harm = true
	var close := move in [&"jab", &"ram", &"drive"]
	await _put(what, 3.4 if close else (6.0 if move in [&"palm", &"burst"] else 9.0))
	if node == null and body == null:
		return "(not there yet)"
	if close and body and not what in STREET:
		exo.global_position = Vector3(spot.x, 0.05, spot.z + 3.2)
		await ticks(4)
	LOG.cues.clear()
	var was := _look_at()
	var stood := exo.global_position
	if Game.args.has("why") and close:
		look(_now())
		await ticks(1)
		print("   pile sees ", exo.pile.find(4.2), " middle ", _now(), " eye ", exo.eye.eye_now())
	var lump := 0
	var tied := 0
	look(_now())
	await ticks(2)
	match move:
		&"jab": await click(&"pile")
		&"ram", &"drive":
			press(&"pile")
			await ticks(70)
			look(_now())
			press(&"pile", false)
			await ticks(40)
			if move == &"drive":
				look(_now())
				await click(&"pile")
		&"hook":
			press(&"grapple")
			await ticks(75)
			look(Vector3(20, 3, -20))
			await ticks(30)
			press(&"grapple", false)
		&"car":
			var c := car(Vector3(0, 1.2, 1.5), PI * 0.5)
			c.add_collision_exception_with(exo)
			c.linear_velocity = (_now() + Vector3.UP * 0.8 - c.global_position).normalized() * 24.0
			c.set_meta(&"by", exo)
		&"palm":
			press(&"guard")
			await ticks(90)
			look(Vector3(20, 3, -20))
			await ticks(10)
			press(&"guard", false)
		&"plate":
			exo.global_position = Vector3(0, 0.05, -4.0)
			await ticks(3)
			look(_now())
			press(&"guard")
			await ticks(12)
			exo.take_hit(Hit.make(Hit.SHOT, 90.0, exo.chest() + exo.eye.forward() * 2.0, -exo.eye.forward()))
			await ticks(6)
			press(&"guard", false)
		&"tie_car":
			var c := car(Vector3(9, 0, -9))
			await ticks(6)
			look(_now())
			await click(&"tether")
			look(c.global_position + Vector3.UP * 0.7)
			await click(&"tether")
		&"tie_wall":
			box(Vector3(12, 4, -9), Vector3(1, 8, 8))
			await ticks(3)
			look(_now())
			await click(&"tether")
			look(Vector3(11.5, 3, -9))
			await click(&"tether")
		&"puck", &"flip":
			# Before it, not in it.
			var out := (node as Robot).react.reach() + 0.8 if node is Robot and (node as Robot).react else 2.0
			for i in 4:
				crate(_now() + Vector3(2.5 - i * 1.6, 0.6, maxf(out, 2.0)), 90.0)
			await click(&"puck")
			await ticks(100)
			if move == &"flip":
				await click(&"puck")
		&"fork":
			await click(&"resonator")
			await ticks(200)
		&"stomp":
			exo.global_position = _now() + Vector3.UP * 12.0
			exo.velocity = Vector3.ZERO
			var r := node as Robot
			for i in 70:
				# It may fly on: he steers after it.
				if is_instance_valid(r) and not r.dead:
					exo.velocity.x = (r.center().x - exo.global_position.x) * 8.0
					exo.velocity.z = (r.center().z - exo.global_position.z) * 8.0
				await ticks(1)
		&"fire": (node as Robot).react.burn(6.0, exo)
		&"water": (node as Robot).react.soak()
		&"current": Elements.shock(node as Robot, 60.0, exo)
		&"burst":
			want.move = Vector2(0, 1)
			await ticks(20)
			want.thrust = true
			await ticks(3)
			want.thrust = false
			await ticks(20)
			want.move = Vector2.ZERO
	var most := 0.0
	for i in 110:
		await ticks(1)
		lump = maxi(lump, belt.puck.held)
		tied = maxi(tied, belt.tether.links.size())
		if is_instance_valid(node) and node is Robot:
			most = maxf(most, (node as Robot).stun_left)
			if (node as Robot).flung:
				signs["flung"] = true
			if (node as Robot).react and (node as Robot).react.fire > 0.0:
				signs["fire"] = true
	var said := _tell(was, most)
	if lump > 0:
		said = "lump of %d, " % lump + said
	if tied > 0:
		said = "tied, " + said
	if exo.global_position.distance_to(stood) > 2.0 and move == &"hook":
		said = "exo went %.1f, " % exo.global_position.distance_to(stood) + said
	for a: StringName in [&"pile", &"grapple", &"guard", &"tether", &"puck", &"resonator"]:
		press(a, false)
	return said


func _look_at() -> Dictionary:
	var out := {at = _now()}
	if node is Robot:
		out.hull = (node as Robot).hull
		out.parts = (node as Robot).parts.size()
	if body:
		out.whole = _whole()
	return out


func _whole() -> int:
	var n := 0
	for i in body.count:
		n += int(body.state[i] == Breakable.WHOLE)
	return n


func _tell(was: Dictionary, stun: float) -> String:
	var out := PackedStringArray()
	if body:
		var gone: int = was.whole - _whole()
		if gone > 0:
			out.append("broke %d" % gone)
		if not WaterJet.all.is_empty():
			out.append("WATER")
		if get_tree().get_first_node_in_group(&"live_end"):
			out.append("CURRENT")
	elif was.has("hull"):
		if not is_instance_valid(node) or (node as Robot).dead:
			out.append("DEAD")
		else:
			var r := node as Robot
			var lost: float = was.hull - r.hull
			if absf(lost) > 0.5:
				out.append("-%d" % roundi(lost))
			if r.parts.size() < was.parts:
				out.append("parts -%d" % (was.parts - r.parts.size()))
			var went: float = r.center().distance_to(was.at)
			if went > 0.6:
				out.append("went %.1f" % went)
			if stun > 0.05:
				out.append("stun %.1f" % stun)
		for s: String in signs:
			out.append(s)
	elif not is_instance_valid(node):
		out.append("GONE")
	else:
		var went: float = _now().distance_to(was.at)
		if went > 0.4:
			out.append("went %.1f" % went)
		if node is BigCar and (node as BigCar).state != BigCar.FINE:
			out.append("burns" if (node as BigCar).state == BigCar.BURNING else "burnt")
	var heard := PackedStringArray()
	for c: StringName in LOG.cues:
		if not c in OWN:
			heard.append(String(c))
	var line := ", ".join(out)
	if not heard.is_empty():
		line += "   [%s]" % " ".join(heard)
	return line
