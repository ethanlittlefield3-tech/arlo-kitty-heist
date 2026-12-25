extends ExoCase
## The block's own ways up: nets and awnings throw you back, rising air carries you.

var city: City

func run() -> void:
	await _net()
	await _draft()
	await _block()

## A net, 6 x 6 m, with its cloth 3 m over the yard and something solid under it.
func _hang() -> CityNet:
	box(Vector3(0, 2.8, 0), Vector3(6, 0.2, 6))
	var n := CityNet.make(Vector2(6, 6))
	n.position = Vector3(0, 2.9, 0)
	place.add_child(n)
	return n

## Falls from there onto the net. Gives back how low and how high it came after that.
func _drop(from: float) -> Array[float]:
	await start(Vector3(0, from, 0))
	_hang()
	var low := INF; var hard := [0.0]
	exo.landed.connect(func(v: float) -> void: hard[0] = maxf(hard[0], v))
	for i in 200:
		await ticks(1)
		low = minf(low, exo.global_position.y)
		if exo.velocity.y > 1.0 or exo.on_foot: break
	var top := low
	for i in 120:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
		if exo.velocity.y < 0.0: break
	return [low, top, hard[0]]

func _net() -> void:
	var far := await _drop(40.0)
	check(far[1] > 2.9 + 8.0, "a fall of twelve storeys onto a net ends with a throw of more than 8 m (up to %.1f m)" % far[1])
	check(far[1] < 2.9 + 16.0, "a net never throws anybody over a house")
	check(far[2] == 0.0, "whoever falls into a net does not hit the ground")
	var near_ := await _drop(6.5)
	check(near_[1] > 2.9 + 3.0 and near_[1] < far[1] - 2.0, "a hop onto a net throws you over a storey high, a long fall much higher (%.1f and %.1f m)" % [near_[1], far[1]])
	await start(Vector3(0, 20, 0))
	_hang(); exo.air_jumps = 0
	for i in 200:
		await ticks(1)
		if exo.velocity.y > 1.0: break
	check(exo.velocity.y > 1.0 and exo.air_jumps == exo.tune.air_jumps, "a net gives the double jump back")
	await start(Vector3(0, 0, 0))
	_hang(); exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 2.92, 0)))
	await ticks(40)
	check(exo.on_foot and absf(exo.global_position.y - 2.9) < 0.1, "you can stand on a net and walk over it")
	await start(Vector3(4.5, 20, 0))
	_hang()
	await ticks(90)
	check(exo.global_position.y < 1.0, "beside the net you fall past it")

func _blow(high: float) -> CityDraft:
	var d := CityDraft.make(2.4, high)
	place.add_child(d)
	return d

func _draft() -> void:
	await start()
	_blow(14.0)
	await ticks(60)
	check(exo.global_position.y < 0.3, "whoever stands or walks on a grate stays on the ground")
	await tap(&"jump")
	var top := 0.0
	for i in 150:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	check(top > 12.0, "a jump into rising air goes up four storeys (%.1f m)" % top)
	check(top < 17.0, "and not through the clouds")
	var low := INF
	for i in 120:
		await ticks(1)
		low = minf(low, exo.global_position.y)
	check(low > 9.0, "at the top the air holds you up (%.1f m)" % low)
	want.move = Vector2(1, 0)
	await ticks(150)
	check(exo.global_position.y < 0.3 and exo.global_position.x > 3.0, "a push of the stick and you are out of it")
	want.clear()
	await start(Vector3(8, 0, 0))
	_blow(14.0)
	var light := crate(Vector3(0.4, 0.5, 0), 60.0); var heavy := crate(Vector3(-1.2, 0.6, 0), 2500.0, 1.2)
	var up := 0.0
	for i in 150:
		await ticks(1)
		up = maxf(up, light.global_position.y)
	check(up > 4.0, "rising air takes light things with it (%.1f m)" % up)
	check(heavy.global_position.y < 1.0, "and leaves heavy ones where they are")

func _block() -> void:
	place.free(); place = null
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	Game.arena = self
	add_child(city)
	await ticks(3)
	check(CityNet.all.size() >= 16, "there are at least 16 nets and awnings to jump on (%d)" % CityNet.all.size())
	check(CityDraft.all.size() >= 5, "there are at least 5 places with rising air (%d)" % CityDraft.all.size())
	var blocked := 0
	for n in CityNet.all:
		var at := n.global_position + Vector3.UP * 0.6
		var r := Phys.ray(self, at, at + Vector3.UP * 6.0, Layers.WORLD)
		if not r.is_empty(): blocked += 1; print("   no room over the net at ", n.global_position, ": ", r.position.y - at.y, " m")
	check(blocked == 0, "over every net there are 6 m of open air")
	blocked = 0
	for d in CityDraft.all:
		for k in 5:
			var side := Vector3.ZERO if k == 0 else Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 4) * (d.radius * 0.6)
			var at := d.global_position + side + Vector3.UP * 0.4
			var r := Phys.ray(self, at, at + Vector3.UP * (d.high - 1.5), Layers.WORLD)
			if not r.is_empty(): blocked += 1; print("   something is in the rising air at ", d.global_position, ": ", r.position.y)
	check(blocked == 0, "nothing stands in the rising air")
	var e: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	city.add_child(e); exo = e
	e.brain = func(i: ExoInput, _dt: float) -> void: i.move = want.move; i.jump = want.jump
	want.clear()
	await _ride(&"garage", 24.0, "the shaft in the garage's ramp carries you to its roof")
	await _ride(&"tower", 60.0, "the tower's shaft carries you from the lobby to the roof")
	# what carries it goes, and so does the net
	var was := CityNet.all.size()
	var first: CityNet = null
	for n in CityNet.all:
		if n.global_position.distance_to(CityLayout.SHOPS) < 40.0: first = n
	check(first != null, "the shops have awnings")
	if first == null: return
	Wreck.blast(first.global_position + Vector3.UP * 0.3, 3.0, 400.0, 100.0)
	await ticks(5)
	check(CityNet.all.size() < was, "an awning that is torn off throws nobody any more")

## Jumps into the air that rises in a building, and says how high it goes.
func _ride(id: StringName, least: float, rule: String) -> void:
	var d: CityDraft = null
	var at := CityPlans.get_plan(id).xf.origin
	for q in CityDraft.all:
		if Vector2(q.global_position.x - at.x, q.global_position.z - at.z).length() < 45.0 and (d == null or q.high > d.high): d = q
	if d == null:
		check(false, rule)
		return
	exo.put(Transform3D(Basis.IDENTITY, d.global_position + Vector3.UP * 0.1)); exo.velocity = Vector3.ZERO
	await ticks(10)
	await tap(&"jump")
	var top := 0.0
	for i in 600:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
		if top > least: break
	check(top > least, "%s (%.1f m)" % [rule, top])
