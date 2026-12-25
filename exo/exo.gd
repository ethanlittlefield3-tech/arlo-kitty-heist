class_name Exo
extends CharacterBody3D
## The exo: an eight-foot suit, seen from inside. This file is the body: running, jumping,
## kicking off walls, thrust, stepping over rubble and climbing over edges.
## The hook is in grapple.gd, the right arm in pile_driver.gd, the plate on the left forearm in
## rebound_plate.gd, the eye in exo_camera.gd and what the pilot sees of the suit in exo_arms.gd.
## All numbers are in exo_tune.gd.

signal stepped(foot: int, speed: float, at: Vector3)
signal jumped(kind: StringName)          ## jump, double, wall, leap (off the cable), mantle
signal landed(speed: float)
signal thrusted(dir: Vector3, left: int)
signal thrust_changed(charges: float)
signal thrust_refused                    ## asked for a dash and there is none left
signal scraping(on: bool, at: Vector3, normal: Vector3)
signal hurt(h: Hit)
signal repaired
signal died
signal respawned

signal grapple_fired
signal grapple_bit(at: Vector3, normal: Vector3, thing: Node)
signal grapple_let_go(kind: StringName)
signal grapple_missed

signal pile_charge(level: float)
signal pile_stage(stage: int)
signal pile_fired(level: float)
signal pile_hit(h: Hit)
## Quick punches in a row: 1 and 2 have landed, 3: now is the moment for the heavy third, 0: over.
signal pile_beat(n: int)
signal spike_set(spike: Node3D)
signal spike_driven(spike: Node3D)
signal slammed(at: Vector3, level: float)

signal plate_up
signal plate_down
signal plate_ate(amount: float, at: Vector3, perfect: bool)
signal plate_stored(level: float)
signal plate_let_go(at: Vector3, dir: Vector3, power: float)

const BELT := "res://gadgets/belt.tscn"
const MOVES := "res://robots/finish/hands.tscn"
const GADGETS: Array[StringName] = [&"tether", &"puck", &"resonator"]

## What the feet, hands and hook can touch.
const SOLID := Layers.WORLD | Layers.LOOSE | Layers.ROBOTS
const THROUGH_KG := 2500.0       ## the heaviest piece that swings aside when it goes through a wall
const RIDE := 0.1                ## seconds it stands on a light thing that moves before that takes it along
const RIDE_KG := 900.0           ## what is this heavy (a car, a train) does so at once
const SOFT := 2.1                ## metres a second: feet that go up or down faster leave the eye behind

@export var tune: ExoTune

var raw := ExoInput.new()        ## what the pilot presses
var inp := ExoInput.new()        ## what the suit does with it: `hands` gives each press to one job
var brain := Callable()          ## a test or a demo drives the exo: brain.call(inp, dt) every tick
var input_on := true
var no_harm := false             ## free play: nothing hurts the hull

var cam: Camera3D
var eye: ExoCamera
var arms: ExoArms
var grapple: ExoGrapple
var pile: PileDriver
var plate: ReboundPlate
var body: BodyBlow               ## going through windows and walls
var sounds: SuitSounds             ## wind, servos, the alarm
var suit: ExoSuit                ## its own legs, and a shadow that is a whole suit
var hands: Hands                 ## which job each hand has: guard, tear, throw, finish, hit
var belt: Node3D                 ## the gadgets: tether, puck, resonator, palm, and the wrecking ball
var moves: Node3D                ## tearing parts off, throwing them, and finishing moves
var hand_l: Marker3D
var hand_r: Marker3D
var palm_l: Marker3D

var hull := 100.0
var alive := true
var charges := 3.0
var air_jumps := 1
var on_foot := false             ## standing on something this tick
var mantling := false
var bursting := 0.0              ## seconds of burst left
var burst_dir := Vector3.ZERO
var burning := false             ## the button stayed down after the burst: that dash goes on
var through := 0.0               ## seconds in which the pieces of a broken wall do not stop it
var wall := {}                   ## nearest wall in the air: normal, at, body, dist
var scrape := false
var fall_speed := 0.0            ## how fast it was falling just before it touched down
var wish := Vector3.ZERO         ## where the stick points, in the world, flat
var slow := 1.0                  ## the pile and the plate make the legs slower
var busy_l: StringName = &""
var left_pose: StringName = &""

## Feet at the last two ticks: the eye draws between them.
var feet_was := Vector3.ZERO
var feet_now := Vector3.ZERO
var _hopped := Vector3.ZERO          ## how far a step has taken the feet from under the eye in this tick

var _moved := false              ## put somewhere else since the last step
var _ride := 0.0                 ## seconds it has been standing on something that moves
var _was := ExoInput.new()
var _jump_wait := 0.0
var _thrust_want := 0.0
var _early := {}                 ## gadget buttons pressed a moment ago -> seconds they still count
var _coyote := 0.0
var _wall_t := 0.0
var _kick_lock := 0.0
var _burst_wait := 0.0
var _burst_speed := 0.0
var _burst_after := 0.0
var _burn_in := INF              ## seconds until the thrusters go on burning
var _burn_left := 0.0            ## how much longer this dash can be stretched
var _burn_loop: Object
var _nozzle: Marker3D
var _no_snap := 0.0
var _air_time := 0.0
var _stride := 0.0
var _foot := 0
var _since_hurt := 99.0
var _mantle := {}
var _safe := Vector3.ZERO
var _safe_t := 0.0
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D
var _plowed := {}                ## small rubble the feet push aside instead of stopping at it
var _feet := SphereShape3D.new()
var _wide := CapsuleShape3D.new()

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _enter_tree() -> void:
	add_to_group(&"player")
	Game.exo = self

