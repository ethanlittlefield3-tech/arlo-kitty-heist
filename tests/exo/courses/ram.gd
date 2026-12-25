extends Node
## Through the wall of the Exchange, seen from inside the suit.
var d: Node

func run() -> void:
	var exo: Exo = d.exo
	exo.respawn(Transform3D(Basis.looking_at(Vector3(0, 0, -1), Vector3.UP), Vector3(-6.5, 0.1, -5.8)))
	await d.ticks(20)
	await d.snap("before")
	d.want.pile = true
	await d.ticks(70)
	await d.snap("cocked")
	d.want.pile = false
	d.want.move = Vector2(0, 1)
	await d.ticks(8)
	await d.snap("lunge")
	var hit := [false]
	exo.pile_hit.connect(func(_h: Hit) -> void: hit[0] = true)
	await d.until(func() -> bool: return hit[0], 60)
	await d.ticks(1)
	await d.snap("hit")
	await d.ticks(4)
	await d.snap("in_it")
	await d.ticks(5)
	await d.snap("in_it")
	await d.ticks(6)
	await d.snap("through")
	await d.ticks(10)
	await d.snap("inside")
	d.want.move = Vector2.ZERO
	await d.ticks(20)
	await d.turn(rad_to_deg(exo.eye.yaw) + 180.0, 0.0, 24)
	await d.snap("looking_back")
