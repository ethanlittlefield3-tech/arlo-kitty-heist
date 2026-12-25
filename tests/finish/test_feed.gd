extends FinishCase
## The Paver's own end: he leaps up to its hopper, tears a flap off and rams it down its throat.

var r: Paver
var ended: StringName = &""

func run() -> void:
	await from_the_side()
	await from_all_round()
	await with_what_he_has()
	await without_flaps()
	await on_its_back()
	await as_any_other()

func _paver(at: Vector3) -> void:
	await start(at)
	r = Game.spawn(&"paver", Vector3.ZERO, Vector3(0, 0, -30)) as Paver
	r.begin_nothing()
	ended = &""
	moves.finished.connect(func(_r: Robot, how: StringName) -> void: ended = how)
	await ticks(20)

func _throat() -> Vector3:
	return r.part(&"throat").global_position

## It is at its end, and he looks at its throat.
func _at_its_end() -> void:
	r.hull = r.max_hull * 0.12
	await ticks(30)
	look_at_point(_throat())
	await ticks(2)

func from_the_side() -> void:
	await _paver(Vector3(4.8, 0, -2.0))
	look_at_point(_throat())
	await ticks(3)
	check(moves.offer(&"right").is_empty(), "A sound Paver cannot be finished")
	await _at_its_end()
	var o := moves.offer(&"right")
	check(o.get("what") == Hands.FINISH and (o.at as Vector3).distance_to(_throat()) < 0.6, "At its end the mark is on its throat")
	var flap := r.part(&"wing_r")
	await click()
	check(moves.state == RipMoves.Is.FINISH and moves.move.title == &"feed", "One click begins its own end")
	var tore := await until(func() -> bool: return flap.loose, 60)
	check(tore > 0, "He tears the flap off on his side")
	check(TestGrips.gap(flap, exo.palm_l.global_position) < 0.25, "with his left hand (%.2f m)" % TestGrips.gap(flap, exo.palm_l.global_position))
	var worst := 0.0
	var inside := INF
	var struck := false
	while moves.state == RipMoves.Is.FINISH and not struck:
		await ticks(1)
		struck = moves.move.t >= float(moves.move.get(&"stroke_at"))
		if moves.move.t < float(moves.move.get(&"slam_at")):
			worst = maxf(worst, TestGrips.gap(flap, exo.palm_l.global_position))
		for p in r.parts:
			if p.id != &"throat" and not String(p.id).begins_with("wing"):
				inside = minf(inside, TestGrips.gap(p, exo.eye.eye_now()))
	check(worst < 0.25, "It stays in his hand all the way (%.2f m)" % worst)
	check(inside > 0.1, "His eye never goes through the machine (%.2f m)" % inside)
	var l := r.core.global_transform.affine_inverse() * (flap.global_transform * flap.center_of_mass)
	check(absf(l.x) < 0.45 and absf(l.z + 1.15) < 0.5 and l.y < 1.75, "and goes down its throat, upright (%.1f, %.1f, %.1f)" % [l.x, l.y, l.z])
	var to := _throat() + Vector3.UP * 0.6 - exo.eye.eye_now()
	check(exo.eye.forward().angle_to(to) < 0.6 and to.length() < 3.2, "He looks right down into it (%.0f degrees off, %.1f m)" % [rad_to_deg(exo.eye.forward().angle_to(to)), to.length()])
	var took := await until(func() -> bool: return r.dead, 90)
	check(took >= 0, "The pile on top of it, and that is its end")
	check(ended == &"feed" and r.get_meta(&"way", &"") == &"finish" and r.get_meta(&"by", null) == exo, "It counts as finished by hand")
	await until(func() -> bool: return not moves.busy(), 30)
	await ticks(24)
	check(exo.chest().distance_to(_at_core()) > 4.0, "He is off it by then (%.1f m)" % exo.chest().distance_to(_at_core()))
	check(exo.hull >= 99.0, "and unhurt")

func _at_core() -> Vector3:
	return r.core.global_position if is_instance_valid(r) and is_instance_valid(r.core) else Vector3.ZERO