func _ready() -> void:
	if tune == null:
		tune = ExoTune.new()
	collision_layer = Layers.PLAYER
	collision_mask = Layers.PLAYER_MASK
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	wall_min_slide_angle = deg_to_rad(3.0)
	max_slides = 6
	safe_margin = 0.015
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	platform_floor_layers = SOLID
	_capsule = CapsuleShape3D.new()
	_capsule.radius = tune.radius
	_capsule.height = tune.height - 0.04
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = tune.height * 0.5
	add_child(_shape)
	_feet.radius = tune.radius + 0.35
	_wide.radius = tune.radius + 0.3
	_wide.height = tune.height + 0.4
	hull = tune.hull
	charges = tune.charges
	air_jumps = tune.air_jumps
	eye = ExoCamera.new()
	eye.name = "Eye"
	eye.exo = self
	add_child(eye)
	cam = eye.cam
	hand_l = _marker("HandL", Vector3(-0.34, -0.3, -0.9))
	hand_r = _marker("HandR", Vector3(0.3, -0.24, -1.1))
	palm_l = _marker("PalmL", Vector3(-0.28, -0.22, -0.85))
	_nozzle = _marker("Nozzle", Vector3(0.0, -0.6, 0.7))
	grapple = ExoGrapple.new()
	grapple.name = "Grapple"
	grapple.exo = self
	add_child(grapple)
	pile = PileDriver.new()
	pile.name = "Pile"
	pile.exo = self
	add_child(pile)
	plate = ReboundPlate.new()
	plate.name = "Plate"
	plate.exo = self
	add_child(plate)
	body = BodyBlow.new()
	body.name = "Body"
	body.exo = self
	add_child(body)
	sounds = SuitSounds.new()
	sounds.name = "Sounds"
	sounds.exo = self
	add_child(sounds)
	if ResourceLoader.exists(BELT):
		belt = (load(BELT) as PackedScene).instantiate() as Node3D
		add_child(belt)
		grapple.haul = belt.get(&"haul")
	hands = Hands.new()
	hands.name = "Hands"
	hands.exo = self
	add_child(hands)
	if ResourceLoader.exists(MOVES):
		moves = (load(MOVES) as PackedScene).instantiate() as Node3D
		add_child(moves)
		hands.moves = moves
	arms = ExoArms.new()
	arms.name = "Arms"
	arms.exo = self
	cam.add_child(arms)
	RailSpike.warm(self)
	_take_turn()
	feet_was = global_position
	feet_now = global_position
	_safe = global_position
	suit = ExoSuit.new()
	suit.name = "Suit"
	suit.exo = self
	add_child(suit)

