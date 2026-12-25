extends TestCase
## What each robot's own motion adds, looked at on the robot itself. A robot that is not in the game
## yet is passed over.

var bot: Robot

func run() -> void:
	seed(5)
	yard()
	await the_hornet()
	await the_magpie()
	await the_balloonist()
	await the_truck()
	await the_bulwark()
	await all_of_them_can_be_thrown_about()

func less(a: float, most: float, rule: String) -> void:
	check(a < most, "%s (%.3f)" % [rule, a])

func more(a: float, least: float, rule: String) -> void:
	check(a > least, "%s (%.3f)" % [rule, a])

## A new one, alone in the yard. False: nobody has built it yet.
func put(kind: StringName, at: Vector3) -> bool:
	if is_instance_valid(bot):
		bot.free()
	for b in get_tree().get_nodes_in_group(&"loose") + get_tree().get_nodes_in_group(&"catchable"):
		if is_instance_valid(b):
			b.queue_free()
	await ticks(2)
	bot = null
	if not ResourceLoader.exists(Game.ROBOTS[kind]):
		return false
	Game.exo.global_position = Vector3.ZERO
	bot = Game.spawn(kind, at) as Robot
	await ticks(40)
	return bot != null

func kill() -> void:
	bot.die(Hit.make(Hit.PILE, 9999.0, bot.center() + Vector3(0, 0, -1), Vector3(0.2, 0, 1), null, null, 4000.0))

func falls() -> bool:
	return is_instance_valid(bot) and bot.motion.fall != null and bot.motion.fall.phase != RobotFall.Phase.DONE

## How a part is turned against the body, from how it sits there by itself, in degrees.
func turned(p: RobotPart) -> float:
	var own := p.holder.global_basis.orthonormalized().inverse() * p.global_basis.orthonormalized()
	return rad_to_deg((p.rest.basis.orthonormalized().inverse() * own).get_rotation_quaternion().get_angle())

func the_hornet() -> void:
	if not await put(&"hornet", Vector3(0, 14, -26)):
		return
	bot.set(&"calm", true)
	await ticks(60)
	var pod := bot.part(&"PodFL")
	var still := turned(pod)
	bot.core.push(bot.core.global_basis.x * bot.mass_total * 8.0)
	var most := 0.0
	for i in 20:
		await ticks(1)
		most = maxf(most, turned(pod))
	less(still, 3.5, "The Hornet's rotors sit level while it hangs in the air (degrees)")
	more(most, 4.0, "They tilt against a shove before its body does (degrees)")
	kill()
	var spins: Array = bot.get(&"_spin")
	var fast: float = spins.max()
	var took := 0
	while falls() and took < 300:
		await ticks(1)
		took += 1
	var off := 0
	for id: StringName in [&"PodFL", &"PodFR", &"PodBL", &"PodBR"]:
		if not is_instance_valid(bot.part(id)) or bot.part(id).loose:
			off += 1
	check(off >= 2, "Dead, it loses at least two rotors (%d)" % off)
	less((spins.max() as float) / maxf(fast, 0.01), 0.75, "and the others run down on its way to the ground (share of their speed)")
	check(took > 40 and took < 290, "It falls and breaks up on the ground (%.1f s)" % (took / 60.0))

func the_magpie() -> void:
	if not await put(&"magpie", Vector3(0, 16, -26)):
		return
	kill()
	await ticks(45)
	var up := -INF
	for id: StringName in [&"wing_l", &"wing_r"]:
		var w := bot.part(id)
		if not is_instance_valid(w) or w.loose:
			continue
		var side := 1.0 if id == &"wing_r" else -1.0
		var tip := w.global_transform * Vector3(side * 2.2, 0, 0.2)
		up = maxf(up, (tip - w.global_position).dot(bot.core.global_basis.y))
	more(up, 0.8, "A dead Magpie does not glide: the wind folds its wings up (metres its wing tip is over its shoulder)")

func the_balloonist() -> void:
	if not await put(&"balloonist", Vector3(0, 15, -26)):
		return
	await ticks(60)
	var from := bot.core.global_position.y
	kill()
	var hands: Array = bot.get(&"_hands")
	var was: Vector3 = hands[0]
	var waved := 0.0
	var took := 0
	while falls() and took < 300:
		await ticks(1)
		took += 1
		waved += (hands[0] as Vector3).distance_to(was)
		was = hands[0]
	more(waved, 2.0, "A dead Balloonist's cab goes down with waving hands (metres its hand went)")
	less(took / 60.0, sqrt(2.0 * from / 12.0) + 0.35, "Nothing holds it up any more: it drops like a stone (seconds)")
	var cab := bot.core
	var hit := cab.global_position.y
	var high := hit
	for i in 60:
		await ticks(1)
		if is_instance_valid(cab):
			high = maxf(high, cab.global_position.y)
	less(high - hit, 0.8, "It lands heavy: it does not jump up again (metres)")

