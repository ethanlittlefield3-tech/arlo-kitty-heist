class_name Tether
extends Node3D
## The tether pulls any two things together. Press on the one, press on the other: a car to a
## robot, a drone to a falling tank, a robot to the train. Between two walls it is a tight line for
## something to trip over, and from one leg of a robot to the other it brings that one down. Pressed
## at nothing, the end in your hand is let go.
##
## That is all there is to know. (The wheel lets the cables out or in, the cut button drops them.)
##
## A cable holds by real forces (Cables). An end on a wall tears at the wall, and when the wall
## breaks it hangs on to the piece that came loose. Robots that walk into a tight one trip.

signal changed
signal tied(a: Node3D, b: Node3D)
signal let_go                  ## the end in the hand was dropped: nothing was tied

const REACH := 60.0
const MOST := 8
const DART := 150.0            ## m/s, the flying end
const PULL := 95000.0          ## newtons it can reel in with
const REEL := 26.0             ## metres a second
const REEL_SLOW := 9.0         ## by the wheel
const LEASH := 7.0             ## and with a robot on it that holds out, tied to what does not come:
const SHORT := 3.0             ## so far from that it stays, on a short leash, past its own size
const SPARE := 28.0            ## metres it can be drawn out by what is stronger than it
const HOLDS := 0.3             ## of a robot's weight: what weighs less on the other end just comes along
const TIGHT := 0.2             ## seconds of a hard pull that throw it out of step
const TIED := 2.2              ## seconds it stands open then
const HUG := 40000.0           ## newtons in a cable between two parts of one robot
## A cable on these is not one on the robot: the truck's door is held shut or comes off, and the
## Paver's roller winds it up. What comes of that is their own business.
const OWN_WAY: Array[StringName] = [&"door", &"drum"]


## One end on its way. It homes, so it always lands on what was aimed at.
class Dart extends RefCounted:
	var to: Grip
	var from := Vector3.ZERO
	var at := Vector3.ZERO
	var t := 0.0
	var far := 1.0


class Link extends RefCounted:
	var a: Grip                ## null while that end is still in the air, or in the hand
	var b: Grip
	var dart_a: Dart
	var dart_b: Dart
	var cable: Cable
	var clamp_a: Node3D
	var clamp_b: Node3D
	var over := 0.0            ## how long it has been stretched too far
	var near := INF            ## the shortest it has been
	var still := 0.0           ## seconds in which it came no nearer
	var long := INF            ## drawn out further than this, it snaps
	var tripped := {}          ## robot -> when, so one line trips it once
	var tight := {}            ## robot -> seconds it has pulled hard at it, so one line ties it once
	var hobble := 0.0          ## seconds a robot has walked with its own legs tied together
	var loop: RefCounted
	var ring := 0.0            ## a Resonator's shaking runs along it, 0..1, and dies away slowly
	var ring_from: Node3D      ## the end it comes from
	var wear := 0.0            ## 0..1: gnawed or burnt. It frays, holds less, and at 1 it snaps


var exo: Node3D
var links: Array[Link] = []
## The other end of this one is still in the hand.
var open: Link

var _flying: Array[Link] = []  ## both ends are on their way, or one still is


func ready_in() -> float:
	return 0.0


## Does the next press take a charge? The second end belongs to the first.
func pays() -> bool:
	return open == null


## A press: the first end, or the second one. It never has to wait for the end before it.
func press() -> bool:
	var g := Grip.on_a_spike(exo, REACH)
	if g == null:
		g = Grip.from_hit(GadgetKit.aim(exo, REACH))
	var first: Grip = (open.a if open.a else open.dart_a.to) if open else null
	if g == null or (first and g.body == first.body and not g.is_fixed()):
		_drop_open()
		Fx.play(&"gadget_empty", _hand())
		return false
	var d := Dart.new()
	d.to = g
	d.from = _hand()
	d.at = d.from
	d.far = maxf(d.from.distance_to(g.pos()), 1.0)
	var end := GadgetModels.clamp_end()
	end.top_level = true
	end.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(end)
	end.global_position = d.from
	if open == null:
		open = Link.new()
		open.cable = Cable.new()
		add_child(open.cable)
		open.dart_a = d
		open.clamp_a = end
	else:
		open.dart_b = d
		open.clamp_b = end
		_flying.append(open)
		open = null
	Fx.play(&"tether_fire", d.from, 1.0, g.pos() - d.from)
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
	for l in _flying:
		_free(l)
	_flying.clear()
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
	for l in _flying:
		_draw_loose(l, delta)
	if open:
		_draw_loose(open, delta)


