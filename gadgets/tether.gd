class_name Tether
extends Node3D
## The tether pulls any two things together. Press on the one, press on the other: a car to a
## robot, a drone to a falling tank, a robot to the train. Between two walls it is a tight line for
## something to trip over. Pressed at nothing, the end in your hand is let go.
##
## That is all there is to know. (The wheel lets the cables out or in, the cut button drops them.)
##
## A cable holds by real forces (Cables). An end on a wall tears at the wall, and when the wall
## breaks it hangs on to the piece that came loose. Robots that walk into a tight one trip.

signal changed
signal tied(a: Node3D, b: Node3D)

const REACH := 60.0
const MOST := 8
const DART := 150.0            ## m/s, the flying end
const PULL := 95000.0          ## newtons it can reel in with
const REEL := 26.0             ## metres a second
const REEL_SLOW := 9.0         ## by the wheel


class Link extends RefCounted:
	var a: Grip
	var b: Grip
	var cable: Cable
	var clamp_a: Node3D
	var clamp_b: Node3D
	var over := 0.0            ## how long it has been stretched too far
	var tripped := {}          ## robot -> when, so one line trips it once
	var loop: RefCounted
	var ring := 0.0            ## a Resonator's shaking runs along it, 0..1, and dies away slowly
	var ring_from: Node3D      ## the end it comes from
	var wear := 0.0            ## 0..1: gnawed or burnt. It frays, holds less, and at 1 it snaps


var exo: Node3D
var links: Array[Link] = []
## The first end is set and the other one is still in the hand.
var open: Link

var _dart: Node3D              ## the end that is flying
var _dart_to: Grip
var _dart_from := Vector3.ZERO
var _dart_t := 0.0
var _dart_len := 1.0
var _lost := 0.0


func ready01() -> float:
	return 0.0 if _dart else 1.0


func left() -> int:
	return MOST - links.size()


## A press: the first end, or the second one.
func press() -> bool:
	if _dart:
		return false
	var g := Grip.from_hit(GadgetKit.pick(exo, REACH))
	if g == null or (open and GadgetKit.heart(g.body) == GadgetKit.heart(open.a.body) and not g.is_fixed()):
		_drop_open()
		Fx.play(&"gadget_empty", _hand())
		return false
	_dart_to = g
	_dart_from = _hand()
	_dart_len = maxf(_dart_from.distance_to(g.pos()), 1.0)
	_dart_t = 0.0
	_dart = GadgetModels.clamp_end()
	_dart.top_level = true
	_dart.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dart)
	_dart.global_position = _dart_from
	if open == null:
		open = Link.new()
		open.cable = Cable.new()
		add_child(open.cable)
	open.cable.coil = 0.3
	Fx.play(&"tether_fire", _dart_from, 1.0, g.pos() - _dart_from)
	return true


## Every tether pulls itself in (metres above 0) or pays out (below 0).
func reel(by: float) -> void:
	for l in links:
		var gap := l.cable.gap()
		if by > 0.0:
			l.cable.rest = minf(l.cable.rest, gap)
			l.cable.reel_to = maxf(minf(l.cable.rest, l.cable.reel_to if l.cable.reel_speed > 0.0 else INF) - by, 0.4)
			l.cable.reel_speed = REEL_SLOW
		else:
			l.cable.reel_speed = 0.0
			l.cable.rest = minf(maxf(l.cable.rest, gap) - by, REACH * 1.5)


func cut_all() -> void:
	for l in links.duplicate():
		cut(l)
	_drop_open()


func cut(l: Link) -> void:
	if not links.has(l):
		return
	links.erase(l)
	var ends: Array[Vector3] = []
	for g: Grip in [l.a, l.b]:
		if g:
			ends.append(g.last)
	if not ends.is_empty():
		Fx.play(&"tether_snap", (ends[0] + ends[-1]) * 0.5, clampf(l.cable.tension / 60000.0, 0.4, 2.0))
	_free(l)
	changed.emit()


## Torn, gnawed or burnt through at this place.
func snap(l: Link, at: Vector3) -> void:
	if not links.has(l):
		return
	Fx.play(&"tether_snap", at, 1.0)
	links.erase(l)
	_free(l)
	changed.emit()


## Links holding this body, for the Resonator: its shaking runs along the cable.
func on_body(body: Node) -> Array[Link]:
	var out: Array[Link] = []
	for l in links:
		if l.a.body == body or l.b.body == body:
			out.append(l)
	return out


