class_name GravityPuck
extends Node3D
## The gravity puck. Thrown, it sticks to whatever it meets (a wall, a car, a robot, what hangs
## on your own cable) and pulls everything loose around it into one spinning lump. Pressed again
## while it flies, it stays hanging in the air right there. Pressed once more, it flips: the
## whole lump flies apart, and so do you when you stand close (that is a jump, if you mean it).
##
## It pulls by real forces, so what it holds still crashes, drags cables and breaks things.
##
## The plate's wave goes through the lump too: let a stored blow go behind a heap that the puck has
## gathered, and the whole heap flies to where you look.

signal thrown

enum Is { READY, FLY, PULL, REST }

const THROW := 48.0            ## m/s
const FALL := 7.0              ## it is light: it falls slower than the rest of the world
const REACH_OUT := 70.0        ## how far off it still aims at a thing
const REACH := 14.0            ## metres it pulls from
const LIFE := 5.5              ## seconds it pulls
const COOL := 0.6              ## seconds until the next one, so that a double press does not throw it
const LUMP := 3.0              ## inside this the things calm down and pack together
const BLOW := 15.0             ## metres the flip reaches
const LOOK := 4                ## ticks between two looks round for what is new
const DRAG := 1.5              ## 1/s, how soon a lump that slides along the street comes to rest
const JERK := 18.0             ## m/s², the most that what it pulls pulls the thing it sits on
const ALONG := 2.0             ## seconds a thing that you threw takes its lump along for nothing
const STUCK := 4.0             ## 1/s, how soon it pulls harder at what hangs on something and does not come,
const HARDER := 6.0            ## and how much harder at most: so many times as hard again
const GRASP := 0.6             ## seconds it has to have held a robot to daze it
const DAZED := 2.0             ## seconds that one stands open when it lets go
const WAVE_SLOW := 30.0        ## m/s, a lump thrown by a plate that had hardly anything in it
const WAVE_FAST := 54.0        ## and by a full one

var exo: Node3D
var haul: Haul                 ## the hook: what hangs on it takes its lump along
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
var _had := {}                 ## robot -> seconds it has held it: sat on it, or had it in the lump
var _lump: Array[Caught] = []  ## what it pulls
var _look := 0                 ## ticks until it looks round again
var _spared: Array[Caught] = []  ## the plate's wave goes round these
var _spare := 0                ## for so many ticks more
var _base := Vector3.ZERO      ## how fast its host went a tick ago
var _along := 0.0              ## seconds in which its host still takes the lump along
var _view: Node3D
var _spin: Node3D
var _lamp: MeshInstance3D
var _field: GadgetField
var _loop: RefCounted
var _bite := 0.0
var _saved := 0.0              ## what is left of its pull after somebody threw it on
var _thrower: Array[RID] = []  ## it does not stick to that one's hand again at once


## One thing it pulls. What stays the same is asked once and not sixty times a second: a heap of a
## hundred pieces must not cost a hundred searches.
class Caught:
	var body: Node3D
	var heart: Node3D          ## the one body that moves the whole of it
	var who: Node3D            ## the robot it belongs to, or null
	var rid: RID               ## its place and speed are read straight from the physics
	var life := 0.0
	var kg := 0.0
	var heft := 0.0
	var size := 0.0
	var falls := 1.0
	var plain := false         ## a push on it is a push on this one body
	var alone := false         ## a robot, or as heavy as one: it is no part of the lump
	var there := false         ## it moves in this tick
	var stays := 0.0           ## seconds it has hung where it is, though it is pulled
	var drift := Vector3.ZERO  ## where it goes, a swing to and fro left out
	var a := Vector3.ZERO      ## how it is pulled in this tick, m/s²
	var free := Vector3.ZERO   ## and what carries it

	func _init(b: Node3D) -> void:
		body = b
		var h := GadgetKit.heart(b)
		heart = h
		who = GadgetKit.robot_of(b)
		life = GadgetKit.life(b)
		kg = Phys.mass(b)
		heft = GadgetKit.heft(kg)
		size = GadgetKit.radius(b)
		alone = who != null or kg > GadgetKit.SWING_MAX
		if h is RigidBody3D:
			rid = (h as RigidBody3D).get_rid()
			falls = (h as RigidBody3D).gravity_scale
			plain = not h.has_method(&"push")

	## It is still the same thing, and it can move.
	func same() -> bool:
		if not is_instance_valid(body) or not is_instance_valid(heart) or not body.is_inside_tree() or GadgetKit.life(body) != life:
			return false
		return not (heart is RigidBody3D and (heart as RigidBody3D).freeze)


