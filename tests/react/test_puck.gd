extends ReactCase
## What a robot does in the pull of a puck.


func run() -> void:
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
