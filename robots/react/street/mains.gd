class_name Mains
extends Node
## What runs under the street: water to the hydrants, current to the power boxes, the lamps and
## the traffic lights. Tear one off and it comes out: water that lifts, wets and puts out; current
## that jumps to whatever comes near the stump, stands in the water or hangs on the cable. And the
## fuel of whatever goes up: it burns on where that stood.
##
## One of these watches them all. It does not matter who broke the thing, the piledriver, the
## hook, a robot's shoulder or a falling wall: it only looks whether the thing still stands.

const WATER: Array[StringName] = [&"st_hydrant"]
const BOXES: Array[StringName] = [&"st_cabinet"]
const LAMPS: Array[StringName] = [&"st_lamp", &"st_globe", &"st_signal"]

const BOX_POINTS := 48.0       ## what a power box gives the first robot it is thrown into
const LAMP_POINTS := 22.0
const KEEPS := 14.0            ## seconds a thing that was torn off keeps its current
const ALONG := 1.5             ## seconds between two shocks along a cable tied to it
const FUEL := 120.0            ## a blast of this many points had fuel in it


## One hydrant, box or lamp that still stands.
class Point extends RefCounted:
	var house: Breakable
	var part := 0
	var what: StringName        ## water, box, lamp
	var foot := Vector3.ZERO
	var tied: Array[Robot] = [] ## robots on a cable to it just now


## One that was torn off and still has current in it.
class Live extends RefCounted:
	var body: Debris
	var born := 0.0
	var points := 0.0
	var left := KEEPS
	var next := ALONG


static var _live: Array[Live] = []

var points: Array[Point] = []

var _n := 0


func _ready() -> void:
	name = &"Mains"
	add_to_group(&"mains")
	_live.clear()
	look_through()
	_warm()
	Wreck.blasted.connect(_on_blast)


## Finds every hydrant, box and lamp in whatever stands now.
func look_through() -> void:
	points.clear()
	for h in Wreck.houses:
		if not is_instance_valid(h):
			continue
		for i in h.count:
			var id: StringName = h.kind[i].id
			var what := &"water" if id in WATER else (&"box" if id in BOXES else (&"lamp" if id in LAMPS else &""))
			if what == &"" or h.state[i] != Breakable.WHOLE:
				continue
			var p := Point.new()
			p.house = h
			p.part = i
			p.what = what
			p.foot = h.rest[i].origin
			points.append(p)


