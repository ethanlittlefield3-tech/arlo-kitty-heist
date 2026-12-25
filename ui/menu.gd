extends CanvasLayer
## Autoload `Menu`: title, pause, settings, challenges, the free-play panel and the end card.
##
##   Menu.title()   Menu.pause()   Menu.end_card(won, numbers)   Menu.sandbox(groups)   Menu.close()
##   Menu.loading("Building the block again")   Menu.progress(0.5)     while the block is built
##
## It never changes the game itself: it says what was picked, and flow/main.gd does it.
## The pages are in ui/menu/, one at a time; `go` and `back` move between them.

signal start(mode: StringName)      ## &"story", &"free", &"training" or &"challenge/<id>"
signal resume
signal restart
signal quit_to_title
signal pick(id: StringName, on: bool)      ## an entry of the free-play panel
signal spawn(kind: StringName)             ## a robot, when nobody handed the panel its own groups
signal reset_block
signal no_harm(on: bool)

const LEFT := 0.38                  ## The menus stand on this much of the picture's width.

var page: MenuPage                  ## what is open, or null
var root: Control
var wall := MenuWall.new()          ## stands between the player and the block until there is something to play
var _trail: Array[Array] = []       # the pages behind this one: how to make each, and its picked line
var _here := Callable()
var _shade: ColorRect
var _shade_a := 0.0
var _wide := 0.5                    # how far the dark edge reaches, and how dark it is
var _deep := 0.86
var _wide_now := 0.5
var _deep_now := 0.86
var _place: StringName = &""        ## &"title", &"pause", &"end", &"panel" or &""

func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(wall)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_shade = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/menu/shade.gdshader")
	_shade.material = m
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.visible = false
	root.add_child(_shade)
	set_process(false)

func is_open() -> bool:
	return is_instance_valid(page)

# ---------------------------------------------------------------- what is called from outside

## The picture while the block is built, until title() or close(). It may stand there already.
func loading(words := "") -> void:
	_shut_page()
	_place = &""
	wall.words = words
	if not wall.up or wall.going():
		wall.stand()
	wall.saw_to(0.3)

## How much of it is done, 0 to 1. Let a frame pass now and then, or nothing moves.
func progress(part: float) -> void:
	wall.saw_to(part)

func title() -> void:
	_place = &"title"
	_trail.clear()
	if not wall.up or wall.going():
		wall.stand()
	wall.words = ""
	wall.open()
	_open(func() -> MenuPage: return MenuTitle.new())

func pause() -> void:
	_place = &"pause"
	_trail.clear()
	Hud.dim(0.0)
	_open(func() -> MenuPage: return MenuPause.new())

## The wall comes down once more in front of the block, but half of it is gone: what is left of the block stays in view.
func end_card(won: bool, numbers := {}) -> void:
	_shut_page()
	_place = &"end"
	if not Game.headless:
		wall.words = ""
		wall.come_down(MenuWall.END)
		await wall.landed
		if _place != &"end" or not wall.up:
			return                       # somebody went on meanwhile
	_open(func() -> MenuPage: return MenuEnd.new(won, numbers))

## The free-play panel. groups: [{title, items: [{id, title, kind: &"button" or &"switch", on}]}].
func sandbox(groups: Array = []) -> void:
	_place = &"panel"
	_trail.clear()
	_open(func() -> MenuPage: return MenuPanel.new(groups))

func close() -> void:
	_shut_page()
	_place = &""
	wall.give()
	Hud.dim(1.0)

func _shut_page() -> void:
	_trail.clear()
	_here = Callable()
	if is_instance_valid(page):
		page.leave(true)
	page = null

# ---------------------------------------------------------------- pages

## Opens a page over this one; `back` returns here.
func go(make: Callable) -> void:
	if _here.is_valid():
		_trail.append([_here, page.at if is_open() else 0])
	_open(make)

func back() -> void:
	Sfx.ui(&"back")
	if not _trail.is_empty():
		var last: Array = _trail.pop_back()
		_open(last[0], last[1])
	elif _place == &"pause" or _place == &"panel":
		close()
		resume.emit()

func _open(make: Callable, at := 0) -> void:
	_here = make
	if is_instance_valid(page):
		page.leave()
	page = make.call()
	page.at = at
	if wall.up:                          # written on the wall, each page further down
		page.depth = _trail.size() + (MenuWall.END if _place == &"end" else 0)
		page.size = MenuWall.DESIGN
		wall.walk(page.depth)
	else:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	_wide = page.shade()
	_deep = page.deep()
	if _shade_a <= 0.0:                  # nothing is to be seen yet: no need to glide there
		_wide_now = _wide
		_deep_now = _deep
	set_process(true)

func _process(dt: float) -> void:
	var want := 1.0 if is_open() and not wall.up else 0.0
	_shade_a = move_toward(_shade_a, want, dt / 0.25)
	_shade.visible = _shade_a > 0.0
	_wide_now = Look.ease_to(_wide_now, _wide, 12.0, dt)
	_deep_now = Look.ease_to(_deep_now, _deep, 12.0, dt)
	var m := _shade.material as ShaderMaterial
	m.set_shader_parameter(&"wide", _wide_now)
	m.set_shader_parameter(&"deep", _deep_now)
	m.set_shader_parameter(&"amount", smoothstep(0.0, 1.0, _shade_a))
	if not is_open() and _shade_a <= 0.0:
		set_process(false)

func _input(e: InputEvent) -> void:
	if wall.coming() and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
	if not is_open() or e.is_echo():
		return
	if e.is_action_pressed(&"menu") or (_place == &"panel" and e.is_action_pressed(&"sandbox")) or _is_back(e):
		get_viewport().set_input_as_handled()
		if e.is_action_pressed(&"menu") and _place == &"pause":
			_trail.clear()               # Esc closes the pause menu from any of its pages
		back()

func _is_back(e: InputEvent) -> bool:
	return e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B

# ---------------------------------------------------------------- what a page picks

func play(mode: StringName) -> void:
	Sfx.ui(&"pick")
	if _place == &"title":
		_through(func() -> void: start.emit(mode))
	else:
		_come_down(func() -> void: start.emit(mode))

func again() -> void:
	Sfx.ui(&"pick")
	_come_down(func() -> void: restart.emit())

func leave_to_title() -> void:
	Sfx.ui(&"pick")
	_come_down(func() -> void: quit_to_title.emit(), "")

## From the title: the spike goes into the wall, it cracks, and it breaks when the game behind it runs.
func _through(then: Callable) -> void:
	var at := page.tip() if is_open() else Vector2.ZERO
	_shut_page()
	if not Game.headless:
		wall.ram(at)
		await wall.split
	close()
	then.call()

## Back from the game: the wall comes down in front of it, and what has to be built again is built behind.
func _come_down(then: Callable, words := "Building the block again") -> void:
	_shut_page()
	_place = &""
	if not Game.headless:
		wall.words = words
		if wall.up and not wall.going():
			wall.go_up()                 # the end card stands on it already
		else:
			wall.come_down()
		await wall.landed
		await get_tree().process_frame
	then.call()

func go_on() -> void:
	Sfx.ui(&"pick")
	close()
	resume.emit()
