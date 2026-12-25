class_name Resonator
extends Node3D
## The resonator: a tuning fork that is shot at something and shakes it in its own note, louder and
## louder, until it breaks. It goes through armour, brings pillars down one by one, and makes a
## loose slab hum: thrown or swung while it hums, it bursts on the first thing it meets.
##
## Off a robot it shakes the part it sits on. The body itself cannot come off: then what hangs on it
## next to the fork does.
##
## What it shakes shakes on: along a tether to whatever hangs on the other end, and a gravity puck
## close by flips when it bursts. One press, no more: it does the rest itself.

signal stuck

const REACH := 58.0            ## metres
const DART := 130.0            ## m/s
const LIFE := 5.0              ## seconds it shakes at most
const LOOSE_LIFE := 2.6        ## something loose bursts sooner
const RISE := 1.1              ## seconds until it is at full power
const SHOCK := 5.5             ## metres its burst reaches
const AFTER := 1.2             ## seconds it hums on in a piece that broke off with it
const PASSES := 0.6            ## of the shaking, that goes on through a body to the part next to the fork
const NEXT := [0.5, 1.2, 2.2, 3.5]  ## metres round the fork in which it looks for that part
const JAMMED := 2.4            ## seconds a robot stands open after the burst, or after it lost a part to it


class Fork extends RefCounted:
	var grip: Grip
	var node: Node3D
	var tines: Array[Node3D] = []
	var lamp: MeshInstance3D
	var from := Vector3.ZERO
	var way := 0.0             ## 0..1 on its flight
	var far := 1.0
	var sits := false
	var t := 0.0
	var beat := 0.0            ## seconds to the next pulse
	var power := 0.0
	var life := LIFE
	var v := Vector3.ZERO      ## of what it sits on, a tick ago
	var at := Vector3.ZERO
	var normal := Vector3.UP
	var loose := false
	var beside: RobotPart      ## the part next to it, when the one it sits on cannot come off
	var jammed: Array[int] = []  ## robots it has thrown out of step already: one fork does it once
	var loop: RefCounted
	var field: GadgetField     ## the rings that run over what it shakes


var exo: Node3D
var tether: Tether
var puck: GravityPuck
var forks: Array[Fork] = []


func ready_in() -> float:
	return 0.0


## Does the next press take a charge? Every fork does.
func pays() -> bool:
	return true


func press() -> bool:
	var g := Grip.from_hit(GadgetKit.aim(exo, REACH))
	if g == null:
		Fx.play(&"gadget_empty", _hand())
		return false
	var f := Fork.new()
	f.grip = g
	f.from = _hand()
	f.at = f.from
	f.far = maxf(f.from.distance_to(g.pos()), 1.0)
	f.node = GadgetModels.fork()
	f.tines = [f.node.get_node(^"TineL"), f.node.get_node(^"TineR")]
	f.lamp = f.node.get_node(^"Lamp")
	f.node.top_level = true
	f.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(f.node)
	f.node.global_position = f.from
	forks.append(f)
	Fx.play(&"tether_fire", f.from, 0.8, g.pos() - f.from)
	return true


func _hand() -> Vector3:
	var m: Node3D = exo.get(&"palm_l")
	return m.global_position if m else GadgetKit.eye(exo).origin


func _physics_process(delta: float) -> void:
	for f in forks.duplicate():
		if f.sits:
			_shake(f, delta)
		elif not f.grip.alive():
			_drop(f)
		elif f.way >= 1.0:
			_sit(f)


func _process(delta: float) -> void:
	for f in forks:
		if f.grip == null or not f.grip.alive():
			continue
		var goal := f.grip.seen()
		if not f.sits:
			f.way += delta * DART / f.far
			var p := f.from.lerp(goal, minf(f.way, 1.0))
			f.node.global_position = p
			var to := goal - p
			if to.length() > 0.05:
				f.node.look_at(goal, Vector3.UP if absf(to.normalized().y) < 0.98 else Vector3.RIGHT)
			continue
		var out := f.grip.seen_normal()
		f.node.global_position = goal
		f.node.look_at(goal - out, Vector3.UP if absf(out.y) < 0.98 else Vector3.RIGHT)
		# The two tines swing against each other, too fast to see: a blur and a shiver.
		var swing := sin(f.t * 170.0) * 0.05 * (0.35 + f.power)
		f.tines[0].rotation.z = swing
		f.tines[1].rotation.z = -swing
		f.node.rotate_object_local(Vector3.BACK, sin(f.t * 143.0) * 0.03 * f.power)
		f.field.global_position = goal
		f.field.show_force(f.power, 6.0 + 5.0 * f.t / f.life, delta, 1.25)


