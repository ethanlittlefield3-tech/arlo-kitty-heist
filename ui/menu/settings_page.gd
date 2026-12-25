class_name MenuSettings
extends MenuPage

func build() -> void:
	heading = "Settings"
	top = 236.0
	var degrees := func(v: float) -> String: return "%d°" % roundi(v)
	var times := func(v: float) -> String: return "%.2f" % v
	add(MenuItem.Head.new("Looking"))
	add(MenuItem.Slide.new("Mouse speed", &"mouse_speed", 0.1, 3.0, 0.05, times))
	add(MenuItem.Slide.new("Stick speed", &"pad_speed", 0.2, 3.0, 0.05, times))
	add(MenuItem.Slide.new("View", &"fov", 70.0, 120.0, 1.0, degrees))
	add(MenuItem.Choice.new("Up and down", &"invert_y", [false, true], ["Normal", "Turned round"]))
	add(MenuItem.Slide.new("Shake", &"shake", 0.0, 1.0, 0.1))
	add(MenuItem.Head.new("Picture"))
	var q := MenuItem.Choice.new("Quality", &"quality", [3, 2, 1, 0], ["Automatic", "High", "Medium", "Low"])
	q.titled = Quality.title
	add(q)
	add(MenuItem.Choice.new("Window", &"window", [0, 1], ["Full screen", "Window"]))
	add(MenuItem.Head.new("Sound"))
	add(MenuItem.Slide.new("Everything", &"volume_all", 0.0, 1.0, 0.05))
	add(MenuItem.Slide.new("Music", &"volume_music", 0.0, 1.0, 0.05))
	say("Back", Menu.back).size = 34

func shade() -> float:
	return 0.72
