class_name GravityPuck
extends Node3D
## The gravity puck. Thrown, it sticks to whatever it meets (a wall, a car, a robot, what hangs
## on your own cable) and pulls everything loose around it into one spinning lump. Pressed again
## while it flies, it stays hanging in the air right there. Pressed once more, it flips: the
## whole lump flies apart, and so do you when you stand close (that is a jump, if you mean it).
##
## It pulls by real forces, so what it holds still crashes, drags cables and breaks things.

signal thrown

enum Is { READY, FLY, PULL, REST }

const THROW := 48.0            ## m/s
const FALL := 7.0              ## it is light: it falls slower than the rest of the world
const REACH_OUT := 70.0        ## how far off it still aims at a thing
const REACH := 14.0            ## metres it pulls from
const LIFE := 5.5              ## seconds it pulls
const COOL := 1.4              ## seconds until the next one
const LUMP := 3.0              ## inside this the things calm down and pack together
const BLOW := 15.0             ## metres the flip reaches

var exo: Node3D
var state := Is.READY
var grip: Grip                 ## what it sticks to; null when it hangs in the air
var at := Vector3.ZERO
var left := 0.0                ## seconds of pull still to go
var held := 0                  ## how many things it has

var _v := Vector3.ZERO
var _t := 0.0
var _rest := 0.0
var _axis := Vector3.UP
var _caught := {}              ## robots that were told
var _base := Vector3.ZERO      ## how fast its host went a tick ago
var _view: Node3D
var _spin: Node3D
var _lamp: MeshInstance3D
var _field: GadgetField
var _loop: RefCounted
var _bite := 0.0
var _saved := 0.0              ## what is left of its pull after somebody threw it on
var _thrower: Array[RID] = []  ## it does not stick to that one's hand again at once


func ready01() -> float:
	match state:
		Is.READY: return 1.0
		Is.REST: return 1.0 - _rest / COOL
		Is.PULL: return left / LIFE
	return 0.5


## Seconds until a press does something.
func ready_in() -> float:
	return _rest if state == Is.REST else 0.0


func press() -> bool:
	match state:
		Is.READY:
			_throw()
		Is.FLY:
			# Hang here.
			_settle(null, Vector3.UP)
		Is.PULL:
			flip()
		_:
			Fx.play(&"gadget_empty", _hand())
			return false
	return true


func _hand() -> Vector3:
	var m: Node3D = exo.get(&"palm_l")
	return m.global_position if m else GadgetKit.eye(exo).origin


func _throw() -> void:
	var from := _hand()
	# Out of a hand that is beside the eye, to what is under the crosshair: also to what the exo is
	# swinging itself. Help with the aim only for robots: a puck meant for the middle of a heap
	# must not end on the first stone.
	var hit := GadgetKit.aim(exo, REACH_OUT, false)
	at = from
	if hit.is_empty():
		var eye := GadgetKit.eye(exo)
		_v = (eye.origin - eye.basis.z * REACH_OUT - from).normalized() * THROW + Vector3.UP * 1.5
		_v += (exo.get(&"velocity") as Vector3) * 0.4
	else:
		var goal: Vector3 = hit.position
		# Something that moves is led by the time the puck needs.
		if GadgetKit.moves(hit.collider):
			goal += GadgetKit.speed(hit.collider) * from.distance_to(goal) / THROW
		_v = GadgetKit.lob(from, goal, THROW, FALL)
	_t = 0.0
	_saved = 0.0
	_thrower.clear()
	grip = null
	state = Is.FLY
	_make()
	Fx.play(&"puck_throw", from, 1.0, _v)
	thrown.emit()


