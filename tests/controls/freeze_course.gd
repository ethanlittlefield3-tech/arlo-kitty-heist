extends Node
## Which press makes the game stand still? Plays each button many times in the real city and says
## how long the slowest ticks took, and right after what.
##   bash tests/exo/drive.sh ../../controls/freeze_course /tmp/out --from=warmup_1 --dry
var d: Node
var exo: Exo
var slow: Array = []
var last := 0
var doing := "standing"
var ticks_seen := 0

func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if last > 0:
		ticks_seen += 1
		var ms := (now - last) / 1000.0
		if ms > 12.0:
			slow.append([ms, doing, Engine.get_physics_frames()])
	last = now

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	await d.ticks(60)
	slow.clear()
	for spot: StringName in [&"warmup_1", &"warmup_2", &"ground_1", &"ground_5", &"boss"]:
		exo.respawn(d.city.call(&"spawn_point", spot))
		doing = "%s: standing" % spot
		await d.ticks(30)
		for i in 8:
			d.look(i * 45.0, 14.0)
			doing = "%s: hook" % spot
			await d.ticks(3)
			Input.action_press(&"grapple")
			await d.ticks(34)
			Input.action_release(&"grapple")
			doing = "%s: hook let go" % spot
			await d.ticks(20)
		exo.respawn(d.city.call(&"spawn_point", spot))
		await d.ticks(10)
		for what: StringName in [&"pile", &"guard", &"tether", &"puck", &"resonator"]:
			for i in 3:
				d.look(i * 120.0 + 20.0, 4.0)
				doing = "%s: %s" % [spot, what]
				await d.ticks(3)
				Input.action_press(what)
				await d.ticks(24)
				Input.action_release(what)
				await d.ticks(24)
	await d.ticks(200)
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	d.say("%d ticks, %d over 12 ms" % [ticks_seen, slow.size()])
	for i in mini(16, slow.size()):
		d.say("  %.0f ms in tick %d, %s" % [slow[i][0], slow[i][2], slow[i][1]])
	var by := {}
	for s: Array in slow:
		var k: String = (s[1] as String).get_slice(": ", 1)
		by[k] = int(by.get(k, 0)) + 1
	d.say("by what: %s" % by)
