extends TestCase
## The menu with keys, a controller and the mouse, the way a player walks it.

var heard: Array = []

func run() -> void:
	Settings.file = "user://settings_test.cfg"
	for s: Array in [[&"start", 1], [&"resume", 0], [&"restart", 0], [&"quit_to_title", 0], [&"spawn", 1], [&"pick", 2]]:
		var n: StringName = s[0]
		match s[1]:
			0: Menu.connect(n, func() -> void: heard.append([n]))
			1: Menu.connect(n, func(a: Variant) -> void: heard.append([n, a]))
			2: Menu.connect(n, func(a: Variant, b: Variant) -> void: heard.append([n, a, b]))
	check(Menu.get_child_count() > 0 and not Menu.is_open(), "The menu is there and shut")
	Menu.title()
	await _frames(20)
	check(Menu.is_open() and _picked() == "Play", "The title opens with Play picked")
	await _tap(&"ui_down")
	check(_picked() == "Free play", "Down goes to the next line")
	await _tap(&"ui_up")
	await _tap(&"ui_up")
	check(_picked() == "Quit", "Up from the first line goes round to the last")
	await _tap(&"ui_down")
	await _tap(&"ui_down")
	await _tap(&"ui_accept")
	check(heard == [[&"start", &"free"]] and not Menu.is_open(), "Free play starts free play and shuts the menu")
	heard.clear()

	get_tree().paused = true
	Menu.pause()
	await _frames(20)
	check(_picked() == "Go on", "Pause opens with Go on picked, also while the game stands still")
	await _tap(&"menu")
	check(heard == [[&"resume"]] and not Menu.is_open(), "Esc goes on")
	heard.clear()
	Menu.pause()
	await _frames(20)
	await _tap(&"ui_down")
	await _tap(&"ui_down")
	await _tap(&"ui_accept")
	await _frames(20)
	check(Menu.page is MenuSettings and _picked() == "Looking", "Settings opens from the pause menu, with its groups")
	await _tap(&"ui_accept")
	await _frames(20)
	check(_picked() == "Mouse speed", "A group opens a page of its own")
	var before := float(Settings.get_value(&"mouse_speed"))
	await _tap(&"ui_right")
	check(float(Settings.get_value(&"mouse_speed")) > before, "Right turns a slider up")
	await _tap(&"ui_left")
	near(float(Settings.get_value(&"mouse_speed")), before, 0.001, "And left turns it down again")
	Menu.back()
	await _frames(20)
	Menu.back()
	await _frames(20)
	check(Menu.page is MenuPause and heard.is_empty(), "Back returns page by page to the pause menu")
	check(_picked() == "Settings", "And the line one came from is still picked")
	await _pad(JOY_BUTTON_B)
	check(heard == [[&"resume"]], "The controller's B goes on")
	heard.clear()
	get_tree().paused = false

	Menu.pause()
	await _frames(20)
	await _mouse(2)
	check(_picked() == "Settings", "The mouse picks the line it is over")
	await _mouse(1, true)
	check(heard == [[&"restart"]], "And a click presses it")
	heard.clear()

	Settings.reset()
	Menu.title()
	Menu.go(func() -> MenuPage: return MenuSettings.new(1))
	await _frames(20)
	var shake: MenuItem = Menu.page.items[0]
	var bar: float = MenuPage.X + MenuItem.Slide.VALUE_X
	await _frames(60)                    # the wall has walked to this page
	await _drag(Vector2(bar + 150.0, Menu.page._line_y(0)), Vector2(bar + 30.0, Menu.page._line_y(2)))
	check(is_equal_approx(float(Settings.get_value(&"shake")), 0.1), "A slider follows the mouse, also when it leaves the line")
	check(is_equal_approx(float(Settings.get_value(&"flashes")), 1.0) and shake.text == "Shake", "And no other slider moves with it")
	Menu.close()
	await _frames(20)
	heard.clear()

	Menu.sandbox([{title = "Robots", items = [{id = &"bulwark", title = "Bulwark"}, {id = &"calm", title = "Robots stand still", kind = &"switch", on = false}]}])
	await _frames(20)
	await _tap(&"ui_accept")
	await _tap(&"ui_down")
	await _tap(&"ui_accept")
	await _tap(&"ui_accept")
	check(heard == [[&"pick", &"bulwark", true], [&"pick", &"calm", true], [&"pick", &"calm", false]], "The free play panel tells what was picked and stays open")
	check(Menu.is_open(), "So that several robots can be put in at once")
	await _tap(&"sandbox")
	check(not Menu.is_open(), "Its key shuts it again")
	heard.clear()

	Menu.end_card(true, {seconds = 61.0, robots = 3, deaths = 0, ways = ["One"], ways_all = 20, lines = []})
	await _frames(20)
	check(_picked() == "Again", "The end card asks whether to play again")
	Menu.end_card(false)
	await _frames(20)
	check(Menu.is_open(), "An end card without numbers does no harm")
	Menu.close()
	await _frames(40)
	check(Menu.root.get_child_count() == 1, "A shut menu leaves nothing behind")

func _picked() -> String:
	return Menu.page.items[Menu.page.at].text if Menu.is_open() else ""

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)

func _pad(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)

## Both are points of the open page.
func _drag(from: Vector2, to: Vector2) -> void:
	from = Menu.page.get_global_transform_with_canvas() * from
	to = Menu.page.get_global_transform_with_canvas() * to
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = from
	b.global_position = from
	get_viewport().push_input(b, true)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, i / 5.0)
		m.global_position = m.position
		m.relative = (to - from) / 5.0
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(m, true)
	await _frames(2)

func _mouse(line: int, click := false) -> void:
	var p: Vector2 = Menu.page.get_global_transform_with_canvas() * Vector2(MenuPage.X + 40.0, Menu.page._line_y(line))
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = Vector2(3, 3)
	get_viewport().push_input(m, true)
	await _frames(2)
	if click:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = true
		b.position = p
		b.global_position = p
		get_viewport().push_input(b, true)
		await _frames(2)