func _sit(f: Fork) -> void:
	f.sits = true
	f.t = 0.0
	f.at = f.grip.pos()
	f.normal = f.grip.normal()
	f.loose = f.grip.is_rigid()
	f.life = LOOSE_LIFE if f.loose else LIFE
	f.v = f.grip.vel()
	GadgetKit.keep(f.grip.body, true)
	GadgetKit.mine(f.grip.body, exo) if f.loose else null
	GadgetKit.tell(f.grip.body, self, &"resonator", true)
	f.field = GadgetField.make(self, [&"rings"], 4.6, GadgetModels.PUSH)
	f.field.global_position = f.at
	f.loop = Fx.loop(&"resonator_hum", f.node)
	Fx.play(&"resonator_stick", f.at, 1.0, f.normal)
	stuck.emit()


func _shake(f: Fork, delta: float) -> void:
	f.t += delta
	if not f.grip.alive():
		# It broke. Is there a piece left to sit on, it hums on in that one for a moment.
		_broke(f)
		return
	f.at = f.grip.pos()
	f.normal = f.grip.normal()
	f.power = clampf(0.2 + f.t / RISE, 0.0, 1.0)
	if f.loop:
		f.loop.level = f.power
	var on := f.grip.body as RobotPart
	if on and (on.loose or not is_instance_valid(on.robot)):
		on = null
	f.beat -= delta
	if f.beat <= 0.0:
		f.beat = lerpf(0.34, 0.11, clampf(f.t / f.life, 0.0, 1.0))
		Fx.play(&"resonator_pulse", f.at, 0.4 + f.power, f.normal)
		_dance(f)
		if on:
			_rattle(f, on)
	if on:
		_shake_robot(f, on, delta)
	elif f.grip.body.has_method(&"shake"):
		f.grip.body.call(&"shake", f.at, f.power, delta)
	if tether:
		tether.ring(f.grip.body, f.power * 0.9)
	if not f.grip.alive():
		_broke(f)
		return
	if f.loose:
		GadgetKit.way(f.grip.body, &"hum", 0.3)
		# Thrown or swung into something: that is when it goes.
		var v := f.grip.vel()
		var lost := f.v.length() - v.length()
		f.v = v
		if lost > 7.0 and f.t > 0.1:
			_burst(f, 1.5)
			return
	if f.t >= f.life:
		_burst(f, 1.0)


## A robot holds together better than a wall, so there it gets louder to the very end: one fork is
## worth three good blows to the part it sits on.
func _shake_robot(f: Fork, on: RobotPart, delta: float) -> void:
	var power := f.power * (1.0 + f.t / f.life)
	var who := on.robot
	on.shake(f.at, power, delta)
	if on.loose:
		# It came off: that is a loose thing now, and it hums.
		f.loose = true
		f.life = f.t + AFTER
		f.v = f.grip.vel()
		GadgetKit.mine(on, exo)
		_jam(f, who, 1.0)
	elif is_instance_valid(f.beside) and not f.beside.loose and not _comes_off(on):
		f.beside.shake(f.at, power * PASSES, delta)


## It throws a robot out of step: that one stands open for a moment, `near` 0..1 how long. False when
## this fork has done that to it before.
func _jam(f: Fork, who: Node3D, near: float) -> bool:
	if f.jammed.has(who.get_instance_id()):
		return false
	f.jammed.append(who.get_instance_id())
	GadgetKit.open_up(who, lerpf(1.4, JAMMED, near), &"jam")
	return true


## With every beat what it works on jumps in its place, and the one next to it is looked for.
func _rattle(f: Fork, on: RobotPart) -> void:
	var what := on
	if not _comes_off(on):
		if not is_instance_valid(f.beside) or f.beside.loose:
			f.beside = _next_to(f, on)
		if f.beside:
			what = f.beside
	var m := on.robot.motion
	if m:
		var far := 0.07 * f.power * (1.0 + f.t / f.life) * minf(on.robot.size, 2.0)
		m.kick(what.id, Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)) * far, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * far * 0.8)


static func _comes_off(p: RobotPart) -> bool:
	return p != p.robot.core and (p.breaks or p.has_method(&"knocked"))


func _next_to(f: Fork, on: RobotPart) -> RobotPart:
	for reach: float in NEXT:
		var best: RobotPart = null
		var near := INF
		for body in Phys.around(self, f.at, reach, Layers.ROBOTS, 32):
			var p := body as RobotPart
			if p == null or p.robot != on.robot or p.loose or not _comes_off(p):
				continue
			var far := (p.global_transform * p.center_of_mass).distance_squared_to(f.at)
			if far < near:
				near = far
				best = p
		if best:
			return best
	return null


