class_name MenuPage
extends Control
## A page of the menu: a heading and a list the player walks through with the arrows, the
## controller or the mouse. A rail spike is driven in beside the picked line.

const X := 118.0                 ## where the words begin
const LINE := 66.0

var heading := ""
var items: Array[MenuItem] = []
var at := 0
var top := 330.0                 ## where the list begins
var reach := 760.0               ## how far right of a line's beginning the mouse still picks it
var depth := -1                  ## how far down the title's wall this page is written, -1 when there is no wall
var ink := Ink.new()
var _spike_x := X
var _spike_y := 0.0
var _spike_in := 0.0             ## 0 out, 1 driven home
var _hit := 9.0
var _t := 0.0
var _gone := false
var _repeat := 0.0
var _dir := Vector2i.ZERO
var _from_before := true         ## the stick or an arrow is still held from before the page came
var _words_from := 0.0           ## the lines come in this many seconds after the page
var _jolt := 0.0
var _held: MenuItem              ## the line the mouse was pressed on

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Fill `items` here with `add`.
func build() -> void:
	pass

## How far the dark edge reaches over the picture, 0 to 1.
func shade() -> float:
	return 0.52

## And how dark it is at the edge.
func deep() -> float:
	return 0.86

func add(i: MenuItem) -> MenuItem:
	items.append(i)
	return i

func say(text: String, does: Callable, note := "") -> MenuItem:
	var i := MenuItem.new()
	i.text = text
	i.does = does
	i.note = note
	return add(i)

func _ready() -> void:
	build()
	position = _place()
	at = clampi(at, 0, maxi(items.size() - 1, 0))
	while at < items.size() - 1 and not items[at].can_pick():
		at += 1
	_spike_x = _line_x(at)
	_spike_y = _line_y(at)
	modulate.a = 0.0

## `done`: something was picked that ends the menu, not only this page.
func leave(_done := false) -> void:
	_gone = true

## The whole page jumps, as if something heavy had struck it.
func jolt(power: float) -> void:
	_jolt = maxf(_jolt, power)

func _process(dt: float) -> void:
	_t += dt
	_hit += dt
	modulate.a = move_toward(modulate.a, 0.0 if _gone else 1.0, dt / 0.16)
	_jolt = maxf(_jolt - dt / 0.28, 0.0)
	position = _place() + Vector2(sin(_t * 95.0), cos(_t * 71.0) * 0.6) * 9.0 * _jolt * _jolt * float(Settings.get_value(&"shake"))
	if _gone:
		if modulate.a <= 0.0:
			queue_free()
		return
	_steer(dt)
	var want := _line_y(at)
	if absf(_spike_y - want) > 0.5 or absf(_spike_x - _line_x(at)) > 0.5:
		_spike_in = maxf(_spike_in - dt / 0.05, 0.0)       # pull it out, move, drive it in
		if _spike_in <= 0.0:
			_spike_x = _line_x(at)
			_spike_y = want
	elif _spike_in < 1.0:
		_spike_in = minf(_spike_in + dt / 0.06, 1.0)
		if _spike_in >= 1.0:
			_hit = 0.0
	for i in items.size():
		items[i].lit = Look.ease_to(items[i].lit, 1.0 if i == at else 0.0, 18.0, dt)
	queue_redraw()

## Where the page's corner is: a page on the wall goes where the wall goes.
func _place() -> Vector2:
	return Menu.wall.to_screen(Vector2(0.0, MenuWall.DESIGN.y * depth)) if depth >= 0 else Vector2.ZERO

## Where the spike's point is, in the picture.
func tip() -> Vector2:
	return _place() + Vector2(_line_x(at) - 24.0, _line_y(at))

## Where a line begins, from the left. A page with columns has its own answer to these two.
func _line_x(_i: int) -> float:
	return X

func _line_y(i: int) -> float:
	var y := top
	for j in mini(i, items.size()):
		y += items[j].high()
	return y + (items[i].high() * 0.5 if i < items.size() else 0.0)

func move(by: int) -> void:
	if items.is_empty():
		return
	var n := at
	for step in items.size():
		n = posmod(n + by, items.size())
		if items[n].can_pick():
			break
	if n != at:
		at = n
		Sfx.ui(&"move")

