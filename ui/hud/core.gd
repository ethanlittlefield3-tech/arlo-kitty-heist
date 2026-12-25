class_name HudCore
extends HudPart
## The row at the bottom, on the helmet's console: the hull as ten plates, the dashes on its left; on its
## right what the gadgets can still fire, and the three gadgets. A lost plate breaks off and falls out of the picture, as everything
## else here does; a repaired one is pushed back in from below.

const PLATES := 10
const PLATE := Vector2(33, 26)
const GAP := 5.0
const LEAN := 9.0
const FOOT := 54.0               ## from the lower edge of the picture
const FOOT_ON := 39.0            ## the same on the console
const BOX := Vector2(51, 38)     ## a gadget's
const APART := 58.0              ## from one gadget to the next
const BESIDE := 28.0             ## between the hull and what stands on its right
const CELL := Vector2(19, 32)    ## one shot of the gadgets, with the room beside it
const SHAKE := 0.28              ## seconds what is empty shakes when it is asked for
const GADGETS: Array[StringName] = [&"tether", &"puck", &"resonator"]

var hull := 1.0
var shown := 1.0                 ## the hull as drawn: runs after the real one
var thrust := 3.0
var thrust_max := 3
var still := false               ## in free flight nothing comes back: the next dash waits
var shots := 0.0                 ## what the gadgets can still fire; what is after the point is the next one on its way
var shots_most := 0              ## 0: this exo does not count them
var _was_thrust := 3.0
var _refused := 9.0
var _foot := FOOT
var _hole := Color(Look.SOOT, 0.55)      # where something could be
var _was_shots := 0.0
var _no_shot := 9.0
var _belt: Node
var _kick: Array[float] = []     # seconds since a dash came back or went
var _shot: Array[float] = []     # and a shot
var _back: Array[float] = []     # 0 to 1: how far a repaired plate has come in
var _bits: Array[Dictionary] = []   # plates that fall: at, v, turn, spin, t
var _low := 0.0
var _g := {}                     # id -> {ready, left, on, pop, press}
var _last := ""

func _init() -> void:
	for i in PLATES:
		_back.append(1.0)
	for i in 8:
		_kick.append(9.0)
		_shot.append(9.0)
	for id in GADGETS:
		_g[id] = {ready = 1.0, left = 1, on = false, pop = 9.0, press = 9.0}

func _ready() -> void:
	if is_instance_valid(hud.player) and hud.player.has_signal(&"thrust_refused"):
		hud.player.connect(&"thrust_refused", func() -> void: _refused = 0.0)

