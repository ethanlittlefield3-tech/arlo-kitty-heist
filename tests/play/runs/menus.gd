extends PlayRun
## The menus with real keys and a real controller: every line of every page can be picked and
## left again, every way to play starts and can be paused, started over and left, nobody is ever
## stuck in a stopped game without a menu, and three minutes of mashing break nothing.
## --mash=180 seconds of it   --only=pages,ways,away,mash

const PADS: Array[int] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const KEYS: Array[int] = [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_E, KEY_Q, KEY_F]

func mode() -> StringName:
	return &"title"

func play() -> void:
	bot.on = false
	await _ready_again(true)                         # the title comes only when the block is built
	var only := names_in("only")
	for w: StringName in [&"pages", &"ways", &"away", &"mash"]:
		if only.is_empty() or only.has(w):
			await call("_" + w)

# --- fingers ----------------------------------------------------------------

func _key(k: int, hold := 3) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k as Key
		e.physical_keycode = k as Key
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(hold)

func _pad(b: int, hold := 3) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b as JoyButton
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		await _frames(hold)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _now() -> String:
	var p: Object = Menu.page
	return "no menu" if not Menu.is_open() else str((p.get_script() as Script).get_global_name())

## Walks to a line by its words and presses it.
func _choose(words: String, pad := false) -> bool:
	await _frames(14)
	for i in 40:
		if not Menu.is_open() or Menu.page.items.is_empty():
			return false
		if str(Menu.page.items[Menu.page.at].text) == words:
			var was: Object = Menu.page
			if pad:
				await _pad(JOY_BUTTON_A)
			else:
				await _key(KEY_ENTER)
			await _frames(4)
			return not Menu.is_open() or Menu.page != was      # something has to come of it
		if pad:
			await _pad(JOY_BUTTON_DPAD_DOWN)
		else:
			await _key(KEY_DOWN)
	return false

## The block is built and somebody can play, or the title stands there.
func _ready_again(title := false) -> bool:
	var t0 := Time.get_ticks_msec()                  # by the real clock: without a window an empty picture takes no time
	while Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
		var main: Object = get_tree().current_scene
		if main == null or main.get(&"mode") == null:
			continue
		if title and main.mode == &"title" and Menu.is_open():
			return true
		if not title and main.mode != &"title" and is_instance_valid(Game.exo) and Game.exo.is_inside_tree() and Game.exo.get(&"input_on") == true:
			await _frames(20)
			return true
	return false

# --- every line of every page -----------------------------------------------

func _pages() -> void:
	var bad: Array[String] = []
	var tried := 0
	await _frames(30)
	var front := _lines()
	for pad: bool in [false, true]:
		for words in front:
			if words in ["Play", "Free play", "Training", "Quit"]:
				continue
			if not await _choose(words, pad):
				bad.append("%s cannot be picked with the %s" % [words, "controller" if pad else "keys"])
				continue
			var name_of := _now()
			var lines := _lines()
			for i in lines.size():
				tried += 1
				if Menu.is_open() and _now() == name_of and lines[i] != "":
					# Left and right on every line, and back to what it was.
					await _key(KEY_RIGHT)
					await _key(KEY_LEFT)
					await _key(KEY_DOWN)
			if _now() != name_of:
				bad.append("%s left by itself for %s" % [name_of, _now()])
			if pad:
				await _pad(JOY_BUTTON_B)
			else:
				await _key(KEY_ESCAPE)
			await _frames(20)
			if _now() != "MenuTitle":
				bad.append("back from %s leads to %s" % [name_of, _now()])
	result(bad.is_empty() and tried > 4, "Every page of the title can be opened, walked through and left", {"lines": tried, "bad": bad})

func _lines() -> Array[String]:
	var out: Array[String] = []
	if Menu.is_open():
		for i in Menu.page.items:
			out.append(str(i.text) if i.can_pick() else "")
	return out

# --- every way to play ------------------------------------------------------