func _marker(n: String, at: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = n
	m.position = at
	cam.add_child(m)
	return m

# --- what others call -------------------------------------------------------

## Newton seconds: a 450 kg suit.
func add_impulse(j: Vector3) -> void:
	kick(j / tune.mass)

## Metres a second, straight on top of the speed, up to the top one: two blasts in one tick add up.
func kick(dv: Vector3) -> void:
	velocity = (velocity + dv).limit_length(tune.top)
	if dv.y > 1.0:
		_leave_floor()

## What is under the crosshair: position, normal, collider, distance. Empty when nothing is.
func aim(range_m := 60.0, mask := SOLID) -> Dictionary:
	var from := eye.eye_now()
	return ray(from, from + eye.forward() * range_m, mask)

func ray(from: Vector3, to: Vector3, mask := SOLID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		r.distance = from.distance_to(r.position)
	return r

func chest() -> Vector3:
	return global_position + Vector3.UP * (tune.height * 0.6)

func facing() -> Vector3:
	return Vector3(-sin(eye.yaw), 0.0, -cos(eye.yaw))

func claim_l(who: StringName) -> bool:
	if busy_l == &"" or busy_l == who:
		busy_l = who
		return true
	return false

func free_l(who: StringName) -> void:
	if busy_l == who:
		busy_l = &""

func pose_l(name: StringName) -> void:
	left_pose = name

## Something hangs on the hook or in the palm: a click throws it, the pile stays quiet.
func hands_full() -> bool:
	return hands.full()

## Was this gadget's button pressed, now or a moment ago while the hand was busy? Says yes once a
## press: ask it instead of Controls.tapped, whenever the gadget could go.
func early(action: StringName) -> bool:
	if float(_early.get(action, 0.0)) <= 0.0:
		return false
	_early[action] = 0.0
	return true

func shake(amount: float, from := Vector3.INF) -> void:
	Fx.shake(amount, from if from != Vector3.INF else global_position)

## Answers what got through: 0 when the Rebound Plate ate it.
func take_hit(h: Hit) -> float:
	if not alive or h.amount <= 0.0 and h.push <= 0.0:
		return 0.0
	var dir := h.dir
	if dir == Vector3.ZERO:
		dir = (chest() - h.at).normalized() if h.at.distance_to(chest()) > 0.1 else Vector3.DOWN
	if plate.eat(h, dir):
		return 0.0
	if moves != null and moves.call(&"eat", h, dir):
		return 0.0
	if not no_harm:
		hull -= h.amount
	_since_hurt = 0.0
	if h.push > 0.0:
		add_impulse(dir * h.push)
	eye.knock(dir, clampf(h.amount / 40.0, 0.15, 1.2))
	hurt.emit(h)
	Fx.play(&"hurt", chest() - dir * 0.6, clampf(h.amount / 25.0, 0.3, 3.0), -dir)
	Hud.hurt(chest() - dir * 6.0, clampf(h.amount / 50.0, 0.1, 1.0))
	if hull <= 0.0:
		hull = 0.0
		alive = false
		grapple.let_go(&"dead")
		cut_thrust()
		hands.reset()
		if moves != null:
			moves.call(&"reset")
		h.broke = true
		died.emit()
		Fx.play(&"death", chest())
	return h.amount

func respawn(to: Transform3D) -> void:
	var at := to.origin
	put(to)
	eye.yaw = to.basis.get_euler().y             # the way the spot looks, not on top of the old way
	eye.pitch = 0.0
	velocity = Vector3.ZERO
	hull = tune.hull
	alive = true
	charges = tune.charges
	air_jumps = tune.air_jumps
	mantling = false
	cut_thrust()
	_safe = at
	grapple.let_go(&"respawn")
	pile.reset()
	plate.reset()
	hands.reset()
	if moves != null:
		moves.call(&"reset")
	eye.reset()
	respawned.emit()

## Somewhere else at once. The physics would take it for a move of fifty metres in one tick and
## shoot away whatever the suit touches, so for that moment it is no moving body; and the block
## it stood on, still turning far away, must not carry it any more.
func put(to: Transform3D) -> void:
	PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
	global_transform = to
	_take_turn()
	force_update_transform()
	PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	feet_was = global_position
	feet_now = global_position
	_moved = true

## Whoever puts the suit somewhere may turn its root: the eye takes that turn over, and the root
## itself always stays straight.
func _take_turn() -> void:
	if global_basis.is_equal_approx(Basis.IDENTITY):
		return
	eye.yaw = global_basis.get_euler().y
	global_basis = Basis.IDENTITY

## What the display draws. Keys are the effects thread's.
func hud_state() -> Dictionary:
	return {
		hull = hull / tune.hull, speed = velocity.length(), thrust = charges, thrust_max = tune.charges, thrust_wait = next_dash(),
		jumps = air_jumps, grapple = grapple.hud_state(), plate = plate.hud_state(), driver = pile.hud_state(),
		gadgets = belt.call(&"hud_state") if belt != null else [],
		aim = belt.call(&"aim_state") if belt != null else {},
	}

# --- one tick ---------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_take_turn()
	if global_position.distance_to(feet_now) > 6.0:
		put(global_transform)                    # put somewhere else: the eye must not glide there
	_read(dt)
	_since_hurt += dt
	if alive and hull < tune.hull and _since_hurt > tune.repair_wait:
		hull = minf(tune.hull, hull + tune.repair_rate * dt)
		if hull >= tune.hull:
			repaired.emit()
	slow = 1.0
	var flat := Basis(Vector3.UP, eye.yaw) * Vector3(inp.move.x, 0.0, -inp.move.y)
	wish = flat
	# A finishing move takes the whole body for half a second. What is pressed meanwhile waits.
	var led: bool = moves != null and alive and moves.call(&"tick", dt)
	_remember(0.0 if led else dt)
	_burst_wait -= dt
	_kick_lock -= dt
	_no_snap -= dt
	through -= dt
	body.tick(dt)
	if led:
		_set_burning(false)
		pile.tick(dt)
		plate.tick(dt)
		grapple.tick(dt)
	elif mantling:
		_set_burning(false)
		pile.tick(dt)
		plate.tick(dt)
		grapple.tick(dt)
		_mantle_tick(dt)
	else:
		_refill(dt)
		_feel_walls(dt)
		plate.tick(dt)
		grapple.tick(dt)
		_jump()
		_thrust(dt)
		pile.tick(dt)
		_walk(dt)
		_fall(dt)
		grapple.constrain(dt)
		_plow()
		var stood := on_foot
		if not _step_up(dt):
			_try_mantle()
		_move(dt)
		if stood and on_foot:
			_soften(dt)
	# What went too quickly for the eye is in `eye.over`: the picture goes on from where it was.
	feet_was = feet_now + _hopped
	_hopped = Vector3.ZERO
	feet_now = global_position
	_remember_safe(dt)
	sounds.tick(dt)
	_was.move = inp.move
	_was.jump = inp.jump
	_was.thrust = inp.thrust
	_was.grapple = inp.grapple
	_was.pile = inp.pile
	_was.plate = inp.plate

func _read(dt: float) -> void:
	if brain.is_valid():
		raw.turn = Vector2.ZERO
		brain.call(raw, dt)
		eye.yaw -= raw.turn.x
		eye.pitch = clampf(eye.pitch + raw.turn.y, -1.5, 1.5)
	elif input_on and alive:
		raw.read()
	else:
		raw.clear()
	hands.tick(raw, inp, dt)

## Presses that came a little early.
func _remember(dt: float) -> void:
	_jump_wait = tune.buffer if _pressed(&"jump") else maxf(0.0, _jump_wait - dt)
	_thrust_want = tune.early if _pressed(&"thrust") else maxf(0.0, _thrust_want - dt)
	_burn_in = _burn_in - dt if inp.thrust else INF
	for a in GADGETS:
		if Controls.tapped(a) and input_on and alive:
			_early[a] = tune.early
		else:
			_early[a] = maxf(0.0, float(_early.get(a, 0.0)) - dt)

func _pressed(what: StringName) -> bool:
	return inp.get(what) and not _was.get(what)

func _released(what: StringName) -> bool:
	return not inp.get(what) and _was.get(what)

# --- legs -------------------------------------------------------------------

func _walk(dt: float) -> void:
	if bursting > 0.0 or burning or grapple.holding():
		return
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var sp := hv.length()
	var run := tune.run * slow
	if on_foot:
		if sp > run * 1.06:
			# Too fast for the legs: the feet skid, the speed bleeds off, and the stick bends the way.
			var with := wish.dot(hv / sp) if wish != Vector3.ZERO else 0.0
			var drag := lerpf(tune.brake, tune.skid_brake, clampf(with * 1.4, 0.0, 1.0))
			if wish == Vector3.ZERO:
				drag = tune.brake * 0.55
			var dir := hv / sp
			if wish != Vector3.ZERO and with > -0.4:
				dir = dir.slerp(wish.normalized(), 1.0 - exp(-tune.skid_turn * dt)).normalized()
			hv = dir * maxf(run * 0.98, sp - drag * dt)
		else:
			hv = hv.move_toward(wish * run, (tune.accel if wish != Vector3.ZERO else tune.brake) * dt)
	elif wish != Vector3.ZERO:
		var w := wish.normalized()
		var room := run * wish.length() - hv.dot(w)
		if room > 0.0:
			hv += w * minf(room, tune.air_accel * wish.length() * dt)
		var most := maxf(sp, run)
		if hv.length() > most:
			hv = hv.normalized() * most
	velocity.x = hv.x
	velocity.z = hv.z

func _fall(dt: float) -> void:
	if bursting > 0.0 or on_foot or burning and not grapple.holding():
		return
	var g := tune.gravity
	if grapple.holding():
		g *= grapple.gravity()
	elif velocity.y > 0.0:
		if inp.jump:
			g *= tune.rise_held
	else:
		g *= tune.fall
	velocity.y = maxf(velocity.y - g * dt, -tune.terminal)
	if scrape and velocity.y < -tune.scrape_fall:
		velocity.y = move_toward(velocity.y, -tune.scrape_fall, 70.0 * dt)

func _jump() -> void:
	if _jump_wait <= 0.0:
		return
	if grapple.holding():
		_jump_wait = 0.0
		grapple.leap()
		_leave_floor()
		jumped.emit(&"leap")
		Fx.play(&"double_jump", global_position, 1.0, Vector3.DOWN)
	elif on_foot or _coyote > 0.0:
		_jump_wait = 0.0
		_coyote = 0.0
		velocity.y = maxf(velocity.y, 0.0) * 0.4 + tune.jump
		_leave_floor()
		eye.push(Vector3(0, -0.9, 0), Vector3(-0.5, 0, 0))
		jumped.emit(&"jump")
		Fx.play(&"jump", global_position, 1.0, Vector3.UP)
	elif _wall_t > 0.0 and _kick_lock <= 0.0 and not wall.is_empty():
		_jump_wait = 0.0
		_wall_kick()
	elif air_jumps > 0:
		if _wall_coming():
			return                              # a kick is better: wait for the wall
		_jump_wait = 0.0
		air_jumps -= 1
		_double_jump()

## Will a wall be in reach before the press runs out?
func _wall_coming() -> bool:
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if _jump_wait < 0.025 or hv.length() < 4.0 or _kick_lock > 0.0:
		return false
	var way := hv.normalized()
	var r := ray(chest(), chest() + hv * _jump_wait + way * (tune.radius + tune.wall_reach))
	return not r.is_empty() and absf(r.normal.y) < 0.4 and r.normal.dot(way) < -0.3 \
		and not (r.collider is RigidBody3D and r.collider.mass < 250.0)

func _double_jump() -> void:
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if wish != Vector3.ZERO:
		var w := wish.normalized()
		var sp := hv.length()
		var turned := (hv.normalized().slerp(w, tune.double_turn) if hv.dot(w) > -0.9 * sp and sp > 0.5 else w) * maxf(sp, 2.0)
		hv = turned + w * tune.double_push
		var most := maxf(sp + 1.5, tune.run * 1.25)
		if hv.length() > most:
			hv = hv.normalized() * most
	velocity = Vector3(hv.x, maxf(velocity.y * 0.35, 0.0) + tune.double_jump, hv.z)
	_leave_floor()
	eye.push(Vector3(0, -1.5, 0), Vector3(-0.9, 0, -wish.dot(_right()) * 0.9))
	jumped.emit(&"double")
	Fx.play(&"double_jump", global_position, 1.0, Vector3.DOWN)

func _wall_kick() -> void:
	var n: Vector3 = wall.normal
	n = Vector3(n.x, 0.0, n.z).normalized()
	var along := velocity - n * velocity.dot(n)
	along.y = 0.0
	var look := facing()
	var out := n
	if look.dot(n) > -0.35:
		out = (n * 0.62 + look * 0.5).normalized()
	elif wish.dot(n) > 0.1:
		out = (n * 0.7 + wish.normalized() * 0.4).normalized()
	velocity = along * 0.92 + out * tune.kick_out
	velocity.y = tune.kick_up
	air_jumps = tune.air_jumps
	give_dash()
	_kick_lock = 0.22
	_wall_t = 0.0
	_set_scrape(false)
	_leave_floor()
	var side := n.dot(_right())
	eye.push(Vector3(side * 0.9, -0.8, 0), Vector3(-0.5, side * 0.5, -side * 2.4))
	jumped.emit(&"wall")
	Fx.play(&"wall_kick", wall.at, 1.0, n)
	var thing: Object = wall.get("body")
	if thing is RigidBody3D:
		thing.apply_impulse(-out * tune.mass * 8.0, wall.at - thing.global_position)

func _leave_floor() -> void:
	on_foot = false
	_coyote = 0.0
	_no_snap = 0.12
	floor_snap_length = 0.0

## Thrown up off something it came down on (a head, a car): the way on is open again.
func bounce(up := 7.0) -> void:
	velocity.y = maxf(velocity.y, up)
	air_jumps = tune.air_jumps
	give_dash()
	_leave_floor()

func _right() -> Vector3:
	return Vector3(cos(eye.yaw), 0.0, -sin(eye.yaw))

# --- walls ------------------------------------------------------------------

func _feel_walls(dt: float) -> void:
	_wall_t -= dt
	if on_foot:
		_set_scrape(false)
		_wall_t = 0.0
		wall = {}
		return
	var best := {}
	var near := tune.radius + tune.wall_reach
	for i in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0 + eye.yaw)
		for h: float in [0.45, 1.5]:
			var from := global_position + Vector3.UP * h
			var r := ray(from, from + d * near)
			if r.is_empty() or absf(r.normal.y) > 0.4 or r.normal.dot(d) > -0.3:
				continue
			if r.collider is RigidBody3D and r.collider.mass < 250.0:
				continue
			if best.is_empty() or r.distance < best.dist:
				best = {normal = r.normal, at = r.position, body = r.collider, dist = r.distance}
	if not best.is_empty():
		wall = best
		_wall_t = tune.wall_memory
	var into := not best.is_empty() and wish.dot(best.normal) < -0.25 * maxf(wish.length(), 0.01)
	_set_scrape(into and velocity.y < -0.5 and best.dist < tune.radius + 0.2 and not grapple.holding() and bursting <= 0.0)
	if scrape:
		scraping.emit(true, wall.at, wall.normal)

func _set_scrape(on: bool) -> void:
	if on == scrape:
		return
	scrape = on
	if not on:
		scraping.emit(false, Vector3.ZERO, Vector3.UP)

# --- thrust -----------------------------------------------------------------

## How long a dash takes to come back here. In free flight none does: what is left is all there is.
func _refill_time() -> float:
	if on_foot:
		return tune.refill
	return tune.refill_hanging if scrape or grapple.holding() else INF

func _refill(dt: float) -> void:
	if charges >= tune.charges or _refill_time() == INF:
		return
	var had := int(charges)
	charges = minf(tune.charges, charges + dt / _refill_time())
	if int(charges) != had:
		thrust_changed.emit(charges)

## Seconds until the next dash is there; -1 when no timer runs: all there, or in free flight.
func next_dash() -> float:
	if charges >= tune.charges or _refill_time() == INF:
		return -1.0
	return (1.0 - fposmod(charges, 1.0)) * _refill_time()

## One dash back at once: for a kick off a wall, a wall rammed through, a robot finished.
func give_dash() -> void:
	charges = minf(tune.charges, charges + 1.0)
	thrust_changed.emit(charges)

## Any way at all: the stick decides, and with the stick forward (or let go) the eye does, so
## looking up and thrusting goes up.
func thrust_way() -> Vector3:
	var m := inp.move
	var fwd := eye.forward()
	if m.length() < 0.2:
		if inp.jump and not on_foot:
			return Vector3.UP
		return _flatten(fwd)
	if m.y > 0.35 and absf(m.x) < m.y * 1.2:
		return _flatten((eye.basis_now() * Vector3(m.x, 0.0, -m.y)).normalized())
	return wish.normalized()

func _flatten(d: Vector3) -> Vector3:
	if on_foot and d.y < 0.3:
		return Vector3(d.x, 0.0, d.z).normalized()
	if absf(d.y) < 0.14:
		return Vector3(d.x, 0.0, d.z).normalized()
	return d.normalized()

func _thrust(dt: float) -> void:
	if bursting > 0.0:
		bursting -= dt
		var k := clampf(1.0 - bursting / tune.burst_time, 0.0, 1.0)
		velocity = burst_dir * lerpf(_burst_speed, _burst_after, k * k)
		if bursting <= 0.0 and burst_dir.y > 0.3:
			velocity.y *= 0.72
		return
	if _thrust_want > 0.0 and _burst_wait <= 0.0:    # pressed during the last burst: it follows
		_burst()
	if bursting <= 0.0:
		_burn(dt)

func _burst() -> void:
	if charges < 1.0:
		var soon := next_dash()
		if soon < 0.0 or soon > _thrust_want:
			_thrust_want = 0.0
			thrust_refused.emit()
			Fx.play(&"thrust_empty", global_position)
		return
	_thrust_want = 0.0
	charges -= 1.0
	_burst_wait = tune.burst_time + tune.burst_gap
	_burn_in = tune.burst_time + tune.burn_wait
	_burn_left = tune.burn_time
	burst_dir = thrust_way()
	_burst_speed = maxf(tune.burst, velocity.dot(burst_dir) + tune.burst_add)
	_burst_after = minf(_burst_speed, maxf(tune.burst_exit, _burst_speed - tune.burst_add * 1.4))
	bursting = tune.burst_time
	velocity = burst_dir * _burst_speed
	if burst_dir.y > 0.05 or not on_foot:
		_leave_floor()
	eye.burst(eye.basis_now().inverse() * burst_dir)
	thrusted.emit(burst_dir, int(charges))
	thrust_changed.emit(charges)
	Fx.play(&"thrust_burst", chest() - burst_dir * 0.7, 1.0, -burst_dir)

## The button stayed down: the same dash goes on a little, and the stick and the eye steer it.
func _burn(dt: float) -> void:
	if _burn_in > 0.0 or _burn_left <= 0.0:
		_set_burning(false)
		return
	_set_burning(true)
	_burn_left -= dt
	burst_dir = thrust_way()
	if burst_dir.y > 0.05:
		_leave_floor()
	if grapple.holding():
		if velocity.dot(burst_dir) < tune.burst:
			velocity += burst_dir * tune.burn_push * 0.5 * dt
		return
	var goal := tune.burn * lerpf(1.0, tune.burn_up, maxf(burst_dir.y, 0.0))
	velocity = velocity.move_toward(burst_dir * maxf(goal, velocity.dot(burst_dir)), tune.burn_push * dt)

func _set_burning(on: bool) -> void:
	if on == burning:
		return
	burning = on
	if on:
		_burn_loop = Fx.loop(&"thrust", _nozzle)
	elif _burn_loop:
		_burn_loop.call(&"stop")
		_burn_loop = null

## Something else moves the suit now: a lunge, a slam, a new place.
func cut_thrust() -> void:
	bursting = 0.0
	_burn_in = INF
	_set_burning(false)

# --- moving, landing --------------------------------------------------------

func _move(dt: float) -> void:
	var before := velocity
	floor_snap_length = 0.35 if on_foot and _no_snap <= 0.0 and bursting <= 0.0 else 0.0
	if on_foot and velocity.y <= 0.0:
		velocity.y = 0.0
	var was_on := on_foot
	# What it stands on takes it along. What only slips under the feet (a kite, a wheel, a piece of
	# rubble), or whirls, does not: the engine would give the suit all its speed.
	platform_floor_layers = SOLID if _ride > RIDE and not _moved and get_platform_velocity().length() <= tune.carry else 0
	_moved = false
	velocity = velocity.limit_length(tune.top)
	var was_at := global_position
	var own := velocity.length()
	move_and_slide()
	if global_position.distance_to(was_at) > (own + tune.carry) * dt + 0.4 or velocity.length() > own + tune.carry:
		# The floor whirled or shot away and took the suit along: it stays behind.
		global_position = was_at
		velocity = before.limit_length(tune.top)
		_moved = true
	velocity = velocity.limit_length(tune.top)
	_shove(before)
	body.after_step(before)
	on_foot = is_on_floor() and _no_snap <= 0.0
	_ride_on(dt)
	if on_foot:
		_coyote = tune.coyote
		if not was_on:
			_land(before)
		_air_time = 0.0
		_stride_on(dt)
	else:
		_coyote = maxf(0.0, _coyote - dt)
		_air_time += dt
		if velocity.y > 0.0 and is_on_ceiling():
			velocity.y = minf(velocity.y, 0.0)

func _ride_on(dt: float) -> void:
	if not is_on_floor() or get_platform_velocity().length() < 0.3:
		_ride = 0.0
		return
	if _ride == 0.0:
		var under := ray(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5)
		var it: Object = under.get("collider")
		if it is AnimatableBody3D or (it != null and Phys.mass(it) >= RIDE_KG and Phys.velocity_at(it, under.position).length() > 0.2):
			_ride = RIDE
	_ride += dt

func _land(before: Vector3) -> void:
	fall_speed = maxf(0.0, -before.y)
	air_jumps = tune.air_jumps
	if fall_speed < 1.5 and _air_time < 0.2:
		return
	eye.land(fall_speed)
	plate.on_land(fall_speed)
	pile.on_land(fall_speed)
	landed.emit(fall_speed)
	Fx.play(&"land", global_position, clampf(fall_speed / 14.0, 0.2, 3.0), Vector3.UP)
	if fall_speed > 14.0:
		blast(global_position, 3.2, 700.0 * clampf(fall_speed / 20.0, 0.6, 2.0), 0.0, &"land")

## Every 2.3 m a foot comes down. The camera, the sound and the arms go by this, not by a clock.
func _stride_on(dt: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp < 0.8:
		_stride = move_toward(_stride, 0.0, dt * 2.0)
		return
	if sp > tune.run * 1.25:
		return                                  # skidding: both feet are down
	var length := lerpf(1.25, 2.35, clampf(sp / tune.run, 0.0, 1.0))
	_stride += sp * dt / length
	if _stride >= 1.0:
		_stride -= 1.0
		_foot = 1 - _foot
		var side := 0.27 if _foot == 1 else -0.27
		var at := global_position + _right() * side
		eye.footfall(_foot, sp / tune.run)
		stepped.emit(_foot, sp, at)
		Fx.play(&"step" if sp < tune.run * 0.7 else &"step_heavy", at, clampf(sp / tune.run, 0.35, 1.0), Vector3.UP)

func stride() -> float:
	return _stride + float(_foot)

func skidding() -> bool:
	return on_foot and Vector2(velocity.x, velocity.z).length() > tune.run * 1.25

## What it runs into gets pushed by 450 kg. A robot answers for itself (robots/react).
func _shove(before: Vector3) -> void:
	var parted := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var thing := c.get_collider()
		if not thing is RigidBody3D:
			continue
		if thing is RobotPart and through <= 0.0 and not thing.loose and thing.robot and thing.robot.react:
			thing.robot.react.bumped(self, thing, before, c.get_position(), -c.get_normal())
			continue
		if through > 0.0 and thing.mass <= THROUGH_KG and not thing.freeze and c.get_normal().y < 0.7:
			_part(thing, before)
			parted = true
			continue
		var n := -c.get_normal()
		var speed := before.dot(n)
		if thing is RigidBody3D and not thing.freeze:
			speed -= thing.linear_velocity.dot(n)
		if speed <= 0.2:
			continue
		var share: float = tune.mass / (tune.mass + thing.mass)
		var j: float = minf(speed * thing.mass * share * 1.1, tune.mass * 14.0)
		thing.apply_impulse(n * j, c.get_position() - thing.global_position)
	if parted:
		velocity = before

## A piece of the wall it goes through swings aside, like a curtain: it neither stops the suit nor
## stands in front of the eye.
func _part(b: RigidBody3D, v: Vector3) -> void:
	if _plowed.has(b.get_instance_id()):
		return
	add_collision_exception_with(b)
	_plowed[b.get_instance_id()] = b
	var ahead := v.normalized()
	var off := mid_of(b) - eye.eye_now()
	off -= ahead * off.dot(ahead)
	if off.length() < 0.3:
		off = _right() * (0.6 if randf() < 0.5 else -0.6) + Vector3.UP * randf_range(-0.3, 0.3)
	off = off.normalized()
	var out := lerpf(9.0, 4.0, clampf(b.mass / THROUGH_KG, 0.0, 1.0))
	b.apply_central_impulse((v * 0.45 + off * out + Vector3.UP * 0.8 - b.linear_velocity) * b.mass)
	b.angular_velocity = ahead.cross(off) * randf_range(2.0, 5.0)

## Where its weight is: a piece of a building keeps its origin where the building has it.
static func mid_of(b: RigidBody3D) -> Vector3:
	return b.global_transform * b.center_of_mass if b.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM else b.global_position

## Small rubble never stops the exo: the feet plow through it.
func _plow() -> void:
	if Engine.get_physics_frames() % 2 == 1 and through <= 0.0:
		return
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var q := PhysicsShapeQueryParameters3D.new()
	if through > 0.0:
		# In a hole it has just made: the whole suit goes through the pieces, head to foot.
		q.shape = _wide
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * tune.height * 0.5 + velocity * 0.03)
	else:
		q.shape = _feet
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.6 + hv * 0.03)
	q.collision_mask = Layers.LOOSE
	for b in _all_in(q, 32):
		if not b is RigidBody3D or b.mass > (THROUGH_KG if through > 0.0 else 110.0) or b.freeze:
			continue
		if through > 0.0:
			if mid_of(b).y > global_position.y + 0.3:
				_part(b, velocity)
			continue
		if not _plowed.has(b.get_instance_id()):
			add_collision_exception_with(b)
			_plowed[b.get_instance_id()] = b
		var away: Vector3 = b.global_position - (global_position + Vector3.UP * 0.3)
		var want: Vector3 = hv * 0.9 + Vector3(away.x, 0.0, away.z).normalized() * 2.0 + Vector3.UP * 1.2
		if hv.length() > 1.0 and away.dot(hv) > 0.0 and b.linear_velocity.dot(hv.normalized()) < hv.length() * 0.7:
			b.apply_central_impulse((want - b.linear_velocity) * b.mass * 0.45)
	if Engine.get_physics_frames() % 20 == 0:
		for id in _plowed.keys():
			var b: Variant = _plowed[id]          # it may be gone by now
			if not is_instance_valid(b):
				_plowed.erase(id)
			elif not b.is_inside_tree() or b.global_position.distance_to(global_position) > 2.9:
				remove_collision_exception_with(b)
				_plowed.erase(id)