## Loose things round it hop with every beat.
func _dance(f: Fork) -> void:
	for body in Phys.around(self, f.at, 3.6, Layers.LOOSE, 14):
		var rb := body as RigidBody3D
		if rb == null or rb.freeze or rb.mass > 2500.0:
			continue
		var up := f.power * lerpf(1.7, 0.4, GadgetKit.heft(rb.mass))
		if rb == f.grip.body:
			up *= 0.5
		GadgetKit.shove(rb, Vector3(randf_range(-0.5, 0.5), 1.0, randf_range(-0.5, 0.5)) * up)
		rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * rb.mass * 0.12 * f.power)


## What it sat on came apart.
func _broke(f: Fork) -> void:
	var next := f.grip.again(self, 2.2) if f.life - f.t > 0.2 and not f.loose else null
	Fx.play(&"resonator_break", f.at, 1.0, f.normal)
	if next == null:
		_burst(f, 1.0, true)
		return
	if f.grip.same():
		GadgetKit.keep(f.grip.body, false)
	f.grip = next
	f.loose = true
	f.t = maxf(f.t, RISE)
	f.life = f.t + AFTER
	f.v = next.vel()
	GadgetKit.keep(next.body, true)
	GadgetKit.mine(next.body, exo)


## It ends in a shock: hurts and stuns robots close by, throws loose things about, cracks walls, and
## flips a puck.
func _burst(f: Fork, power: float, already := false) -> void:
	var at := f.at
	var host := f.grip.body if f.grip and f.grip.same() else null
	var on := f.grip.robot if f.grip and f.grip.is_robot() else null
	_drop(f)
	Fx.play(&"resonator_break", at, 1.6 * power, f.normal)
	var wave := GadgetField.make(self, [&"lens", &"rings", &"streaks", &"light"], SHOCK, GadgetModels.PUSH)
	wave.global_position = at
	wave.burst(GadgetModels.PUSH, SHOCK * 1.3)
	var done := {}
	for body in Phys.around(self, at, SHOCK * sqrt(power), Layers.LOOSE | Layers.ROBOTS, 48):
		var h := GadgetKit.heart(body)
		if done.has(h):
			continue
		done[h] = true
		var mid := GadgetKit.middle(body)
		var out := mid - at
		var near := clampf(1.2 - out.length() / (SHOCK * sqrt(power)), 0.15, 1.0)
		var who := GadgetKit.robot_of(body)
		if who:
			# The one it sat on has all of it, however far its middle is. What it does not jam is too
			# short a stun to open it.
			var close := 1.0 if who == on else near
			var dizzy := 1.3 * near * power
			if close < 0.5 or not _jam(f, who, close):
				dizzy = minf(dizzy, 0.3)
			var hit := Hit.make(Hit.SHAKE, 42.0 * near * power, at.lerp(mid, 0.6), out, exo, host, 0.0, dizzy)
			hit.radius = SHOCK             # a wave goes round armour that stops a blow
			Hit.deal(who.call(&"part_near", at) if who.has_method(&"part_near") else body, hit)
			GadgetKit.shove(body, (out.normalized() + Vector3.UP * 0.4) * 5.0 * near * power * lerpf(1.0, 0.25, GadgetKit.heft(Phys.mass(body))))
		elif body != host and Phys.movable(body):
			GadgetKit.mine(body, exo)
			GadgetKit.shove(body, (out.normalized() + Vector3.UP * 0.5) * 9.0 * near * power * lerpf(1.0, 0.35, GadgetKit.heft(Phys.mass(body))))
	for body in Phys.around(self, at, 2.4, Layers.WORLD, 6):
		if body == host:
			continue
		var hit := Hit.make(Hit.SHAKE, 45.0 * power, at, body.global_position - at, exo)
		hit.radius = 2.4
		Hit.deal(body, hit)
	if host and not already:
		var end := Hit.make(Hit.SHAKE, 260.0 if f.loose else 110.0, at, -f.normal, exo)
		end.radius = 2.5
		if not GadgetKit.robot_of(host):
			Hit.deal(host, end)
	if puck and puck.state == GravityPuck.Is.PULL and puck.at.distance_to(at) < SHOCK:
		puck.flip()


func _drop(f: Fork) -> void:
	forks.erase(f)
	if f.loop:
		f.loop.stop()
	if f.field:
		f.field.queue_free()
	if f.sits and f.grip and f.grip.same():
		GadgetKit.keep(f.grip.body, false)
		GadgetKit.tell(f.grip.body, self, &"resonator", false)
	f.node.queue_free()


## Knocked off: every fork on this body (or anywhere on this robot) falls away without its burst.
## True when there was one.
func drop_off(body: Node3D) -> bool:
	var any := false
	var h := GadgetKit.heart(body)
	for f in forks.duplicate():
		if f.sits and f.grip.same() and (f.grip.body == body or GadgetKit.heart(f.grip.body) == h):
			any = true
			Fx.play(&"resonator_break", f.at, 0.5, f.normal)
			_drop(f)
	return any
