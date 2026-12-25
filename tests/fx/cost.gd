extends PlayRun
## What the effects cost a real graphics card, in the real street, on each level of quality. Run it on
## the laptop with nothing else open (about 70 seconds):
##   godot --path . --fullscreen res://tests/play/play.tscn -- --do=../../fx/cost
## Prints one line for each: the card's time without it, with it on average, at its worst, and the script's.

const SHOTS := [
	["ten blows on a wall", 0.0], ["a wall breaks 6 m away", 0.0], ["a blast 14 m away", 0.0], ["a house comes down 15 m away", 0.0],
	["two houses, a second apart", 0.0], ["in the middle of the dust", 0.0], ["a car burns 8 m away", 0.0],
]
var _rid: RID
var _fire: Object

func play() -> void:
	title = "fx-cost"
	bot.on = false
	Game.exo.set(&"no_harm", true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_rid, true)
	var rows: Array[Dictionary] = []
	Quality.hold = true                   # nothing of this goes into the player's own settings
	for level: String in ["low", "medium", "high"]:
		Quality.level = ["low", "medium", "high"].find(level)
		Quality.apply()
		await _frames_of(90)
		print("--- %s: %s at %s" % [level, RenderingServer.get_video_adapter_name(), get_viewport().size])
		for i in SHOTS.size():
			put(Vector3(-6, 0.2, 20), 0.0)
			Fx.clear()
			var base := await _frames_of(40)
			var from := Time.get_ticks_usec()
			_do(i)
			var script_ms := (Time.get_ticks_usec() - from) / 1000.0
			var with := await _frames_of(110, i == 4)
			if _fire:
				_fire.call(&"stop")
				_fire = null
			rows.append({"level": level, "what": SHOTS[i][0], "before": base.mean, "mean": with.mean, "worst": with.most, "script": script_ms})
			print("%-32s before %5.2f ms   with it %5.2f ms   worst %5.2f ms   script %4.2f ms" % [SHOTS[i][0], base.mean, with.mean, with.most, script_ms])
	numbers.fx = rows
	result(true, "The effects' cost was measured")

func _do(i: int) -> void:
	var at := Game.exo.global_position + Vector3(0, 0, -15)
	match i:
		0:
			for k in 10:
				Fx.hit(at + Vector3(k * 2.5 - 12.0, 2, 8), Vector3.BACK, 1.6, &"concrete")
		1: Fx.play(&"wall_break", at + Vector3(0, 2, 9), 2.0, Vector3.BACK)
		2: Fx.play(&"blast", at + Vector3(0, 0.5, 1), 1.5, Vector3.UP)
		3, 4: Fx.play(&"collapse", at, 8.0, Vector3.UP)
		5: Fx.play(&"collapse", at + Vector3(0, 0, 13), 8.0, Vector3.UP)
		6: _fire = Fx.loop(&"fire", Game.exo, Vector3(0, 0.5, -8))

func _frames_of(n: int, again := false) -> Dictionary:
	var sum := 0.0
	var most := 0.0
	var from := Time.get_ticks_msec()
	for i in n:
		if again and Time.get_ticks_msec() - from > 1000:
			again = false
			_do(3)
		await RenderingServer.frame_post_draw
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(_rid)
		sum += ms
		most = maxf(most, ms)
	return {"mean": sum / n, "most": most}