## So that nothing compiles when the first one breaks: each look is in the picture once, under
## the street, while the loading picture is up.
func _warm() -> void:
	var under := Node3D.new()
	under.position = Vector3(0, -30, 0)
	add_child(under)
	for m: Array in [[WaterJet.column(), WaterJet.look()], [FirePatch.flames(), FirePatch.look()]]:
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.material_override = m[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under.add_child(mi)
	Arc.warm(under.position)
	get_tree().create_timer(1.0).timeout.connect(under.queue_free)


func _physics_process(dt: float) -> void:
	_n += 1
	for i in range(points.size() - 1, -1, -1):
		if i % 6 != _n % 6:
			continue
		var p := points[i]
		if not is_instance_valid(p.house):
			points.remove_at(i)
		elif p.house.state[p.part] != Breakable.WHOLE:
			points.remove_at(i)
			_open(p)
		elif p.what != &"water":
			_look_for_cables(p)
	for i in range(_live.size() - 1, -1, -1):
		if not _run_down(_live[i], dt):
			_live.remove_at(i)


# ------------------------------------------------------------ what comes out

func _open(p: Point) -> void:
	if p.what == &"water":
		WaterJet.start(p.foot)
		return
	var strong := p.what == &"box"
	var give := BOX_POINTS if strong else LAMP_POINTS
	if strong:
		LiveEnd.start(p.foot + Vector3.UP * 0.35)
	var d := Wreck.body_in(p.house.slot[p.part])
	if d:
		var l := Live.new()
		l.body = d
		l.born = d.born
		l.points = give
		_live.append(l)
	var from := p.foot + Vector3.UP * (0.8 if strong else 1.6)
	Fx.play(&"kite_zap", from, 1.4 if strong else 0.8, Vector3.UP)
	# Whoever tore it off with the cable it hangs on gets the first of it, and so does whoever ran
	# it over.
	var done: Array[Robot] = []
	for r in p.tied:
		if is_instance_valid(r) and not r.dead:
			done.append(r)
			Elements.shock(r, give * 1.3, Elements.player(), from)
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r and r.react and not done.has(r) and Elements.beside(r.center(), p.foot + Vector3.UP * 1.5, r.react.reach() + 1.3):
			Elements.shock(r, give, Elements.player(), from)


## A car, a gas bottle, the tank wagon: what was in it lies about and burns.
func _on_blast(at: Vector3, radius: float, amount: float, _push: float, by: Node) -> void:
	if amount < FUEL:
		return
	FirePatch.start(at, clampf(radius * 0.32, 1.3, 2.4), FirePatch.LASTS, by)
	for i in (3 if radius > 10.0 else 0):
		var a := TAU * i / 3.0 + 0.6
		FirePatch.start(at + Vector3(cos(a), 0.3, sin(a)) * 4.2, 1.9, FirePatch.LASTS, by)


func _look_for_cables(p: Point) -> void:
	p.tied.clear()
	var belt := get_tree().get_first_node_in_group(&"gadget_belt") as GadgetBelt
	if belt == null or belt.tether == null:
		return
	for l in belt.tether.links:
		for g: Array in [[l.a, l.b], [l.b, l.a]]:
			var here: Grip = g[0]
			var there: Grip = g[1]
			if here and there and is_instance_valid(there.robot) and there.robot is Robot and here.is_fixed() and Elements.beside(here.last, Vector3(p.foot.x, here.last.y, p.foot.z), 1.0):
				p.tied.append(there.robot)


## A torn-off thing with current in it: whoever hangs on the same cable gets it again and again.
## False when there is nothing left in it.
func _run_down(l: Live, dt: float) -> bool:
	l.left -= dt
	if l.left <= 0.0 or l.points <= 0.0 or not is_instance_valid(l.body) or l.body.born != l.born or l.body.house == null:
		return false
	l.next -= dt
	if l.next > 0.0:
		return true
	l.next = ALONG * randf_range(0.8, 1.2)
	var at := GadgetKit.middle(l.body)
	Arc.between(at, at + Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1)).normalized() * 1.4)
	var belt := get_tree().get_first_node_in_group(&"gadget_belt") as GadgetBelt
	if belt and belt.tether:
		for c in belt.tether.links:
			var other: Grip = c.b if c.a and c.a.body == l.body else (c.a if c.b and c.b.body == l.body else null)
			if other and other.alive() and is_instance_valid(other.robot) and other.robot is Robot:
				Elements.shock(other.robot, l.points * 0.5, Elements.player(), at)
	return true


## Asked by a robot about whatever hits it: the points in that thing, if it is a live one. Then
## it is empty.
static func touch(body: Node3D) -> float:
	if not body is Debris:
		return 0.0
	for l in _live:
		if l.body == body and l.body.born == l.born:
			var p := l.points
			l.points = 0.0
			return p
	return 0.0


## The nearest place on the street where a burning robot can put itself out: water that runs, or
## a hydrant that still stands when it is strong enough to knock it over. INF: none.
static func water_near(of: Node, at: Vector3, within: float, strong: bool) -> Vector3:
	var best := Vector3.INF
	var least := within
	for j in WaterJet.all:
		var d := Vector2(j.global_position.x - at.x, j.global_position.z - at.z).length()
		if j.runs() and d < least and absf(j.global_position.y - at.y) < 6.0:
			least = d
			best = j.global_position
	var m := of.get_tree().get_first_node_in_group(&"mains") as Mains
	if m and strong:
		for p in m.points:
			if p.what != &"water":
				continue
			var d := Vector2(p.foot.x - at.x, p.foot.z - at.z).length()
			if d < least and absf(p.foot.y - at.y) < 6.0:
				least = d
				best = p.foot
	return best