func the_truck() -> void:
	if not await put(&"hive_truck", Vector3(0, 0.2, -30)):
		return
	bot.set(&"idle", true)
	await ticks(60)
	var nose := func() -> float: return rad_to_deg(asin(clampf(-bot.core.global_basis.z.y, -1.0, 1.0)))
	var level: float = nose.call()
	bot.call(&"begin_ram")
	var low := 0.0
	var high := 0.0
	for i in 100:
		await ticks(1)
		low = minf(low, nose.call() - level)
		if i > 44:
			high = maxf(high, nose.call() - level)
	less(low, -1.2, "Before the Hive Truck rams it digs its nose in (degrees)")
	more(high, 1.2, "and its nose comes up when it shoots off (degrees)")
	var gate := bot.motion.joint(&"door")
	var inward := 0.0
	bot.call(&"begin_unload")
	for i in 420:
		if i % 25 == 0:
			bot.motion.flinch(bot.center(), Vector3(0.2, 0, 1), 1.5)
		await ticks(1)
		if (bot.get(&"door") as float) < 0.01:
			inward = minf(inward, gate.r.x)
	more(inward, -0.02, "Its door never swings into the box (radians)")
	less(rad_to_deg(gate.most), 15.0, "and claps only a little (degrees)")

func the_bulwark() -> void:
	if not await put(&"bulwark", Vector3(0, 0.2, -7)):
		return
	bot.set(&"calm", true)
	bot.set(&"idle", true)
	bot.look_at_from_position(bot.global_position, bot.global_position + Vector3.BACK)
	await ticks(60)
	var plate := bot.part(&"shield")
	var beside := func() -> float: return (bot.core.global_transform.affine_inverse() * plate.global_position).x
	for act: Array in [[&"begin_bash", 100], [&"begin_slam", 130]]:
		var from := bot.core.global_rotation.y
		var low := INF
		var round_ := 0.0
		var off := 0
		bot.call(act[0])
		for i: int in act[1]:
			await ticks(1)
			round_ = maxf(round_, absf(angle_difference(from, bot.core.global_rotation.y)))
			for x: float in [-2.2, 2.2]:
				low = minf(low, (plate.global_transform * Vector3(x, -2.5, -0.6)).y)
			var fist := bot.part(&"forearm_r").global_transform * Vector3(0, -1.6, 0)
			off += 1 if fist.distance_to(plate.global_transform * Vector3(0.75, 0, 0)) > 0.4 else 0
		more(low, 0.0, "%s: the Bulwark's shield never goes into the street (metres over it)" % act[0])
		less(round_, 0.35, "%s: and whoever it meets does not throw it round (radians)" % act[0])
		less(off, 17, "%s: its hands stay on the shield, but for the blink in which it falls (ticks off it)" % act[0])
	await ticks(60)
	less(absf(beside.call()), 0.35, "Standing, the Bulwark has its shield before it (metres off the middle)")
	bot.open_up(1.2, &"stagger")
	await ticks(36)
	more(absf(beside.call()), 0.8, "Out of step its shield swings open like a gate (metres off the middle)")
	await ticks(110)
	less(absf(beside.call()), 0.35, "and is shut again after it (metres off the middle)")

func all_of_them_can_be_thrown_about() -> void:
	for kind: StringName in Game.ROBOTS:
		if not await put(kind, Vector3(0, 0.3 if kind in [&"bulwark", &"paver", &"hive_truck", &"crawler", &"landlord"] else 15.0, -34)):
			continue
		var bad := false
		var far := 0.0
		# What holds is asked here, not what breaks.
		bot.max_hull = 1e9
		bot.hull = 1e9
		for p in bot.parts:
			p.breaks = false
			p.tear_force = INF
			p.tear_dist = INF
		for i in 300:
			if bot.dead:
				break
			match randi() % 30:
				24: bot.open_up(randf_range(0.2, 1.4), [&"trip", &"stun", &"jam"][randi() % 3])
				25: bot.call(&"_use_opening")
				0: bot.motion.flinch(bot.center() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), 2.0)
				1: bot.stun(randf_range(0.1, 0.6))
				2: bot.motion.heave(bot.center(), Vector3(1, 0, 0), 1.0)
				3: bot.motion.bump(2.5)
			if i % 120 == 60:
				bot.hauled(true)
			elif i % 120 == 90:
				bot.hauled(false)
			await ticks(1)
			for p: RobotPart in bot.parts:
				# Lying there, its own code draws its legs in: that is not looked at here.
				if p.loose or p.hold != RobotPart.Hold.SERVO or bot.is_down() and bot.motion.stands(p):
					continue
				bad = bad or not p.global_position.is_finite()
				far = maxf(far, p.global_position.distance_to(p.goal.origin))
		check(not bad, "%s: every part has a place, however it is thrown about" % bot.hud_name)
		less(far, 1.2 * maxf(bot.size, 1.0), "%s: and none is torn from it by its own motion (metres off its place)" % bot.hud_name)
		if not bot.dead:
			kill()
		var took := 0
		while falls() and took < 360:
			await ticks(1)
			took += 1
		check(took < 330, "%s: dead, it is down and in pieces in time (%.1f s)" % [bot.hud_name if is_instance_valid(bot) else String(kind), took / 60.0])
