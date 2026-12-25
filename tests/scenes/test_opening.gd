extends TestCase
## The opening, on a yard, with the real exo: however it ends, the player stands at the start with
## the suit in hand.

const START := Vector3(0, 0.4, 40)
const TURN := 2.4                 ## the way the suit looks at the start

## A city that only knows where the player starts.
class Town extends Node3D:
	func spawn_point(_name: StringName) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, TURN), START)

var scenes: Scenes
var exo: Exo

func run() -> void:
	yard(false)
	var town := Town.new()
	add_child(town)
	Game.city = town
	await ticks(2)
	Scenes.opened = false
	await _fresh()
	Scenes.forced = false
	await scenes.opening()
	check(scenes.cradle == null and exo.input_on, "Without a window no scene plays")
	Scenes.forced = true

	var t0 := _now()
	scenes.opening()
	check(not exo.input_on, "While the opening runs nobody walks")
	check(scenes.cam.current, "It begins outside the suit")
	var seen_inside := false
	var off := 0.0
	while scenes.now:
		await get_tree().process_frame
		if exo.cam.current:
			seen_inside = true
			off = maxf(off, absf(angle_difference(exo.eye.yaw, TURN)))
	check(_now() - t0 < 12.0, "The opening takes 12 seconds at most")
	check(seen_inside, "It ends in the pilot's own view, without a cut")
	check(off < 0.3, "From inside the pilot looks the way the suit stands (%.2f off at most)" % off)
	check(not is_instance_valid(scenes.life), "What flew past in it is gone: nobody meets a robot that is only a picture")
	await _is_ready("After the whole opening")
	check(Scenes.opened, "Who has seen it once gets the short one from then on")

	await _fresh()
	t0 = _now()
	await scenes.opening()
	check(_now() - t0 < 6.0, "The short one takes 6 seconds at most")
	await _is_ready("After the short opening")

	# The menu's concrete wall still stands before the picture when the scene is asked for.
	for seen: bool in [false, true]:
		var which := "short" if seen else "whole"
		Scenes.opened = seen
		await _fresh()
		var wall: MenuWall = Menu.wall
		wall.stand()
		t0 = _now()
		scenes.opening()
		await ticks(20)
		check(scenes._t == 0.0, "The %s opening waits while the wall stands" % which)
		wall.give()
		while scenes._t == 0.0 and _now() - t0 < 5.0:
			await get_tree().process_frame
		check(not Scenes.walled() and _now() - t0 < 3.0, "and begins when it breaks")
		while scenes.now:
			await get_tree().process_frame
		await _is_ready("After the %s opening behind the wall" % which)
		wall.up = false
		wall.visible = false
		wall.set_process(false)

	for at: float in [0.5, 1.7, 2.9, 4.0, 4.6, 5.6, 6.8, 8.0, 8.9, 9.6]:
		Scenes.opened = false
		await _fresh()
		scenes.opening()
		while scenes.now and scenes._t < at:
			await get_tree().process_frame
		_key(KEY_SPACE, true)
		await ticks(2)
		check(scenes.now == null, "A key ends it at once at %.1f s" % at)
		_key(KEY_SPACE, true, true)
		await ticks(3)
		check(exo.velocity.y < 1.0 and exo.air_jumps == exo.tune.air_jumps, "and the suit does not jump from that key, also when it is held")
		_key(KEY_SPACE, false)
		await _is_ready("Skipped at %.1f s" % at)
	Scenes.forced = false
	Game.city = null

func _fresh() -> void:
	if exo:
		exo.free()
	if scenes:
		if is_instance_valid(scenes.cradle):
			scenes.cradle.free()
		scenes.free()
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.transform = Game.city.spawn_point(&"start")
	add_child(exo)
	scenes = Scenes.new()
	add_child(scenes)
	await ticks(2)

func _is_ready(when: String) -> void:
	await ticks(45)
	var p := exo.global_position
	check(exo.input_on and exo.alive and not exo.brain.is_valid(), "%s the player has control" % when)
	check(exo.cam.current, "%s the view is the pilot's" % when)
	check(Vector2(p.x - START.x, p.z - START.z).length() < 0.3 and p.y < 0.4 and p.y > -0.05, "%s the suit stands at the start, on the ground (%.2f, %.2f, %.2f)" % [when, p.x, p.y, p.z])
	check(absf(angle_difference(exo.eye.yaw, TURN)) < 0.02 and absf(exo.eye.pitch) < 0.05, "%s it looks straight ahead" % when)
	check(exo.arms.visible and not scenes.cradle.body.visible and scenes.cradle.step == null, "%s nothing of the scene is left in the way" % when)
	check(not scenes.glass.visible and scenes.cam.attributes == null, "%s the picture is clear, and as bright as always" % when)

func _key(k: Key, down: bool, again := false) -> void:
	var e := InputEventKey.new()
	e.echo = again
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func _now() -> float:
	return Engine.get_process_frames() / 60.0
