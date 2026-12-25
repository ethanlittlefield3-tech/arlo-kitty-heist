class_name AimMark
extends Control
## The middle of the screen. By its shape alone it says what a press would do right now, so no
## sentence has to. The left hand's signs are on the left of the point, the right hand's on the
## right, the hook's around it:
##   a ring                      the hook gets you there
##   four corners round a thing  it can come to you
##   a wedge, solid or hollow    a blow reaches, or only a ram does; it shoots in with the blow
##   an arrow up                 there is something in your hand or on the hook: it will fly
##   four wedges round the point a robot at its end: finish it
##   a claw round a part         it can be torn off
## It stays inside a circle of 34 pixels (at 1080 lines); round that the display draws how full the
## plate is and how far the pile is charged.
## Beside a sign stands its button, until the player has used it a few times (`user://hands.cfg`).
## The display adds one of these and is done; everything is read from `exo.hands`.

const INK := Color(0.09, 0.075, 0.06, 0.72)   ## under every shape: half of this city is light concrete in the sun
const PAPER := Color(0.957, 0.937, 0.894)
const HOT := Color(1.0, 0.478, 0.141)      ## only for "now"
const ENOUGH := 3              ## uses until a button is known
const BUTTON := {
	&"go": &"grapple", &"bring": &"grapple", &"take": &"guard", Hands.TEAR: &"guard",
	Hands.THROW: &"pile", Hands.FINISH: &"pile", Hands.HIT: &"pile", &"ram": &"pile",
}
const PRESS := {
	&"go": KeyIcon.HOLD, &"bring": KeyIcon.HOLD, &"take": KeyIcon.HOLD, Hands.TEAR: KeyIcon.TAP,
	Hands.THROW: KeyIcon.TAP, Hands.FINISH: KeyIcon.TAP, Hands.HIT: KeyIcon.TAP, &"ram": KeyIcon.LET_GO,
}

var book := "user://hands.cfg" ## what the player has used, kept between games

## No button beside the signs: a prompt is up that says it already.
var quiet := false
var scale_by := 1.0            ## the player's `hud_size`

var _exo: Node3D
var _cam: Camera3D
var _show := {}                ## sign -> how much of it is there, 0 to 1
var _since := {}               ## sign -> seconds it has been there
var _used := {}                ## sign -> times
var _t := 0.0
var _hook := Vector2.ZERO
var _hook_r := 12.0
var _snap := 0.0               ## the wedge shoots in when the blow goes off


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_read_book()
	Game.exo_changed.connect(_take)
	if is_instance_valid(Game.exo):
		_take(Game.exo)


func _take(exo: Node3D) -> void:
	if exo == null or exo == _exo:
		_exo = exo
		return
	_exo = exo
	if not exo.is_node_ready():
		await exo.ready
	if not is_instance_valid(exo) or exo.get(&"hands") == null:
		return
	(exo.get(&"hands") as Hands).took.connect(func(_hand: StringName, job: StringName) -> void:
		if job != Hands.HIT:
			count(job))
	exo.connect(&"pile_hit", func(_h: Hit) -> void: count(Hands.HIT))
	exo.connect(&"pile_fired", func(level: float) -> void:
		_snap = 1.0
		if level > 0.1:
			count(&"ram"))
	exo.connect(&"grapple_bit", func(_a: Vector3, _n: Vector3, _b: Node) -> void: count(&"go"))
	var belt: Object = exo.get(&"belt")
	if is_instance_valid(belt):
		belt.connect(&"hauling", func(_b: Node3D) -> void: count(&"bring"))
		belt.connect(&"palm_caught", func(_b: Node3D) -> void: count(&"take"))


# ------------------------------------------------------------ what the player knows already

func knows(what: StringName) -> bool:
	return int(_used.get(what, 0)) >= ENOUGH


func count(what: StringName) -> void:
	if not BUTTON.has(what) or knows(what):
		return
	_used[what] = int(_used.get(what, 0)) + 1
	var f := ConfigFile.new()
	for k: StringName in _used:
		f.set_value("used", String(k), _used[k])
	f.save(book)


## Shows every button again.
func forget() -> void:
	_used.clear()
	DirAccess.remove_absolute(book)


