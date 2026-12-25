class_name RobotWinder
extends RefCounted
## A cable tied to something that turns gets wound up: on the Paver's roller, on a wheel of the
## truck. The machine reels in what hangs on the other end with its own engine, much harder than
## the tether does by itself, and it does not know how to stop. What comes of it when that arrives
## is for its kind to say: `arrived`.

const NEAR := 1.3              ## metres between the roller and what it reels in: it is there
const LEAST := 0.35            ## seconds it winds at least, so that one sees it
const STUCK := 1.4             ## seconds the engine pulls at something that does not come
const LAPS := 14               ## rings of cable that show

## What was on the other end has come all the way: the cable, its place on the machine, the other
## end, and how many metres it wound.
signal arrived(link: Tether.Link, mine: Grip, other: Grip, metres: float)

## What turns: id of the part -> metres from its axle (its own x) to where the cable lies.
var rolls := {}
## Newtons it pulls with, and how fast (m/s) at least while it can drive.
var pull := 170000.0
var speed := 7.0

var robot: Robot
var react: RobotReact

var _on := {}                  # Tether.Link -> Wound

static var _ring: ArrayMesh


class Wound extends RefCounted:
	var part: RobotPart
	var x := 0.0               ## where along the axle it lies
	var metres := 0.0
	var t := 0.0
	var near := INF            ## the closest it has been
	var still := 0.0
	## How well the part held before: with the cable round it, it does not come off by itself.
	var held := Vector3.ZERO
	var look: MultiMeshInstance3D


func _init(r: Robot, a: RobotReact) -> void:
	robot = r
	react = a


## Is a cable being wound up just now?
func winds() -> bool:
	return not _on.is_empty()


## The place it winds itself up to: something that stands, or is too heavy to come. INF: nothing, or
## what hangs there comes by itself.
func drawn_to() -> Vector3:
	for l: Tether.Link in _on:
		var mine: Grip = l.a if l.a and l.a.robot == robot else l.b
		var other: Grip = l.b if mine == l.a else l.a
		if other and other.alive() and (other.is_fixed() or other.mass() > robot.mass_total * 0.5):
			return other.pos()
	return Vector3.INF


## Every tick.
func tick(dt: float) -> void:
	var belt := react._belt()
	var still := {}
	if belt and belt.tether and not rolls.is_empty():
		for l: Tether.Link in belt.tether.links.duplicate():
			for g: Array in [[l.a, l.b], [l.b, l.a]]:
				var mine: Grip = g[0]
				var p := mine.body as RobotPart if mine and mine.alive() else null
				if p == null or p.robot != robot or p.loose or not rolls.has(p.id):
					continue
				var other: Grip = g[1]
				if other == null or not other.alive() or other.robot == robot:
					continue
				still[l] = true
				_wind(l, mine, other, p, dt)
	for l: Tether.Link in _on.keys():
		if not still.has(l):
			_unwind(l)


func _wind(l: Tether.Link, mine: Grip, other: Grip, p: RobotPart, dt: float) -> void:
	var r: float = rolls[p.id]
	var w: Wound = _on.get(l)
	if w == null:
		w = Wound.new()
		w.part = p
		w.x = mine.local.x
		w.look = _laps(p, r, w.x)
		w.held = Vector3(p.tear_force, p.tear_dist, p.hold_accel)
		p.tear_force = INF
		p.tear_dist = 6.0
		p.hold_accel = maxf(p.hold_accel, pull * 4.0 / p.mass)
		_on[l] = w
	# It leaves the roller at the bottom on the side of what it pulls: that is dragged under.
	var to := p.global_transform.affine_inverse() * other.pos()
	to.x = 0.0
	var out := ((to.normalized() if to.length() > 0.1 else Vector3.FORWARD) + Vector3.DOWN * 0.55).normalized()
	mine.local = Vector3(w.x, 0, 0) + out * r
	mine.local_normal = out
	w.t += dt
	if robot.stun_left > 0.0 or react.feet.off() or robot.is_hauled:
		return
	var c := l.cable
	c.reel_to = 0.3
	c.reel_speed = maxf(c.reel_speed, 14.0)
	c.pull_max = maxf(pull, c.pull_max)
	var goes := maxf(absf(robot.velocity().dot(-robot.core.global_basis.z)), speed)
	w.metres += goes * dt
	w.look.multimesh.visible_instance_count = clampi(ceili(w.metres / (TAU * r)), 1, LAPS)
	var gap := (p.global_transform * Vector3(w.x, 0, 0)).distance_to(other.pos()) - r
	w.still = 0.0 if gap < w.near - 0.4 * dt else w.still + dt
	w.near = minf(w.near, gap)
	if w.t > LEAST and (gap < NEAR + (0.0 if other.is_fixed() else GadgetKit.radius(other.body) * 0.6) or w.still > STUCK):
		var far := w.metres
		_unwind(l)
		arrived.emit(l, mine, other, far)


func _unwind(l: Tether.Link) -> void:
	var w: Wound = _on.get(l)
	_on.erase(l)
	if w and is_instance_valid(w.look):
		w.look.queue_free()
	if w and is_instance_valid(w.part):
		w.part.tear_force = w.held.x
		w.part.tear_dist = w.held.y
		w.part.hold_accel = w.held.z


## Rings of cable side by side round the axle. None shows yet.
func _laps(p: RobotPart, r: float, x: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ring()
	mm.instance_count = LAPS
	for i in LAPS:
		# To and fro, each a little askew, as a cable that nobody guides lies down.
		var off := (((i + 1) >> 1) * (1 if i % 2 == 1 else -1)) * 0.085
		var turn := Basis(Vector3.UP, sin(i * 2.7) * 0.05) * Basis(Vector3.BACK, cos(i * 1.9) * 0.04)
		mm.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1.0, r + 0.02 + 0.012 * (i % 3), r + 0.02 + 0.012 * (i % 3))), Vector3(x + off, 0, 0)))
	mm.visible_instance_count = 1
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(m)
	return m


## One lap round the x axis, one metre in radius, as thick as a cable.
static func ring() -> ArrayMesh:
	if _ring:
		return _ring
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var round := 26
	var sides := 5
	for i in round + 1:
		var a := TAU * i / round
		var out := Vector3(0, cos(a), sin(a))
		for k in sides + 1:
			var b := TAU * k / sides
			var d := out * cos(b) + Vector3.RIGHT * sin(b)
			v.append(out + Vector3(d.x * 0.045, d.y * 0.035, d.z * 0.035))
			n.append(d)
	for i in round:
		for k in sides:
			var q := i * (sides + 1) + k
			idx.append_array([q, q + sides + 1, q + 1, q + 1, q + sides + 1, q + sides + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	_ring = ArrayMesh.new()
	_ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.2, 0.21)
	steel.metallic = 0.7
	steel.roughness = 0.42
	_ring.surface_set_material(0, steel)
	return _ring
