extends TestCase
## Which keys and buttons end a scene.

func run() -> void:
	check(Scenes.is_skip(_key(KEY_SPACE), false), "Space skips")
	check(Scenes.is_skip(_key(KEY_ESCAPE), false), "Escape skips")
	check(Scenes.is_skip(_key(KEY_W), false), "Before play any letter skips")
	check(not Scenes.is_skip(_key(KEY_W), true), "In the middle of play a hand that is still walking does not skip")
	check(Scenes.is_skip(_key(KEY_SPACE), true), "In play Space skips")
	check(not Scenes.is_skip(_key(KEY_META), false), "The Windows key does not skip")
	check(not Scenes.is_skip(_key(KEY_PRINT), false), "Taking a screenshot does not skip")
	check(not Scenes.is_skip(_key(KEY_F12), false), "A function key does not skip")
	var up := _key(KEY_SPACE)
	up.pressed = false
	check(not Scenes.is_skip(up, false), "Letting go of a key does not skip")
	var again := _key(KEY_SPACE)
	again.echo = true
	check(not Scenes.is_skip(again, false), "A key that was held all along does not skip")
	var m := InputEventMouseButton.new()
	m.pressed = true
	m.button_index = MOUSE_BUTTON_LEFT
	check(Scenes.is_skip(m, false), "A click skips")
	m.button_index = MOUSE_BUTTON_WHEEL_DOWN
	check(not Scenes.is_skip(m, false), "The wheel does not skip")
	check(not Scenes.is_skip(InputEventMouseMotion.new(), false), "Moving the mouse does not skip")
	var p := InputEventJoypadButton.new()
	p.pressed = true
	p.button_index = JOY_BUTTON_A
	check(Scenes.is_skip(p, false), "A on the controller skips")
	var s := InputEventJoypadMotion.new()
	s.axis = JOY_AXIS_LEFT_X
	s.axis_value = 1.0
	check(not Scenes.is_skip(s, false), "Moving a stick does not skip")

func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = true
	return e