func _read_book() -> void:
	var f := ConfigFile.new()
	if f.load(book) == OK:
		for k in f.get_section_keys("used") if f.has_section("used") else PackedStringArray():
			_used[StringName(k)] = int(f.get_value("used", k, 0))


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	var real := minf(dt / maxf(Engine.time_scale, 0.02), 0.1)
	_t += real
	_snap = move_toward(_snap, 0.0, real * 7.0)
	scale_by = float(Controls.setting(&"hud_size", 1.0))
	var on := {}
	var ok: bool = is_instance_valid(_exo) and _exo.is_inside_tree() and _exo.get(&"hands") != null and _exo.get(&"alive") == true
	visible = ok
	if not ok:
		return
	_cam = _exo.get(&"cam")
	var hands: Hands = _exo.get(&"hands")
	var m := hands.mark
	var hook_out: bool = _exo.get(&"grapple").out()
	# One thing, one sign: a claw on a door needs no corners round its car, and what the palm would
	# take is mostly what the hook would bring.
	if m.left == Hands.TEAR:
		on[Hands.TEAR] = true
	if m.hook == &"go" or (m.hook == &"bring" and m.left != Hands.TEAR):
		if not hook_out:
			on[m.hook] = true
	if m.left == &"take" and (m.hook != &"bring" or hook_out):
		on[&"take"] = true
	if m.right != &"":
		on[m.right] = true
	for k: StringName in [&"go", &"bring", &"take", Hands.TEAR, Hands.THROW, Hands.FINISH, Hands.HIT, &"ram"]:
		var there: bool = on.has(k)
		_show[k] = move_toward(float(_show.get(k, 0.0)), 1.0 if there else 0.0, real * (11.0 if there else 8.0))
		_since[k] = float(_since.get(k, 0.0)) + real if there else 0.0
	# The hook's sign glides to its thing instead of jumping.
	var mid := size * 0.5
	var goal := mid
	var r := 12.0
	if m.hook == &"bring":
		goal = _place(m.hook_at, mid)
		r = _span(m.hook_at, m.hook_size)
	elif m.hook == &"go":
		goal = _place(m.hook_at, mid)
		if goal.distance_to(mid) < 16.0 * scale_by:
			goal = mid
	var k := 1.0 - exp(-24.0 * real)
	_hook = _hook.lerp(goal, k) if _hook.distance_to(goal) < 260.0 else goal
	_hook_r = lerpf(_hook_r, r, k)
	queue_redraw()


## Where a point of the world is on the screen.
func _place(at: Vector3, otherwise: Vector2) -> Vector2:
	if _cam == null or _cam.is_position_behind(at):
		return otherwise
	return _cam.unproject_position(at)


## How far a thing reaches on the screen, within what a sign may take.
func _span(at: Vector3, metres: float) -> float:
	if _cam == null:
		return 14.0
	var far := maxf(_cam.global_position.distance_to(at), 0.5)
	var px := metres / far * size.y * 0.5 / tan(deg_to_rad(_cam.fov) * 0.5)
	return clampf(px * 0.8, 16.0, 54.0)


# ------------------------------------------------------------ the signs

## The sign whose button is shown, or &"": one at a time, the one that matters most.
func button_for() -> StringName:
	if quiet:
		return &""
	for k: StringName in [Hands.FINISH, Hands.TEAR, Hands.THROW, Hands.HIT, &"bring", &"take", &"go", &"ram"]:
		if not knows(k) and float(_since.get(k, 0.0)) >= 0.3:
			return k
	return &""


## How much of a sign is there, 0 to 1.
func shows(what: StringName) -> float:
	return _show.get(what, 0.0)


func _draw() -> void:
	if not is_instance_valid(_exo):
		return
	var c := size * 0.5
	var u := scale_by * size.y / 1080.0
	draw_circle(c, 4.2 * u, INK, true, -1.0, true)
	draw_circle(c, 2.4 * u, PAPER, true, -1.0, true)

	var a := _much(&"go")
	if a > 0.0:
		_ring(_hook, (13.0 + 5.0 * (1.0 - a)) * u, a * 0.85, u)
	a = maxf(_much(&"bring"), _much(&"take") * 0.8)
	if a > 0.0:
		var at := _hook
		var r := _hook_r
		if _much(&"bring") <= 0.0:
			var m: Dictionary = (_exo.get(&"hands") as Hands).mark
			at = _place(m.left_at, c)
			r = _span(m.left_at, m.left_size)
		_corners(at, (r + 9.0 * (1.0 - a)) * maxf(u, 0.6), a, u)

	# The right hand.
	var beat := 0.5 + 0.5 * sin(_t * 9.0)
	a = maxf(_much(Hands.HIT), _much(&"ram") * 0.8)
	if a > 0.0:
		var now := _gift()
		_wedge(c + Vector2((13.0 + 6.0 * (1.0 - a) - _snap * 7.0) * u, 0.0), Vector2.LEFT, (9.5 + (beat * 2.0 if now else 0.0)) * u,
			HOT if now else PAPER, a, _much(Hands.HIT) > 0.4 or now, u)
	a = _much(Hands.THROW)
	if a > 0.0:
		var haul: Object = _exo.get(&"belt").get(&"haul") if is_instance_valid(_exo.get(&"belt")) else null
		var fast := clampf(float(haul.get(&"speed")) / 34.0, 0.0, 1.0) if haul and haul.call(&"is_active") else 0.0
		_arrow(c + Vector2(22.0 * u, 0.0), (10.0 + fast * 7.0) * u, HOT, a, u)
	a = _much(Hands.FINISH)
	if a > 0.0:
		for i in 4:
			var d := Vector2.RIGHT.rotated(PI * 0.25 + PI * 0.5 * i)
			_wedge(c + d * (13.0 + beat * 5.0 + 6.0 * (1.0 - a)) * u, -d, 10.0 * u, HOT, a, true, u)

	# The left hand.
	a = _much(Hands.TEAR)
	if a > 0.0:
		var hands: Hands = _exo.get(&"hands")
		_claw(_place(hands.mark.left_at, c + Vector2(-26.0 * u, 0.0)), (21.0 - beat * 4.0 + 10.0 * (1.0 - a)) * u, a, u)
	_buttons(c, u)