func from_all_round() -> void:
	var from := {"its other side": Vector3(-4.6, 0, -1.0), "in front of its drum": Vector3(0.6, 0, -7.4), "behind it": Vector3(0.4, 0, 5.6)}
	for where: String in from:
		await _paver(from[where])
		await _at_its_end()
		check(moves.offer(&"right").get("what") == Hands.FINISH, "It works from %s" % where)
		await click()
		var inside := INF
		var n := 0
		while moves.busy() and n < 150:
			n += 1
			if not r.dead:
				for p in r.parts:
					if p.id != &"throat" and not String(p.id).begins_with("wing"):
						inside = minf(inside, TestGrips.gap(p, exo.eye.eye_now()))
			await ticks(1)
		await until(func() -> bool: return r.dead, 30)
		check(r.dead and ended == &"feed" and n < 80, "in %.1f seconds" % (n / 60.0))
		check(inside > 0.1, "and never through the machine (%.2f m)" % inside)

## Something is in his fist already: that goes down its throat, and it keeps its flaps.
func with_what_he_has() -> void:
	await _paver(Vector3(4.8, 0, -2.0))
	var c := crate(exo.eye.eye_now() + exo.eye.forward() * 1.2, 220.0, 0.9)
	await ticks(1)
	moves.take(c, c.global_transform.affine_inverse() * Seen.hand(c.global_position + Vector3.UP * 0.45, exo.eye.forward()))
	await _at_its_end()
	await click()
	await until(func() -> bool: return moves.state != RipMoves.Is.FINISH or moves.move.t >= float(moves.move.get(&"stroke_at")), 90)
	check(r.has(&"wing_l") and r.has(&"wing_r"), "With something in his fist he does not need a flap")
	check(is_instance_valid(c) and c.global_position.distance_to(_throat()) < 1.2, "that goes down its throat instead (%.1f m)" % c.global_position.distance_to(_throat()))
	await until(func() -> bool: return r.dead, 60)
	check(r.dead and moves.holding() == null, "and is not in his hand any more")

func without_flaps() -> void:
	await _paver(Vector3(4.8, 0, -2.0))
	for id: StringName in [&"wing_l", &"wing_r"]:
		r.part(id).break_off(Vector3(0, 4000, 0))
	await _at_its_end()
	await click()
	await until(func() -> bool: return r.dead, 120)
	check(r.dead and ended == &"feed", "Without its flaps the pile alone does it")

func on_its_back() -> void:
	await _paver(Vector3(4.8, 0, 0))
	r.core.push(Vector3(1.0, 0.9, 0) * r.core.mass * 9.0, r.center() + Vector3.UP * 1.6)
	r.hull = r.max_hull * 0.5
	await ticks(100)
	r.set_meta(&"at_its_end", true)
	r.hull = r.max_hull * 0.12
	r.stun(9.0)
	exo.global_position = r.core.global_position + Vector3(4.6, 1.0 - r.core.global_position.y, 0)
	await ticks(6)
	look_at_point(r.center())
	await ticks(2)
	var over := r.core.global_basis.y.y
	await click()
	await until(func() -> bool: return not moves.busy(), 120)
	check(r.dead, "Turned over (%.1f) it can be finished as well" % over)

## Its throat is gone: then it ends like any robot, only that nobody throws a machine this long about.
func as_any_other() -> void:
	for at: Vector3 in [Vector3(0.4, 0, -7.6), Vector3(0.4, 0, 6.6)]:
		await _paver(at)
		r.part(&"throat").break_off()
		await _at_its_end()
		look_at_point(r.center())
		await ticks(2)
		var was := -r.core.global_basis.z
		var most := 0.0
		await click()
		for i in 120:
			await ticks(1)
			if r.dead or not moves.busy():
				break
			most = maxf(most, was.angle_to(-r.core.global_basis.z))
		check(r.dead and ended != &"feed", "Without its throat it ends like any other robot (%s)" % ended)
		check(most > 0.02 and most < 0.15, "and nods under the blows, no more: it is long and heavy (%.2f rad)" % most)