func tick(dt: float, s: Dictionary) -> void:
	var busy: bool = hud.woke(0.0) < 1.0
	var on: bool = hud.helmet.framed()
	_foot = FOOT_ON if on else FOOT
	_hole = Color(Look.INK, 0.10) if on else Color(Look.SOOT, 0.55)
	var now := clampf(float(s.get("hull", hull)), 0.0, 1.0)
	if now < hull - 0.001:
		_lose(hull, now)
	elif now > hull:
		for i in PLATES:
			if _full(now, i) > 0.0 and _full(hull, i) <= 0.0:
				_back[i] = 0.0
	hull = now
	shown = Look.ease_to(shown, hull, 12.0, dt)
	for i in PLATES:
		if _back[i] < 1.0:
			_back[i] = minf(_back[i] + dt / 0.28, 1.0)
			busy = true
	if not _bits.is_empty():
		busy = true
		for b in _bits:
			b.t += dt
			b.v.y += 1900.0 * dt
			b.at += b.v * dt
			b.turn += b.spin * dt
		_bits = _bits.filter(func(b: Dictionary) -> bool: return b.t < 1.1)
	if hull < 0.31 and hull > 0.0:
		_low = fmod(_low + dt * (1.3 if hull > 0.15 else 2.2), 1.0)
		busy = true
	else:
		_low = 0.0

	thrust = float(s.get("thrust", thrust))
	thrust_max = int(s.get("thrust_max", thrust_max))
	for i in mini(thrust_max, _kick.size()):
		_kick[i] += dt
		if (thrust >= i + 1.0) != (_was_thrust >= i + 1.0):
			_kick[i] = 0.0
		busy = busy or _kick[i] < 0.4
	_was_thrust = thrust
	still = float(s.get("thrust_wait", 0.0)) < 0.0 and thrust < thrust_max
	_refused += dt
	busy = busy or _refused < SHAKE

	var most := 0
	for g: Variant in s.get("gadgets", []):
		if g is Dictionary and g.get("id") == &"charges":
			most = clampi(int(g.get("most", 3)), 0, _shot.size())
			shots = clampf(float(g.get("left", 0)) + (float(g.get("ready", 0.0)) if int(g.get("left", 0)) < most else 0.0), 0.0, most)
		if not (g is Dictionary) or not _g.has(g.get("id")):
			continue
		var mine: Dictionary = _g[g.id]
		var ready := clampf(float(g.get("ready", 1.0)), 0.0, 1.0)
		if ready >= 1.0 and mine.ready < 1.0:
			mine.pop = 0.0
		mine.ready = ready
		mine.left = int(g.get("left", 1))
		mine.on = bool(g.get("on", false))
	if most != shots_most:
		shots_most = most
		_was_shots = shots
	for i in shots_most:
		_shot[i] += dt
		if (shots >= i + 1.0) != (_was_shots >= i + 1.0):
			_shot[i] = 0.0
		busy = busy or _shot[i] < 0.4
	_was_shots = shots
	_listen()
	_no_shot += dt
	busy = busy or _no_shot < SHAKE
	for id in GADGETS:
		var mine: Dictionary = _g[id]
		mine.pop += dt
		mine.press += dt
		if Controls.tapped(id):
			mine.press = 0.0
		busy = busy or mine.pop < 0.4 or mine.press < 0.25
	var key := "%.3f %.2f %d %.2f %s %s %.2f %s %s %s" % [shown, thrust, thrust_max, shots, _g, size, k(), Controls.pad, still, on]
	if busy or key != _last:
		_last = key
		queue_redraw()

## The gadgets say when one was asked for and there was nothing to fire. They come and go with the exo.
func _listen() -> void:
	if is_instance_valid(_belt) or shots_most == 0:
		return
	_belt = get_tree().get_first_node_in_group(&"gadget_belt")
	if _belt and _belt.has_signal(&"refused"):
		_belt.connect(&"refused", func(_what: Variant = null) -> void: _no_shot = 0.0)

func shaking() -> bool:
	return _no_shot < SHAKE

## Seconds since shot `i` was fired or came back.
func shot_age(i: int) -> float:
	return _shot[i]

## Where the signs of the gadgets begin, from the middle.
func signs_x() -> float:
	return hull_end() + (shots_most * CELL.x + 13.0 if shots_most > 0 else 0.0)

func hull_end() -> float:
	return _plate_at(PLATES - 1).x + PLATE.x + BESIDE

## 0 to 1: how much of plate `i` a hull of `h` fills.
static func _full(h: float, i: int) -> float:
	return clampf(h * PLATES - i, 0.0, 1.0)

func _plate_at(i: int) -> Vector2:
	var wide := PLATES * PLATE.x + (PLATES - 1) * GAP
	return Vector2(-wide * 0.5 + i * (PLATE.x + GAP), -_foot - PLATE.y)

## The plates that went fly off, the way loose things do.
func _lose(from: float, to: float) -> void:
	for i in PLATES:
		if _full(from, i) > 0.0 and _full(to, i) <= 0.0:
			_bits.append({
				at = _plate_at(i) + PLATE * 0.5, turn = 0.0, t = 0.0,
				v = Vector2(randf_range(-150.0, 150.0), randf_range(-520.0, -300.0)), spin = randf_range(-9.0, 9.0),
			})

