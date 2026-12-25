extends Node
## A minute through the city the way a player would: off the roof, hook, swing, kick, slam.
var d: Node

func run() -> void:
	var exo: Exo = d.exo
	await d.snap("start")
	# Off the edge toward the station, hook its corner.
	d.look_at_point(Vector3(20, 22, -40))
	d.want.move = Vector2(0, 1)
	await d.ticks(60)
	await d.tap(&"jump")
	await d.ticks(18)
	await d.tap(&"thrust")
	await d.ticks(8)
	await d.snap("thrust")
	d.look_at_point(Vector3(18, 26, -20))
	await d.ticks(4)
	d.want.grapple = true
	var bit: int = await d.until(func() -> bool: return exo.grapple.holding(), 40)
	d.say("hook %s" % ("bit after %d" % bit if bit > 0 else "missed"))
	await d.snap("hooked")
	await d.turn(rad_to_deg(exo.eye.yaw) + 50.0, 8.0, 20)
	await d.ticks(20)
	await d.snap("swing")
	d.want.grapple = false
	await d.ticks(14)
	await d.snap("flying")
	d.want.move = Vector2.ZERO
	var fell: int = await d.until(func() -> bool: return exo.on_foot, 240)
	d.say("landed after %d" % fell)
	await d.snap("landed")
