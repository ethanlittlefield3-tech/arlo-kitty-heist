extends ReactCase
## What a robot does in the pull of a puck.


func run() -> void:
	await _near()
	await _on_its_chest()
	await _on_its_back()


func _near() -> void:
	await set_up()
	var r := walker(Vector3(-6, 0.1, -20), 8000.0)
	r.walk = Vector3(-5, 0, 0)
	await ticks(40)
	var free := Vector3(r.velocity().x, 0, r.velocity().z).length()
	look(Vector3(2, 0.2, -20))
	await tap(&"puck")
	var on := await until(func() -> bool: return r.react._since.has(&"puck"), 90)
	check(on >= 0, "A puck near it takes hold of it")
	await ticks(30)
	var slow := Vector3(r.velocity().x, 0, r.velocity().z).length()
	check(slow < free * 0.7, "It braces against the pull and gets on slowly (%.1f of %.1f m/s)" % [slow, free])
	check(r.react.aim_off > 0.1, "And it aims badly meanwhile")
	var d := Vector3.FORWARD
	var off := 0.0
	for i in 30:
		off = maxf(off, r.react.spoil(d).angle_to(d))
		await ticks(1)
	check(off > 0.08 and off < 0.6, "Its shots go wide, not wild (%.2f rad)" % off)
	await until(func() -> bool: return not r.react._since.has(&"puck"), 500)
	await ticks(60)
	check(r.react.aim_off < 0.01, "When the puck is gone it aims straight again")
	await done()


## A robot with a puck on it, and six blocks of concrete round it.
func _worn(faces: Vector3) -> ReactWalker:
	await set_up()
	var r := walker(Vector3(0, 0.1, -18), 8000.0, faces)
	r.react.temper = 0.0
	r.react.lifts = 0.0
	r.set_target(exo)
	for i in 6:
		box(Vector3(sin(i * 1.05) * 6.0, 0.5, -18 + cos(i * 1.05) * 6.0), Vector3(0.9, 0.9, 0.9), 700.0)
	await ticks(30)
	look(r.center())
	await tap(&"puck")
	return r


func _on_its_chest() -> void:
	var r := await _worn(Vector3.ZERO)
	var on := await until(func() -> bool: return r.react._since.has(&"puck") and belt.puck.grip != null, 60)
	check(on >= 0, "A puck sits on a big robot's chest: it knows")
	await ticks(50)
	check(r.react.pace < 0.8, "What clings to it slows it down (%.2f)" % r.react.pace)
	check(r.react.aim_off > 0.15, "And is in its way when it aims (%.2f)" % r.react.aim_off)
	var off := await until(func() -> bool: return belt.puck.state == GravityPuck.Is.FLY, 200)
	check(off >= 0, "It plucks the puck off")
	var near := INF
	for i in 150:
		await ticks(1)
		if belt.puck.state in [GravityPuck.Is.FLY, GravityPuck.Is.PULL]:
			near = minf(near, belt.puck.at.distance_to(exo.global_position + Vector3.UP))
	check(near < 6.0, "And throws it at the player (%.1f m)" % near)
	check(not r.react._since.has(&"puck") or belt.puck.grip == null or belt.puck.grip.robot != r, "It is rid of it")
	await done()


func _on_its_back() -> void:
	var r := await _worn(Vector3(0, 0, -100))
	await until(func() -> bool: return belt.puck.state == GravityPuck.Is.PULL, 60)
	var turned := 0.0
	var last := r.core.global_rotation.y
	var kept := true
	for i in 240:
		await ticks(1)
		turned += absf(wrapf(r.core.global_rotation.y - last, -PI, PI))
		last = r.core.global_rotation.y
		kept = kept and belt.puck.state == GravityPuck.Is.PULL
	check(kept, "On its back it does not get at the puck")
	check(turned > 1.0, "It turns after it (%.1f rad)" % turned)
	await done()
