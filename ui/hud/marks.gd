class_name HudMarks
extends HudPart
## What the display draws onto the world: every robot's name and hull, its open weak spots, a wedge
## at the rim for each one you cannot see, and the place the task is about. All of it stands still
## on its thing, so it is worked out again every frame, after the camera has moved.

const FAR := 170.0               ## Metres: further robots only get a wedge when they are outside the view.
const NEAR_AIM := 170.0          ## Pixels round the crosshair in which a robot shows its name.
const WEAK_FAR := 60.0
const STAY := 2.6                ## Seconds a name stays after the last look or the last blow.

var _robots := {}                # robot -> {top, lit, hurt, hull, late, seen}
var _marked := {}                # node -> {kind, word, t}
var _goal: Variant = null        # node or place
var _goal_on := false
var _goal_t := 0.0
var _look := 0.0
var _t := 0.0
var _big := 1.0
var _low := 0.0                  # what the helmet's console covers at the bottom

func _ready() -> void:
	Game.robot_spawned.connect(_meet)
	for r in Game.robots():
		_meet(r)

func goal(where: Variant) -> void:
	_goal = where
	_goal_on = where is Vector3 or where is Node3D
	_goal_t = 0.0

func mark(node: Node3D, kind: StringName, word: String) -> void:
	if is_instance_valid(node):
		_marked[node.get_instance_id()] = {node = node, kind = kind, word = word, t = 0.0}

func unmark(node: Variant) -> void:
	if is_instance_valid(node):
		_marked.erase((node as Node).get_instance_id())

func _meet(r: Node3D) -> void:
	var id := r.get_instance_id()
	if _robots.has(id):
		return
	_robots[id] = {node = r, top = -1.0, lit = 0.0, hurt = 9.0, hull = 1.0, late = 1.0, fresh = STAY + 1.5}

func tick(dt: float, _s: Dictionary) -> void:
	_t += dt
	_goal_t += dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.3
		for r in Game.robots():
			_meet(r)
	queue_redraw()
	for id in _robots.keys():
		var m: Dictionary = _robots[id]
		if not is_instance_valid(m.node) or m.node.get(&"dead") == true:
			_robots.erase(id)
			continue
		m.hurt += dt
		m.fresh -= dt
		var now := clampf(float(m.node.call(&"hull01")) if m.node.has_method(&"hull01") else 1.0, 0.0, 1.0)
		if now < m.hull - 0.002:
			m.hurt = 0.0
		m.hull = now
		m.late = maxf(now, move_toward(m.late, now, dt * 0.6)) if m.hurt > 0.35 else maxf(m.late, now)
	for id in _marked.keys():
		if not is_instance_valid(_marked[id].node):
			_marked.erase(id)
		else:
			_marked[id].t += dt

func _draw() -> void:
	var cam: Camera3D = hud.camera
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return
	ink.clear()
	_big = words_big()
	_low = (HelmetFrame.CONSOLE.y * k() * 0.5 + 0.055) * size.y if hud.helmet.framed() else 0.0
	var words: Array = []
	var w: float = hud.woke(0.8)
	var inv := cam.global_transform.affine_inverse()
	for id in _robots:
		_robot(cam, inv, _robots[id], w, words)
	for id in _marked:
		_marked_one(cam, inv, _marked[id], w, words)
	if _goal_on:
		_goal_mark(cam, inv, w, words)
	ink.put(self)
	for l: Array in words:
		Look.write(self, l[0], l[1], roundi(l[2] * _big), l[3], 0.5)

