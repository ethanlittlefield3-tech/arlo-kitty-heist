extends Node
## What the pilot sees at the start: straight ahead, both sides, down at the street.
var d: Node

func run() -> void:
	await d.snap("start")
	await d.turn(rad_to_deg(d.exo.eye.yaw) + 70.0, -8.0, 20)
	await d.snap("left")
	await d.turn(rad_to_deg(d.exo.eye.yaw) - 140.0, -20.0, 20)
	await d.snap("right")