func ready01() -> float:
	match state:
		Is.READY: return 1.0
		Is.REST: return 1.0 - _rest / COOL
		Is.PULL: return left / LIFE
	return 0.5


## Seconds until a press does something.
func ready_in() -> float:
	return _rest if state == Is.REST else 0.0


## Does the next press take a charge? Out there it only does what it was thrown for.
func pays() -> bool:
	return state == Is.READY or state == Is.REST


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
	_look = 0
	_along = 0.0
	_had.clear()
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
	var dazed := _daze()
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
		var who := GadgetKit.robot_of(body)
		if who and near > 0.35:
			# One that it has not held is only pushed: too short a stun to open it.
			var dizzy := 0.6 * near if dazed.has(who) else minf(0.6 * near, 0.3)
			Hit.deal(body, Hit.make(Hit.BLAST, 30.0 * near, mid, dir, exo, null, 0.0, dizzy))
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


## What it has held for a while stumbles when it lets go, and stands open for a moment.
func _daze() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for who: Variant in _had:
		if is_instance_valid(who) and _had[who] >= GRASP:
			GadgetKit.open_up(who, DAZED, &"dazed")
			out.append(who)
	_had.clear()
	return out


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


## Between here and the plate's wave: near enough, and in front of it.
func _in_the_wave() -> bool:
	if state != Is.PULL:
		return false
	var plate: Object = exo.get(&"plate")
	var eye := GadgetKit.eye(exo)
	var to := at - eye.origin
	return to.length() < lerpf(7.0, 17.0, plate.call(&"level")) + LUMP and (to.length() < LUMP or (-eye.basis.z).angle_to(to) < 0.66)


## The plate comes down. When it lets a blow go through the lump, that must not smash what it throws.
func wave_comes() -> void:
	if not _in_the_wave():
		return
	for c in _lump:
		if c.who == null and c.same() and c.heart is PhysicsBody3D:
			(c.heart as PhysicsBody3D).add_collision_exception_with(exo)
			_spared.append(c)
	_spare = 20


## The wave that is coming goes round this one: it is in the lump, and is thrown by it.
func spares(b: Node) -> bool:
	return _spared.any(func(c: Caught) -> bool: return is_same(c.heart, b))


func _spare_no_more() -> void:
	for c in _spared:
		if is_instance_valid(c.heart):
			(c.heart as PhysicsBody3D).remove_collision_exception_with(exo)
	_spared.clear()


## The wave of the plate, `power` 0..1: all that is in the lump goes to what is under the crosshair,
## drawing together on the way, and the puck is spent.
func blown(_from: Vector3, _way: Vector3, power: float) -> void:
	if _spared.is_empty() or state != Is.PULL:
		return
	var skip: Array[RID] = []
	for c in _lump:
		if c.rid.is_valid():
			skip.append(c.rid)
	var fast := lerpf(WAVE_SLOW, WAVE_FAST, power)
	var v := GadgetKit.throw_at(exo, at, fast, skip)
	_daze()
	# On the way it draws together, so that most of it is on one spot when it gets there.
	var hit := GadgetKit.pick(exo, 160.0, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS, 1.3, skip)
	var draw := clampf(0.8 * fast / maxf(at.distance_to(hit.position), 1.0), 0.8, 4.0) if not hit.is_empty() else 0.8
	Fx.play(&"puck_push", at, clampf(1.0 + held * 0.05, 1.0, 2.5), v)
	for c in _lump:
		if not c.same():
			continue
		var off := GadgetKit.middle(c.body) - at
		if off.length() > LUMP + c.size + 1.0:
			continue
		var to := (v - off * draw) * lerpf(1.0, 0.7, c.heft)
		if c.kg > GadgetKit.SWING_MAX:
			to *= clampf(GadgetKit.SWING_MAX / c.kg, 0.12, 1.0)
		GadgetKit.way(c.body, &"puck", 2.5)
		GadgetKit.shove(c.body, to - GadgetKit.speed(c.body))
	if _field:
		_field.burst(GadgetModels.PUSH, BLOW * 0.7)
		_field = null
	_finish()


