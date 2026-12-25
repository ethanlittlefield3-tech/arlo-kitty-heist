extends ReactCase
## What a robot does about a Resonator on its body.


func run() -> void:
	await _fork_in_front()
	await _fork_on_back()


func _fork_in_front() -> void:
	await set_up()
	var r := walker(Vector3(0, 0.1, -16), 8000.0, Vector3(0, 0, 0))
	r.react.temper = 0.0
	await ticks(20)
	look(r.center())
	await tap(&"resonator")
	var on := await until(func() -> bool: return not belt.resonator.forks.is_empty() and belt.resonator.forks[0].sits, 60)
	check(on >= 0, "A Resonator sits on its chest")
	var off := await until(func() -> bool: return belt.resonator.forks.is_empty() or not belt.resonator.forks[0].sits, 280)
	check(off > 0 and off < 200, "On its chest it slaps it off before it bursts (%.1f s)" % (off / 60.0))
	await done()


func _fork_on_back() -> void:
	await set_up()
	var r := walker(Vector3(0, 0.1, -16), 8000.0, Vector3(0, 0, -100))
	r.react.temper = 0.0
	await ticks(20)
	look(r.center())
	await tap(&"resonator")
	var on := await until(func() -> bool: return not belt.resonator.forks.is_empty() and belt.resonator.forks[0].sits, 60)
	check(on >= 0, "A Resonator sits on its back")
	var before := r.hull
	var turned := 0.0
	var last := r.core.global_rotation.y
	for i in 240:
		await ticks(1)
		turned += absf(wrapf(r.core.global_rotation.y - last, -PI, PI))
		last = r.core.global_rotation.y
	check(turned > 2.0, "On its back it can not reach it: it turns and turns after it (%.1f rad)" % turned)
	await ticks(120)
	check(r.hull < before, "And it bursts there")
	await done()
