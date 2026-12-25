extends Node
## Not a test: the real exo in the filled rooms, by script, with pictures.
##   bash tests/exo/drive.sh ../../inside/live /tmp/out --part=office [--dry]
var d: Node
var ins: CityInside

func run() -> void:
	ins = CityInside.me
	var only := str(Game.args.get("part", ""))
	for part: String in ["office", "ram", "jab", "hook", "shelves", "flat", "blast", "robots", "swing"]:
		if only == "" or part in only.split(","): await call(part)

## Puts the exo down at a place of a building's own space, looking at another one.
func stand(id: StringName, at: Vector3, to: Vector3) -> void:
	var xf: Transform3D = CityFrame.made[id].p.xf
	d.want.clear()
	var a := xf * at; var b := xf * to
	d.exo.respawn(Transform3D(Basis.looking_at((b - a) * Vector3(1, 0, 1), Vector3.UP), a))
	await d.ticks(30)
	d.look_at_point(b)
	await d.ticks(30)
	tell("stands")

func tell(what: String) -> void:
	d.say("%s: %d at rest, %d awake, %d moving in Wreck" % [what, ins.resting.size(), ins.awake.size(), Wreck.moving.size()])

func here(id: StringName) -> Vector3: return CityFrame.made[id].p.xf.affine_inverse() * d.exo.global_position

## Runs along the desks of the tower's third floor.
func office() -> void:
	await stand(&"tower", Vector3(-16.6, 9.3, 10.5), Vector3(10, 10.8, 10.5))
	await d.snap("office0")
	d.want.move = Vector2(0, 1)
	for n in 6:
		await d.ticks(30)
		tell("runs, at %s" % str(here(&"tower").snapped(Vector3.ONE * 0.1)))
		if n % 2 == 1: await d.snap("office%d" % (n + 1))
	d.want.move = Vector2.ZERO
	await d.ticks(240)
	tell("four seconds later")
	d.look(90.0, -8.0)
	await d.ticks(3)
	await d.snap("office_after")

## Rams through desks and a glass wall.
func ram() -> void:
	await stand(&"tower", Vector3(-2.0, 9.3, 10.5), Vector3(20, 10.6, 10.5))
	d.want.pile = true
	await d.ticks(66)
	d.want.move = Vector2(0, 1); d.want.pile = false
	for n in 5:
		await d.ticks(8)
		tell("ram %d at %s" % [n, str(here(&"tower").snapped(Vector3.ONE * 0.1))])
		await d.snap("ram%d" % n)
	d.want.move = Vector2.ZERO
	await d.ticks(200)
	tell("after")
	await d.snap("ram_after")

## Three jabs at a desk with screens.
func jab() -> void:
	await stand(&"tower", Vector3(-8.0, 9.3, -10.4), Vector3(-10.5, 10.0, -10.5))
	await d.snap("jab0")
	for n in 3:
		await d.tap(&"pile", 3)
		await d.ticks(7)
		tell("jab %d" % n)
		await d.snap("jab%d" % (n + 1))
		await d.ticks(20)
	await d.ticks(120)
	tell("after")

## Pulls what hangs on the walls and from the ceiling.
func hook() -> void:
	var tried := 0
	for i in ins._bits_from:
		if not String(ins.kind[i].id) in ["tv_wall", "picture_a", "rings", "departures", "clock"] or ins.houses[ins.home[i]].id == &"halden": continue
		var id := ins.houses[ins.home[i]].id; var xf: Transform3D = CityFrame.made[id].p.xf
		var out := ins.at[i].basis.z; var from := ins.at[i].origin + out * 7.0; from.y = xf.origin.y + floorf((ins.at[i].origin.y + 0.3) / 4.6) * 4.6 + 0.3
		if ins.kind[i].hold == InsideKind.CEILING: from.y = 0.3 if ins.at[i].origin.y < 10.0 else from.y - 4.6
		tried += 1
		if tried > 5: break
		var inv := xf.affine_inverse()
		await stand(id, inv * from, inv * (ins.at[i].origin + (Vector3.DOWN * 0.5 if ins.kind[i].hold == InsideKind.CEILING else Vector3.ZERO)))
		await d.snap("hook%d" % tried)
		d.want.grapple = true
		await d.ticks(40)
		d.say("hook on %s: holds %s, %s" % [ins.kind[i].id, d.exo.grapple.holding(), "no body" if ins.body[i] == null else ("frozen" if ins.body[i].freeze else "loose, %.1f m/s" % ins.body[i].linear_velocity.length())])
		await d.snap("hook%d_b" % tried)
		d.want.move = Vector2(0, -1)
		await d.ticks(40)
		d.want.grapple = false; d.want.move = Vector2.ZERO
		await d.ticks(30)
		d.say("then %s" % ["gone" if ins.state[i] == 2 else ("no body" if ins.body[i] == null else ("frozen" if ins.body[i].freeze else "loose"))])