func _draw() -> void:
	ink.clear()
	var o := Transform2D(0.0, Vector2.ONE * k(), 0.0, Vector2(size.x * 0.5, size.y))
	draw_set_transform_matrix(o)
	_draw_hull()
	_draw_thrust()
	_draw_shots()
	_draw_gadgets()
	ink.put(self)
	_letters()

func _draw_hull() -> void:
	var w: float = hud.woke(0.0)
	var alarm := pow(1.0 - _low, 2.0) if hull < 0.31 else 0.0
	for i in PLATES:
		var into := clampf(w * PLATES - i, 0.0, 1.0)
		if into <= 0.0:
			continue
		var r := Rect2(_plate_at(i) + Vector2(0, (1.0 - into) * 30.0), PLATE)
		ink.box(r, 5.0, Color(_hole, _hole.a * into), 0.0, LEAN)
		var f := _full(shown, i)
		if f <= 0.02:
			continue
		var rise := 1.0 - pow(1.0 - _back[i], 3.0)
		var q := r
		q.position.y += (1.0 - rise) * 26.0
		q.size.x = maxf(r.size.x * f, 9.0)
		var col := Look.INK.lerp(Look.HURT, 0.85 if hull < 0.31 else 0.0).lerp(Look.INK, alarm * 0.6)
		ink.box(q.grow(-1.5), 4.5, Color(col, into * rise), 1.5, LEAN * 0.9)
	for b in _bits:
		var pts := Ink.box_points(Rect2(-PLATE * 0.5, PLATE), 5.0, LEAN)
		var t := Transform2D(b.turn, b.at)
		ink.poly(t * pts, Color(Look.HURT.lerp(Look.INK, clampf(1.0 - b.t * 4.0, 0.0, 1.0)), clampf(1.6 - b.t * 1.5, 0.0, 1.0)), 2.0)

func _draw_thrust() -> void:
	var w: float = hud.woke(0.5)
	var x := _plate_at(0).x - 34.0
	var no := maxf(0.0, 1.0 - _refused / SHAKE)
	for i in thrust_max:
		var full := clampf(thrust - i, 0.0, 1.0)
		var pop := maxf(0.0, 1.0 - _kick[i] / 0.3) if i < _kick.size() else 0.0
		var c := Vector2(x - (thrust_max - 1 - i) * 31.0, -_foot - 13.0 + (1.0 - w) * 30.0)
		if full < 1.0:
			c.x += sin(_refused * 72.0) * 6.0 * no
		var big := 1.0 + 0.35 * pop * pop
		var tri := func(h: float) -> PackedVector2Array:
			# a nozzle's flame: flat on top, filled from the top down
			return [c + Vector2(-12, -13) * big, c + Vector2(12, -13) * big, c + Vector2(lerpf(12.0, 3.5, h), lerpf(-13.0, 15.0, h)) * big, c + Vector2(lerpf(-12.0, -3.5, h), lerpf(-13.0, 15.0, h)) * big]
		ink.poly(tri.call(1.0), Color(_hole.lerp(Look.HURT, no * 0.8) if full < 1.0 else _hole, lerpf(_hole.a, 0.9, no if full < 1.0 else 0.0) * w))
		if full >= 1.0:
			ink.poly(tri.call(1.0), Color(Look.HOT, w), 1.5)
		elif full > 0.04:                       # on its way; in free flight it waits, and is only a shadow
			ink.poly(tri.call(full), Color(Look.STONE, (0.30 if still else 0.75) * w), 1.5)