## A cable with an end in the air or in the hand.
func _draw_loose(l: Link, delta: float) -> void:
	var p := _end(l.a, l.dart_a, l.clamp_a, delta)
	var in_hand := l.b == null and l.dart_b == null
	var q := _hand_seen() if in_hand else _end(l.b, l.dart_b, l.clamp_b, delta)
	if l.a:
		_seat(l.clamp_a, l.a, null if in_hand else l.b)
	if l.b:
		_seat(l.clamp_b, l.b, l.a)
	l.cable.coil = move_toward(l.cable.coil, 0.0 if l.dart_a == null else 0.3, delta * 2.0)
	l.cable.show_between(p, q, minf(p.distance_to(q) * 0.05, 1.2))


func _end(g: Grip, d: Dart, clamp_: Node3D, delta: float) -> Vector3:
	if g:
		return g.seen()
	if not d.to.alive():
		return d.at
	d.t += delta * DART / d.far
	var goal := d.to.seen()
	d.at = d.from.lerp(goal, minf(d.t, 1.0))
	clamp_.global_position = d.at
	if d.at.distance_to(goal) > 0.05:
		clamp_.look_at(goal, Vector3.UP if absf((goal - d.at).normalized().y) < 0.98 else Vector3.RIGHT)
	return d.at


func _physics_process(delta: float) -> void:
	if open:
		if not _arrive(open):
			_drop_open()
		elif open.a and open.a.pos().distance_to(_hand()) > REACH * 1.35:
			_drop_open()
	for l: Link in _flying.duplicate():
		if not _arrive(l):
			_flying.erase(l)
			_free(l)
			changed.emit()
		elif l.a and l.b:
			_flying.erase(l)
			_tie(l)
	for l in links.duplicate():
		_mind(l, delta)


## Sets the ends that have reached their place. False when what one was meant for is gone.
func _arrive(l: Link) -> bool:
	if l.a and not l.a.alive():
		return false
	for d: Dart in [l.dart_a, l.dart_b]:
		if d == null:
			continue
		if not d.to.alive():
			return false
		if d.t < 1.0:
			continue
		var at := d.to.pos()
		Fx.play(&"tether_link", at, 1.0, d.to.normal())
		Fx.hit(at, d.to.normal(), 0.5, d.to.body)
		GadgetKit.keep(d.to.body, true)
		if d == l.dart_a:
			l.a = d.to
			l.dart_a = null
		else:
			l.b = d.to
			l.dart_b = null
		changed.emit()
	return true


## Both ends hold: the cable pulls.
func _tie(l: Link) -> void:
	l.cable.coil = 0.0
	l.cable.link(l.a, l.b)
	l.cable.pull_max = PULL
	l.long = l.cable.rest + SPARE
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
	# (One floor of a building is one body: a line between two of its pillars is a line.)
	if l.a == null or l.b == null or (l.a.body == l.b.body and not l.a.is_fixed()):
		cut(l)
		return
	l.cable.a = l.a
	l.cable.b = l.b
	if l.cable.taut:
		for g: Grip in [l.a, l.b]:
			if not g.is_fixed():
				GadgetKit.mine(g.body, exo)
				if l.cable.reel_speed > 0.0:
					GadgetKit.way(g.body, &"winch", 1.5)
	var gap := l.cable.gap()
	# Tied to itself a robot holds both ends with its own servos: the cable is tight, a door it holds
	# stays shut, and no winch drags the robot along by its own bootstraps or tears it apart.
	var to_itself := l.a.is_robot() and l.a.robot == l.b.robot
	l.cable.only_drawn = to_itself
	if to_itself:
		l.cable.rest = minf(l.cable.rest, gap)
		l.cable.felt(HUG, delta)
	l.cable.pull_max = _winch(l, gap, delta) * (1.0 - l.wear * 0.8)
	if l.cable.reel_speed > 0.0:
		for g: Grip in [l.a, l.b]:
			if _on_a_leash(g, l.b if g == l.a else l.a):
				l.cable.reel_speed = LEASH
				l.cable.reel_to = minf(GadgetKit.radius(g.body), 4.0) + SHORT
				if gap < l.cable.reel_to + 0.5:
					l.cable.reel_speed = 0.0       # near enough: from here on it just holds, and
					l.cable.rest = maxf(l.cable.rest, gap)       # without a jerk
	l.over = l.over + delta if gap > l.cable.rest * 1.3 + 4.0 else 0.0
	if l.wear >= 1.0 or gap > l.long:
		snap(l, (l.a.pos() + l.b.pos()) * 0.5)
		return
	if l.over > 0.35:
		cut(l)
		return
	if l.loop:
		l.loop.level = clampf(l.cable.tension / 120000.0, 0.0, 1.0)
	if l.ring > 0.03:
		_ring(l, delta)
	if not l.cable.holds():      # the shaking may just have broken an end
		return
	if to_itself:
		if _walks_on(l):
			_hobble(l, delta)
	else:
		_hold_tight(l, delta)
		_trip(l, gap)


