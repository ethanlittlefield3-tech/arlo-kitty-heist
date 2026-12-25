extends TestCase
## Slow time: a big block of a building that comes down in front of you slows it for a moment,
## and while it is slow only so many physics steps run as that time needs.

const STEP := 1.0 / 60.0

class House extends Node3D:
	var full_kg := 3_000_000.0

var longest := 0.0           # the longest physics step seen, in seconds of the game's time

func run() -> void:
	Game.headless = false                       # time only bends where there is a picture
	var fps := Engine.max_fps
	Engine.max_fps = 60
	await _steps()
	await _smooth()
	await _moment()
	Engine.max_fps = fps
	Game.headless = true

func _process(_dt: float) -> void:
	longest = maxf(longest, Engine.time_scale / Engine.physics_ticks_per_second)

func _steps() -> void:
	Game.slowmo(0.35, 0.5, true)
	await real(0.25)
	check(is_equal_approx(Engine.time_scale, 0.35) and Engine.physics_ticks_per_second == 21, "At a third of the speed a third of the physics steps run (%d a second)" % Engine.physics_ticks_per_second)
	await get_tree().physics_frame
	near(get_physics_process_delta_time(), STEP, 0.0002, "And a step is still a sixtieth of a second of the game's time")
	Game.hitstop(0.06)
	await real(0.03)
	check(Engine.time_scale < 0.05 and Engine.physics_ticks_per_second == 21, "A hit stop inside a slow moment stops time and leaves the steps alone")
	await real(0.6)
	check(is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 60, "Afterwards time and steps are as they were (%.2f, %d)" % [Engine.time_scale, Engine.physics_ticks_per_second])
	Game.hitstop(0.06)
	await real(0.03)
	check(Engine.time_scale < 0.05 and Engine.physics_ticks_per_second == 60, "A hit stop by itself never touches the steps")
	await real(0.06)
	check(is_equal_approx(Engine.time_scale, 1.0), "And time is back at once after it")
	Game.slowmo(0.4, 0.2)
	await real(0.1)
	check(is_equal_approx(Engine.time_scale, 0.4) and Engine.physics_ticks_per_second == 60, "The short slow motion of a finishing move is as it was")
	await real(0.2)
	await get_tree().physics_frame
	Game.slowmo(0.04, 0.1)                      # in a step, as every blow does
	await get_tree().process_frame
	check(Game.real < 0.05, "A picture in which a blow stops time does not count as a long one (%.3f s)" % Game.real)
	await real(0.2)

## Something that flies at an even speed is drawn at an even speed all the way through.
func _smooth() -> void:
	var b := RigidBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	b.add_child(c)
	b.gravity_scale = 0.0
	b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.linear_velocity = Vector3(20, 0, 0)
	b.position = Vector3(0, 40, 0)
	add_child(b)
	Engine.max_fps = 144                        # so that the pictures fall everywhere between two steps
	await real(0.2)
	Game.slowmo(0.35, 0.4, true)
	var was := b.get_global_transform_interpolated().origin.x
	var back := 0.0                             # metres it ever went back
	var hop := 0.0                              # the longest way in a picture, over what the time in it makes
	var t := 0.0
	while t < 0.9:
		await get_tree().process_frame
		t += Game.real
		var x := b.get_global_transform_interpolated().origin.x
		back = maxf(back, was - x)
		hop = maxf(hop, x - was - 20.0 * get_process_delta_time())
		was = x
	check(back < 0.03, "What flies never jumps back when time slows (%.3f m)" % back)
	check(hop < 0.2, "Nor ahead when time comes back (%.2f m too far in one picture)" % hop)
	check(longest <= STEP + 0.00001, "No physics step is ever longer than a sixtieth of a second (%.4f)" % longest)
	b.queue_free()
	Engine.max_fps = 60

func _moment() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var house := House.new()
	add_child(house)
	var f := SlowFall.new()
	add_child(f)
	var ahead := Vector3(0, 20, -60)
	Wreck.let_go.emit(house, ahead, 80_000.0)
	await real(0.2)
	check(Engine.time_scale == 1.0, "A piece of floor that falls does not bend time")
	Wreck.let_go.emit(house, Vector3(0, 20, 80), 1_500_000.0)
	await real(0.2)
	check(Engine.time_scale == 1.0, "Nor does half a building behind your back")
	Wreck.let_go.emit(house, Vector3(0, 20, -300), 1_500_000.0)
	await real(0.2)
	check(Engine.time_scale == 1.0, "Nor one far away")
	Wreck.let_go.emit(house, ahead, 1_500_000.0)
	await real(0.3)
	check(Engine.time_scale < 0.4, "Half a building that lets go in front of you slows time (%.2f)" % Engine.time_scale)
	check(Engine.physics_ticks_per_second < 25, "And saves the machine work while it does (%d steps a second)" % Engine.physics_ticks_per_second)
	var took := 0.3
	while Engine.time_scale < 1.0 and took < 4.0:
		await get_tree().process_frame
		took += Game.real
	check(took > 1.0 and took < 2.2, "It is a moment, not a film (%.1f s)" % took)
	Wreck.let_go.emit(house, ahead, 1_500_000.0)
	await real(0.2)
	check(Engine.time_scale == 1.0, "The next block a second later does not do it again")
	f.rest = 0.0
	Wreck.let_go.emit(house, Vector3(0, 12, 15), 1_500_000.0)
	await real(0.25)
	check(Engine.time_scale < 0.4, "A while later it does, also from behind when it comes down on you")
	f.queue_free()
	await real(0.4)
	check(Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 60, "When play ends in the middle of it, time runs again by itself")
	house.full_kg = 400_000.0
	f = SlowFall.new()
	add_child(f)
	Wreck.let_go.emit(house, ahead, 200_000.0)
	await real(0.2)
	check(Engine.time_scale < 0.5, "Half of a small house is worth it too")
	f.queue_free()
	await real(0.4)
	cam.queue_free()
	house.queue_free()

## Waits by the player's clock.
func real(seconds: float) -> void:
	while seconds > 0.0:
		await get_tree().process_frame
		seconds -= Game.real