## Every body that touches a shape, once each. The engine counts shapes and not bodies: a house of
## 140 walls fills its whole answer, and the robots beside it are never told. So whoever has
## answered is left out, and it is asked again until the answer is not full.
func _all_in(q: PhysicsShapeQueryParameters3D, most: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var known: Array[RID] = [get_rid()]
	for turn in 8:
		q.exclude = known
		var got := get_world_3d().direct_space_state.intersect_shape(q, most)
		for r in got:
			if not known.has(r.rid):
				known.append(r.rid)
				if is_instance_valid(r.collider):
					out.append(r.collider)
		if got.size() < most:
			break
	return out

## A blast from the exo: a slam, a hard landing, the plate. Loose things fly, everything that can
## be hurt is told once. What the hook or the palm holds is left alone. With `pop` loose things go
## up instead of away, to where a hand can catch them.
func blast(at: Vector3, radius: float, push: float, damage: float, kind: StringName, cone := Vector3.ZERO, half_angle := PI, pop := false) -> int:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = SOLID | Layers.SHOTS
	var paid := {}
	var count := 0
	var found := _all_in(q, 64)
	# The nearest first: a robot of many parts takes the wave once, where it is nearest.
	found.sort_custom(func(a: Node3D, c: Node3D) -> bool: return _far_from(at, a) < _far_from(at, c))
	for b: Variant in found:
		if not is_instance_valid(b) or has_hold_of(b):      # a blow before this one may have ended it
			continue
		var mid: Vector3 = mid_of(b) if b is RigidBody3D else b.global_position
		var to := mid - at
		var d := to.length()
		var way := to / d if d > 0.05 else Vector3.UP
		if cone != Vector3.ZERO:
			var near := _nearest_in_cone(b, at, cone, radius)
			if way.angle_to(cone) > half_angle and near.is_empty():
				continue
			way = (way * 0.35 + cone * 0.65).normalized()
		var near01 := clampf(1.0 - maxf(0.0, d - 1.0) / radius, 0.15, 1.0)
		if pop and b is RigidBody3D and not b.freeze and b.collision_layer & Layers.LOOSE != 0:
			_pop(b, way, near01)
			count += 1
			continue
		var target := struck(b)
		if target != null and damage > 0.0:
			var whole := Phys.robot_of(b)
			var who: Node = whole if whole else target
			if paid.has(who):
				continue
			paid[who] = true
			var h := Hit.new()
			h.kind = kind
			h.amount = damage * near01
			h.at = at + way * minf(d, radius)
			h.dir = way
			h.push = push * near01
			h.radius = radius
			h.by = self
			target.take_hit(h)
			count += 1
		elif b is RigidBody3D and not b.freeze:
			var dv := minf(push * near01 / b.mass, 26.0)
			b.apply_impulse((way + Vector3.UP * 0.25).normalized() * dv * b.mass, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.3)
			count += 1
	return count

## What hangs on the hook or sits in the palm or the fist goes through the suit, and no blast of its
## own touches it. Asked of those who hold it: the engine's list of what a body goes through keeps
## what is gone long since, and it complains about each of those.
func has_hold_of(b: Node) -> bool:
	if grapple.hauling() and _same(b, grapple.hangs()):
		return true
	if belt != null and (belt.puck.spares(b) or belt.palm.held.any(func(h: MagnetPalm.Held) -> bool: return _same(b, h.body))):
		return true
	return moves != null and _same(b, moves.call(&"holding"))

## One and the same thing: a robot is all of its parts.
static func _same(b: Node, other: Variant) -> bool:
	if b == null or not is_instance_valid(other):
		return false
	var r := Phys.robot_of(b)
	return b == other or (r != null and r == Phys.robot_of(other))

static func _far_from(at: Vector3, b: Object) -> float:
	return at.distance_squared_to(mid_of(b) if b is RigidBody3D else (b as Node3D).global_position) if b is Node3D else INF

## Up into the air, light things higher than a head, a car to the chest.
func _pop(b: RigidBody3D, way: Vector3, near01: float) -> void:
	var up := lerpf(9.8, 2.2, sqrt(clampf(b.mass / 6500.0, 0.0, 1.0))) * lerpf(0.75, 1.0, near01)
	var out := Vector3(way.x, 0.0, way.z).normalized() * 1.3
	b.apply_central_impulse((out + Vector3.UP * up - b.linear_velocity) * b.mass)
	b.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 5.0
	b.set_meta(&"by", self)

## A wall's middle can lie outside the cone while its near face is right in front.
func _nearest_in_cone(b: Object, at: Vector3, cone: Vector3, radius: float) -> Dictionary:
	var r := ray(at, at + cone * radius)
	return r if not r.is_empty() and r.collider == b else {}

## The thing that takes the hit: the collider or the nearest parent with take_hit.
func struck(b: Object) -> Node:
	var n := b as Node
	while n != null:
		if n.has_method(&"take_hit"):
			return n if n != self else null
		n = n.get_parent()
	return null

func _remember_safe(dt: float) -> void:
	if on_foot and absf(velocity.y) < 1.0:
		_safe_t += dt
		if _safe_t > 0.5:
			_safe_t = 0.0
			_safe = global_position
	if global_position.y < -40.0:
		velocity = Vector3.ZERO
		put(Transform3D(Basis.IDENTITY, _safe + Vector3.UP * 0.5))

# --- over things ------------------------------------------------------------

## Rubble, kerbs and low blocks: the leg goes up by itself, the eye follows softly.
func _step_up(dt: float) -> bool:
	if not on_foot or _no_snap > 0.0:
		return false
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if hv.length() < 0.6:
		return false
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, hv * dt + hv.normalized() * 0.04, hit):
		return false
	if hit.get_normal().y > 0.64:
		return false                             # a slope the feet can walk
	var thing := hit.get_collider()
	if thing is RigidBody3D and not thing.freeze and thing.mass < 160.0:
		return false                             # shoved aside instead
	var dir := hv.normalized()
	var gap := hit.get_travel().length()
	var from := global_position + dir * (tune.radius + gap + 0.14) + Vector3.UP * (tune.step + 0.25)
	var top := ray(from, from + Vector3.DOWN * (tune.step + 0.3))
	if top.is_empty() or top.normal.y < 0.6:
		return false
	var h: float = top.position.y - global_position.y
	if h < 0.03 or h > tune.step:
		return false
	var t := global_transform
	if test_move(t, Vector3.UP * (h + 0.05)):
		return false
	t.origin.y += h + 0.05
	var fwd := dir * maxf(hv.length() * dt, gap + 0.2)
	if test_move(t, fwd):
		return false
	t.origin += fwd
	var down := KinematicCollision3D.new()
	if not test_move(t, Vector3.DOWN * (h + 0.1), down):
		return false
	t.origin += down.get_travel()
	var rise := t.origin.y - global_position.y
	if rise < 0.01:
		return false
	_hop(t.origin - global_position - hv * dt)
	global_position = t.origin
	return true

