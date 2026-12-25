extends Node
## What the signs in the middle cost, in microseconds a tick, at some places of the city.
##   bash tests/exo/drive.sh ../../controls/cost_course /tmp/out --dry
var d: Node
var exo: Exo

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	await d.ticks(20)
	for spot: StringName in [&"start", &"warmup_1", &"warmup_3", &"ground_2", &"boss"]:
		exo.respawn(d.city.call(&"spawn_point", spot))
		await d.ticks(20)
		var worst := {}
		var sum := {}
		for i in 48:
			d.look(i * 7.5, 0.0 if i % 2 == 0 else 12.0)
			await d.ticks(1)
			for what: Array in [["signs", exo.hands._look_ahead], ["hook", exo.grapple.find], ["pile", exo.pile.find.bind(14.0)], ["palm", exo.belt.palm.would_take], ["aim", exo.belt.aim_state]]:
				var t := Time.get_ticks_usec()
				for n in 5:
					(what[1] as Callable).call()
				var us := (Time.get_ticks_usec() - t) / 5.0
				sum[what[0]] = float(sum.get(what[0], 0.0)) + us / 48.0
				worst[what[0]] = maxf(float(worst.get(what[0], 0.0)), us)
		var line := ""
		for k: String in sum:
			line += "  %s %.0f (most %.0f)" % [k, sum[k], worst[k]]
		d.say("%s:%s" % [spot, line])
