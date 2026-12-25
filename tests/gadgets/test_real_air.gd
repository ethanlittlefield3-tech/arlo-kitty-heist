extends GadgetReal
## The gadgets on the robots of the air: what they carry comes off, and what they are tied to
## brings them down.

func run() -> void:
	for where: StringName in [&"cab", &"bomb"]:
		await _bombs_come_off(where)


func _flyer(kind: StringName, at: Vector3) -> Robot:
	await start()
	exo.set(&"no_harm", true)
	var r := Game.spawn(kind, at) as Robot
	r.set_target(null)
	r.max_hull = 9000.0
	r.hull = 9000.0
	await ticks(60)
	return r


## Four bombs hang close round the puck, each held by its clamp: it has to tear them off.
func _bombs_come_off(where: StringName) -> void:
	var r := await _flyer(&"balloonist", Vector3(0, 17, -10)) as Balloonist
	check(r.bomb_count() == 4, "The Balloonist carries four bombs")
	look(r.core.global_position if where == &"cab" else r.bombs[0].global_position)
	await click(&"puck")
	var n := 0
	while belt.puck.state != GravityPuck.Is.PULL and n < 90:
		await ticks(1)
		n += 1
	check(belt.puck.grip != null and belt.puck.grip.robot == r, "A puck sits on it, thrown at its %s" % where)
	n = 0
	while r.bomb_count() > 0 and n < 180 and not r.dead:
		await ticks(1)
		n += 1
	check(r.bomb_count() == 0 or r.dead, "It tears all of them off the rack (%d left after %.1f s)" % [r.bomb_count(), n / 60.0])
	await ticks(60)
	check(belt.puck.held >= 3, "and packs them round itself (%d)" % belt.puck.held)
	await all_done()