## Pushes one of the archive's stacks over.
func shelves() -> void:
	await stand(&"exchange", Vector3(-11.6, 23.1, -13.4), Vector3(-18, 25, -11.5))
	await d.snap("shelves0")
	d.want.pile = true
	await d.ticks(66)
	d.want.move = Vector2(0, 1); d.want.pile = false
	for n in 4:
		await d.ticks(14); tell("shelves %d" % n); await d.snap("shelves%d" % (n + 1))
	d.want.move = Vector2.ZERO
	await d.ticks(150); tell("after"); await d.snap("shelves_after")

## Through the walls from flat to flat.
func flat() -> void:
	await stand(&"halden", Vector3(-24.0, 11.1, 3.0), Vector3(20, 12.5, 3.0))
	d.want.move = Vector2(0, 1)
	for n in 5:
		d.want.pile = true
		await d.ticks(50)
		d.want.pile = false
		await d.ticks(12)
		tell("flat %d at %s" % [n, str(here(&"halden").snapped(Vector3.ONE * 0.1))])
		await d.snap("flat%d" % n)
	d.want.move = Vector2.ZERO
	await d.ticks(200); tell("after"); await d.snap("flat_after")

## A blast in a full room, and one under it.
func blast() -> void:
	await stand(&"exchange", Vector3(11.0, 27.7, 11.0), Vector3(11, 28.6, -4))
	await d.snap("blast0")
	Wreck.blast(CityFrame.made[&"exchange"].p.xf * Vector3(11, 28.4, 0), 6.0, 120.0, 6000.0, null)
	for n in 5:
		await d.ticks([4, 10, 20, 40, 120][n]); tell("blast %d" % n); await d.snap("blast%d" % (n + 1))

## Three kinds of robots come for the exo through full rooms.
## Lanterns in the tower's canteen and the punching bags of its gym, when something shakes them.
func swing() -> void:
	await stand(&"tower", Vector3(-15.5, 23.2, 7.6), Vector3(0, 25.6, 7.0))
	await d.snap("swing_0")
	Wreck.blast(CityFrame.made[&"tower"].p.xf * Vector3(-8.5, 24.0, 5.0), 3.0, 14.0, 500.0, d.exo)
	for n in 6: await d.ticks(8 if n < 3 else 24); await d.snap("swing_%d" % (n + 1)); tell("%d swing" % ins.sway.count())
	await stand(&"tower", Vector3(-1.9, 41.4, -8.2), Vector3(-1.9, 43.2, -10.6))
	await d.snap("bag_0")
	d.want.pile = true; await d.ticks(3); d.want.pile = false
	for n in 3: await d.ticks(12); await d.snap("bag_%d" % (n + 1))

func robots() -> void:
	for q: Array in [[&"bulwark", &"tower", Vector3(-12.0, 0.2, 9.0), Vector3(10.0, 0.4, 9.0)], [&"bulwark", &"exchange", Vector3(-15.0, 27.7, 11.0), Vector3(15.0, 27.9, 10.0)], [&"hornet", &"garage", Vector3(-12.0, 0.2, 9.0), Vector3(10.0, 2.4, 3.0)], [&"paver", &"exchange", Vector3(-16.0, 0.2, 10.5), Vector3(14.0, 0.4, 10.5)]]:
		if not ResourceLoader.exists(Game.ROBOTS[q[0]]): continue
		var xf: Transform3D = CityFrame.made[q[1]].p.xf
		await stand(q[1], q[2], q[3])
		var r: Node3D = (load(Game.ROBOTS[q[0]]) as PackedScene).instantiate()
		r.transform = Transform3D(Basis.looking_at(xf * q[2] - xf * q[3], Vector3.UP), xf * q[3])
		d.add_child(r)
		if r.has_method(&"set_target"): r.call(&"set_target", d.exo)
		for n in 6:
			await d.ticks(45)
			var c: Vector3 = r.call(&"center") if is_instance_valid(r) else Vector3.ZERO
			d.exo.hull = d.exo.tune.hull
			tell("%s %d, it is at %s, hull %.0f" % [q[0], n, str((xf.affine_inverse() * c).snapped(Vector3.ONE * 0.1)), r.get(&"hull") if is_instance_valid(r) else 0.0])
			d.look_at_point(c)
			await d.ticks(2)
			await d.snap("%s_%s_%d" % [q[0], q[1], n])
		if is_instance_valid(r): r.queue_free()
		await d.ticks(5)