## A robot whose engines hold against the winch, on a wall or on something much heavier: it is got in
## bit by bit, and hangs there on a short leash instead of being smashed. Tied to a car it is the car
## that flies.
func _on_a_leash(g: Grip, other: Grip) -> bool:
	return g.holds_out() and other.mass() > g.mass() * Cables.ENGINES


## Does the cable hold on to what moves this robot? On one that drives only its wheels and tracks do.
## A cable from its door to its own box lets it drive, and the door stays shut.
func _walks_on(l: Link) -> bool:
	var feet: Variant = l.a.robot.get(&"feet")
	if not feet is Array or (feet as Array).is_empty():
		return true
	for f: Variant in feet:
		if f is Object and f.get(&"part") in [l.a.body, l.b.body]:
			return true
	return false


## Leg to leg of one robot, or any part of it to any other: it walks, and falls over its own feet.
## The cable goes with the fall, so it has to be tied again for the next one.
func _hobble(l: Link, delta: float) -> void:
	var v := GadgetKit.speed(l.a.body) * Vector3(1, 0, 1)
	l.hobble = l.hobble + delta if l.cable.taut and v.length() > 1.2 else 0.0
	if l.hobble < 0.35 or not l.a.robot.has_method(&"trip"):
		return
	var mid := (l.a.pos() + l.b.pos()) * 0.5
	l.a.robot.call(&"trip", mid, v.normalized(), 1.0)
	snap(l, mid)


## Pulled tight to a wall, a truck or another robot it tears a robot out of its step: that one stands
## open for a moment. A crate on the other end just comes along. One cable does it once.
func _hold_tight(l: Link, delta: float) -> void:
	if not l.cable.taut:
		return
	for g: Grip in [l.a, l.b]:
		var part := g.body as RobotPart
		if not g.is_robot() or part and part.id in OWN_WAY:
			continue
		var kg := g.mass()
		var so_far: float = l.tight.get(g.robot, 0.0)
		if so_far >= TIGHT or (l.b if g == l.a else l.a).mass() < kg * HOLDS:
			continue
		# At the end of a leash one good jerk does it.
		var hard := minf(l.cable.tension / minf(kg * 10.0, 60000.0), 3.0 if g.holds_out() else 1.0)
		l.tight[g.robot] = maxf(so_far + (hard - 0.3) * delta, 0.0)
		if l.tight[g.robot] >= TIGHT:
			l.cable.shake = 0.16
			Fx.play(&"tether_link", g.pos(), 2.0, g.normal())
			GadgetKit.open_up(g.robot, TIED, &"tied")


## How hard the winch pulls now: with all it has while they come nearer, or something holds one back.
## Once they lie against each other it only holds them, until something parts them again.
func _winch(l: Link, gap: float, delta: float) -> float:
	if gap < l.near - 0.04:
		l.near = gap
		l.still = 0.0
	elif gap > l.near + 0.7:
		l.near = gap
		l.still = 0.0
	else:
		l.still += delta
	if l.still < 0.4 or l.a.is_fixed() and l.b.is_fixed():
		return PULL
	var room := 0.8
	var light := INF
	for g: Grip in [l.a, l.b]:
		if not g.is_fixed():
			room += GadgetKit.radius(g.body)
			light = minf(light, g.mass())
	return clampf(light * GadgetKit.gravity() * 1.7, 5000.0, PULL) if gap < room else PULL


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
	# The foot that meets it may just be standing: then it is the rest of the robot that falls over it.
	var across := Vector3.ZERO
	for v: Vector3 in [Phys.velocity_at(hit.collider, hit.position), GadgetKit.speed(hit.collider)]:
		var a_ := v - along * v.dot(along)
		if a_.length() > across.length():
			across = a_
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


func _drop_open() -> void:
	if open:
		_free(open)
		open = null
		changed.emit()
		let_go.emit()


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
