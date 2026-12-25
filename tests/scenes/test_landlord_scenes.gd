extends TestCase
## The Landlord's entrance, his fall and the ending, on a yard, with the real exo and the real
## robot: however a scene ends, everything stands where it has to and the player has control.

var scenes: Scenes
var exo: Exo
var boss: Landlord

func run() -> void:
	yard(false)
	await ticks(2)
	Scenes.forced = true
	await _entrance(-1.0, Vector3(3, 0.1, 2))
	for at: float in [0.0, 1.3, 3.2, 5.0, 7.5]:
		await _entrance(at, Vector3(0, 0.1, 40))
	for from: Vector3 in [Vector3(0, 12.6, -5.4), Vector3(1.5, 0.1, 1.0)]:
		await _fall(-1.0, from)
	for at: float in [0.0, 1.0, 2.6, 4.4]:
		await _fall(at, Vector3(0, 12.6, -5.4))
	await _fall(-1.0, Vector3(4, 0.1, 31), true)
	for at: float in [-1.0, 0.0, 1.2, 3.0]:
		await _end(at)
	Scenes.forced = false

func _entrance(skip_at: float, stands: Vector3) -> void:
	await _fresh(stands)
	var was := boss.core.global_transform
	var t := await _play(func() -> void: scenes.landlord_arrives(boss), skip_at)
	var when := "After the entrance" if skip_at < 0.0 else "Entrance skipped at %.1f s" % skip_at
	check(t < 8.1, "%s took %.1f s" % [when, t])
	check(boss.core.global_position.distance_to(was.origin) < 0.6, "%s the Landlord stands where it was put (%.2f m off)" % [when, boss.core.global_position.distance_to(was.origin)])
	check(boss.process_mode != Node.PROCESS_MODE_DISABLED and not boss.dead, "%s it lives" % when)
	await _has_control(when)
	check(Vector2(exo.global_position.x, exo.global_position.z).length() > 16.0, "%s the player is not where it came up" % when)
	await ticks(60)
	check(boss.core.global_position.y > 9.0, "%s it still stands a second later" % when)

func _fall(skip_at: float, stands: Vector3, stays := false) -> void:
	await _fresh(stands)
	boss.die(Hit.make(Hit.PILE, 9999.0, boss.heart.global_position, Vector3.DOWN, exo, exo))
	await ticks(8)
	var t := await _play(func() -> void: scenes.landlord_falls(boss), skip_at)
	var when := "After the fall" if skip_at < 0.0 else "Fall skipped at %.1f s" % skip_at
	check(t < 7.4, "%s took %.1f s" % [when, t])
	await _has_control(when)
	var far := Vector2(exo.global_position.x, exo.global_position.z).length()
	check(far > 19.0, "%s the player stands clear of it (%.0f m)" % [when, far])
	if stays:
		check(exo.global_position.distance_to(stands) < 0.5, "Who stands far enough away is not moved")
	check(exo.hull >= 100.0 and not exo.no_harm, "%s nothing hurt the player, and from now on it can again" % when)
	check(exo.collision_mask == Layers.PLAYER_MASK, "%s the player touches the block again" % when)
	await ticks(160)
	check(boss.get(&"_falling") < 0.0, "%s the Landlord lies" % when)

func _end(skip_at: float) -> void:
	await _fresh(Vector3(0, 0.1, 27))
	scenes.wreck = Vector3.ZERO
	var t := await _play(func() -> void: scenes.ending(true, {}), skip_at)
	var when := "After the ending" if skip_at < 0.0 else "Ending skipped at %.1f s" % skip_at
	check(t < 8.0, "%s took %.1f s" % [when, t])
	check(scenes.cam.current and scenes.has_node("LastLook"), "%s the picture goes on behind the card" % when)
	check(not exo.arms.visible and not exo.input_on, "%s the pilot's arms are not in it and nobody walks" % when)
	var was := scenes.cam.global_position
	await ticks(30)
	check(scenes.cam.global_position.distance_to(was) > 0.02, "%s it moves on" % when)
	await ticks(60)
	# where it is in a picture of 1920 by 1080: the card's wall is broken open from 1080 to 1900
	var seen := scenes.cam.global_transform.affine_inverse() * (scenes.wreck + Vector3.UP * 3.0)
	var x := 960.0 + 540.0 * seen.x / -seen.z / tan(deg_to_rad(scenes.cam.fov * 0.5))
	check(seen.z < 0.0 and x > 1080.0 and x < 1900.0, "%s the wreck lies in the hole beside the card, not behind its words (%.0f)" % [when, x])

## Plays it, with a key at `skip_at` seconds, and answers how long it took.
func _play(what: Callable, skip_at: float) -> float:
	var t0 := Engine.get_process_frames()
	what.call()
	check(scenes.now != null and not exo.input_on, "While it runs nobody walks")
	while scenes.now:
		if skip_at >= 0.0 and scenes._t >= maxf(skip_at, scenes.now.hold + 0.02):
			_key(KEY_SPACE, true)
			await ticks(2)
			_key(KEY_SPACE, false)
			skip_at = 99.0
		await get_tree().process_frame
	return (Engine.get_process_frames() - t0) / 60.0

func _fresh(at: Vector3) -> void:
	for n: Node in [boss, exo, scenes]:
		if is_instance_valid(n):
			n.free()
	for n in Game.home().get_children():
		if n is SquareHole or n is RigidBody3D:
			n.free()
	await ticks(2)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = at
	add_child(exo)
	scenes = Scenes.new()
	add_child(scenes)
	boss = Game.spawn(&"landlord", Vector3.ZERO)
	await ticks(3)

func _has_control(when: String) -> void:
	await ticks(40)
	check(exo.input_on and exo.alive and exo.cam.current, "%s the player has control" % when)
	check(exo.on_foot and exo.global_position.y > -0.1, "%s the suit stands on the ground (%.2f)" % [when, exo.global_position.y])
	check(not scenes.glass.visible, "%s the picture is clear" % when)

func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
