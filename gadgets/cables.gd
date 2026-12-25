class_name Cables
extends Node
## Works out every cable of the world together, once a physics step, after everything else has
## moved: a rope only pulls, never pushes. A few rounds over all of them, each cable taking the
## parting speed out of its two ends, and chains and nets come out right.

const ROUNDS := 10
const BIAS := 0.25          ## the part of a stretch that is taken back each step
const CATCH_UP := 14.0      ## metres a second at most while it does
const STALL := 2.0          ## a winch gets this far ahead of its load at most
const ENGINES := 4.0        ## a robot that holds out stands against a cable like so many of its weight

static var _one: Cables

var list: Array[Cable] = []


## The one node, made the first time somebody asks.
static func of(node: Node) -> Cables:
	if _one == null or not is_instance_valid(_one):
		_one = Cables.new()
		_one.name = "Cables"
		node.get_tree().root.add_child.call_deferred(_one)
	return _one


func _init() -> void:
	process_physics_priority = 1000


## One body as the sums see it.
class Weight extends RefCounted:
	var st: PhysicsDirectBodyState3D
	var grip: Grip
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	var v0 := Vector3.ZERO
	var im := 0.0
	var ii := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	var com := Vector3.ZERO
	var m := 0.0
	var bears := INF           ## newtons it can take
	var touched := false

	func at(r: Vector3) -> Vector3:
		return v + w.cross(r)

	func hit(j: Vector3, r: Vector3) -> void:
		v += j * im
		w += ii * r.cross(j)
		touched = true


class Line extends RefCounted:
	var c: Cable
	var x: Weight
	var y: Weight
	var rx := Vector3.ZERO
	var ry := Vector3.ZERO
	var n := Vector3.UP
	var k := 0.0
	var want := 0.0
	var most := INF
	var sum := 0.0


func _physics_process(delta: float) -> void:
	if list.is_empty():
		return
	var weights := {}
	var lines: Array[Line] = []
	for c: Cable in list.duplicate():
		if c.a == null or c.b == null or c.only_drawn:
			continue
		if not c.holds():
			c.felt(0.0, delta)
			continue
		var pa := c.a.pos()
		var pb := c.b.pos()
		var d := pb - pa
		var far := d.length()
		if c.reel_speed > 0.0:
			# The winch stalls when the load does not follow, it does not run away from it.
			c.rest = maxf(c.reel_to, maxf(c.rest - c.reel_speed * delta, far - STALL))
			if c.rest <= c.reel_to and far < c.rest + 0.2:
				c.reel_speed = 0.0
		var over := far - c.rest
		if far < 0.01 or over < -1.5 - 40.0 * delta:
			c.felt(0.0, delta)
			continue
		var l := Line.new()
		l.c = c
		l.n = d / far
		l.x = _weight(weights, c.a)
		l.y = _weight(weights, c.b)
		if l.x == l.y or (l.x.im == 0.0 and l.y.im == 0.0):
			c.felt(0.0, delta)
			continue
		l.rx = pa - l.x.com
		l.ry = pb - l.y.com
		l.k = l.x.im + l.y.im \
			+ l.n.dot((l.x.ii * l.rx.cross(l.n)).cross(l.rx)) \
			+ l.n.dot((l.y.ii * l.ry.cross(l.n)).cross(l.ry))
		# Slack: the ends may part until it is taut. Stretched: they close in again, gently.
		var reeling := c.reel_speed > 0.0 and over > 0.0
		l.want = -over / delta if over < 0.0 else -minf(over * BIAS / delta, c.reel_speed if reeling else CATCH_UP)
		l.most = minf(c.pull_max if reeling else c.strength, minf(l.x.bears, l.y.bears)) * delta
		lines.append(l)
	for i in ROUNDS:
		for l in lines:
			var parting := l.n.dot(l.y.at(l.ry) - l.x.at(l.rx))
			var j := (parting - l.want) / l.k
			var before := l.sum
			l.sum = clampf(before + j, 0.0, l.most)
			j = l.sum - before
			if j != 0.0:
				l.x.hit(l.n * j, l.rx)
				l.y.hit(l.n * -j, l.ry)
	for key: Object in weights:
		var w: Weight = weights[key]
		if not w.touched:
			continue
		if w.st:
			w.st.sleeping = false
			w.st.linear_velocity = w.v
			w.st.angular_velocity = w.w
			Wreck.pushed(w.grip.rb, w.v - w.v0)
		elif w.im > 0.0:
			w.grip.push((w.v - w.v0) * w.m)
	for l in lines:
		var force := l.sum / delta
		l.c.felt(force, delta)
		if force > 1000.0:
			if l.x.im == 0.0:
				l.c.a.strain(l.n * force, delta)
			if l.y.im == 0.0:
				l.c.b.strain(l.n * -force, delta)
		if force >= l.c.strength * 0.98:
			l.c.snap()


func _weight(weights: Dictionary, g: Grip) -> Weight:
	var key: Object = g.body
	if weights.has(key):
		return weights[key]
	var w := Weight.new()
	w.grip = g
	if g.is_rigid():
		w.st = PhysicsServer3D.body_get_direct_state(g.rb.get_rid())
		w.v = w.st.linear_velocity
		w.w = w.st.angular_velocity
		w.im = w.st.inverse_mass
		w.ii = w.st.inverse_inertia_tensor
		w.com = w.st.transform.origin + w.st.center_of_mass
	else:
		w.v = g.vel()
		w.com = g.pos()
		if not g.is_fixed():
			w.m = g.mass()
			w.im = 1.0 / maxf(w.m, 1.0)
			if g.holds_out():
				w.im /= ENGINES
				if g.body == g.robot.get(&"core"):
					w.m = g.rb.mass          # a push at the core moves the core alone
		# A part of a robot is held in its place by a servo and stands for the whole robot. With more
		# than the servo makes good again in a step it would be jerked to and fro, harder every time.
		var p := g.body as RobotPart
		if p and p.hold == RobotPart.Hold.SERVO:
			w.bears = p.mass * p.hold_accel * 0.8
	w.v0 = w.v
	weights[key] = w
	return w