func _physics_process(delta: float) -> void:
	if _spare > 0:
		_spare -= 1
		if _spare == 0:
			_spare_no_more()
	match state:
		Is.REST:
			_rest -= delta
			if _rest <= 0.0:
				state = Is.READY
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
	_along -= delta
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
		_daze()
		_finish()
		return
	if grip and grip.is_robot():
		_had[grip.robot] = _had.get(grip.robot, 0.0) + delta
	var power := clampf(_t / 0.35, 0.0, 1.0)
	var host := GadgetKit.heart(grip.body) if grip else null
	# What the player swings takes its lump along: what is packed round it turns with it, and it pulls
	# harder the faster it goes.
	var base := grip.vel() if grip else Vector3.ZERO
	var kg := _host_kg(host)
	var turn := ((base - _base) / delta).limit_length(240.0) if kg <= 0.0 else Vector3.ZERO
	var hard := 1.0 + clampf(base.length() / 13.0, 0.0, 2.0) if kg <= 0.0 else 1.0
	_base = base
	_look -= 1
	if _look <= 0:
		_look = LOOK
		_gather(host)
	held = 0
	var full := Vector3.UP * GadgetKit.gravity()
	var pull := Vector3.ZERO       # newtons, all in all
	var lump := kg                 # the kilograms of the host and all that belongs to its lump
	var goes := Vector3.ZERO       # and where all of that is going
	for c in _lump:
		c.there = c.same()
		if not c.there:
			continue
		var st := PhysicsServer3D.body_get_direct_state(c.rid) if c.rid.is_valid() else null
		if st == null and c.rid.is_valid():
			c.there = false
			continue                                # out of the world a moment ago
		var mid := st.transform.origin + st.center_of_mass if st else c.body.global_position
		var rel := (st.linear_velocity if st else GadgetKit.speed(c.body)) - base
		var to := at - mid
		var far := maxf(to.length(), 0.05)
		var dir := to / far
		var fade := clampf(1.25 - far / REACH, 0.0, 1.0)
		# Flat out from afar, then slower and slower into the lump.
		# What hangs on something (a bomb on its rack) swings, but does not come: it is pulled harder
		# and harder.
		var short := maxf(far - c.size * 0.7, 0.0)
		c.drift = c.drift.lerp(rel, 0.08)
		c.stays = maxf(c.stays + (delta if short > 0.2 and c.drift.length_squared() < 0.4 else -2.0 * delta), 0.0)
		var want := dir * minf(24.0, 3.2 * (1.0 + minf(c.stays * STUCK, HARDER)) * short) * lerpf(1.0, 0.62, c.heft)
		var round_ := _axis.cross(dir)
		if round_.length_squared() > 0.0025:
			var swirl := lerpf(3.0, 7.5, clampf(far / 7.0, 0.0, 1.0))
			if kg > 0.0:
				swirl *= clampf((far - c.size) / LUMP - 0.3, 0.0, 1.0)      # or the lump would turn its host
			want += round_.normalized() * swirl
		var a := ((want - rel) * (5.5 if far > LUMP else 9.0)).limit_length(lerpf(78.0, 34.0, c.heft) * hard) * fade
		var free := turn * clampf(1.6 - (far - c.size) / LUMP, 0.0, 1.0)
		# It carries what it holds. On something that moves that thing does: the lump hangs on it with
		# all its weight, and a robot that flies comes down.
		var carried := 1.0
		if kg > 0.0:
			carried = 0.0 if c.alone else clampf((far - c.size) / LUMP * 2.0 - 1.0, 0.0, 1.0)
		free += full * (clampf(fade * 1.5, 0.0, 1.0) * c.falls * carried)
		if c.kg > GadgetKit.SWING_MAX:
			var less := clampf(GadgetKit.SWING_MAX / c.kg, 0.12, 1.0)
			a *= less
			free *= less
		c.a = a
		c.free = free
		if far < LUMP + c.size:
			held += 1
			if _look == LOOK:
				GadgetKit.way(c.body, &"puck", 0.5)
			if c.who:
				_had[c.who] = _had.get(c.who, 0.0) + delta
		if not c.alone:
			pull += a * c.kg
			goes += (rel + base) * c.kg
			lump += c.kg
	# It pulls its host towards the things as hard as the things towards it. Without that the lump
	# would push its host before it, faster and faster, and a road machine of 21 t flew through town.
	var back := Vector3.ZERO
	var slow := Vector3.ZERO
	var part := 1.0
	if kg > 0.0:
		for c in _lump:
			if c.there and c.alone:
				# Two that pull at each other: the lighter one moves more.
				c.a *= lump / (lump + c.kg)
				pull += c.a * c.kg
		back = pull / lump
		part = minf(1.0, JERK / maxf(back.length(), 0.01))
		back *= part
		slow = back + Vector3(goes.x, 0.0, goes.z) * (DRAG / lump)
	var dt := delta * power
	for c in _lump:
		if not c.there:
			continue
		var dv := (c.a * part + c.free) * dt if c.alone else (c.a * part + c.free - slow) * dt
		if c.plain:
			var rb := c.heart as RigidBody3D
			rb.sleeping = false
			rb.apply_central_impulse(dv * rb.mass)
			Wreck.pushed(rb, dv)
		else:
			GadgetKit.shove(c.body, dv)
	if back != Vector3.ZERO:
		Phys.push(host, -back * dt * (host as RigidBody3D).mass, at)
	_eat(delta)
	if _loop:
		_loop.level = clampf(0.35 + held * 0.04, 0.0, 1.0) * clampf(left / 0.6, 0.2, 1.0)
	_place(delta)


