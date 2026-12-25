extends HandsCase
## The guard is one button, and one button alone must not win a fight: what a robot in step holds on
## to, and a bird that flies, stay out of the hand. Thrown out of step they come.

func run() -> void:
	await _rack()
	await _dropped()
	await _bird()
	await _small_ones()
	up(&"guard")

func meet(kind: StringName, at: Vector3) -> Robot:
	await start()
	var r := Game.spawn(kind, at) as Robot
	r.reparent(place)
	await ticks(10)
	return r

## The guard held up and the eye on it, for so many ticks: what is in the hand then.
func hold_at(r: Robot, n: int) -> Array:
	down(&"guard")
	for i in n:
		if is_instance_valid(r):
			aim_at(r.center())
		await ticks(1)
	return exo.belt.palm.held.map(func(h: Object) -> Node3D: return h.get(&"body"))

func _rack() -> void:
	var r := await meet(&"balloonist", Vector3(0, 7, -14)) as Balloonist
	check(r.bomb_count() == 4, "four bombs hang on its rack")
	r.set_physics_process(true)
	var had := r.bomb_count()
	var got := await hold_at(r, 45)
	check(got.all(func(b: Node3D) -> bool: return not b is AirBomb or (b as AirBomb).state != AirBomb.State.RACK), "the palm held up at a Balloonist in step takes none off the rack")
	check(r.bomb_count() >= had - 1, "they stay on their clamps (%d of %d; it may have thrown one itself)" % [r.bomb_count(), had])
	up(&"guard")
	await ticks(30)
	exo.hull = 100.0
	r.open_up(2.0, &"trip")
	had = r.bomb_count()
	await hold_at(r, 60)
	check(exo.belt.palm.held.any(func(h: Object) -> bool: return h.get(&"body") is AirBomb), "thrown out of step it can not hold them: they come into the palm (%d of %d left)" % [r.bomb_count(), had])
	r.queue_free()

## What it lets go of is anybody's: that is how its bombs are sent back.
func _dropped() -> void:
	var r := await meet(&"balloonist", Vector3(0, 9, -12)) as Balloonist
	var b := r.bombs[0]
	check(b.has_meta(&"no_palm"), "its clamps hold a bomb that hangs on them")
	r.call(&"_open", 0, Vector3.ZERO)
	check(not b.has_meta(&"no_palm"), "one that it drops is free")
	down(&"guard")
	for i in 40:
		if is_instance_valid(b):
			aim_at(b.global_position)
		await ticks(1)
		if exo.belt.palm.has(b):
			break
	check(is_instance_valid(b) and exo.belt.palm.has(b), "and the palm catches it in the air")
	for i in 50:
		aim_at(r.center() + r.velocity() * 0.3)
		await ticks(1)
	up(&"guard")
	await ticks(60)
	var left := r.hull01() if is_instance_valid(r) else 0.0
	check(left < 0.65, "sent back it costs the one who dropped it a good third of its hull at least (%.2f left)" % left)
	if is_instance_valid(r):
		r.queue_free()
	await ticks(4)

func _bird() -> void:
	var r := await meet(&"magpie", Vector3(0, 6, -12)) as Magpie
	var got := await hold_at(r, 60)
	check(not got.any(func(b: Node3D) -> bool: return Phys.robot_of(b) == r), "a Magpie that flies does not come into the hand")
	up(&"guard")
	r.queue_free()
	await ticks(4)
	r = await meet(&"magpie", Vector3(0, 5, -10)) as Magpie
	r.stun(1.6)
	check(r.is_open(), "stunned it stands open")
	got = await hold_at(r, 40)
	check(got.any(func(b: Node3D) -> bool: return Phys.robot_of(b) == r), "and then the hand takes the whole bird")
	r.queue_free()
	await ticks(4)

## A kite is small: the hand takes one as it flies, that is what it is for.
func _small_ones() -> void:
	var r := await meet(&"kites", Vector3(0, 5, -11)) as Kites
	down(&"guard")
	var got := false
	for i in 90:
		if is_instance_valid(r) and not r.living().is_empty():
			aim_at((r.living()[0] as Node3D).global_position)
		await ticks(1)
		got = got or exo.belt.palm.held.any(func(h: Object) -> bool: return Phys.robot_of(h.get(&"body")) == r)
	check(got, "a kite, small as it is, comes into the hand out of full flight")
	up(&"guard")
	await ticks(4)