func _hand() -> Vector3:
	var m: Node3D = exo.get(&"palm_l")
	return m.global_position if m else exo.global_position + Vector3.UP * 1.8


func _hand_seen() -> Vector3:
	var m: Node3D = exo.get(&"hand_l")
	return m.get_global_transform_interpolated().origin if m else exo.global_position + Vector3.UP * 1.8


func _process(delta: float) -> void:
	for l in links:
		if l.cable.holds():
			_seat(l.clamp_a, l.a, l.b)
			_seat(l.clamp_b, l.b, l.a)
			l.cable.flow = l.ring
			l.cable.fray = l.wear
	if _dart:
		_fly(delta)
	elif open and open.a:
		if not open.a.alive():
			_drop_open()
			return
		var p := open.a.seen()
		var h := _hand_seen()
		open.cable.show_between(p, h, minf(p.distance_to(h) * 0.05, 1.2))
		_seat(open.clamp_a, open.a, null)
		if p.distance_to(h) > REACH * 1.35:
			_drop_open()


## The end on its way. It homes, so it always lands on what was aimed at.
func _fly(delta: float) -> void:
	if not _dart_to.alive():
		_drop_dart()
		return
	_dart_t += delta * DART / _dart_len
	var goal := _dart_to.seen()
	var p := _dart_from.lerp(goal, minf(_dart_t, 1.0))
	_dart.global_position = p
	if p.distance_to(goal) > 0.05:
		_dart.look_at(goal, Vector3.UP if absf((goal - p).normalized().y) < 0.98 else Vector3.RIGHT)
	open.cable.show_between(open.a.seen() if open.a else _hand_seen(), p, 0.1)


func _physics_process(delta: float) -> void:
	if _dart and _dart_t >= 1.0:
		_land()
	for l in links.duplicate():
		_mind(l, delta)


func _land() -> void:
	var g := _dart_to
	_dart.queue_free()
	_dart = null
	if not g.alive():
		_drop_dart()
		return
	var at := g.pos()
	var end := GadgetModels.clamp_end()
	end.top_level = true
	end.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(end)
	Fx.play(&"tether_link", at, 1.0, g.normal())
	Fx.hit(at, g.normal(), 0.5, g.body)
	if open.a == null:
		open.a = g
		open.clamp_a = end
		GadgetKit.keep(g.body, true)
		_seat(end, g, null)
		changed.emit()
		return
	open.b = g
	open.clamp_b = end
	GadgetKit.keep(g.body, true)
	var l := open
	open = null
	l.cable.link(l.a, l.b)
	l.cable.pull_max = PULL
	l.cable.shake = 0.1
	if not (l.a.is_fixed() and l.b.is_fixed()):
		l.cable.reel_to = 0.4
		l.cable.reel_speed = REEL
	l.loop = Fx.loop(&"tether_strain", l.clamp_b)
	links.append(l)
	for end_ in [l.a, l.b]:
		_told(end_.body)
		GadgetKit.tell(end_.body, exo, &"tether", true)
	tied.emit(l.a.body, l.b.body)
	while links.size() > MOST:
		cut(links[0])
	changed.emit()


## Look after one cable: ends that broke, stretching, pulling, tripping.
func _mind(l: Link, delta: float) -> void:
	if not l.a.alive():
		l.a = _again(l.a)
	if not l.b.alive():
		l.b = _again(l.b)
	if l.a == null or l.b == null or l.a.body == l.b.body:
		cut(l)
		return
	l.cable.a = l.a
	l.cable.b = l.b
	var pulls := l.cable.taut
	if pulls:
		GadgetKit.mine(l.a.body, exo) if l.a.is_rigid() else null
		GadgetKit.mine(l.b.body, exo) if l.b.is_rigid() else null
	if l.wear > 0.0:
		l.cable.pull_max = PULL * (1.0 - l.wear * 0.8)
		if l.wear >= 1.0:
			snap(l, (l.a.pos() + l.b.pos()) * 0.5)
			return
	var gap := l.cable.gap()
	l.over = l.over + delta if gap > l.cable.rest * 1.3 + 4.0 else 0.0
	if l.over > 0.35:
		cut(l)
		return
	if l.loop:
		l.loop.level = clampf(l.cable.tension / 120000.0, 0.0, 1.0)
	if l.ring > 0.03:
		_ring(l, delta)
	_trip(l, gap)


