extends FinishCase
## The Hive Truck's own ends. From behind: its door is slammed shut on the nest and nailed. From the
## front: its grille is ripped away and its engine torn out.

var r: HiveTruck
var ended: StringName = &""

func run() -> void:
	await the_open_door()
	await a_shut_door()
	await the_engine()
	await from_all_round()
	await with_something_in_his_fist()
	await with_nothing_of_that_left()

## It stands at zero, its nose to -Z.
func _truck(at: Vector3, open := false) -> void:
	await start(at, PI if at.z < 0.0 else 0.0)
	r = Game.spawn(&"hive_truck", Vector3.ZERO, Vector3(0, 0, -30)) as HiveTruck
	r.begin_nothing()
	ended = &""
	moves.finished.connect(func(_r: Robot, how: StringName) -> void: ended = how)
	await ticks(15)
	if open:
		r.begin_crash()
		await until(func() -> bool: return r.door > 0.98, 90)

func _at_its_end(what: StringName) -> void:
	r.hull = r.max_hull * 0.12
	await ticks(6)
	look_at_point(middle(r.part(what)))
	await ticks(2)

## How far its door stands open, in degrees.
func _angle() -> float:
	var up := (r.part(&"hive").global_basis.inverse() * r.part(&"door").global_basis).y
	return rad_to_deg(atan2(up.z, up.y))

## The nearest his eye comes to the truck's body, besides what moves out of his way.
func _room(but: Array[StringName]) -> float:
	var near := INF
	for p in r.parts:
		if not p.loose and p.id not in but:
			near = minf(near, TestGrips.gap(p, exo.eye.eye_now()))
	return near

func the_open_door() -> void:
	await _truck(Vector3(0.5, 0, 9.6), true)
	look_at_point(middle(r.part(&"door")))
	await ticks(3)
	check(r.hull01() > 0.5 and moves.offer(&"right").is_empty(), "A sound Hive Truck cannot be finished, also with its door open")
	await _at_its_end(&"nest")
	var door := r.part(&"door")
	var lay := _angle()
	var o := moves.offer(&"right")
	check(o.get("what") == Hands.FINISH, "At its end it can, from behind")
	await click()
	check(moves.state == RipMoves.Is.FINISH and moves.move.title == &"shut", "One click begins its own end")
	var shut_at: float = moves.move.get(&"slam_at")
	var off := INF
	var near := INF
	var fell := 0.0
	var from := 0.0
	while moves.busy() and moves.move.t < shut_at - 0.12:
		await ticks(1)
		if absf(_angle() - lay) < 1.0:
			from = exo.palm_l.global_position.y
		if off > 0.12:
			fell = maxf(fell, absf(_angle() - lay))
		off = minf(off, TestGrips.gap(door, exo.palm_l.global_position))
		near = minf(near, _room([&"door"]))
	check(off < 0.12 and from < 1.0, "His left hand takes the door off the street (%.2f m, from %.1f m up)" % [off, from])
	check(from > 0.02, "and stays out of the street itself (%.2f m)" % from)
	check(fell < 12.0, "and it lies still until then (%.0f degrees)" % fell)
	var on := [0.0]
	var eyes := every_picture(func() -> void:
		if moves.busy() and moves.move.t > shut_at - 0.05 and moves.move.t < float(moves.move.get(&"nail_at")):
			on[0] = maxf(on[0], gap_seen(door, exo.palm_l.global_position)))
	await until(func() -> bool: return moves.move.t > shut_at + 0.02, 30)
	check(absf(_angle()) < 9.0, "and slams it shut (%.0f degrees)" % _angle())
	var n := 0
	while moves.busy() and n < 60:
		n += 1
		near = minf(near, _room([&"door"]))
		await ticks(1)
	eyes.queue_free()
	check(on[0] < 0.2, "It stays shut under his flat hand (%.2f m)" % on[0])
	check(door.find_children("*", "RailSpike", false, false).size() > 0 and not r.dead, "He nails it to its frame, and it still stands")
	check(near > 0.3, "His eye never goes through the truck (%.2f m)" % near)
	var took := await until(func() -> bool: return r.dead, 90)
	check(took > 6, "What is shut in there bursts out a moment after he has let go (%.2f s)" % (took / 60.0))
	check(ended == &"shut" and r.get_meta(&"by", null) == exo, "It counts as his")
	check(exo.chest().distance_to(Vector3(0, 2, 2)) > 7.0, "He is off it by then (%.1f m)" % exo.chest().distance_to(Vector3(0, 2, 2)))
	await ticks(20)
	check(exo.hull >= 99.0, "and unhurt (%.0f)" % exo.hull)

