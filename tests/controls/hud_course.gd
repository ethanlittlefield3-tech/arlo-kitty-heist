extends "res://tests/controls/city_course.gd"
## The whole picture as the player has it: the real display with the sign in the middle, at the
## moments that matter for the hands. Pictures only make sense large:
##   bash tests/exo/drive.sh ../../controls/hud_course /tmp/out --from=warmup_1 --size=1600x900

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	Hud.begin(exo, exo.cam)
	mark = Hud.sight.get(&"_mark")
	mark.book = "user://city_course.cfg"
	mark.forget()
	await d.ticks(40)
	Hud.prompt(&"pile", "Ram the wall")
	await d.ticks(30)
	await d.snap("prompt")
	Hud.prompt_done()
	var car := nearest(&"car")
	for i in 420:
		var to := car.global_position - exo.global_position
		to.y = 0.0
		if to.length() < 11.0:
			break
		d.look_at_point(car.global_position + Vector3.UP * 0.6)
		Input.action_press(&"move_forward")
		await d.ticks(1)
	Input.action_release(&"move_forward")
	d.look_at_point(car.global_position + Vector3.UP * 0.5)
	await d.ticks(40)
	tell("at a car")
	await d.snap("car")
	Input.action_press(&"grapple")
	await d.ticks(70)
	Input.action_press(&"pile")
	await d.ticks(50)
	tell("the car wound up")
	await d.snap("wound_up")
	Input.action_release(&"pile")
	await d.ticks(30)
	Input.action_release(&"grapple")
	Input.action_press(&"guard")
	await d.ticks(50)
	tell("the guard up")
	await d.snap("guard")
	Input.action_release(&"guard")
	mark.forget()
