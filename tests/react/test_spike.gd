extends ReactCase
## What a robot does about a rail spike that stands in it.


func run() -> void:
	y = yard(false)
	Game.arena = y
	var e: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	e.position = Vector3(0, 0, 20)
	y.add_child(e)
	await ticks(10)
	check(Game.exo == e, "The real exo is there")
	var front := walker(Vector3(-8, 0.1, -10), 8000.0, Vector3(-8, 0, 100))
	var back := walker(Vector3(8, 0.1, -10), 8000.0, Vector3(8, 0, -100))
	await ticks(20)
	for r: ReactWalker in [front, back]:
		var s := RailSpike.new()
		s.exo = e
		s.plant(r.core, r.center() + Vector3(0, 0, 1.2), Vector3.FORWARD)
		e.pile.spikes.append(s)
	await ticks(60)
	check(front.can_act(), "At first it goes on with the spike in it")
	var out := await until(func() -> bool: return front.react._spikes().is_empty(), 480)
	check(out > 120, "It pulls a spike out of its chest after some seconds (%.1f s)" % ((out + 60) / 60.0))
	check(back.react._spikes().size() == 1, "In its back the spike stays")
	y.queue_free()
	await ticks(2)