func a_shut_door() -> void:
	await _truck(Vector3(-0.6, 0, 9.0))
	await _at_its_end(&"door")
	await click()
	check(moves.move != null and moves.move.title == &"shut", "With the door shut already he nails it at once")
	var n := await until(func() -> bool: return not moves.busy(), 90)
	check(n > 0 and n < 45, "That is quicker (%.2f s)" % (n / 60.0))
	await until(func() -> bool: return r.dead, 90)
	check(r.dead and ended == &"shut" and exo.hull >= 99.0, "and ends it as well")

func the_engine() -> void:
	await _truck(Vector3(0.4, 0, -9.4))
	await _at_its_end(&"grille")
	var grille := r.part(&"grille")
	var engine := r.part(&"engine")
	await click()
	check(moves.state == RipMoves.Is.FINISH and moves.move.title == &"engine", "From the front there is another end")
	var bare := await until(func() -> bool: return grille.loose, 60)
	check(bare > 0, "He rips the grille away")
	var near := INF
	var most := 0
	while moves.busy() and most < 90:
		most += 1
		near = minf(near, _room([&"grille", &"engine"]))
		await ticks(1)
	check(moves.holding() != null and engine.loose, "tears the engine out, and has it in his fist")
	check(near > 0.25, "His eye never goes through the truck (%.2f m)" % near)
	await until(func() -> bool: return r.dead, 60)
	check(r.dead and ended == &"engine" and r.get_meta(&"by", null) == exo, "That is its end")
	check(exo.chest().distance_to(Vector3(0, 2, -4)) > 3.0, "He is off it by then (%.1f m)" % exo.chest().distance_to(Vector3(0, 2, -4)))
	await ticks(20)
	check(exo.hull >= 99.0 and moves.holding() != null, "unhurt, the engine still in his hand")
	# It runs hot: thrown it bursts.
	var target := brute(exo.global_position + Vector3(0, 0, -16), PI)
	await ticks(30)
	var had := target.hull
	look_at_point(target.center())
	await ticks(2)
	await click()
	await until(func() -> bool: return target.hull < had, 90)
	check(had - target.hull > 60.0, "It is hot: thrown it bursts (%.0f points of harm)" % (had - target.hull))

func from_all_round() -> void:
	var from := {
		"beside its tail": [Vector3(4.4, 0, 4.4), &"door", &"shut"],
		"behind it, off to the side": [Vector3(-4.0, 0, 8.6), &"door", &"shut"],
		"beside its nose": [Vector3(-4.6, 0, -4.8), &"grille", &"engine"],
		"right before its plow": [Vector3(0, 0, -7.2), &"grille", &"engine"],
	}
	for where: String in from:
		var f: Array = from[where]
		for open: bool in ([true, false] if f[2] == &"shut" else [false]):
			await _truck(f[0], open)
			exo.eye.yaw = 0.0
			await _at_its_end(f[1])
			await click()
			var as_it_should: bool = moves.move != null and moves.busy() and moves.move.title == f[2]
			var near := INF
			var n := 0
			while moves.busy() and n < 120:
				n += 1
				near = minf(near, _room([&"door", &"grille", &"engine"]))
				await ticks(1)
			await until(func() -> bool: return r.dead, 90)
			check(as_it_should and r.dead and near > 0.25 and n < 80, "It works from %s%s: %.1f seconds, never through the truck (%.2f m)" % [where, " with the door open" if open else "", n / 60.0, near])

func with_something_in_his_fist() -> void:
	for at: Vector3 in [Vector3(0.3, 0, 9.4), Vector3(0.3, 0, -9.0)]:
		await _truck(at, at.z > 0.0)
		var b := crate(exo.eye.eye_now() + exo.eye.forward() * 1.2, 120.0, 0.6)
		moves.take(b, Seen.hand(Vector3(0, 0.3, 0), Vector3.FORWARD, Vector3.UP), &"torn")
		await ticks(4)
		await _at_its_end(&"nest" if at.z > 0.0 else &"grille")
		await click()
		check(moves.busy(), "With something in his fist he can do it too (%s)" % (moves.move.title if moves.move else &"-"))
		await until(func() -> bool: return moves.holding() != b, 30)
		check(moves.holding() != b, "that goes in first")
		await until(func() -> bool: return r.dead, 180)
		check(r.dead and ended != &"", "and it ends")

## Without its door and without its engine it ends like any other robot.
func with_nothing_of_that_left() -> void:
	for at: Vector3 in [Vector3(0.3, 0, 8.4), Vector3(3.6, 0, -1.0)]:
		await _truck(at)
		for id: StringName in [&"door", &"grille", &"engine"]:
			r.part(id).break_off(Vector3(9000, 4000, 0))
		await ticks(50)
		await _at_its_end(&"nest" if at.z > 0.0 else &"chassis")
		await click()
		check(moves.busy() and moves.move.title not in [&"shut", &"engine"], "Without its door and its engine it ends like any other (%s)" % (moves.move.title if moves.move else &"-"))
		await until(func() -> bool: return r.dead, 120)
		check(r.dead, "and it does")