## The feet go up or down there at once, the eye and the body come after them: over a high one
## slower, as 450 kg have to be heaved up.
func _hop(by: Vector3) -> void:
	_hopped += by
	eye.step_over(by)
	eye.over.hz = lerpf(5.0, 3.2, clampf(absf(eye.over.x.y) / 0.5, 0.0, 1.0))

## A kerb under the round bottom of the suit is up in two ticks, and down again in as many: more
## than `SOFT` in one tick is for the eye to come after. What carries the suit takes it along.
func _soften(dt: float) -> void:
	var up := global_position.y - feet_now.y - _hopped.y - get_platform_velocity().y * dt
	var most := SOFT * dt
	if absf(up) > most and absf(up) < tune.step + 0.1:
		_hop(Vector3(0.0, up - signf(up) * most, 0.0))

## An edge in reach while in the air (or a chest-high block in the way on foot): the arms go over it.
func _try_mantle() -> void:
	if bursting > 0.0 and on_foot:
		return
	var want := inp.move.y > 0.3 or grapple.arriving()
	if not want or _kick_lock > 0.0:
		return
	if on_foot and Vector2(velocity.x, velocity.z).length() < 2.5:
		return
	if not on_foot and velocity.y > tune.jump * 0.75:
		return
	var f := facing()
	if grapple.arriving():
		var a := grapple.anchor() - global_position
		a.y = 0.0
		if a.length() > 0.2:
			f = a.normalized()
	var most := 1.35 if on_foot else tune.mantle_high
	var ledge := find_ledge(f, most)
	if ledge.is_empty():
		return
	if on_foot and Vector3(velocity.x, 0, velocity.z).normalized().dot(f) < 0.6:
		return
	_start_mantle(ledge, f)

