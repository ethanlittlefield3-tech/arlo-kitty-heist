class_name OpenMark
extends Control
## A robot that was thrown out of step stands open for a moment, and one heavy blow goes through
## any armour then (docs/INTERFACES.md, "Openings"). Its sign is four thick orange arcs:
##   small, at the robot, or at the rim when it is out of sight    it is open: get there
##   big, round the crosshair                                      it is in reach: now, with everything
## The arcs close in as its time runs out, always at the same pace, so the eye learns how far out
## they must be for a ram that begins now. When they touch the ring of the pile it is over.
## The mark at the crosshair (AimMark) makes one of these and steps back while the big one is there.

const END := 64.0              ## pixels (at 1080 lines): just outside the rings of the two hands
const PACE := 46.0             ## pixels a second
const SMALL_END := 12.0
const SMALL_PACE := 9.0
const MOST := 2.2              ## seconds: with more time left than this they stand still
const HALF := 0.42             ## radians an arc reaches to each side; its button fits between two
const FAR := 70.0              ## metres
const GOES := 0.26             ## seconds it takes to leave

var scale_by := 1.0
var _exo: Node3D
var _cam: Camera3D
var _met := {}                 ## the robots it listens to
var _open: Array[Dictionary] = []   ## {who, left, big, born, gone, used, at}
var _look := 0.0
var _drawn := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	Game.robot_spawned.connect(_meet)


func _meet(r: Node3D) -> void:
	var id := r.get_instance_id()
	if _met.has(id) or not r.has_signal(&"opened"):
		return
	_met[id] = true
	r.connect(&"opened", func(_why: StringName, seconds: float) -> void: _opened(r, seconds))
	r.connect(&"closed_up", func(used: bool) -> void: _closed(id, used))
	r.tree_exited.connect(func() -> void: _met.erase(id), CONNECT_ONE_SHOT)
	if r.call(&"is_open"):
		_opened(r, float(r.get(&"open_left")))


func _opened(r: Node3D, seconds: float) -> void:
	for o in _open:
		if o.id == r.get_instance_id() and o.gone < 0.0:
			return
	_open.append({who = r, id = r.get_instance_id(), left = seconds, big = 0.0, born = 0.0, gone = -1.0, used = false, at = Vector2.INF})


func _closed(id: int, used: bool) -> void:
	for o in _open:
		if o.id == id and o.gone < 0.0:
			o.gone = 0.0
			o.used = used


## How much of the big one is there, 0 to 1.
func big() -> float:
	var most := 0.0
	for o in _open:
		if o.gone < 0.0:
			most = maxf(most, o.big)
	return most


## Seconds left for the robot in reach, 0 for none: tests read it.
func left() -> float:
	for o in _open:
		if o.gone < 0.0 and o.big > 0.5:
			return o.left
	return 0.0


## How many robots show as open, near or far.
func count() -> int:
	return _open.reduce(func(n: int, o: Dictionary) -> int: return n + (1 if o.gone < 0.0 else 0), 0)


## Called by the mark at the crosshair, once a frame. `who` is the robot that a blow would meet now.
func tick(real: float, exo: Node3D, cam: Camera3D, who: Variant) -> void:
	_exo = exo
	_cam = cam
	_look -= real
	if _look <= 0.0:                             # robots that stood here before the display did
		_look = 0.5
		for r in Game.robots():
			_meet(r)
	for i in range(_open.size() - 1, -1, -1):
		var o := _open[i]
		o.born += real
		var there: bool = is_instance_valid(o.who) and (o.who as Node3D).is_inside_tree()
		if o.gone < 0.0 and not (there and o.who.call(&"is_open")):
			o.gone = 0.0
		if o.gone >= 0.0:
			o.gone += real
			if o.gone > GOES:
				_open.remove_at(i)
				continue
		else:
			var s: float = o.who.get(&"open_left")
			o.left = s if s > 0.0 else MOST      # it lies there: open until it gets up
			o.big = move_toward(o.big, 1.0 if is_same(o.who, who) else 0.0, real * 11.0)
		if there:
			o.at = _where(o.who)
	if _drawn or not _open.is_empty():
		_drawn = not _open.is_empty()
		queue_redraw()


## Its place on the screen, or at the rim beside the wedge that shows where it is. INF: do not show.
func _where(r: Node3D) -> Vector2:
	if not is_instance_valid(_cam) or not is_instance_valid(_exo) or r.get(&"is_hauled") == true:
		return Vector2.INF
	var at: Vector3 = r.call(&"center")
	if at.distance_to(_exo.global_position) > FAR:
		return Vector2.INF
	var l := _cam.global_transform.affine_inverse() * at
	if l.z < -0.2:
		var p := _cam.unproject_position(at)
		if Rect2(Vector2.ZERO, size).grow(-24.0).has_point(p):
			return p
	return HudMarks.rim(l, size)


func _draw() -> void:
	var c := size * 0.5
	var u := scale_by * size.y / 1080.0
	for o in _open:
		var b: float = o.big * o.big * (3.0 - 2.0 * o.big)
		if o.at == Vector2.INF and b <= 0.0:
			continue
		var at: Vector2 = c if o.at == Vector2.INF else (o.at as Vector2).lerp(c, b)
		var s := minf(o.left, MOST)
		var r := lerpf(SMALL_END + SMALL_PACE * s, END + PACE * s, b)
		var w := lerpf(4.5, 10.0, b)
		# It springs open: a little too far, then back.
		var k := minf(o.born / 0.16, 1.0)
		r *= 0.45 + 0.55 * (1.0 - pow(1.0 - k, 3.0)) + 0.16 * sin(k * PI)
		var a := 1.0
		var tint := AimMark.HOT
		if o.gone >= 0.0:
			var g: float = o.gone / GOES
			a = 1.0 - g * g
			if o.used:                               # the blow went in: it flies apart
				r += 130.0 * (1.0 - pow(1.0 - g, 3.0)) * lerpf(0.35, 1.0, b)
				w *= 1.0 - 0.7 * g
			else:                                    # too late: it shuts
				r = lerpf(r, lerpf(SMALL_END, END, b) - 6.0, minf(g * 2.0, 1.0))
				tint = AimMark.PAPER
				a *= 0.7
		_arcs(at, r * u, w * u, tint, a, 3.0 * u)


func _arcs(c: Vector2, r: float, w: float, tint: Color, a: float, rim: float) -> void:
	var n := 8 + int(r / 14.0)
	for i in 4:
		var mid := PI * 0.5 * i
		draw_arc(c, r, mid - HALF - rim / r, mid + HALF + rim / r, n, Color(AimMark.INK, AimMark.INK.a * a), w + rim * 2.0, true)
	for i in 4:
		var mid := PI * 0.5 * i
		draw_arc(c, r, mid - HALF, mid + HALF, n, Color(tint, a), w, true)