func press() -> void:
	if at < items.size():
		items[at].press(self)

func turn(by: int) -> void:
	if at < items.size():
		items[at].turn(by, self)

## Held arrows and the stick go on by themselves.
func _steer(dt: float) -> void:
	var d := Vector2i(int(Input.is_action_pressed(&"ui_right")) - int(Input.is_action_pressed(&"ui_left")),
		int(Input.is_action_pressed(&"ui_down")) - int(Input.is_action_pressed(&"ui_up")))
	if _from_before:
		# Whoever pauses while running holds the stick forward: that picks nothing.
		_from_before = d != Vector2i.ZERO
	elif d != _dir:
		_dir = d
		_repeat = 0.38
		_step(d)
	elif d != Vector2i.ZERO:
		_repeat -= dt
		if _repeat <= 0.0:
			_repeat = 0.075 if d.x != 0 else 0.12
			_step(d)

func _step(d: Vector2i) -> void:
	if d.y != 0:
		move(d.y)
	elif d.x != 0:
		turn(d.x)

func _input(e: InputEvent) -> void:
	if _gone or modulate.a < 0.4:
		return
	if e.is_action_pressed(&"ui_accept") and not e.is_echo():
		get_viewport().set_input_as_handled()
		press()
	elif e is InputEventMouseMotion:
		var p := (make_input_local(e) as InputEventMouseMotion).position
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_held = null
		if _held:
			_held.drag(p.x, self)            # a slider keeps the mouse until it is let go
			return
		var m := _under(p)
		if m >= 0 and m != at and e.relative.length() > 0.0:
			at = m
			Sfx.ui(&"move")
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p := (make_input_local(e) as InputEventMouseButton).position
		var m := _under(p)
		if m >= 0:
			at = m
			_held = items[m]
			get_viewport().set_input_as_handled()
			items[m].click(p.x, self)

func _under(p: Vector2) -> int:
	for i in items.size():
		var x := p.x - _line_x(i)
		if items[i].can_pick() and x > -90.0 and x < reach and absf(p.y - _line_y(i)) < items[i].high() * 0.5:
			return i
	return -1

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	ink.clear()
	_under_words()
	_draw_spike()
	ink.put(self)
	if heading != "":
		Look.write(self, heading, Vector2(X, _heading_y()), 64, Look.INK, 0.0, true)
	for i in items.size():
		var into := 1.0 - pow(1.0 - clampf((_t - _words_from - i * 0.025) / 0.22, 0.0, 1.0), 3.0)
		items[i].draw(self, Vector2(_line_x(i) - (1.0 - into) * 40.0, _line_y(i)), into)
	_over_words()

func _heading_y() -> float:
	return top - 74.0

## More shapes under and over the list.
func _under_words() -> void:
	pass

func _over_words() -> void:
	pass

## The spike of the pile driver stands beside the picked line, driven in from the picture's edge.
func _draw_spike() -> void:
	if items.is_empty():
		return
	var shake := maxf(0.0, 1.0 - _hit / 0.16) * 3.0
	spike(Vector2(lerpf(_spike_x - 148.0, _spike_x - 24.0, _spike_in * _spike_in) + sin(_hit * 150.0) * shake, _spike_y))

## A rail spike with its point at `tip`: a flat point, a square shaft, a head that sticks out on one side.
func spike(tip: Vector2, long := 74.0) -> void:
	var back := tip.x - long
	ink.poly([tip, tip + Vector2(-22, -7), Vector2(back, tip.y - 7), Vector2(back, tip.y + 7), tip + Vector2(-22, 7)], Look.HOT, 2.5)
	ink.poly([Vector2(back + 3, tip.y - 16), Vector2(back + 3, tip.y + 11), Vector2(back - 8, tip.y + 9), Vector2(back - 11, tip.y + 2), Vector2(back - 11, tip.y - 9), Vector2(back - 7, tip.y - 16)], Look.HOT, 2.5)
	# the light catches its upper side
	ink.poly([tip + Vector2(-20, -6), Vector2(back + 4, tip.y - 6), Vector2(back + 4, tip.y - 2), tip + Vector2(-10, -2)], Color(1.0, 0.72, 0.42, 0.85))