func find_ledge(f: Vector3, most: float) -> Dictionary:
	var base := global_position
	if ray(base + Vector3.UP * 0.5, base + Vector3.UP * 0.5 + f * (tune.radius + 0.75)).is_empty() \
			and ray(base + Vector3.UP * 1.3, base + Vector3.UP * 1.3 + f * (tune.radius + 0.75)).is_empty() \
			and ray(base + Vector3.UP * 2.2, base + Vector3.UP * 2.2 + f * (tune.radius + 0.75)).is_empty():
		return {}
	for out: float in [0.3, 0.62]:
		var over := base + f * (tune.radius + out)
		var top := ray(over + Vector3.UP * (most + 0.3), over + Vector3.UP * (tune.mantle_low - 0.05))
		if top.is_empty() or top.normal.y < 0.8:
			continue
		if top.collider is RigidBody3D and top.collider.mass < 300.0:
			continue
		var h: float = top.position.y - base.y
		if h < tune.mantle_low or h > most:
			continue
		# Nothing between the head and the place above the edge, and room to stand there.
		var head := Vector3(base.x, top.position.y + 0.35, base.z)
		if not ray(head, head + f * (tune.radius + out + 0.1)).is_empty():
			continue
		if test_move(global_transform, Vector3.UP * (h + 0.06)):
			continue
		var stand: Vector3 = top.position + Vector3.UP * 0.05 + f * 0.12
		if not fits(stand):
			continue
		return {at = stand, edge = top.position, height = h, body = top.collider}
	return {}

