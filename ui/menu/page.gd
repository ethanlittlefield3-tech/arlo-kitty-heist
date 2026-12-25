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
var ink := Ink.new()
var _spike_x := X
var _spike_y := 0.0
var _spike_in := 0.0             ## 0 out, 1 driven home
var _hit := 9.0
var _t := 0.0
var _gone := false
var _repeat := 0.0
var _dir := Vector2i.ZERO
var _mouse_used := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Fill `items` here with `add`.
func build() -> void:
	pass

## How far the dark edge reaches over the picture, 0 to 1.
func shade() -> float:
	return 0.52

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
	at = clampi(at, 0, maxi(items.size() - 1, 0))
	while at < items.size() - 1 and not items[at].can_pick():
		at += 1
	_spike_x = _line_x(at)
	_spike_y = _line_y(at)
	modulate.a = 0.0

func leave() -> void:
	_gone = true

func _process(dt: float) -> void:
	_t += dt
	_hit += dt
	modulate.a = move_toward(modulate.a, 0.0 if _gone else 1.0, dt / 0.16)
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
	if d != _dir:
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
		var m := _under((make_input_local(e) as InputEventMouseMotion).position)
		if m >= 0 and m != at and e.relative.length() > 0.0:
			at = m
			Sfx.ui(&"move")
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT and m >= 0:
			items[m].drag((make_input_local(e) as InputEventMouseMotion).position.x, self)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p := (make_input_local(e) as InputEventMouseButton).position
		var m := _under(p)
		if m >= 0:
			at = m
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
		Look.write(self, heading, Vector2(X, top - 74.0), 64, Look.INK, 0.0, true)
	for i in items.size():
		var into := 1.0 - pow(1.0 - clampf((_t - i * 0.025) / 0.22, 0.0, 1.0), 3.0)
		items[i].draw(self, Vector2(_line_x(i) - (1.0 - into) * 40.0, _line_y(i)), into)
	_over_words()

## More shapes under and over the list.
func _under_words() -> void:
	pass

func _over_words() -> void:
	pass

## The spike of the pile driver, driven into the picture's edge toward the picked line.
func _draw_spike() -> void:
	if items.is_empty():
		return
	var shake := maxf(0.0, 1.0 - _hit / 0.16) * 3.0
	var tip := Vector2(lerpf(_spike_x - 128.0, _spike_x - 26.0, _spike_in * _spike_in) + sin(_hit * 150.0) * shake, _spike_y)
	var long := 116.0
	ink.poly([tip, tip + Vector2(-20, -8), tip + Vector2(-long, -8), tip + Vector2(-long, 8), tip + Vector2(-20, 8)], Look.HOT, 2.5)
	ink.box(Rect2(tip.x - long - 12.0, tip.y - 14.0, 14.0, 28.0), 3.0, Look.HOT, 2.5)