func _ways() -> void:
	var bad: Array[String] = []
	var done: Array[String] = []
	for words: String in ["Play", "Free play", "Training"]:
		if not await _choose(words, words == "Free play"):
			bad.append("%s cannot be picked with the %s" % [words, "controller" if words == "Free play" else "keys"])
			if not await _choose(words):
				continue
		if not await _ready_again():
			bad.append(words + " does not start: " + _now())
			await _home()
			continue
		await wait(2.0)
		var from := Game.exo.global_position
		await _walk(1.0)
		if Game.exo.global_position.distance_to(from) < 1.0:
			bad.append(words + ": the exo does not walk")
		await _key(KEY_ESCAPE)
		await _frames(10)
		if not get_tree().paused or _now() != "MenuPause":
			bad.append("%s: Esc does not pause (%s)" % [words, _now()])
		var t := time
		await _frames(40)
		if time > t + 0.1:
			bad.append(words + " goes on under the pause menu")
		await _choose("Settings")
		await _key(KEY_ESCAPE)                       # from any page of it back into the game
		await _frames(20)
		if get_tree().paused or Menu.is_open():
			bad.append("%s: Esc in the settings does not lead back into the game (%s)" % [words, _now()])
			await _key(KEY_ESCAPE)
		await _pad(JOY_BUTTON_BACK)                  # the panel, or nothing
		await _frames(20)
		if Menu.is_open():
			await _pad(JOY_BUTTON_B)
			await _frames(20)
		if get_tree().paused or Menu.is_open():
			bad.append("%s: B does not close the panel (%s)" % [words, _now()])
		await _pad(JOY_BUTTON_START)
		await _frames(10)
		var before := get_tree().current_scene.get_instance_id()
		if not await _choose("Start over", true):
			bad.append(words + ": Start over cannot be picked with the controller")
			await _choose("Start over")
		if not await _ready_again() or get_tree().current_scene.get_instance_id() == before:
			bad.append(words + ": Start over does not start over")
		await wait(1.0)
		await _home()
		done.append(words)
	result(bad.is_empty() and done.size() == 3, "Every way to play starts, pauses, starts over and leads back to the title", {"done": done, "bad": bad})

func _walk(secs: float) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	await wait(secs)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)

func _home() -> void:
	if not get_tree().paused:
		await _key(KEY_ESCAPE)
		await _frames(10)
	await _choose("Leave to title")
	await _ready_again(true)
	await _frames(30)

# --- the window loses the player --------------------------------------------

func _away() -> void:
	await _choose("Free play")
	await _ready_again()
	var main: Node = get_tree().current_scene
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(10)
	result(get_tree().paused and _now() == "MenuPause", "Another window stops the game", {"menu": _now()})
	await _choose("Go on")
	await _frames(10)
	result(not get_tree().paused and not Menu.is_open(), "Go on goes on", {"menu": _now()})
	main._on_over(true) if main.game else null
	await _frames(60)
	var card := _now()
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(20)
	result(card == "MenuEnd" and _now() == "MenuEnd", "Another window leaves the end card standing", {"card": card, "then": _now()})
	if _now() == "MenuPause":
		await _choose("Go on")
		await _frames(20)
		note("after the end card: a game with the controls off and no menu", Vector3.ZERO, "%s, input_on %s" % [_now(), Game.exo.get(&"input_on")])
	if not Menu.is_open():
		await _key(KEY_ESCAPE)
	for w in ["Leave to title", "To the title", "Title"]:
		if Menu.is_open() and await _choose(w):
			break
	await _ready_again(true)

# --- mashing ----------------------------------------------------------------

func _mash() -> void:
	var until := time + float(Game.args.get("mash", "180"))
	var t0 := Time.get_ticks_msec()
	var stuck := 0
	var seen := {}
	var last := ""
	while time < until and Time.get_ticks_msec() - t0 < 150000:
		# Never the line that ends the program.
		if Menu.is_open() and not Menu.page.items.is_empty() and str(Menu.page.items[Menu.page.at].text) == "Quit":
			await _key(KEY_UP, 2)
			continue
		if rng.randf() < 0.5:
			await _key(KEYS[rng.randi() % KEYS.size()], rng.randi_range(1, 6))
		else:
			await _pad(PADS[rng.randi() % PADS.size()], rng.randi_range(1, 6))
		var main: Object = get_tree().current_scene
		var here := "%s/%s" % [main.mode if main and main.get(&"mode") != null else &"loading", _now()]
		seen[here] = int(seen.get(here, 0)) + 1
		if get_tree().paused and not Menu.is_open():
			stuck += 1
			if stuck == 60:
				note("the game stands still and no menu is open", Vector3.ZERO, "%s, before it %s" % [here, last])
		else:
			stuck = 0
			last = here
	result(stuck < 60 and seen.size() > 3, "Mashing the menus never stops the game without a menu", {"seen": seen})
	await _frames(10)