func _settle(g: Grip, normal: Vector3) -> void:
	grip = g
	if g:
		at = g.pos() + g.normal() * 0.08
		GadgetKit.keep(g.body, true)
	state = Is.PULL
	left = _saved if _saved > 0.0 else LIFE
	_saved = 0.0
	_t = 0.0
	_bite = 0.0
	_base = g.vel() if g else Vector3.ZERO
	_axis = (normal + Vector3(0.35, 0.6, 0.15)).normalized()
	_field = GadgetField.make(self, [&"lens", &"streaks", &"rings", &"light"], REACH * 0.7)
	_field.global_position = at
	_loop = Fx.loop(&"puck_field", _view)
	Fx.play(&"puck_land", at, 1.0, normal)
	Fx.play(&"puck_pull", at, 1.0, normal)
	_lamp.material_override = GadgetModels.lamp(GadgetModels.PULL, 7.0)


## Somebody snatched it (a Magpie): out of the air or off what it sat on. False when there is none.
func taken(_by: Node) -> bool:
	if state != Is.FLY and state != Is.PULL:
		return false
	Fx.play(&"puck_end", at)
	_finish()
	return true


## Plucked off what it sat on and thrown on, by the robot it sat on. It sticks to the next thing it
## meets and pulls there for the rest of its time: what hung on it comes after it.
func tossed(v: Vector3) -> bool:
	if state != Is.PULL:
		return false
	_thrower.clear()
	if grip and grip.alive():
		for b in GadgetKit.bodies(grip.body):
			_thrower.append(b.get_rid())
	_saved = maxf(left, 1.5)
	_let_all_go()
	state = Is.FLY
	_v = v
	_t = 0.0
	_lamp.material_override = GadgetModels.lamp(GadgetModels.PULL, 2.0)
	Fx.play(&"puck_throw", at, 1.0, v)
	return true


## The other way round: everything flies apart.
func flip() -> void:
	if state != Is.PULL:
		return
	var host := grip.body if grip and grip.alive() else null
	Fx.play(&"puck_push", at, clampf(0.8 + held * 0.05, 0.8, 2.5), _axis)
	for body in _things(BLOW):
		var mid := GadgetKit.middle(body)
		var out := mid - at
		var far := out.length()
		var near := clampf(1.15 - far / BLOW, 0.0, 1.0)
		var dir := (out / far if far > 0.2 else Vector3.UP) + Vector3.UP * 0.22
		var kg := Phys.mass(body)
		var v := lerpf(38.0, 13.0, GadgetKit.heft(kg)) * near
		if kg > GadgetKit.SWING_MAX:
			v *= clampf(GadgetKit.SWING_MAX / kg, 0.15, 1.0)
		if host and (body == host or GadgetKit.heart(body) == GadgetKit.heart(host)):
			# It pushes itself off what it sits on.
			dir = -grip.normal() * 0.5 + Vector3.UP * 0.2
			v *= 0.6
		GadgetKit.mine(body, exo)
		GadgetKit.way(body, &"puck", 2.5)
		GadgetKit.shove(body, dir.normalized() * v)
		if GadgetKit.robot_of(body) and near > 0.35:
			Hit.deal(body, Hit.make(Hit.BLAST, 30.0 * near, mid, dir, exo, null, 0.0, 0.6 * near))
	for body in Phys.around(self, at, 5.0, Layers.WORLD, 12):
		var spot := at + (body.global_position - at).limit_length(1.0) if grip == null or body != grip.body else at
		var h := Hit.make(Hit.BLAST, 55.0, spot, -grip.normal() if grip and body == grip.body else (body.global_position - at), exo)
		h.radius = 3.0
		if grip and body == grip.body:
			h.shape = grip.shape
		Hit.deal(body, h)
	_kick_exo()
	if _field:
		_field.burst(GadgetModels.PUSH, BLOW)
		_field = null
	_finish()


## Standing next to it when it flips is a jump.
func _kick_exo() -> void:
	var chest := exo.global_position + Vector3.UP * 1.1
	var out := chest - at
	var near := clampf(1.2 - out.length() / 9.0, 0.0, 1.0)
	if near <= 0.0 or not exo.has_method(&"kick"):
		return
	var v: Vector3 = exo.get(&"velocity")
	var dv := (out.normalized() + Vector3.UP * 0.55).normalized() * 21.0 * near
	# Falling does not eat the jump.
	if v.y < 0.0 and dv.y > 0.0:
		dv.y -= v.y
	exo.call(&"kick", dv)


