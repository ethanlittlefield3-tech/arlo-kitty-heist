class_name MenuSettings
extends MenuPage
## What can be set, in four groups. Each group is a page of its own, so there is room for few and
## big lines, and what is changed shows at once: the page shakes, flashes or sounds as set.

const GROUPS: Array[String] = ["Looking", "Feel", "Picture", "Sound"]

var group := -1

func _init(which := -1) -> void:
	super()
	group = which

func build() -> void:
	if group < 0:
		heading = "Settings"
		top = 340.0
		for i in GROUPS.size():
			say(GROUPS[i], func() -> void: _to(func() -> MenuPage: return MenuSettings.new(i)))
		say("Buttons", func() -> void: _to(func() -> MenuPage: return MenuManual.new()))
	else:
		heading = GROUPS[group]
		top = 340.0
		match group:
			0: _looking()
			1: _feel()
			2: _picture()
			3: _sound()
		say("As it came", _reset).size = 34
	say("Back", Menu.back).size = 34

func shade() -> float:
	return 0.52 if group < 0 else 0.80

func _to(make: Callable) -> void:
	Sfx.ui(&"pick")
	Menu.go(make)

func _looking() -> void:
	var degrees := func(v: float) -> String: return "%d°" % roundi(v)
	var times := func(v: float) -> String: return "%.2f" % v
	add(MenuItem.Slide.new("Mouse speed", &"mouse_speed", 0.1, 3.0, 0.05, times))
	add(MenuItem.Slide.new("Stick speed", &"pad_speed", 0.2, 3.0, 0.05, times))
	add(MenuItem.Slide.new("Stick aim help", &"aim_help", 0.0, 1.0, 0.1))
	add(MenuItem.Slide.new("Width of view", &"fov", 70.0, 120.0, 1.0, degrees))
	add(MenuItem.Choice.new("Up and down", &"invert_y", [false, true], ["Normal", "Turned round"]))

func _feel() -> void:
	add(MenuItem.Slide.new("Shake", &"shake", 0.0, 1.0, 0.1)).shown = func() -> void: jolt(1.0)
	add(MenuItem.Slide.new("Rumble", &"rumble", 0.0, 1.0, 0.1)).shown = _rumble
	add(MenuItem.Slide.new("Flashes", &"flashes", 0.0, 1.0, 0.1)).shown = func() -> void: _flash = 1.0
	add(MenuItem.Slide.new("Helmet sway", &"hud_sway", 0.0, 1.0, 0.1))
	add(MenuItem.Choice.new("Helmet edge", &"helmet", [true, false], ["Seen", "Not seen"]))
	add(MenuItem.Choice.new("Guard", &"plate_hold", [true, false], ["Hold it", "Press for up and down"]))

func _picture() -> void:
	var q := MenuItem.Choice.new("Quality", &"quality", [3, 2, 1, 0], ["Automatic", "High", "Medium", "Low"])
	q.titled = Quality.title
	add(q)
	add(MenuItem.Slide.new("Sharpness", &"scale_3d", 0.5, 1.0, 0.05, func(v: float) -> String: return "%d %%" % roundi(v * 100.0)))
	add(MenuItem.Choice.new("Window", &"window", [0, 1], ["Full screen", "Window"]))
	add(MenuItem.Choice.new("Wait for the screen", &"vsync", [true, false], ["Yes, no torn pictures", "No, soonest picture"]))
	add(MenuItem.Slide.new("Size of the display", &"hud_size", 0.7, 1.4, 0.05, func(v: float) -> String: return "%d %%" % roundi(v * 100.0)))

func _sound() -> void:
	add(MenuItem.Slide.new("Everything", &"volume_all", 0.0, 1.0, 0.05))
	add(MenuItem.Slide.new("The block", &"volume_world", 0.0, 1.0, 0.05))
	add(MenuItem.Slide.new("Music", &"volume_music", 0.0, 1.0, 0.05))
	add(MenuItem.Slide.new("Menus and display", &"volume_ui", 0.0, 1.0, 0.05))

func _reset() -> void:
	Sfx.ui(&"pick")
	Settings.reset(items.filter(func(i: MenuItem) -> bool: return i.get(&"name") != null).map(func(i: MenuItem) -> StringName: return i.get(&"name")))

func _rumble() -> void:
	var much := float(Settings.get_value(&"rumble"))
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, 0.5 * much, 0.8 * much, 0.18)

var _flash := 0.0

func _process(dt: float) -> void:
	super(dt)
	_flash = maxf(_flash - dt / 0.35, 0.0)

func _over_words() -> void:
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.93, 0.80, 0.55 * _flash * _flash * Look.flashes()))