## What its host weighs against a pull. 0 for what does not move, and for what the player swings or
## has just thrown: that one takes its lump along, or a wrecking ball with a lump would be a dud.
func _host_kg(host: Node3D) -> float:
	var rb := host as RigidBody3D
	if rb == null or not Phys.movable(rb):
		return 0.0
	if haul and haul.is_active() and GadgetKit.heart(haul.grip.body) == host:
		_along = ALONG
	if _along > 0.0:
		return 0.0
	# A part of a robot passes on what it feels to the whole of it.
	return Phys.mass(rb) if grip.body != host else rb.mass


## Looks round for everything it can pull, and tells the robots that it has them, or no longer.
func _gather(host: Node3D) -> void:
	var known := {}
	for c in _lump:
		# A part of a robot may have come off since: that one is looked at anew.
		if c.who == null and c.same():
			known[c.body] = c
	_lump.clear()
	var hearts := {host: true}
	var seen := {}
	for body in Phys.around(self, at, REACH, Layers.LOOSE | Layers.ROBOTS | Layers.SHOTS, 128):
		var c: Caught = known.get(body)
		if c == null:
			if not Phys.movable(body):
				continue
			c = Caught.new(body)
			GadgetKit.mine(body, exo)
		# A robot only once, however many parts it has.
		if hearts.has(c.heart):
			continue
		hearts[c.heart] = true
		_lump.append(c)
		if c.who:
			seen[c.who] = true
			if not _caught.has(c.who):
				if c.who.has_method(&"caught_by_puck"):
					c.who.call(&"caught_by_puck", true)
				GadgetKit.tell(c.heart, self, &"puck", true)
	for who: Variant in _caught:
		if not seen.has(who):
			_let_go_of(who)
	_caught = seen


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
	_lump.clear()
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