static func where(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin

func _robot(cam: Camera3D, inv: Transform3D, m: Dictionary, w: float, words: Array) -> void:
	var r: Node3D = m.node
	if m.top < 0.0:
		m.top = height_of(r)
	var at := where(r)
	var top: float = m.top
	var head := at + Vector3.UP * (top + 0.5)
	var mid_at := at + Vector3.UP * top * 0.5
	var l := inv * mid_at
	var dist := l.length()
	var bossy: bool = is_instance_valid(hud.bar.who) and hud.bar.who == r
	var p := cam.unproject_position(mid_at) if l.z < -0.2 else Vector2.INF
	var inside := p != Vector2.INF and Rect2(Vector2.ZERO, size).grow(-24.0).has_point(p)
	if not inside:
		_rim(l, dist, bool(r.get(&"alert")) if r.get(&"alert") != null else true, w)
		return
	var off := p.distance_to(mid())
	var tall := absf(cam.unproject_position(head).y - cam.unproject_position(at).y) if (inv * at).z < -0.2 else 200.0
	var looked: bool = off < maxf(NEAR_AIM, tall * 0.7) and dist < FAR
	var want: float = 1.0 if looked or m.hurt < STAY or m.fresh > 0.0 else 0.0
	m.lit = Look.ease_to(m.lit, want, 9.0 if want > m.lit else 3.0, get_process_delta_time())
	if m.lit > 0.03 and not bossy:
		_tag(cam, inv, m, head, dist, m.lit * w, words)
	if dist < WEAK_FAR and r.has_method(&"weak_points"):
		for q: Vector3 in r.call(&"weak_points"):
			_weak(cam, inv, q, w * (1.0 - smoothstep(WEAK_FAR * 0.6, WEAK_FAR, dist)))

func _tag(cam: Camera3D, inv: Transform3D, m: Dictionary, head: Vector3, dist: float, a: float, words: Array) -> void:
	if (inv * head).z > -0.2:
		return
	var p := cam.unproject_position(head)
	p.y = clampf(p.y, 120.0, size.y - 180.0)
	p.x = clampf(p.x, 90.0, size.x - 90.0)
	var wide := lerpf(132.0, 74.0, clampf(dist / 90.0, 0.0, 1.0)) * _big
	var r := Rect2(p.x - wide * 0.5, p.y - 9.0, wide, 7.0 * _big)
	ink.box(r.grow(2.5), 3.0, Color(Look.SOOT, 0.6 * a))
	if m.late > m.hull + 0.004:
		ink.box(Rect2(r.position, Vector2(wide * m.late, r.size.y)), 1.5, Color(Look.HOT, a))
	if m.hull > 0.01:
		ink.box(Rect2(r.position, Vector2(maxf(wide * m.hull, 4.0), r.size.y)), 1.5, Color(Look.INK, a))
	var called := HudBoss.nice(str(m.node.get(&"hud_name"))) if m.node.get(&"hud_name") != null else ""
	words.append([called, Vector2(p.x, r.position.y - 9.0 * _big), 22, Color(Look.INK, a)])

## Four cyan corners close in on an open weak spot.
func _weak(cam: Camera3D, inv: Transform3D, at: Vector3, a: float) -> void:
	var l := inv * at
	if l.z > -0.4 or a < 0.02:
		return
	var p := cam.unproject_position(at)
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return
	var aimed := 1.0 - smoothstep(30.0, 150.0, p.distance_to(mid()))
	var r := clampf(520.0 / -l.z, 11.0, 46.0) * lerpf(1.35, 1.0, aimed) + sin(_t * 5.0) * 1.5
	var long := maxf(r * 0.45, 6.0)
	var col := Color(Look.WEAK, a * lerpf(0.65, 1.0, aimed))
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c := p + s * r
		ink.path([c - Vector2(s.x * long, 0), c, c - Vector2(0, s.y * long)], 3.0, col, 1.5)

## A robot outside the view: a wedge on a ring round the middle, bigger the nearer it is.
func _rim(l: Vector3, dist: float, alert: bool, w: float) -> void:
	if dist > FAR:
		return
	var p := rim(l, size, _low)
	var near := 1.0 - clampf(dist / 70.0, 0.0, 1.0)
	var d := (p - mid()).normalized()
	var big := lerpf(0.75, 1.35, near) * _big
	ink.wedge(p + d * 14.0 * big, d, 24.0 * big, 32.0 * big, Color(Look.INK, w * (lerpf(0.45, 1.0, near) if alert else 0.35)), 2.5)

## Where on the rim of a picture of `s` a thing stands that the camera sees at `l` (its own axes).
## `low` pixels at the bottom are taken.
static func rim(l: Vector3, s: Vector2, low := 0.0) -> Vector2:
	var d := Vector2(l.x, -l.y)
	if l.z > 0.0:                                     # behind: down, and to its side
		d = Vector2(l.x, absf(l.y) * 0.4 + l.z * 0.8)
	if d.length() < 0.001:
		d = Vector2.DOWN
	d = d.normalized()
	var h := Vector2(s.x * 0.42, minf(s.y * 0.39, s.y * 0.5 - low) if d.y > 0.0 else s.y * 0.39)
	return s * 0.5 + d / sqrt(pow(d.x / h.x, 2.0) + pow(d.y / h.y, 2.0))

func _goal_mark(cam: Camera3D, inv: Transform3D, w: float, words: Array) -> void:
	var at: Vector3
	if _goal is Vector3:
		at = _goal
	elif is_instance_valid(_goal):
		var id: int = (_goal as Node).get_instance_id()
		at = where(_goal) + Vector3.UP * (float(_robots[id].top) + 2.0 if _robots.has(id) else 1.6)
	else:
		_goal_on = false
		return
	var l := inv * at
	var a := w * smoothstep(0.0, 0.3, _goal_t)
	var drop := maxf(0.0, 1.0 - _goal_t / 0.45)
	var p := cam.unproject_position(at) if l.z < -0.2 else Vector2.INF
	if p != Vector2.INF and Rect2(Vector2.ZERO, size).grow(-70.0).has_point(p):
		var bob := sin(_t * 3.2) * 3.0 - drop * drop * 60.0
		ink.wedge(p + Vector2(0, bob), Vector2.DOWN, 26.0 * _big, 34.0 * _big, Color(Look.HOT, a), 3.0)
		if l.length() > 12.0:
			words.append(["%d m" % roundi(l.length()), p + Vector2(0, bob - 34.0 * _big), 20, Color(Look.INK, a)])
		return
	var q := rim(l, size, _low)
	var d := (q - mid()).normalized()
	ink.wedge(q + d * 18.0, d, 32.0 * _big, 40.0 * _big, Color(Look.HOT, a), 3.0)

func _marked_one(cam: Camera3D, inv: Transform3D, m: Dictionary, w: float, words: Array) -> void:
	var at := where(m.node)
	var l := inv * at
	if l.z > -0.3:
		return
	if m.kind == &"weak":
		_weak(cam, inv, at, w)
		return
	var p := cam.unproject_position(at)
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return
	var into := 1.0 - pow(1.0 - clampf(m.t / 0.3, 0.0, 1.0), 3.0)
	var r := clampf(300.0 / -l.z, 12.0, 34.0) * lerpf(2.2, 1.0, into)
	if m.kind == &"danger":
		var beat := 1.0 + 0.18 * sin(_t * 12.0)
		ink.path([p + Vector2(0, -r) * beat, p + Vector2(r, r * 0.75) * beat, p + Vector2(-r, r * 0.75) * beat], 5.0, Color(Look.HURT, w * into), 2.5, true)
	else:
		ink.path([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)], 3.5, Color(Look.INK, w * into), 2.0, true)
	if m.word != "":
		words.append([m.word, p + Vector2(0, -r - 12.0), 22, Color(Look.INK, w * into)])

## How high a robot reaches over its own origin, from its pictures. Worked out once.
static func height_of(r: Node3D) -> float:
	var top := 0.0
	var inv := r.global_transform.affine_inverse()
	for n in r.find_children("*", "VisualInstance3D", true, false):
		if n is Light3D or n is GPUParticles3D or n is CPUParticles3D or n is Decal:
			continue
		var b := (inv * (n as Node3D).global_transform) * (n as VisualInstance3D).get_aabb()
		if b.size.length() < 60.0:
			top = maxf(top, b.end.y)
	return clampf(top, 0.6, 40.0)
