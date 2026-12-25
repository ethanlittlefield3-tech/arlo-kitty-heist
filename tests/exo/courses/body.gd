extends Node
## Your own body in the real city: the long shadow, the feet on the roof, over an edge, running.
##   --part=roof, square or air for one of them
var d: Node

func run() -> void:
	var only := str(Game.args.get("part", ""))
	for part: String in ["roof", "square", "air"]:
		if only == "" or only == part:
			await call(part)

## Looks the way the sun throws the shadow, a little to the side of it.
func _along_the_shadow(aside: float, pitch: float) -> void:
	var rays := -(get_tree().get_first_node_in_group(&"sun") as Node3D).global_basis.z
	d.look(rad_to_deg(atan2(-rays.x, -rays.z)) + aside, pitch)

func roof() -> void:
	var exo: Exo = d.exo
	_along_the_shadow(-14.0, -24.0)
	await d.ticks(20)
	await d.snap("start_shadow")
	# To the edge, and straight down over it.
	var start := exo.global_position
	d.look_at_point(Vector3(0, start.y, -20))
	d.want.move = Vector2(0, 0.45)
	for i in 400:
		await d.ticks(1)
		var ahead := exo.feet_now + exo.facing() * 0.75
		if exo.ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 1.5).is_empty():
			break
	d.want.move = Vector2.ZERO
	await d.ticks(20)
	exo.eye.pitch = deg_to_rad(-62)
	await d.ticks(15)
	await d.snap("over_the_edge")

func square() -> void:
	var exo: Exo = d.exo
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(-20, 0.3, 30)))
	await d.ticks(30)
	_along_the_shadow(-16.0, -16.0)
	d.want.move = Vector2(0, 1)
	await d.ticks(50)
	await d.snap("run_a")
	_along_the_shadow(-20.0, -48.0)
	await d.ticks(9)
	await d.snap("run_b")
	d.want.move = Vector2.ZERO
	await d.ticks(40)

func air() -> void:
	var exo: Exo = d.exo
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(-20, 0.3, 30)))
	await d.ticks(30)
	_along_the_shadow(-12.0, -30.0)
	d.want.move = Vector2(0, 1)
	await d.ticks(40)
	d.want.jump = true
	await d.ticks(24)
	d.want.jump = false
	await d.ticks(3)
	d.want.jump = true
	await d.ticks(16)
	await d.snap("double_jump")
	d.want.jump = false
	exo.eye.pitch = deg_to_rad(-75)
	await d.until(func() -> bool: return exo.velocity.y < -7.0, 90)
	await d.snap("falling")
