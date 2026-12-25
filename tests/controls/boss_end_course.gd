extends "res://tests/controls/boss_course.gd"
## The end of the Landlord with the eight buttons: a chimney torn off while it reels, and its heart
## taken when it kneels. What does the sign say, and does the press do that?
##   bash tests/exo/drive.sh ../../controls/boss_end_course /tmp/out --from=warmup_1 [--dry]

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
	boss.died.connect(func(_h: Hit) -> void: d.say("  ** it is dead, way %s" % str(boss.get_meta(&"way", &"?"))))
	await _chimney()
	await _heart()
	mark.forget()

func _chimney() -> void:
	var c: RobotPart = boss.chimneys[0]
	d.say("chimney 0: %.0f kg, breaks %s, rip %s, holder %s, hold %d, can come off %s" % [c.mass, c.breaks, str(c.get_meta(&"rip", &"")), c.holder.id if c.holder else &"-", c.hold, RipSpot.can_come_off(c)])
	var mid: Vector3 = c.global_transform * c.center_of_mass
	var deck := boss.core.global_transform
	d.say("chimney mid at %s from the core" % str(deck.affine_inverse() * mid))
	# On the deck, a step from its foot.
	for off: Vector3 in [Vector3(1.9, 0, -1.2), Vector3(0.4, 0, -2.4), Vector3(2.2, 0, 0)]:
		var foot := Vector3(-4.6, Landlord.DECK_TOP + 0.1, 5.95)
		exo.put(Transform3D(Basis.IDENTITY, deck * (foot + off)))
		exo.velocity = Vector3.ZERO
		await d.ticks(20)
		d.look_at_point(deck * (foot + Vector3.UP * 1.6))
		await d.ticks(8)
		d.say("  from %s: on foot %s, at %s, aiming at %s" % [str(off), exo.on_foot, str(deck.affine_inverse() * exo.global_position), what_is(exo.grapple.can_hit)])
		tell("sound, at a chimney")
		if exo.on_foot:
			break
	await d.snap("chimney")
	boss.stun(3.0)
	await d.ticks(8)
	d.look_at_point(deck * Vector3(-4.6, Landlord.DECK_TOP + 1.7, 5.95))
	await d.ticks(4)
	tell("reeling, at a chimney")
	await d.snap("chimney_reels")
	Input.action_press(&"guard")
	await d.ticks(3)
	Input.action_release(&"guard")
	await d.ticks(50)
	tell("after a tap of guard")
	d.say("  in the fist: %s, chimney loose %s" % [str(exo.moves.call(&"holding")), c.loose])
	await d.snap("chimney_in_hand")
	d.look_at_point(deck * Vector3(0, -2, -12))
	Input.action_press(&"pile")
	await d.ticks(3)
	Input.action_release(&"pile")
	await d.ticks(40)
	d.say("  thrown: in the fist %s" % str(exo.moves.call(&"holding")))

func _heart() -> void:
	boss.hull = boss.max_hull * 0.1
	boss.kneel()
	await d.ticks(90)
	d.say("kneels: act %d, heart open %.1f, is down %s, heart at %s from the core, core at %.1f m" % [boss.act, boss.heart_open, boss.is_down(), str(boss.core.global_transform.affine_inverse() * (boss.heart.global_transform * boss.heart.center_of_mass)), boss.core.global_position.y])
	for off: Vector3 in [Vector3(0, 0, -11), Vector3(0, 0, -8.0)]:
		_stand(off)
		await d.ticks(12)
		d.look_at_point(boss.heart.global_transform * boss.heart.center_of_mass)
		await d.ticks(8)
		tell("in front of it, %.0f m" % -off.z)
		d.say("   aiming at %s, heart %.1f m off, can finish %s" % [what_is(exo.grapple.can_hit), exo.eye.eye_now().distance_to(boss.heart.global_transform * boss.heart.center_of_mass), boss.can_finish(exo)])
	await d.snap("heart")
	# Walk in until the sign comes.
	Input.action_press(&"move_forward", 0.6)
	var got := -1
	for i in 240:
		d.look_at_point(boss.heart.global_transform * boss.heart.center_of_mass)
		await d.ticks(1)
		if exo.hands.mark.right == Hands.FINISH:
			got = i
			break
	Input.action_release(&"move_forward")
	d.say("sign to finish after %d ticks, heart %.1f m off" % [got, exo.eye.eye_now().distance_to(boss.heart.global_transform * boss.heart.center_of_mass)])
	tell("at the heart")
	await d.snap("heart_sign")
	Input.action_press(&"pile")
	await d.ticks(3)
	Input.action_release(&"pile")
	for i in 8:
		await d.ticks(14)
		d.say("  %d: hull %.0f dead %s busy %s" % [i, boss.hull if is_instance_valid(boss) else 0.0, boss.dead if is_instance_valid(boss) else true, exo.hands.busy()])
		if i == 1 or i == 3:
			await d.snap("finish_%d" % i)
	await d.ticks(60)
	await d.snap("after")