## A Resonator shakes one end: the cable carries it to the other, and on along the next cable.
func ring(body: Node3D, power: float) -> void:
	for l in on_body(body):
		if power > l.ring:
			l.ring = power
			l.ring_from = body


func _ring(l: Link, delta: float) -> void:
	var end := l.b if l.ring_from == l.a.body else l.a
	if end.body.has_method(&"shake"):
		end.body.call(&"shake", end.pos(), l.ring, delta)
	if l.ring > 0.3 and end.alive():
		ring(end.body, l.ring * 0.8)
	l.ring = move_toward(l.ring, 0.0, delta * 0.3)


func _again(g: Grip) -> Grip:
	var body := g.body if g.same() else null
	var next := g.again(self)
	if body:
		GadgetKit.keep(body, false)
	if next:
		GadgetKit.keep(next.body, true)
	return next


## Something walks into the line.
func _trip(l: Link, gap: float) -> void:
	if gap < 2.5 or gap < l.cable.rest - 1.0:
		return
	var a := l.a.pos()
	var b := l.b.pos()
	var skip: Array[RID] = []
	for g: Grip in [l.a, l.b]:
		if g.body is CollisionObject3D:
			skip.append((g.body as CollisionObject3D).get_rid())
	var hit := Phys.ray(self, a, b, Layers.ROBOTS, skip)
	if hit.is_empty():
		return
	var who := GadgetKit.robot_of(hit.collider)
	var now := Time.get_ticks_msec() * 0.001
	if who == null or who == l.a.robot or who == l.b.robot or now - float(l.tripped.get(who, -9.0)) < 2.5:
		return
	var along := (b - a).normalized()
	var v := Phys.velocity_at(hit.collider, hit.position)
	var across := v - along * v.dot(along)
	if across.length() < 1.2:
		return
	l.tripped[who] = now
	# How firmly both ends hold decides how much of its own speed goes into the fall.
	var kg := Phys.mass(hit.collider)
	var hold := minf(minf(l.a.mass(), l.b.mass()) / maxf(kg, 1.0), 1.0)
	l.cable.shake = 0.16
	Fx.play(&"tether_link", hit.position, 1.5, -across)
	if who.has_method(&"trip"):
		who.call(&"trip", hit.position, across.normalized(), clampf(hold * across.length() / 6.0, 0.15, 1.0))
	else:
		Phys.push(hit.collider, -across * minf(kg, 9000.0) * 0.8 * hold, hit.position)
	for g: Grip in [l.a, l.b]:
		if not g.is_fixed():
			g.push(across * minf(kg, 9000.0) * 0.3 * hold)


func _told(body: Node3D) -> void:
	if body.has_method(&"tethered"):
		var n := 0
		for l in links:
			n += int(l.a.body == body) + int(l.b.body == body)
		body.call(&"tethered", n)


## The clamp sits on the surface and looks along the cable.
func _seat(end: Node3D, g: Grip, other: Grip) -> void:
	if end == null or not is_instance_valid(end):
		return
	var at := g.seen()
	var n := g.seen_normal()
	var to := (other.seen() if other else _hand_seen()) - at
	var out := (n * 0.55 + to.normalized() * 0.45).normalized() if to.length() > 0.1 else n
	end.global_position = at
	if absf(out.dot(Vector3.UP)) < 0.98:
		end.look_at(at - out, Vector3.UP)
	else:
		end.look_at(at - out, Vector3.RIGHT)


func _drop_dart() -> void:
	if _dart:
		_dart.queue_free()
		_dart = null
	if open and open.a == null:
		_free(open)
		open = null


func _drop_open() -> void:
	_drop_dart()
	if open:
		_free(open)
		open = null
		changed.emit()


func _free(l: Link) -> void:
	if l.loop:
		l.loop.stop()
	for g: Grip in [l.a, l.b]:
		if g and g.same():
			GadgetKit.keep(g.body, false)
	l.cable.cut()
	for n: Node in [l.clamp_a, l.clamp_b]:
		if n and is_instance_valid(n):
			n.queue_free()
	for g: Grip in [l.a, l.b]:
		if g and is_instance_valid(g.body):
			_told(g.body)
			GadgetKit.tell(g.body, exo, &"tether", false)