func _physics_process(delta: float) -> void:
	match state:
		Is.REST:
			_rest -= delta
			if _rest <= 0.0:
				state = Is.READY
				Fx.play(&"gadget_ready", _hand())
		Is.FLY:
			_fly(delta)
		Is.PULL:
			_pull(delta)


func _process(delta: float) -> void:
	if _field and _view:
		_field.global_position = _view.get_global_transform_interpolated().origin
		# It comes up at once, breathes a little, and goes down with its last half second.
		var power := clampf(_t / 0.25, 0.0, 1.0) * clampf(left / 0.5, 0.0, 1.0)
		_field.show_force(power * (0.9 + 0.1 * sin(_t * 9.0)), -7.0, delta, 2.6)


func _fly(delta: float) -> void:
	_t += delta
	_v.y -= FALL * delta
	var next := at + _v * delta
	var hit := _touch(at, next)
	if not hit.is_empty():
		_settle(Grip.from_hit(hit), hit.normal)
	elif _t > 2.2:
		_settle(null, Vector3.UP)
	else:
		at = next
	_place(delta)


func _touch(from: Vector3, to: Vector3) -> Dictionary:
	var skip: Array[RID] = []
	if exo is CollisionObject3D:
		skip.append((exo as CollisionObject3D).get_rid())
	var mask := Layers.WORLD | Layers.LOOSE | Layers.ROBOTS
	if _t < 0.25 and not _thrower.is_empty():
		# Out of the hand of the one it sat on, and through what still hangs round him.
		skip.append_array(_thrower)
		mask &= ~Layers.LOOSE
	var dir := (to - from).normalized()
	return Phys.ray(self, from, to + dir * 0.15, mask, skip)


func _pull(delta: float) -> void:
	left -= delta
	_t += delta
	if grip:
		if not grip.alive():
			# What it sat on broke: it stays with the piece, or hangs where it was.
			var old := grip.body if grip.same() else null
			grip = grip.again(self)
			if old:
				GadgetKit.keep(old, false)
			if grip:
				GadgetKit.keep(grip.body, true)
		if grip:
			at = grip.pos() + grip.normal() * 0.08
	if left <= 0.0:
		Fx.play(&"puck_end", at)
		_finish()
		return
	var power := clampf(_t / 0.35, 0.0, 1.0)
	var host := GadgetKit.heart(grip.body) if grip else null
	# A host on the move (a car on the exo's cable) takes its lump along: what is packed round it
	# turns with it, and it pulls harder the faster it goes.
	var base := grip.vel() if grip else Vector3.ZERO
	var turn := ((base - _base) / delta).limit_length(240.0)
	_base = base
	var hard := 1.0 + clampf(base.length() / 13.0, 0.0, 2.0)
	var seen := {}
	held = 0
	for body in _things(REACH):
		if GadgetKit.heart(body) == host:
			continue
		var kg := Phys.mass(body)
		var heft := GadgetKit.heft(kg)
		var mid := GadgetKit.middle(body)
		var to := at - mid
		var far := maxf(to.length(), 0.05)
		var dir := to / far
		var rel := GadgetKit.speed(body) - base
		var fade := clampf(1.25 - far / REACH, 0.0, 1.0)
		var size := GadgetKit.radius(body)
		# Flat out from afar, then slower and slower into the lump.
		var want := dir * minf(24.0, 3.2 * maxf(far - size * 0.7, 0.0)) * lerpf(1.0, 0.62, heft)
		var round_ := _axis.cross(dir)
		if round_.length() > 0.05:
			want += round_.normalized() * lerpf(3.0, 7.5, clampf(far / 7.0, 0.0, 1.0))
		var a := ((want - rel) * (5.5 if far > LUMP else 9.0)).limit_length(lerpf(78.0, 34.0, heft) * hard) * fade
		a += turn * clampf(1.6 - (far - size) / LUMP, 0.0, 1.0)
		# It carries what it holds.
		a += Vector3.UP * GadgetKit.gravity() * clampf(fade * 1.5, 0.0, 1.0) * _falls(body)
		if kg > GadgetKit.SWING_MAX:
			a *= clampf(GadgetKit.SWING_MAX / kg, 0.12, 1.0)
		GadgetKit.mine(body, exo)
		GadgetKit.shove(body, a * delta * power)
		if far < LUMP + size:
			held += 1
			GadgetKit.way(body, &"puck", 0.5)
		var who := GadgetKit.robot_of(body)
		if who:
			seen[who] = true
			if not _caught.has(who):
				if who.has_method(&"caught_by_puck"):
					who.call(&"caught_by_puck", true)
				GadgetKit.tell(GadgetKit.heart(body), self, &"puck", true)
	for who: Variant in _caught:
		if not seen.has(who):
			_let_go_of(who)
	_caught = seen
	_eat(delta)
	if _loop:
		_loop.level = clampf(0.35 + held * 0.04, 0.0, 1.0) * clampf(left / 0.6, 0.2, 1.0)
	_place(delta)


