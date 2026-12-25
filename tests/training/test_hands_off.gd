extends ChallengeCase
## Hands off: only the city hurts the robot, and a player who throws what stands about beats it.

func run() -> void:
	await open(&"hands_off")
	var r: Robot = ch.robot
	await ticks(60)
	check(r.global_position.distance_to(ch.AT + Vector3.UP * 1.9) < 3.0 and r.hull == r.max_hull, "It waits on the square, whole")
	await _hands()
	await _again()
	_play()
	await over(240.0)
	say_score()
	print("  %d throws, %d suits" % [ch.throws, mode.deaths])
	check(ch.score > 0.0, "A player who only throws things beats it")
	close()

## By hand it costs it nothing, by car it does.
func _hands() -> void:
	var r: Robot = ch.robot
	await bot.press(&"move_forward", 12)
	check(ch.running, "The first step starts the clock")
	r.set(&"idle", true)
	var h := Hit.make(Hit.PILE, 140.0, r.center(), Vector3.LEFT, exo, exo)
	Hit.deal(r.core, h)
	check(r.hull == r.max_hull and not r.dead, "A ram costs it nothing")
	Hit.deal(r.core, Hit.make(Hit.SPIKE, 90000.0, r.center(), Vector3.LEFT, exo, exo))
	check(r.hull == r.max_hull and not r.dead, "Not even one that would end it")
	Hit.deal(r.core, Hit.make(Hit.CRUSH, 300.0, r.center(), Vector3.LEFT, exo, null))
	check(r.hull < r.max_hull, "Something heavy does")
	bot.rest()

## Tab: a new robot, and everything stands where it stood.
func _again() -> void:
	var was: Robot = ch.robot
	var car: Node3D = ch._ground._cars[0][3]
	var n: int = ch._ground._cars.size()
	check(n >= 8, "Enough cars stand round the square (%d)" % n)
	var from: Vector3 = car.global_position
	(car as RigidBody3D).sleeping = false
	(car as RigidBody3D).linear_velocity = Vector3(0, 6, 12)
	await ticks(90)
	check(car.global_position.distance_to(from) > 2.0, "(One is knocked away)")
	mode.panel()
	await ticks(60)
	check(is_instance_valid(ch) and not is_instance_valid(was) and ch.robot.hull == ch.robot.max_hull and not ch.running and mode.waiting, "Tab brings a new one at once")
	check(ch._ground._cars.all(func(c: Array) -> bool: return is_instance_valid(c[3]) and c[3].global_position.distance_to(c[1].origin) < 0.5), "And every car is back in its place")
	check(exo.global_position.distance_to(ch.start_spot().origin) < 0.8, "The player too")

func _play() -> void:
	await bot.press(&"move_forward", 8)
	var r: Robot = ch.robot
	var no := {}                          # what could not be hooked: not that one again
	var had := r.hull                     # when a throw last did something
	var since := 0
	while bot.going.call():
		await bot.wait(1)
		if not is_instance_valid(r) or r.dead:
			return
		if r.hull < had - 30.0:
			print("  %5.1f s  %d%% left after %d throws" % [ch.clock, ceili(r.hull01() * 100.0), ch.throws])
			had = r.hull
			since = ch.throws
		# From far away nothing arrives with any weight, and what lies on it catches the rest.
		var gap := exo.global_position.distance_to(r.center())
		if ch.clock > 5.0 and (gap > 32.0 or (gap > 14.0 and ch.throws > since + 4)):
			await bot.walk(r.center(), 20.0 if gap > 32.0 else 11.0, 150)
			since = ch.throws
		var car := _thing(r, no)
		if car == null:
			no.clear()
			await bot.walk(r.center(), 14.0, 60)
			continue
		if not await bot.hook(car):
			no[car] = true
			continue
		await bot.wait(8)
		if is_instance_valid(r) and not r.dead:
			await bot.throw_at(_mouth(r))
		await bot.wait(14)

func _mouth(r: Robot) -> Vector3:
	var p := r.part(&"throat")
	return p.global_position + Vector3.UP * 0.6 if p and p.weak else r.center() + Vector3.UP * 0.6

## The nearest heavy thing in sight, the heavier the better.
func _thing(r: Robot, no: Dictionary) -> Node3D:
	var best: Node3D = null
	var worth := 0.0
	for b in get_tree().get_nodes_in_group(&"loose"):
		if not b is RigidBody3D or (b as RigidBody3D).freeze or no.has(b) or Phys.robot_of(b) == r:
			continue
		var kg := Phys.mass(b)
		if kg < 300.0 or kg > 4000.0:
			continue
		var at: Vector3 = (b as Node3D).global_position + Vector3.UP * 0.7
		var d := exo.global_position.distance_to(at)
		if d < 3.0 or d > 45.0 or absf(at.y - exo.global_position.y) > 8.0:
			continue
		var w := sqrt(kg) / (12.0 + d)
		if w > worth and Phys.ray(self, exo.eye.eye_now(), at, Layers.WORLD).is_empty():
			worth = w
			best = b
	return best
