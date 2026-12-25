extends "res://tests/controls/city_course.gd"
## The dash and its three flames, on the street and up in the air:
##   bash tests/exo/drive.sh ../../controls/dash_course /tmp/out --from=warmup_1 --size=1600x900

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	Hud.begin(exo, exo.cam)
	mark = Hud.sight.get(&"_mark")
	mark.book = "user://city_course.cfg"
	await d.ticks(40)
	exo.eye.pitch = 0.12
	await _dash()
	await d.ticks(7)
	await _shot("one_out")
	for i in 2:
		await d.ticks(12)
		await _dash()
	await d.ticks(20)
	await _dash()
	await d.ticks(3)
	await _shot("refused")
	await d.ticks(40)
	await _shot("coming_back")

func _dash() -> void:
	Input.action_press(&"thrust")
	await d.ticks(2)
	Input.action_release(&"thrust")

func _shot(what: String) -> void:
	tell("%s: %.2f dashes left, flames %.2f, shaking %.2f, %.1f m up" % [what, exo.charges, mark.dashes(), mark.no_dash(), exo.global_position.y])
	await d.snap(what)