func _much(what: StringName) -> float:
	var k: float = _show.get(what, 0.0)
	return k * k * (3.0 - 2.0 * k)


## A blow was caught in the very moment: the next one of the pile is a gift.
func _gift() -> bool:
	var pile: Object = _exo.get(&"pile")
	return pile != null and pile.get(&"gift") is float and float(pile.get(&"gift")) > 0.0


## The button beside its sign, outside the rings that the display draws.
func _buttons(c: Vector2, u: float) -> void:
	var k := button_for()
	if k == &"":
		return
	var a := clampf((float(_since[k]) - 0.3) * 5.0, 0.0, 1.0) * _much(k)
	var at := c + Vector2(-78.0 if BUTTON[k] == &"guard" else 78.0, 44.0) * u
	if k == Hands.TEAR:
		at = _place((_exo.get(&"hands") as Hands).mark.left_at, c) + Vector2(-46.0, 34.0) * u
	KeyIcon.paint(self, at, 36.0 * u, BUTTON[k], PRESS[k], _t, a)


# Each shape is drawn twice: a dark one a little bigger first, so it can be seen against the sky.

func _ring(c: Vector2, r: float, a: float, u: float) -> void:
	draw_arc(c, r, 0.0, TAU, 40, Color(INK, INK.a * a), 5.6 * u, true)
	draw_arc(c, r, 0.0, TAU, 40, Color(PAPER, a), 2.4 * u, true)


func _corners(c: Vector2, r: float, a: float, u: float) -> void:
	var leg := maxf(r * 0.42, 6.0 * u)
	for i in 4:
		var d := Vector2(1 if i % 2 == 0 else -1, 1 if i < 2 else -1)
		var p := c + d * r
		var l := PackedVector2Array([p - Vector2(d.x * leg, 0), p, p - Vector2(0, d.y * leg)])
		draw_polyline(l, Color(INK, INK.a * a), 6.0 * u, true)
		draw_polyline(l, Color(PAPER, a), 2.8 * u, true)


func _wedge(tip: Vector2, way: Vector2, r: float, tint: Color, a: float, solid: bool, u: float) -> void:
	var n := way.orthogonal()
	var p := PackedVector2Array([tip, tip - way * r * 1.35 + n * r * 0.72, tip - way * r * 1.05, tip - way * r * 1.35 - n * r * 0.72, tip])
	draw_polyline(p, Color(INK, INK.a * a), 5.4 * u, true)
	if solid:
		draw_colored_polygon(p.slice(0, 4), Color(tint, a))
	draw_polyline(p, Color(tint, a), 2.0 * u, true)


func _arrow(c: Vector2, r: float, tint: Color, a: float, u: float) -> void:
	var up := c + Vector2(0, -r)
	var l := PackedVector2Array([up + Vector2(-r * 0.62, r * 0.62), up, up + Vector2(r * 0.62, r * 0.62)])
	var stem := [up, c + Vector2(0, r * 0.95)]
	draw_line(stem[0], stem[1], Color(INK, INK.a * a), 5.6 * u, true)
	draw_polyline(l, Color(INK, INK.a * a), 5.6 * u, true)
	draw_line(stem[0], stem[1], Color(tint, a), 3.0 * u, true)
	draw_polyline(l, Color(tint, a), 3.0 * u, true)


func _claw(c: Vector2, r: float, a: float, u: float) -> void:
	for side: float in [-1.0, 1.0]:
		var mid := 0.0 if side > 0.0 else PI
		var l := PackedVector2Array()
		for i in 13:
			var k := i / 12.0
			l.append(c + Vector2.from_angle(mid + lerpf(-1.15, 1.15, k)) * r)
		# The tips bend in.
		l.insert(0, c + Vector2.from_angle(mid - 1.2) * r * 0.62)
		l.append(c + Vector2.from_angle(mid + 1.2) * r * 0.62)
		draw_polyline(l, Color(INK, INK.a * a), 6.0 * u, true)
		draw_polyline(l, Color(HOT, a), 3.2 * u, true)
