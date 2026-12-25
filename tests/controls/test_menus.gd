extends HandsCase
## Menus with a controller, and what a press in a menu does to the game behind it: nothing.

func run() -> void:
	Controls.pad = false
	Menu.title()
	await _frames(20)
	await _pad(JOY_BUTTON_A, true)
	check(Controls.pad, "The first press on a controller changes the icons, also when a menu takes it")
	check(not Menu.is_open(), "A picks a line")
	await _pad(JOY_BUTTON_A, false)

	await start()
	var go_on := func() -> void: get_tree().paused = false
	Menu.resume.connect(go_on)
	await _pause()
	await _pad(JOY_BUTTON_A, true)
	check(not Menu.is_open() and not get_tree().paused, "A on Go on goes on")
	await ticks(12)
	check(exo.on_foot and not exo.raw.jump, "And that press is no jump, however long it is held")
	await _pad(JOY_BUTTON_A, false)
	await ticks(2)
	await _pad(JOY_BUTTON_A, true)
	await ticks(6)
	check(not exo.on_foot, "The next one is")
	await _pad(JOY_BUTTON_A, false)
	await ticks(90)

	exo.eye.pitch = -0.6
	await _pause()
	await _pad(JOY_BUTTON_B, true)
	await ticks(6)
	check(not Menu.is_open() and exo.belt.resonator.forks.is_empty(), "B goes on without throwing a Resonator")
	await _pad(JOY_BUTTON_B, false)
	await ticks(2)
	await _pad(JOY_BUTTON_B, true)
	await ticks(6)
	check(exo.belt.resonator.forks.size() == 1, "The next one throws it")
	await _pad(JOY_BUTTON_B, false)

	await _pause()
	await _click(true)
	await ticks(12)
	check(not Menu.is_open() and exo.hands.right == &"" and not exo.raw.pile, "A click on Go on is no blow")
	await _click(false)
	await ticks(2)
	await _click(true)
	await ticks(3)
	check(exo.raw.pile, "The next click is")
	await _click(false)
	await ticks(60)

	await _key(KEY_F, true)
	await ticks(6)
	check(exo.plate.up, "The guard is up")
	await _pause()
	await _pad(JOY_BUTTON_B, true)
	await ticks(6)
	check(exo.plate.up, "What was held before the pause still is after it")
	await _pad(JOY_BUTTON_B, false)
	await _pause()
	await _key(KEY_F, false)
	await _pad(JOY_BUTTON_B, true)
	await ticks(12)
	check(not exo.plate.up, "And what was let go in the menu is let go")
	await _pad(JOY_BUTTON_B, false)

	await _pause()
	await _key(KEY_F, true)
	await _pad(JOY_BUTTON_B, true)
	await ticks(12)
	check(not exo.plate.up, "What was pressed in the menu waits until it is let go")
	await _pad(JOY_BUTTON_B, false)
	await _key(KEY_F, false)
	await ticks(2)
	await _key(KEY_F, true)
	await ticks(6)
	check(exo.plate.up, "And counts the next time")
	await _key(KEY_F, false)
	Menu.resume.disconnect(go_on)

func _pause() -> void:
	get_tree().paused = true
	Menu.pause()
	await _frames(20)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _pad(b: JoyButton, now: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = now
	_send(e)
	await get_tree().process_frame

func _key(k: Key, now: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = now
	_send(e)
	await get_tree().process_frame

## Left click on the first line of the menu, or anywhere when there is none.
func _click(now: bool) -> void:
	var p := Vector2(400, 400)
	if Menu.is_open():
		p = Menu.page.get_global_transform_with_canvas() * Vector2(MenuPage.X + 40.0, Menu.page._line_y(0))
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = now
	e.position = get_window().get_final_transform() * p
	e.global_position = e.position
	_send(e)
	await get_tree().process_frame