func fits(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _capsule
	q.margin = -0.04
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (tune.height * 0.5))
	q.collision_mask = SOLID
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _start_mantle(ledge: Dictionary, f: Vector3) -> void:
	mantling = true
	var carry := Vector2(velocity.x, velocity.z).length()
	var time := tune.mantle_time * lerpf(0.62, 1.25, clampf((ledge.height - 0.6) / 2.1, 0.0, 1.0))
	if carry > tune.run:
		time *= 0.75
	var on := ledge.body as Node3D
	_mantle = {
		t = 0.0, time = time, from = global_position, to = ledge.at, f = f, carry = carry, height = ledge.height,
		on = on, frame = on.global_transform if on else Transform3D.IDENTITY,
	}
	grapple.let_go(&"mantle")
	_set_scrape(false)
	on_foot = false
	eye.mantle(ledge.height)
	jumped.emit(&"mantle")
	Fx.play(&"step_heavy", ledge.edge, 0.7, Vector3.UP)

func _mantle_tick(dt: float) -> void:
	var m := _mantle
	m.t += dt
	# The edge may be on a train or a robot's back: go with it.
	if m.on != null and is_instance_valid(m.on) and not (m.on is RigidBody3D and m.on.freeze):
		var now: Transform3D = m.on.global_transform
		var move: Transform3D = now * m.frame.affine_inverse()
		if (move * (m.to as Vector3)).distance_to(m.to) > tune.carry * dt:
			m.on = null                          # it whirls away: over the edge without it
		else:
			m.from = move * m.from
			m.to = move * m.to
			m.frame = now
	var k := clampf(m.t / m.time, 0.0, 1.0)
	var up := ease_out(clampf(k / 0.72, 0.0, 1.0))
	var over := smoothstep(0.38, 1.0, k)
	var p: Vector3 = m.from
	p.y = lerpf(m.from.y, m.to.y, up)
	p.x = lerpf(m.from.x, m.to.x, over)
	p.z = lerpf(m.from.z, m.to.z, over)
	global_position = p
	if k >= 1.0 or _pressed(&"thrust"):
		mantling = false
		velocity = m.f * clampf(m.carry, 4.5, tune.run * 1.35)
		velocity.y = 0.0
		air_jumps = tune.air_jumps
		on_foot = k >= 1.0
		_coyote = tune.coyote
		_no_snap = 0.0
		if k < 1.0:
			_thrust_want = tune.early
	elif _pressed(&"jump"):
		mantling = false
		velocity = m.f * maxf(m.carry * 0.8, 6.0) + Vector3.UP * tune.jump
		_leave_floor()
		jumped.emit(&"jump")

static func ease_out(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)
