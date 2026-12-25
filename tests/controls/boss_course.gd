extends "res://tests/controls/city_course.gd"
## The Landlord with the eight buttons: what the sign says at each of its parts, and whether the
## press then does it. Up its side with the hook, a column out, thrown, its kegs caught.
##   bash tests/exo/drive.sh ../../controls/boss_course /tmp/out --from=warmup_1 [--dry]
var boss: Landlord

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	var over := CanvasLayer.new()
	add_child(over)
	mark = AimMark.new()
	mark.book = "user://city_course.cfg"
	over.add_child(mark)
	mark.forget()
	boss = Game.spawn(&"landlord", Story.spot("boss")) as Landlord
	await d.ticks(60)
	_calm()
	boss.support_out.connect(func(which: int, left: int) -> void: d.say("  ** column %d is out, %d left" % [which, left]))
	boss.died.connect(func(_h: Hit) -> void: d.say("  ** it is dead"))
	exo.hurt.connect(func(a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: d.say("  ** hurt %s" % str(a)))
	await _look_it_over()
	await _up()
	await _columns()
	mark.forget()

## It stands there and does nothing of its own.
func _calm() -> void:
	boss._rest = 9999.0
	boss._next_act = -1

func _stand(local: Vector3) -> void:
	var p := boss.core.global_transform * Vector3(local.x, 0.0, local.z)
	p.y = 0.4
	exo.put(Transform3D(Basis.IDENTITY, p))
	exo.velocity = Vector3.ZERO

func _look_it_over() -> void:
	_stand(Vector3(0, 0, -24))
	await d.ticks(20)
	var spots := {
		"a shin": boss.legs[0].shin.global_transform * boss.legs[0].shin.center_of_mass,
		"a foot": boss.legs[0].foot.global_transform * boss.legs[0].foot.center_of_mass,
		"the deck": boss.core.global_transform * Vector3(0, 0, -6.4),
		"a column": boss.supports[0].global_transform * boss.supports[0].center_of_mass,
		"the heart": boss.heart.global_transform * boss.heart.center_of_mass,
		"its house": boss.tray.global_transform * Vector3(0, 6.0, -5.0),
		"a chimney": boss.chimneys[0].global_transform * Vector3(0, 3.0, 0),
	}
	for what: String in spots:
		d.look_at_point(spots[what])
		await d.ticks(12)
		tell("24 m away, at %s" % what)
		d.say("   aiming at %s" % what_is(exo.grapple.can_hit))
	d.look_at_point(spots["a column"])
	await d.ticks(20)
	await d.snap("boss_column")

func _up() -> void:
	d.look_at_point(boss.core.global_transform * Vector3(-1.0, 1.0, -6.4))
	await d.ticks(12)
	tell("at the deck's edge")
	Input.action_press(&"grapple")
	var up: int = await d.until(func() -> bool: return exo.global_position.y > boss.core.global_position.y, 240)
	d.say("over the deck after %d ticks" % up)
	await d.ticks(6)
	Input.action_release(&"grapple")
	Input.action_press(&"move_forward")
	await d.ticks(40)
	Input.action_release(&"move_forward")
	await d.ticks(30)
	d.say("aboard: %s" % boss.has_aboard(exo))
	await d.snap("aboard")

func _columns() -> void:
	for i in 4:
		var s := boss.supports[i]
		if not is_instance_valid(s) or s.loose:
			continue
		if not boss.has_aboard(exo):
			exo.put(Transform3D(Basis.IDENTITY, boss.core.global_transform * Vector3(0, 1.3, -6.0)))
			await d.ticks(20)
		# Beside it, on the deck.
		for n in 240:
			var mid: Vector3 = s.global_transform * s.center_of_mass
			var to: Vector3 = mid - exo.global_position
			to.y = 0.0
			d.look_at_point(mid)
			if to.length() < 2.6:
				break
			Input.action_press(&"move_forward", 0.6)
			await d.ticks(1)
		Input.action_release(&"move_forward")
		await d.ticks(12)
		d.look_at_point(s.global_transform * s.center_of_mass)
		await d.ticks(12)
		tell("beside column %d" % i)
		d.say("   aiming at %s, slid %.2f" % [what_is(exo.grapple.can_hit), s.slid])
		await d.snap("column_%d" % i)
		match i:
			0:
				for n in 8:
					if not is_instance_valid(s) or s.loose:
						break
					d.look_at_point(s.global_transform * s.center_of_mass)
					Input.action_press(&"pile")
					await d.ticks(2)
					Input.action_release(&"pile")
					await d.ticks(26)
					d.say("   blow %d: slid %.2f" % [n + 1, s.slid])
			1:
				Input.action_press(&"guard")
				await d.ticks(3)
				Input.action_release(&"guard")
				await d.ticks(60)
				tell("guard at a column")
				d.say("   slid %.2f, in the fist %s" % [s.slid, exo.moves.call(&"holding")])
			2:
				Input.action_press(&"grapple")
				await d.ticks(4)
				for n in 200:
					if not is_instance_valid(s) or s.loose:
						break
					Input.action_press(&"move_back")
					await d.ticks(1)
				Input.action_release(&"move_back")
				d.say("   the hook had it out: %s, slid %.2f, haul %s" % [s.loose, s.slid, exo.belt.haul.is_active()])
				await d.ticks(40)
				tell("a column on the hook")
				await d.snap("column_on_hook")
				Input.action_press(&"pile")
				await d.ticks(3)
				Input.action_release(&"pile")
				await d.ticks(20)
				Input.action_release(&"grapple")
				tell("thrown")
		_calm()
		await d.ticks(60)