## Cracked walls close by come apart, piece by piece.
func _eat(delta: float) -> void:
	_bite += delta
	if _bite < 0.22 or _t < 0.4:
		return
	_bite = 0.0
	for body in Phys.around(self, at, 5.0, Layers.WORLD, 8):
		if body.has_method(&"rip"):
			var spot := at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(0.5, 4.5)
			var chunk: RigidBody3D = body.call(&"rip", spot, at)
			if chunk:
				GadgetKit.mine(chunk, exo)
				return


func _falls(body: Node3D) -> float:
	var h := GadgetKit.heart(body)
	return (h as RigidBody3D).gravity_scale if h is RigidBody3D else 1.0


## What can be moved within so many metres, a robot only once, however many parts it has.
func _things(reach: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var hearts := {}
	for body in Phys.around(self, at, reach, Layers.LOOSE | Layers.ROBOTS | Layers.SHOTS, 128):
		if not Phys.movable(body):
			continue
		var h := GadgetKit.heart(body)
		if hearts.has(h):
			continue
		hearts[h] = true
		out.append(body)
	return out


func _let_go_of(who: Variant) -> void:
	if not is_instance_valid(who):
		return
	if who.has_method(&"caught_by_puck"):
		who.call(&"caught_by_puck", false)
	if who.has_method(&"unhooked") and who.get(&"core"):
		who.call(&"unhooked", who.get(&"core"), self, &"puck")


## It pulls no more: whatever it had is on its own again.
func _let_all_go() -> void:
	for who: Variant in _caught:
		_let_go_of(who)
	_caught = {}
	if grip and grip.same():
		GadgetKit.keep(grip.body, false)
	grip = null
	held = 0
	if _loop:
		_loop.stop()
		_loop = null
	if _field:
		_field.queue_free()
		_field = null


func _finish() -> void:
	_let_all_go()
	if _view:
		_view.queue_free()
		_view = null
	state = Is.REST
	_rest = COOL


func _make() -> void:
	if _view:
		_view.queue_free()
	_view = GadgetModels.puck()
	_spin = _view.get_node(^"Spin")
	_lamp = _view.get_node(^"Lamp")
	_view.top_level = true
	add_child(_view)
	_view.global_position = at
	_view.reset_physics_interpolation()


## The disc lies flat on what it sticks to and its ring spins faster while it pulls.
func _place(delta: float) -> void:
	if _view == null:
		return
	var up := Vector3.UP
	if grip:
		up = grip.normal()
	elif state == Is.FLY:
		up = (Vector3.UP * 2.0 + _v.normalized().cross(Vector3.UP) * 0.8).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	_view.global_transform = Transform3D(Basis(side, up, side.cross(up)), at)
	_spin.rotate_y((26.0 if state == Is.FLY else 14.0) * delta)
