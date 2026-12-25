extends ExoCase
## How hard it hits. The exo has 100 points; the owner's word for the whole game is "medium".

var r: Landlord
var blows: Array[Array] = []      ## [tick, points, what it was doing]
var t := 0


func fight(seconds: float, each := Callable()) -> void:
	for i in int(seconds * 60.0):
		await ticks(1)
		t += 1
		if each.is_valid():
			each.call()


func run() -> void:
	seed(4)
	await start(Vector3(4.2, 0, -9.3))
	r = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	exo.no_harm = true
	exo.hurt.connect(func(h: Hit) -> void: blows.append([t, h.amount, r.act_name()]))
	await ticks(10)
	var stay := func() -> void: r._rest = maxf(r._rest, 99.0)

	r._start(Landlord.Do.STOMP)
	var shown := -1
	var from := t
	for i in 110:
		await fight(1.0 / 60.0, stay)
		if not blows.is_empty():
			shown = t - from
			break
	check(blows.size() == 1 and blows[0][1] >= 35.0 and blows[0][1] <= 45.0, "An aimed foot is a big blow (%s)" % [blows])
	check(shown > 42, "and it is up for more than 0.7 s before it comes down (%.2f s)" % (shown / 60.0))
	await fight(3.0, stay)
	blows.clear()

	exo.global_position = r.core.global_position + Vector3(0, -r.core.global_position.y + 0.05, -26)
	exo.velocity = Vector3.ZERO
	from = t
	r._start(Landlord.Do.SLAM)
	await fight(3.5, stay)
	check(blows.any(func(b: Array) -> bool: return b[1] >= 35.0 and b[1] <= 45.0 and b[0] - from > 42), "The wave of a slam is a big one, and it rears up first (%s)" % [blows])

	# Shells that all come down on one place, while it stands still. Two that hit hold the second
	# back; the exo is put back each time, or the first would throw it clear.
	blows.clear()
	await fight(4.0, stay)
	var spot := r.core.global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, -24)
	exo.global_position = spot
	r.set_process_mode(Node.PROCESS_MODE_DISABLED)
	for i in 5:
		LandlordShell.shoot(r, spot + Vector3(0, 20, 0), spot, 2.0 + i * 0.4)
	await fight(6.0, func() -> void:
		stay.call()
		exo.global_position = spot
		exo.velocity = Vector3.ZERO)
	r.set_process_mode(Node.PROCESS_MODE_INHERIT)
	var big := blows.filter(func(b: Array) -> bool: return b[1] > 25.0)
	check(blows.size() >= 3 and big.size() == 1, "Two big ones never come within 1.5 s (%s)" % [blows])

	# A player who goes down and gets up elsewhere.
	r._rest = 0.0
	await fight(1.0)
	r.hull -= 700.0
	var left := r.hull
	exo.no_harm = false
	exo.hull = 1.0
	exo.take_hit(Hit.make(Hit.SLAM, 50.0, exo.global_position, Vector3.UP, r, r))
	check(not exo.alive, "The player is down")
	blows.clear()
	await fight(1.7)
	var there := Transform3D(Basis.IDENTITY, r.core.global_position * Vector3(1, 0, 1) + Vector3(60, 0.1, 40))
	exo.respawn(there)
	exo.no_harm = true
	var before := r.core.global_position.distance_to(exo.global_position)
	await fight(1.5)
	check(blows.is_empty(), "He gets up in peace")
	await fight(18.0)
	var now := r.core.global_position.distance_to(exo.global_position)
	check(now < before - 12.0, "It finds him again by itself (%.0f m, then %.0f)" % [before, now])
	check(r.hull <= left, "and keeps its damage")
