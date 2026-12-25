extends GadgetReal
## The gadgets on the robots of the air: what they carry comes off, what they are tied to holds them,
## and a big one is no wrecking ball before it stands open.

func run() -> void:
	for where: StringName in [&"cab", &"bomb"]:
		await _bombs_come_off(where)
	for kind: StringName in [&"hornet", &"balloonist", &"magpie"]:
		await _hook(kind)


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


## In step the hook only holds on, and he is drawn to it. The moment it is out of step it comes to
## him by itself, and after its few seconds it is off the hook again.
func _hook(kind: StringName) -> void:
	var r := await _flyer(kind, Vector3(0, 13, -16))
	if not r.has_method(&"swings_for"):        # a robot that does not say it swings as it always did
		await all_done()
		return
	for i in 2:
		look(r.core.global_position)
		await ticks(1)
	press(&"grapple")
	await ticks(20)
	check(r.is_hooked() and not r.is_hauled and not belt.haul.is_active(), "%s in step: the hook holds on to it, no more" % r.hud_name)
	check(exo.global_position.y > 0.5, "and he goes to it (%.1f m up)" % exo.global_position.y)
	r.open_up(2.0, &"stun")
	var lasts: float = r.call(&"swings_for")
	await ticks(6)
	check(r.is_hauled and belt.haul.is_active(), "Out of step it hangs on the cable at once, the button still held")
	var n := 0
	while r.is_hauled and n < 600:
		await ticks(1)
		n += 1
	check(n / 60.0 > lasts - 0.2 and n / 60.0 < lasts + 2.5, "It tears itself loose (after %.1f s, it can take %.1f)" % [n / 60.0, lasts])
	check(not belt.haul.is_active() and r.call(&"swings_for") == 0.0, "and is no wrecking ball again for a while")
	press(&"grapple", false)
	await ticks(5)
	check(not r.is_hooked(), "Nothing holds it any more")
	await all_done()