## Three cells that all gadgets draw from: the counterpart of the dashes on the other side.
func _draw_shots() -> void:
	var w: float = hud.woke(0.8)
	var x := hull_end()
	var no := maxf(0.0, 1.0 - _no_shot / SHAKE)
	for i in shots_most:
		var full := clampf(shots - i, 0.0, 1.0)
		var pop := maxf(0.0, 1.0 - _shot[i] / 0.3)
		var c := Vector2(x + (i + 0.5) * CELL.x, -_foot - CELL.y * 0.5 - 1.0 + (1.0 - w) * 30.0)
		if full < 1.0:
			c.x += sin(_no_shot * 72.0) * 6.0 * no
		var r := Rect2(c - Vector2(CELL.x - 5.0, CELL.y) * 0.5, Vector2(CELL.x - 5.0, CELL.y)).grow(3.5 * pop * pop)
		ink.box(r, 4.0, Color(_hole.lerp(Look.HURT, no * 0.8) if full < 1.0 else _hole, lerpf(_hole.a, 0.9, no if full < 1.0 else 0.0) * w))
		if full >= 1.0:
			ink.box(r, 4.0, Color(Look.HOT, w), 1.5)
		elif full > 0.04:
			var high := r.size.y * full
			ink.box(Rect2(r.position.x, r.end.y - high, r.size.x, high), 4.0, Color(Look.STONE, 0.75 * w), 1.5)

func _draw_gadgets() -> void:
	var w: float = hud.woke(1.0)
	var x := signs_x()
	for i in GADGETS.size():
		var g: Dictionary = _g[GADGETS[i]]
		var r := Rect2(Vector2(x + i * APART, -_foot - BOX.y + (1.0 - w) * 30.0), BOX)
		var pop := maxf(0.0, 1.0 - g.pop / 0.35)
		var press := maxf(0.0, 1.0 - g.press / 0.2)
		r = r.grow(5.0 * pop * pop - 4.0 * press)
		ink.box(r, 9.0, Color(_hole, _hole.a * w))
		var can: bool = g.ready >= 1.0 and g.left > 0
		if g.on:
			ink.path(Ink.box_points(r.grow(-1.5), 8.0), 3.0, Color(Look.HOT, w), 0.0, true)
		elif not can and g.ready < 1.0 and g.ready > 0.01:
			var h: float = (r.size.y - 6.0) * g.ready
			ink.box(Rect2(r.position.x + 3.0, r.end.y - 3.0 - h, r.size.x - 6.0, h), 4.0, Color(Look.STONE, 0.35 * w))
		var col := Color((Look.HOT if g.on else Look.INK) if can or g.on else Look.STONE, w * (1.0 if can or g.on else 0.55))
		_icon(GADGETS[i], r.get_center(), col)

func _icon(id: StringName, c: Vector2, col: Color) -> void:
	match id:
		&"tether":                                  # two things and the line between them
			ink.stroke(c + Vector2(-11, 7), c + Vector2(11, -7), 3.0, col)
			ink.disc(c + Vector2(-13, 8), 6.0, col, 0.0, 8)
			ink.disc(c + Vector2(13, -8), 6.0, col, 0.0, 8)
		&"puck":                                    # everything goes to the middle
			ink.disc(c, 5.5, col, 0.0, 8)
			for a in 4:
				var d := Vector2.from_angle(TAU * a / 4.0 + PI / 4.0)
				ink.wedge(c + d * 8.5, -d, 8.0, 10.0, col)
		&"resonator":                               # a fork, and what goes out from it
			ink.path([c + Vector2(-6, -12), c + Vector2(-6, 1), c + Vector2(6, 1), c + Vector2(6, -12)], 3.5, col)
			ink.stroke(c + Vector2(0, 1), c + Vector2(0, 13), 3.5, col)
			ink.ring(c + Vector2(0, -5), 17.0, 3.0, -0.75, 0.75, col)
			ink.ring(c + Vector2(0, -5), 17.0, 3.0, PI - 0.75, PI + 0.75, col)

func _letters() -> void:
	var w: float = hud.woke(1.0)
	var x := signs_x()
	for i in GADGETS.size():
		var c := Vector2(x + i * APART + BOX.x * 0.5, -_foot + (24.0 if _foot == FOOT else 19.0) + (1.0 - w) * 30.0)
		Look.write(self, Controls.key(GADGETS[i]), c, 20, Color(Look.INK, 0.9 * w), 0.5)
