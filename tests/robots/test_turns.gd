extends GadgetBench
## The robots on the street wait for their turn as well (robots/common/turns.gd): two robots at most
## attack at the same moment. Only who walks right up to one gets an answer at once.

const ATTACKS: Array[StringName] = [&"wind", &"slam", &"bash", &"shell", &"lay", &"wave", &"charge", &"ram", &"swing"]


class Waits extends Robot:
	func _build() -> void:
		var s := BoxShape3D.new()
		add_part(&"core", 500.0, null, Transform3D.IDENTITY, null, [s])


func run() -> void:
	await set_up()
	for id: StringName in [&"bulwark", &"paver", &"hive_truck"]:
		await _one(id)
	await done()


func _one(id: StringName) -> void:
	var two: Array[Robot] = []
	for i in 2:
		var w := Waits.new()
		w.position = Vector3(-40.0 + i * 5.0, 1.0, 40.0)
		add_child(w)
		two.append(w)
	await ticks(2)
	for w in two:
		w.may_attack()
	Game.exo.global_position = Vector3.ZERO
	Game.exo.velocity = Vector3.ZERO
	var bot := Game.spawn(id, Vector3(0, 0.2, -21))
	bot.look_at_from_position(bot.global_position, bot.global_position + Vector3.BACK)
	var did: Array[StringName] = []
	bot.connect(&"acted", func(what: StringName) -> void:
		if what in ATTACKS:
			did.append(what))
	for wait: StringName in [&"_slam_wait", &"_charge_wait", &"_shell_wait", &"_lay_wait", &"_wave_wait", &"_ram_wait"]:
		if wait in bot:
			bot.set(wait, 0.0)
	if &"_unload_wait" in bot:
		bot.set(&"_unload_wait", 99.0)          # letting its crawlers out is no attack
	for i in 100:
		for w in two:
			w.may_attack()
		await ticks(1)
	check(did.is_empty(), "%s: while two others attack it waits %s" % [id, did])
	two[0].attack_over()
	for i in 1200:
		if not did.is_empty():
			break
		await ticks(1)
	check(not did.is_empty(), "%s: one of them is done, and it is its turn" % id)
	check(RobotTurns.has(bot), "%s: nobody else begins while it is at it" % id)
	for i in 700:
		if bot.get(&"doing") == 0:
			break
		await ticks(1)
	check(bot.get(&"doing") == 0 and not RobotTurns.has(bot), "%s: when its attack is over it gives its turn back" % id)
	bot.queue_free()
	for w in two:
		w.queue_free()
	await ticks(3)
