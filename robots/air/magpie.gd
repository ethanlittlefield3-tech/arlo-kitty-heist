class_name Magpie
extends Flyer
## A mechanical magpie, 7 m across, 250 kg. It steals loose rubble, carries it over the player and
## drops it where the player will be. It is greedy: what holds its cargo back holds the bird too.
##
## The body is the core. Each inner wing is a part of its own and comes off at its glowing shoulder;
## with one wing left it comes down and goes on hopping. Head, tail, legs and belly doors are drawn
## pieces that `_pose` moves with springs, so nothing ever snaps into place.
##
## The cargo hangs on a spring of our own (`_carry`) and not on a joint: that way we know at every
## moment how hard something else pulls on it.

enum Mind { SEEK, TO_PERCH, PERCH, LINE_UP, SWOOP, LIFT, CARRY, BOMB, GLOAT, REAR_UP, RAKE, AWAY, SNATCH, SPIRAL, HOP }

const WEIGHT := 250.0
const HIP := Vector3(0.0, -0.32, 0.14)      ## between the hips: what the claws hold hangs from here
const LEG := 0.96                          ## metres from there to what they hold
const CLAW := Vector3(0.0, -1.24, -0.10)   ## between the feet when they reach down, on the body
const REACH := Vector2(0.62, 1.12)         ## how far ahead and below the body the claws reach in a dive
const STAND := 1.12                        ## height of the body over what it stands on
const LEAST := 60.0                        ## kg it bothers to steal
const MOST := 1500.0                       ## kg it can lift: a car, a pallet of bricks, a street barrier
const CHUNK := 27.0                        ## points its cargo should be worth when it lands on somebody,
const CAR := 42.0                          ## and what is as heavy as a car
const CLAWS := 18.0                        ## points its claws rake with
const BEAK := 8.0                          ## and its beak pecks with, when it can't fly any more
const HEAD := 2.4                          ## metres over the street where the player's head is
const OPEN_MOST := 0.5                     ## what one heavy blow in an opening takes of its hull, at most
const TOWS := 3.0                          ## seconds somebody may hang on its cable
const CRASH_MOST := 0.35                   ## and what being thrown at a wall takes, with one wing at most
const TEAR := 9000.0                       ## newtons on the claws that tear the cargo out of them
const STUBBORN := 2.5                      ## seconds it will not let go of what is held back
const WARN := 0.9                          ## seconds the ring shows before it lets go
const THROW := 21.0                        ## m/s it can throw its cargo down with, a light one
const FALL := 12.0                         ## the world's gravity, m/s2
const FEELERS := 8                         ## ways it feels for walls, all round (`_keep_off`)
const UNDER := 2.7                         ## metres of air it wants under its body for the wing beat

## Springs of the pose: what each one holds.
enum { DIHEDRAL, BEAT, SWEEP, SWEEP_TIP, TWIST, HANG, FAN, TAIL_UP, TAIL_SIDE, THIGH, LEAN, SHIN, TOES, DOORS, JAW,
	LOOK_SIDE, LOOK_UP, LOOK_ROLL, SPRINGS }
## How fast each of them answers (turns a second) and how little it swings on (1 = not at all).
const QUICK: Array[float] = [2.6, 2.2, 3.0, 3.4, 3.0, 3.2, 3.0, 2.6, 2.6, 3.0, 5.0, 3.2, 6.5, 3.4, 8.0, 6.5, 6.5, 4.0]
const DAMP: Array[float] = [0.75, 1.0, 0.8, 0.7, 0.8, 0.65, 0.8, 0.7, 0.7, 0.75, 0.9, 0.7, 0.8, 0.6, 0.7, 0.85, 0.85, 0.9]

signal grabbed(body: RigidBody3D)
signal let_go(body: RigidBody3D)

var mind := Mind.SEEK
## Seconds in this state of mind.
var since := 0.0
## What it holds, or null.
var cargo: RigidBody3D
## What it has its eye on.
var loot: RigidBody3D
## Newtons between claws and cargo, and how hard something else holds the cargo back.
var tension := 0.0
var held_back := Vector3.ZERO
var wings := 2

var _m: Dictionary[StringName, MeshInstance3D] = {}
var _hands: Dictionary[StringName, CollisionShape3D] = {}
var _x := PackedFloat32Array()
var _v := PackedFloat32Array()
var _want := PackedFloat32Array()
var _beat := 0.0                  # where in the wing beat, 0..1
var _rate := 1.6                  # beats a second
var _effort := 0.0                # 0..1, for the sound
var _acc := Vector3.ZERO          # what it is accelerating with, smoothed, for the lean
var _roll_extra := 0.0            # the barrel roll of a gloating bird
var _nose := 0.0                  # nose up, radians, on top of the way it flies
var _toward := Vector3.FORWARD     # the way it was told to face

var _sent := Vector3.ZERO         # newtons we put on the body in the last tick
var _was := Vector3.ZERO          # its speed then
var _dragged := Vector3.ZERO      # newtons from outside on the body, smoothed

var _grip := Vector3.ZERO         # where the claws hold the cargo, in its space
var _level := Vector3.UP          # which way was up for it when it was taken, in its space
var _held := 0.0                  # seconds it has held it
var _greed := 0.0                 # seconds it has been held back
var _strain := 0.0                # seconds of a pull that tears
var _cargo_was := Vector3.ZERO
var _cargo_sent := Vector3.ZERO
var _cargo_damp := 0.0
var _cargo_size := 1.0
var _leg_way := Vector3.DOWN      # from the hips to what they hold, on the body
var _free: Array[Array] = []      # bodies let go of, and when to collide with them again

var _perch := Vector3.INF         # where its feet go
var _perch_dir := Vector3.FORWARD
var _side := 1.0                  # which way round it circles
var _angle := 0.0
var _run := Vector3.FORWARD       # the way of its dive
var _bump := true                 # its wings bump into things
var _low := false                 # out cold and close to the ground
var _is_exact := false            # flies `_exact_v` this tick, not the wishes of the base
var _exact_v := Vector3.ZERO
var _exact_a := Vector3.ZERO
var _start := Vector3.INF
var _nearest := INF               # metres it has come to it, and when
var _nearer := 0.0
var _spot := Vector3.INF          # where the cargo will land
var _ring: DangerRing
var _tries: Dictionary[int, int] = {}
var _rakes := 0
var _raids := 0                   # things it took since it last sat down
var _stole := 0                   # and in its whole life
var _searched := 0                # times it looked for a place to sit and found none
var _startled := 0.0              # seconds the player has been coming at it on its perch
var _look := Vector3.FORWARD      # what the head turns to, a direction
var _look_next := 0.0
var _calling := 0.0
var _hop := 0.0
var _peck := -1.0
var _blast_tick := -1
var _blast_claws := -1
var _blast_most := 0.0
var _lost_tick := -10             # when its cargo blew up in its claws
var _wing_side := 0.0             # which wing is left when one is gone: 1 right, -1 left
var _spared := 0                  # until this physics frame that one stays on
var _times := 0                   # how often it was in step again after something threw it out
var _in_step := false
var _cracked: Dictionary[StringName, int] = {}    # wings with a crack, and in which of those times they got it
var _lost_in := -1                # in which of them it lost one
var _tow := 0.0
var _belt: GadgetBelt             # the player's gadgets
var _in_puck := false
var _thrown := 0.0                # seconds it only tumbles after a hook, a hand or the puck let go
var _sated := 0.0                 # seconds until a puck tempts it again
var _loop: Object
var _careful := false             # keeps off the walls this tick
var _feeler := 0
var _ways := PackedVector3Array() # the feelers: which way, and how far to the wall there
var _space := PackedFloat32Array()


func _init() -> void:
	super()
	hud_name = "MAGPIE"
	max_hull = 240.0
	chain_most = 0.5
	size = 0.9
	lift = 3.4
	agility = 15.0
	climb = 14.0
	reach = 3.4
	lowest = 5.0
	turn_rate = 4.0
	gain = 3.5
	steers_itself = true
	_x.resize(SPRINGS)
	_v.resize(SPRINGS)
	_want.resize(SPRINGS)
	_ways.resize(FEELERS + 5)
	_space.resize(FEELERS + 5)
	_space.fill(INF)


func _build() -> void:
	_m = AirModel.pieces(&"magpie")
	for pair: Array in [[&"Head", &"Body"], [&"Jaw", &"Head"], [&"Tail_1", &"Body"], [&"Tail_L", &"Body"],
			[&"Tail_R", &"Body"], [&"Door_L", &"Body"], [&"Door_R", &"Body"], [&"Leg_L", &"Body"], [&"Leg_R", &"Body"],
			[&"Claw_L", &"Leg_L"], [&"Claw_R", &"Leg_R"], [&"Toes_L", &"Claw_L"], [&"Toes_R", &"Claw_R"],
			[&"Thumb_L", &"Claw_L"], [&"Thumb_R", &"Claw_R"], [&"Tip_L", &"Wing_L"], [&"Tip_R", &"Wing_R"]]:
		_hang(pair[0], pair[1])
	var body := CapsuleShape3D.new()
	body.radius = 0.43
	body.height = 1.95
	var head := SphereShape3D.new()
	head.radius = 0.30
	add_part(&"body", WEIGHT - 28.0, null, Transform3D.IDENTITY, [_m[&"Body"]], [
		[body, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)],
		[head, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, -1.32))]])
	core.armor = 0.45
	core.max_hp = 400.0
	core.hp = 400.0
	core.gravity_scale = 1.0
	core.center_of_mass = Vector3(0.0, 0.0, 0.0)
	core.set_meta(&"loose_mass", 170.0)
	for side: float in [1.0, -1.0]:
		var id := &"wing_r" if side > 0.0 else &"wing_l"
		var piece := &"Wing_R" if side > 0.0 else &"Wing_L"
		var arm := BoxShape3D.new()
		arm.size = Vector3(1.45, 0.16, 1.05)
		var hand := BoxShape3D.new()
		hand.size = Vector3(1.45, 0.12, 1.05)
		var w := add_part(id, 14.0, core, AirModel.at(&"magpie", piece), [_m[piece]], [
			[arm, Transform3D(Basis.IDENTITY, Vector3(side * 0.80, 0.0, 0.38))],
			[hand, Transform3D(Basis.IDENTITY, Vector3(side * 2.24, 0.0, 0.24))]])
		w.weak = true
		w.weak_scale = 0.45
		w.max_hp = 60.0
		w.hp = 60.0
		w.tear_force = 9000.0
		w.tear_time = 0.15
		w.center_of_mass = Vector3(side * 0.9, 0.0, 0.2)
		w.set_meta(&"loose_mass", 34.0)
		_hands[id] = w.get_child(w.get_child_count() - 1) as CollisionShape3D
	part_broken.connect(_on_broken)
	opened.connect(_on_opened)


## Puts a drawn piece on the one it turns on, at its hinge.
func _hang(piece: StringName, on: StringName) -> void:
	var p := _m[piece]
	p.transform = AirModel.at(&"magpie", on).affine_inverse() * AirModel.at(&"magpie", piece)
	p.set_meta(&"hinge", p.position)
	_m[on].add_child(p)


func _ready_robot() -> void:
	super()
	_side = 1.0 if randf() < 0.5 else -1.0
	_angle = randf() * TAU
	_toward = -global_basis.z
	_loop = Fx.loop(&"magpie_loop", core)
	_x[DIHEDRAL] = 0.15
	_x[BEAT] = 0.5
	_x[SWEEP] = 0.1


# --- what it thinks ------------------------------------------------------------------------


func go(to: Mind) -> void:
	if mind == Mind.BOMB or mind == Mind.RAKE or mind == Mind.REAR_UP:
		if to != Mind.BOMB and to != Mind.RAKE:
			attack_over()
	if _ring and to != Mind.BOMB:
		if is_instance_valid(_ring):
			_ring.done()
		_ring = null
	mind = to
	since = 0.0
	_nose = 0.0
	_nearest = INF
	_nearer = 0.0


## It has come no nearer to where it wants to go for a while: there is a house in between.
func _gets_nowhere(d: float) -> bool:
	if d < _nearest - 0.4:
		_nearest = d
		_nearer = since
	return since - _nearer > 1.7 or since > 12.0


func _brain(dt: float) -> void:
	since += dt
	_sated -= dt
	_towed(dt)
	if cargo != null and (not is_instance_valid(cargo) or not cargo.is_inside_tree()):
		_blown_up()
	if is_hauled:
		_struggle()
		return
	_tempted()
	match mind:
		Mind.SEEK: _seek()
		Mind.TO_PERCH: _to_perch()
		Mind.PERCH: _sit()
		Mind.LINE_UP: _line_up()
		Mind.SWOOP: _swoop()
		Mind.LIFT: _lift_off()
		Mind.CARRY: _bring()
		Mind.BOMB: _bomb()
		Mind.GLOAT: _gloat()
		Mind.REAR_UP: _rear_up()
		Mind.RAKE: _rake()
		Mind.AWAY: _away()
		Mind.SNATCH: _snatch()


## In step the hook does not swing it, it only holds: the bird flies on with him on the cable, off its
## perch too, and after a while it rolls over and is rid of him.
func _towed(dt: float) -> void:
	var hook := _his_hook() if not is_open() else null
	_tow = _tow + dt if hook else 0.0
	if hook == null:
		return
	if mind == Mind.PERCH or mind == Mind.TO_PERCH:
		go(Mind.AWAY)
	if _tow < TOWS:
		return
	_tow = 0.0
	hook.call(&"let_go", &"lost")
	call_out(1.2)
	core.angular_velocity += core.global_basis.z * (9.0 if randf() < 0.5 else -9.0)


## The player's grapple while it holds on to this.
func _his_hook() -> Node:
	var g: Variant = target.get(&"grapple") if is_instance_valid(target) else null
	if not g is ExoGrapple or (g as ExoGrapple).state != ExoGrapple.State.HELD or (g as ExoGrapple).grip == null:
		return null
	return g if g.grip.get(&"robot") == self else null


## Something shiny catches its eye, whatever it is doing: a bomb that lies about, or the player's
## gravity puck at work. It comes at once, straight from where it is.
func _tempted() -> void:
	if cargo or (Engine.get_physics_frames() + get_instance_id()) % 10 != 0:
		return
	if not mind in [Mind.SEEK, Mind.TO_PERCH, Mind.PERCH, Mind.LINE_UP, Mind.GLOAT]:
		return
	var here := core.global_position
	var puck := _live_puck()
	if puck and _sated <= 0.0 and here.distance_to(puck.at) < 45.0 and clear(here, puck.at + Vector3.UP * 0.8):
		_sated = 18.0
		loot = null
		go(Mind.SNATCH)
		call_out(1.2)
		return
	if mind == Mind.LINE_UP and is_instance_valid(loot) and is_shiny(loot):
		return
	for n in get_tree().get_nodes_in_group(&"catchable"):
		var b := n as RigidBody3D
		if b and _fits(b) and here.distance_to(b.global_position) < 40.0 and clear(here, _middle(b) + Vector3.UP * 0.8):
			loot = b
			call_out(1.2)
			if not _line_up_start(true):
				_give_up()
			return


## The player's puck while it pulls, or null.
func _live_puck() -> GravityPuck:
	var belt := _gadgets()
	return belt.puck if belt and is_instance_valid(belt.puck) and belt.puck.state == GravityPuck.Is.PULL else null


## Straight at the puck, claws first. That takes it into the pull of the thing: the player who
## flips it now blows the bird out of the sky, the one who does not has lost it.
func _snatch() -> void:
	var puck := _live_puck()
	if puck == null or since > 5.0:
		go(Mind.AWAY)
		return
	var to := puck.at - core.global_transform * CLAW
	var d := to.length()
	_look_at_point(puck.at)
	if d < 1.3:
		puck.taken(self)
		Fx.play(&"magpie_grab", puck.at, 0.8, Vector3.UP)
		go(Mind.GLOAT)
		return
	_exact(to / d * clampf(6.0 + d * 1.3, 7.0, 21.0))
	face(to)


## Circles the player and picks what to do next.
func _seek() -> void:
	var p := aim_point()
	_angle += _side * 0.011
	var out := Vector3(cos(_angle), 0.0, sin(_angle)) * 21.0
	fly_to(p + out + Vector3.UP * (14.0 + 2.5 * sin(_angle * 2.0)), 11.5)
	_look_at_point(p)
	if since > (0.25 if _rakes < _raids * 2 else 0.6):
		_choose()


## A raid, and two dives with its claws while the player still looks at what fell on them; after two
## rounds of that it sits down for a while and looks at what it has done: the moment to get at it.
func _choose() -> void:
	if _in_hand() == null:
		if _rakes < _raids * 2 and _near():
			_rakes += 1
			go(Mind.REAR_UP)
			return
		if _raids >= 2:
			_searched += 1
			if _find_perch():
				_searched = 0
				go(Mind.TO_PERCH)
				return
			if _searched < 5:
				since = 0.0      # it circles and looks on for a place to sit
				return
			_searched = 0
			_raids = 0
			_rakes = 0
	if _set_out():
		return
	if _rakes < 2 and _near():
		_rakes += 1
		go(Mind.REAR_UP)
	elif _find_perch():
		go(Mind.TO_PERCH)
	else:
		since = 0.0
		_rakes = 0
		_raids = 0


## Close enough to the player to go for them right away.
func _near() -> bool:
	return is_instance_valid(target) and sight and core.global_position.distance_to(aim_point()) < 45.0


func _to_perch() -> void:
	var over := _perch + Vector3.UP * (STAND + 0.1)
	var d := core.global_position.distance_to(over)
	_look_at_point(_perch)
	if d > 7.0:
		fly_to(over + Vector3.UP * 3.0, 13.0)
	else:
		# The last metres: settle down onto it, legs first.
		var to := over - core.global_position
		fly_at(to * 1.4 + Vector3.UP * clampf(Vector2(to.x, to.z).length() * 1.2 - 0.4, 0.0, 3.0))
		face(_perch_dir)
		if d < 0.55 and velocity().length() < 2.6:
			go(Mind.PERCH)
			_raids = 0
			_rakes = 0
			_tries.clear()    # from up here everything is worth another try
			_startled = 0.0
			Fx.thud(_perch, WEIGHT, 2.0)
	if mind == Mind.TO_PERCH and _gets_nowhere(d):
		_raids = 0
		_rakes = 0
		go(Mind.SEEK)    # it does not get there


func _sit() -> void:
	# The head never glides: it snaps from one thing to the next, like a bird's.
	_look_next -= get_physics_process_delta_time()
	if _look_next <= 0.0:
		_look_next = randf_range(0.25, 1.1)
		var at_player := is_instance_valid(target) and randf() < 0.45
		_look = (aim_point() - core.global_position).normalized() if at_player \
			else _perch_dir.rotated(Vector3.UP, randf_range(-1.3, 1.3)) + Vector3.UP * randf_range(-0.7, 0.25)
		if randf() < 0.16:
			call_out()
	var gone := Engine.get_physics_frames() % 12 == 0 \
		and _perch.y - ground_at(_perch + Vector3.UP * 0.5) > 0.4
	# It takes it half a second to see that somebody is coming for it.
	var coming := sight and (aim_point() - core.global_position).length() < 13.0 \
		and target_velocity().dot(core.global_position - aim_point()) > 0.0 and target_velocity().length() > 5.0
	_startled = _startled + get_physics_process_delta_time() if coming else 0.0
	if _dragged.length() > 1600.0 or gone or _startled > 0.55:
		go(Mind.AWAY)    # pulled at, frightened off, or the roof has gone from under it
	elif since > 2.6 and randf() < 0.02 or since > 5.0:
		if _set_out():
			call_out()
		else:
			go(Mind.REAR_UP if randf() < 0.6 and sight else Mind.SEEK)


## Off to steal something: the best thing it can get at from here. False when there is nothing.
func _set_out() -> bool:
	var found := _find_loot()
	for b in found:
		loot = b
		if _line_up_start(false):
			return true
	if not found.is_empty():
		loot = found[0]
		if _line_up_start(true):
			return true
	loot = null
	return false


## Chooses the side to dive from: right here if it can, or else the nearest one with a free run
## down to the loot. `far`: also one it has to look for a way to. False when there is none.
func _line_up_start(far_ones: bool) -> bool:
	var g := _loot_top()
	var from := core.global_position - g
	var high := from.y
	from.y = 0.0
	var far := from.length()
	if far > 9.0 and far < 26.0 and high > 5.0 and high < far * 0.9 + 2.0 and _room(core.global_position, g, from / far):
		_run = -from / far
		go(Mind.SWOOP)
		return true
	var base := atan2(from.z, from.x)
	_start = Vector3.INF
	for i in 8:
		var a := base + (i / 2 + (i % 2)) * (PI / 4.0) * (1.0 if i % 2 else -1.0) * _side
		var dir := Vector3(cos(a), 0.0, sin(a))
		var up := g + dir * 15.0 + Vector3.UP * 11.0
		if (far_ones or clear(core.global_position, up)) and _room(up, g, dir):
			_start = up
			go(Mind.LINE_UP)
			return true
	return false


## Room for its wings all the way from `from` down to the loot at `g`, and up again behind it.
## `out`: level, from the loot to where it comes from.
func _room(from: Vector3, g: Vector3, out: Vector3) -> bool:
	if not fits(from, reach + 0.4):
		return false
	# A ball as wide as the bird is in its dive, down to the loot and up again.
	var low := g + Vector3.UP * 2.6
	for end: Vector3 in [from, g - out * 9.0 + Vector3.UP * 9.0]:
		var way := end - low
		var far := way.length()
		if room_to(low, way / far, far, 2.2) < far - 0.2:
			return false
	return true


func _line_up() -> void:
	if not _still_good(loot):
		_give_up()
		return
	_look_at_point(loot.global_position)
	if fly_to(_start, 14.0, 4.5):
		_run = (loot.global_position - core.global_position) * Vector3(1, 0, 1)
		_run = _run.normalized() if _run.length() > 0.5 else -core.global_basis.z
		go(Mind.SWOOP)
		return
	if _gets_nowhere(core.global_position.distance_to(_start)):
		_give_up()    # there is more to steal elsewhere


## A dive that flattens out over the loot, legs out in front.
func _swoop() -> void:
	if not _still_good(loot):
		_give_up()
		return
	var g := _loot_top()
	_look_at_point(g)
	var flat := (g - core.global_position) * Vector3(1, 0, 1)
	if flat.length() > 2.0:
		_run = flat.normalized()
	var to := g - _run * REACH.x + Vector3.UP * REACH.y - core.global_position
	var d := (to * Vector3(1, 0, 1)).dot(_run)
	if to.length() < 0.55 + minf(velocity().length() * 0.035, 0.4):
		_grab(loot)
	elif d < -0.9 or since > 6.0:
		_missed()
	else:
		_dive(maxf(d, 0.0), to.y, 22.0, 7.5)
		face(_run)


## Flies a dive along `_run` that ends flat: `d` metres to go, `drop` metres up to the goal (below
## it: negative). The height falls with the square of the distance, so the pull-out is one long arc,
## and it knows beforehand how hard that arc pulls.
func _dive(d: float, drop: float, fast: float, slow: float) -> void:
	const CURVE := 0.045
	var s := clampf(slow + d * 1.05, slow, fast)
	var h := minf(CURVE * d * d, 13.0)
	var slope := -2.0 * CURVE * d + (h + drop) / maxf(d * 0.35, 1.0)
	var want := (_run + Vector3.UP * clampf(slope, -1.7, 1.6)).normalized() * s
	var bend := 0.0
	if d < 14.0 and h < 12.0:
		var v := core.linear_velocity
		var along := v.dot(_run)
		# Only as long as it is on that arc: when it is too high it has to come down first.
		bend = minf(2.0 * CURVE * along * along, 24.0) * clampf(1.0 - (v.y - want.y) / 2.5, 0.0, 1.0)
	_exact(want, Vector3.UP * bend)


## Holds a speed exactly, with all the strength of the wings, for one tick. `extra`: what it has
## to accelerate with anyway to stay on its curve.
func _exact(v: Vector3, extra := Vector3.ZERO) -> void:
	_exact_v = v
	_exact_a = extra
	_is_exact = true


func _missed() -> void:
	var id := loot.get_instance_id()
	_tries[id] = _tries.get(id, 0) + 1
	go(Mind.AWAY)


func _give_up() -> void:
	if is_instance_valid(loot):
		_tries[loot.get_instance_id()] = _tries.get(loot.get_instance_id(), 0) + 1
	loot = null
	go(Mind.SEEK)


func _lift_off() -> void:
	if cargo == null:
		go(Mind.SEEK)
		return
	var up := 7.5 - 3.5 * _load()
	# Up first: what hangs under it still stands between other things.
	fly_at(_run * (7.0 - 3.0 * _load()) * clampf(since * 1.4, 0.25, 1.0) + Vector3.UP * up)
	face(_run)
	if since > 1.1 and core.global_position.y - ground_at(core.global_position) > 7.0 or since > 3.0:
		go(Mind.CARRY)


## How full its claws are, 0..1.
func _load() -> float:
	return clampf(cargo.mass / MOST, 0.0, 1.0) if cargo else 0.0


## m/s the cargo has to come down with to be worth its points: a barrel has to be hurled, a car only
## let go of. So whatever it finds is worth stealing, and nothing it finds kills at one blow.
func _hits_with() -> float:
	if cargo == null:
		return 20.0
	return sqrt(2.0 * 3000.0 * lerpf(CHUNK, CAR, smoothstep(700.0, 1150.0, cargo.mass)) / cargo.mass)


## Metres it falls before it meets a head.
func _drop_height() -> float:
	return clampf(_hits_with() * _hits_with() / (2.0 * FALL), 5.5, 11.0)


## Height over the street it drops from.
func _height() -> float:
	return _drop_height() + HEAD + _cargo_size * 0.4


## m/s it throws the cargo down with, on top of the fall.
func _hurls() -> float:
	return clampf(sqrt(maxf(_hits_with() * _hits_with() - 2.0 * FALL * _drop_height(), 0.0)), 0.0, THROW)


func _cruise() -> float:
	return lerpf(13.5, 6.0, _load())


## Seconds the cargo takes to fall `h` metres when it is thrown down. `rise`: how fast it goes up
## just then.
func _falls(h: float, rise := 0.0) -> float:
	var down := _hurls() - rise
	return (sqrt(down * down + 2.0 * FALL * maxf(h, 0.5)) - down) / FALL


## Carries the cargo to where the player will be when it has fallen.
func _bring() -> void:
	if cargo == null:
		go(Mind.SEEK)
		return
	if not is_instance_valid(target):
		since = 0.0
		fly_to(core.global_position + Vector3.UP * 4.0, 5.0)
		return
	var feet := target.global_position
	var h := _height()
	var t := WARN + _falls(h)
	var v := target_velocity() * Vector3(1, 0, 1)
	var spot := feet + (v * t).limit_length(13.0)
	spot.y = feet.y
	_look_at_point(aim_point())
	# Over the roofs on its way with what hangs under it.
	var roof := ground_at(core.global_position + velocity() * 0.5)
	fly_to(Vector3(spot.x, maxf(spot.y + h + 1.0 + _cargo_size * 0.6, roof + 3.4 + _cargo_size), spot.z), _cruise(), 1.5)
	var gap := (spot - cargo.global_position) * Vector3(1, 0, 1)
	var high := cargo.global_position.y - spot.y
	if gap.length() < _cruise() * t * 0.75 and high > h * 0.72 and may_attack():
		if clear(spot + Vector3.UP * (high - 1.0), spot + Vector3.UP * 0.6) and clear(cargo.global_position, spot + Vector3.UP * high):
			_spot = Vector3(spot.x, _floor(spot), spot.z)
			go(Mind.BOMB)
			_ring = DangerRing.show_at(_spot, maxf(1.5, _cargo_size * 0.75 + 0.7), t)
			call_out()
			return
		attack_over()
	if since > 16.0:
		# Under a roof all the time: it throws the thing away and does something else.
		_drop(Vector3.ZERO)
		go(Mind.GLOAT)


func _floor(at: Vector3) -> float:
	return ground_at(at + Vector3.UP * 1.0)


## The run over the ring: flies so that the cargo, let go when the ring has shown long enough,
## lands in its middle.
func _bomb() -> void:
	if cargo == null:
		go(Mind.SEEK)
		return
	var c := cargo.global_position
	var fall := _falls(c.y - _spot.y - _cargo_size * 0.4, cargo.linear_velocity.y)
	var left := WARN - since
	var gap := (_spot - c) * Vector3(1, 0, 1)
	# The speed the cargo needs to land there. The bird flies a little ahead of it: it hangs behind.
	var v := (gap / maxf(maxf(left, 0.0) + fall, 0.35)).limit_length(_cruise() * 1.25)
	var lag := v - cargo.linear_velocity * Vector3(1, 0, 1)
	var over := _spot.y + _height() + 1.0 + _cargo_size * 0.6 - core.global_position.y
	_exact(v + lag * 0.7 + Vector3.UP * clampf(over, -2.0, 2.0), -v / maxf(fall, 0.35) if left <= 0.0 else Vector3.ZERO)
	face(v if v.length() > 1.0 else _run)
	_look_at_point(_spot)
	if left <= 0.0:
		var lands := gap - cargo.linear_velocity * Vector3(1, 0, 1) * fall
		if lands.length() < 0.45 or (left < -0.7 and lands.length() < 1.6) or left < -1.6:
			_ring = null    # it stays until its time is over
			# A flick of the feet on the way out sends it where the ring is.
			cargo.angular_velocity *= 0.3
			_drop(Vector3.DOWN * _hurls() + (lands / maxf(fall, 0.35)).limit_length(2.5))
			Fx.play(&"magpie_drop", c, clampf(_cargo_size, 0.6, 2.0), Vector3.DOWN)
			go(Mind.GLOAT)


## Pleased with itself: a climbing turn and a roll.
func _gloat() -> void:
	var f := -core.global_basis.z
	var side := f.cross(Vector3.UP).normalized() * _side
	fly_at((f * Vector3(1, 0, 1)).normalized() * 8.0 + side * 7.0 + Vector3.UP * (4.0 if since < 0.9 else 0.5))
	if since > 0.25 and since < 1.15:
		_roll_extra = -_side * smoothstep(0.25, 1.15, since) * TAU
	else:
		_roll_extra = 0.0
	if since > 0.15 and since - get_physics_process_delta_time() <= 0.15:
		call_out()
	if since > 1.3:
		_roll_extra = 0.0
		go(Mind.SEEK)


## Nothing to steal: it rears up in the air, screams, and comes down claws first.
func _rear_up() -> void:
	if not is_instance_valid(target):
		go(Mind.SEEK)
		return
	var p := aim_point()
	var away := (core.global_position - p) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 1.0 else core.global_basis.z
	var place := p + away * 13.0 + Vector3.UP * 7.5
	_look_at_point(p)
	face(-away)
	if since < 100.0:
		# Getting into place; the scream starts the clock.
		if fly_to(place, 17.0, 3.5) and sight and may_attack():
			since = 100.0
			call_out(1.5)
		elif since > 5.0:
			go(Mind.SEEK)
		return
	fly_at((place - core.global_position) * 0.8 + Vector3.UP * 1.2)
	_nose = 0.55
	if since > 100.8:
		_run = -away
		go(Mind.RAKE)


func _rake() -> void:
	if not is_instance_valid(target):
		go(Mind.AWAY)
		return
	var chest := aim_point()
	var goal := chest + target_velocity() * Vector3(1, 0, 1) * clampf(core.global_position.distance_to(chest) / 18.0, 0.0, 0.8)
	goal.y = chest.y + 1.75
	var to := goal - core.global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var d := flat.length()
	if d > 1.0:
		# It cannot follow a dodge at the last moment.
		_run = _run.slerp(flat / d, 0.10 if d > 7.0 else 0.03).normalized()
	_dive(maxf(flat.dot(_run), 0.0), to.y, 21.0, 17.0)
	face(_run)
	_look_at_point(chest)
	var claws := core.global_transform * CLAW + _run * 0.6
	if claws.distance_to(chest) < 1.55:
		var got := hurt_target(CLAWS, Hit.SLAM, chest, _run, 2400.0)
		Fx.play(&"magpie_grab", chest, 1.0, _run)
		go(Mind.AWAY)
		if got <= 0.0:
			# The Rebound Plate stopped it dead.
			core.linear_velocity = -_run * 7.0 + Vector3.UP * 4.0
			core.angular_velocity += core.global_basis.x * 5.0
			stun(1.3)
	elif flat.dot(_run) < -1.0 or since > 3.0:
		go(Mind.AWAY)


## Off and up, with the speed it has.
func _away() -> void:
	var f := velocity() * Vector3(1, 0, 1)
	var s := clampf(f.length(), 9.0, 17.0)
	f = f.normalized() if f.length() > 1.0 else (-core.global_basis.z * Vector3(1, 0, 1)).normalized()
	var ahead := core.global_position + f * 12.0
	if not clear(core.global_position, ahead):
		f = f.rotated(Vector3.UP, _side * 0.9)
	fly_at(f * s + Vector3.UP * 8.0)
	if since > (0.9 if _rakes < _raids * 2 else 1.2):
		go(Mind.SEEK)


## The grapple has it: it beats about and pulls away from the player.
func _struggle() -> void:
	var away := core.global_position - aim_point()
	fly_at((away.normalized() + Vector3.UP * 0.8 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.7) * 9.0)


## The call, beak open. `power` over 1 is the scream before an attack.
func call_out(power := 1.0) -> void:
	_calling = 0.30 * power
	Fx.play(&"magpie_call", core.global_transform * Vector3(0.0, 0.3, -1.8), power, -core.global_basis.z)


func _look_at_point(p: Vector3) -> void:
	_look = p - core.global_transform * Vector3(0.0, 0.25, -1.1)


# --- what it steals ------------------------------------------------------------------------


## The best things to steal within 60 m: what the player holds in the magnet palm, then shiny
## things, then what hits hardest for the time it takes to fetch it and to carry it over the player.
## Every third time it is out for something big.
func _find_loot() -> Array[RigidBody3D]:
	var here := core.global_position
	var goal := target.global_position if is_instance_valid(target) else here
	var in_hand := _in_hand()
	var wants_big := _stole % 3 == 2
	var score := {}
	for group: StringName in [&"loose", &"catchable", &"gadget"]:
		for n in get_tree().get_nodes_in_group(group):
			var b := n as RigidBody3D
			if b == null or score.has(b) or (b != in_hand and not _fits(b)):
				continue
			var d := b.global_position.distance_to(here)
			if d > 60.0:
				continue
			var tried: int = _tries.get(b.get_instance_id(), 0)
			var kg := b.mass
			var worth := CHUNK * minf(kg / 215.0, 1.0)
			if kg > 700.0:
				worth = CAR if wants_big else CHUNK * 0.8
			var s: float = worth * 1.5 - d * 0.2 - b.global_position.distance_to(goal) * 3.5 / lerpf(13.5, 6.0, kg / MOST) - tried * 15.0
			if is_shiny(b):
				s += 60.0
			if b == in_hand:
				s += 200.0
			score[b] = s
	var all := score.keys()
	all.sort_custom(func(a: RigidBody3D, b: RigidBody3D) -> bool: return score[a] > score[b])
	# Only what has free air over it: much of what falls off a house lies too close to its foot.
	var best: Array[RigidBody3D] = []
	for i in mini(all.size(), 16):
		var b: RigidBody3D = all[i]
		var top := _middle(b) + Vector3.UP * _size_of(b) * 0.6
		if clear(top + Vector3.UP * 7.0, top + Vector3.UP * 0.3) and fits(top + Vector3.UP * 3.6, 2.6):
			best.append(b)
			if best.size() == 5:
				break
	return best


## Loose, of the right weight, lying still, and nothing the player stands on.
func _fits(b: RigidBody3D) -> bool:
	if b.mass < LEAST or b.mass > MOST or b.freeze or b.linear_velocity.length_squared() > 9.0:
		return false
	if b.has_meta(&"stolen") or int(_tries.get(b.get_instance_id(), 0)) >= 2 or Phys.robot_of(b) or _swung(b):
		return false
	# Not a gas tank and not a car on fire: those would kill whoever stands there at one blow.
	var bang: Variant = b.get(&"bang")
	if (bang != null and float(bang) > 0.0) or (b is BigCar and (b as BigCar).state != BigCar.FINE):
		return false
	if is_instance_valid(target):
		var near := b.global_position.distance_to(target.global_position)
		return near > 2.8 and near < 75.0
	return true


static func is_shiny(b: Node) -> bool:
	return b.has_meta(&"shiny") or b.is_in_group(&"catchable") or b.is_in_group(&"gadget") or (b.get_script() != null and (b.get_script() as Script).get_global_name() == &"AirBomb")


func _gadgets() -> GadgetBelt:
	if not is_instance_valid(_belt):
		_belt = get_tree().get_first_node_in_group(&"gadget_belt") as GadgetBelt
	return _belt


## The heaviest thing in the player's magnet palm that it could carry, or null.
func _in_hand() -> RigidBody3D:
	var belt := _gadgets()
	if belt == null or not is_instance_valid(belt.palm):
		return null
	var best: RigidBody3D = null
	for h in belt.palm.held:
		if not is_instance_valid(h.body) or h.robot:
			continue
		var b := h.body as RigidBody3D
		if b and b.mass >= LEAST and b.mass <= MOST and (best == null or b.mass > best.mass):
			best = b
	return best


## Out of the player's hand with it. The palm does not get it back for a moment.
func _out_of_hand(b: RigidBody3D) -> void:
	var belt := _gadgets()
	if belt == null or not is_instance_valid(belt.palm) or not belt.palm.has(b):
		return
	var palm := belt.palm
	for h in palm.held.duplicate():
		if h.body == b:
			palm.held.erase(h)
			palm._free(h)
	palm._sent[b] = 2.0


## The player swings it on the grapple: too wild to take.
func _swung(b: RigidBody3D) -> bool:
	var belt := _gadgets()
	return belt != null and is_instance_valid(belt.haul) and belt.haul.is_active() and belt.haul.grip.body == b


func _still_good(b: Variant) -> bool:
	if not is_instance_valid(b):
		return false
	var r := b as RigidBody3D
	if not r.is_inside_tree() or r.freeze:
		return false
	return r == _in_hand() or (r.linear_velocity.length() < 7.0 and not _swung(r))


## About how big a body is across.
static func _size_of(b: RigidBody3D) -> float:
	if b is Debris:
		return maxf((b as Debris).reach * 1.3, 0.3)
	return maxf(GadgetKit.radius(b) * 1.3, 0.3)


static func _middle(b: RigidBody3D) -> Vector3:
	var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
	return b.global_position + (st.center_of_mass if st else Vector3.ZERO)


## Where the claws go: the top of the loot.
func _loot_top() -> Vector3:
	var c := _middle(loot)
	var r := Phys.ray(self, c + Vector3.UP * 4.0, c, Layers.LOOSE | Layers.SHOTS)
	if r and r.collider == loot:
		return r.position
	return c + Vector3.UP * _size_of(loot) * 0.35


func _grab(b: RigidBody3D) -> void:
	var top := _loot_top()
	cargo = b
	loot = null
	_grip = b.to_local(top)
	_level = b.global_basis.orthonormalized().inverse() * Vector3.UP
	_held = 0.0
	_greed = 0.0
	_strain = 0.0
	_cargo_size = _size_of(b)
	_cargo_was = b.linear_velocity
	_cargo_sent = Vector3.ZERO
	held_back = Vector3.ZERO
	_cargo_damp = b.angular_damp
	b.angular_damp = 2.0
	_out_of_hand(b)
	_raids += 1
	_stole += 1
	b.set_meta(&"by", self)
	b.set_meta(&"stolen", true)
	if b.has_method(&"caught"):
		b.call(&"caught", self)     # a bomb: its fuse stops
	Wreck.keep(b, true)
	if b.has_signal(&"gone") and not b.is_connected(&"gone", _blown_up):
		b.connect(&"gone", _blown_up)
	_touch(b, false)
	Fx.play(&"magpie_grab", top, clampf(b.mass / 200.0, 0.5, 2.0), Vector3.UP)
	grabbed.emit(b)
	go(Mind.LIFT)


## Whether the bird and a body bump into each other.
func _touch(b: RigidBody3D, on: bool) -> void:
	for p in parts:
		if is_instance_valid(p):
			if on:
				p.remove_collision_exception_with(b)
			else:
				p.add_collision_exception_with(b)


## Opens its claws. `extra`: speed it gives the cargo on the way.
func _drop(extra: Vector3) -> void:
	if cargo == null:
		return
	var b := cargo
	cargo = null
	tension = 0.0
	held_back = Vector3.ZERO
	_greed = 0.0
	if not is_instance_valid(b):
		return
	_forget_cargo(b)
	if not b.is_inside_tree():
		_touch(b, true)
		return
	b.set_meta(&"by", self)
	Wreck.keep(b, false)
	if extra != Vector3.ZERO:
		core.apply_central_impulse((-extra * b.mass).limit_length(core.mass * 3.0))
	if b.has_method(&"caught") and b.has_method(&"let_go"):
		b.call(&"let_go", b.linear_velocity + extra, self)     # a bomb: its fuse runs again
	elif extra != Vector3.ZERO:
		b.apply_central_impulse(extra * b.mass)
	_free.append([b, Engine.get_physics_frames() + 45])
	let_go.emit(b)


func _forget_cargo(b: RigidBody3D) -> void:
	b.angular_damp = _cargo_damp
	b.remove_meta(&"stolen")
	if b.has_signal(&"gone") and b.is_connected(&"gone", _blown_up):
		b.disconnect(&"gone", _blown_up)


## The cargo is gone from its claws without being let go: it blew up or crumbled.
func _blown_up() -> void:
	_lost_tick = Engine.get_physics_frames()
	if cargo != null and is_instance_valid(cargo):
		_forget_cargo(cargo)
		_touch(cargo, true)
	cargo = null
	tension = 0.0
	held_back = Vector3.ZERO
	_greed = 0.0
	if mind == Mind.LIFT or mind == Mind.CARRY or mind == Mind.BOMB:
		go(Mind.AWAY)


## Its load has only caught on a wall or a railing; nobody holds it: no cable, hook, palm or puck.
func _snagged() -> bool:
	var belt := _gadgets()
	if belt and ((is_instance_valid(belt.tether) and not belt.tether.on_body(cargo).is_empty()) or _swung(cargo)
			or (is_instance_valid(belt.palm) and belt.palm.has(cargo)) or _live_puck()):
		return false
	return not Phys.around(self, _middle(cargo), _cargo_size * 0.8 + 0.3, Layers.WORLD, 1).is_empty()


## Held back too long or too hard: the claws give, it is thrown about and drops out of the sky.
func _torn_out() -> void:
	if _greed > STUBBORN and _snagged():
		# Its load only caught on something: it lets go and looks for another.
		_tries[cargo.get_instance_id()] = 2
		_drop(Vector3.ZERO)
		go(Mind.AWAY)
		return
	var pull := held_back.normalized() if held_back.length() > 100.0 else Vector3.DOWN
	var at := core.global_transform * CLAW
	_drop(Vector3.ZERO)
	Fx.play(&"robot_part_off", at, 0.7, pull)
	call_out(1.5)
	open_up(2.5, &"tied")
	stun(2.5)
	core.linear_velocity += (pull + Vector3.DOWN * 0.6).normalized() * 8.0
	core.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized() * 6.0
	_lose(60.0, Hit.TEAR, at, pull)
	if not dead and mind < Mind.SPIRAL:
		go(Mind.AWAY)


## Takes hull points directly: no armour, no weak spot.
func _lose(points: float, kind: StringName, at: Vector3, dir: Vector3, by: Node = null) -> float:
	var armor := core.armor
	core.armor = 1.0
	var lost := super._part_hurt(core, Hit.make(kind, points, at, dir, by))
	core.armor = armor
	return lost


# --- moving --------------------------------------------------------------------------------


func _move(dt: float) -> void:
	if _stood > 1.0 and not _in_step:
		_times += 1
	_in_step = _stood > 1.0
	_feel_drag(dt)
	while not _free.is_empty() and Engine.get_physics_frames() > int(_free[0][1]):
		var f: Array = _free.pop_front()
		if is_instance_valid(f[0]) and f[0] != cargo:
			_touch(f[0], true)
	var power := 1.0 - clampf((_dragged.length() - 700.0) / 6000.0, 0.0, 0.55)
	if _thrown > 0.0:
		var fast := core.linear_velocity.length()
		if fast > 14.0 and _thrown > 1.3:
			stun(0.9)
		_thrown = _thrown - dt if fast > 8.0 or _thrown > 1.3 else 0.0
	flung = out_cold() or is_hauled or _in_puck or _thrown > 0.0
	_low = false
	if out_cold():
		power = 0.12
	elif is_hauled or _in_puck:
		power = 0.35
	control = move_toward(control, power, dt * (6.0 if power < control else 1.6))
	var diving := mind == Mind.SWOOP or mind == Mind.RAKE or (mind == Mind.AWAY and since < 1.5)
	_wings_bump((not out_cold() or _thrown > 0.0) and mind != Mind.PERCH and mind != Mind.HOP and (flung or not diving))
	match mind:
		Mind.SPIRAL: _spiral(dt)
		Mind.HOP: _hopping(dt)
		Mind.PERCH: _hold_perch(dt)
		_:
			if out_cold() and not is_hauled:
				_tumble(dt)
			elif _is_exact and open_left <= 0.0:
				_careful = mind == Mind.BOMB
				_thrust(_exact_a + ((_exact_v - core.linear_velocity) * 7.0).limit_length(26.0), dt)
				_turn(dt)
			else:
				_careful = not is_hauled and not out_cold() and _thrown <= 0.0 \
					and not (mind == Mind.TO_PERCH and core.global_position.distance_to(_perch) < 8.0)
				super(dt)
	_is_exact = false
	_careful = false
	if cargo:
		_carry(dt)
	_was = core.linear_velocity


## Limp or folded wings give way to the ground and to rubble instead of being pushed off their
## shoulders, and so do those of a dive: no bird tears its own wing off at a lamp post. What hits
## them still hits them.
func _wings_bump(on: bool) -> void:
	if on == _bump:
		return
	_bump = on
	for id: StringName in _hands:
		var w := part(id)
		if w and not w.loose:
			w.collision_mask = Layers.ROBOT_MASK if on else 0


## How hard the world pulls on the body: what its speed did in the last step, less what we did.
func _feel_drag(dt: float) -> void:
	var got := (core.linear_velocity - _was) * core.mass / dt
	var ours := _sent + Vector3.DOWN * FALL * core.mass * core.gravity_scale
	_dragged = _dragged.lerp((got - ours).limit_length(40000.0), 0.18)
	_sent = Vector3.ZERO


func _send(force: Vector3) -> void:
	core.apply_central_force(force)
	_sent += force


## Out cold: it falls, thrown about, and rolls over onto its belly where it lands. It lies there
## with its wings out until it comes to: the moment to spike it.
func _tumble(dt: float) -> void:
	var here := core.global_position
	_low = here.y - ground_at(here) < 1.7
	_acc = _acc.lerp(Vector3.ZERO, 0.1)
	if not _low:
		_send(Vector3.UP * lift * WEIGHT * FALL * control * 0.6)
		core.angular_velocity *= 1.0 - 0.6 * dt
		return
	var f := -core.global_basis.z * Vector3(1, 0, 1)
	f = f.normalized() if f.length() > 0.15 else _toward
	_aim_body(Basis.looking_at(f), 4.0, 4.0, 16.0, dt)
	var v := core.linear_velocity
	_send((-Vector3(v.x, 0.0, v.z) * 2.5).limit_length(9.0) * core.mass)


func face(dir: Vector3) -> void:
	super(dir)
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		_toward = dir.normalized()


## The wings carry the bird and its load, with a beat in it: up on the downstroke.
func _thrust(accel: Vector3, dt: float) -> void:
	if _careful:
		accel = _keep_off(accel, dt)
	_acc = _acc.lerp(accel, 1.0 - exp(-7.0 * dt))
	var m := core.mass
	var f := m * (accel + Vector3.UP * FALL)
	if cargo:
		f += Vector3.UP * FALL * cargo.mass + accel * cargo.mass * 0.8
	# It is as strong as what it carries is heavy, or a bird that lifts a car could also fly off with
	# the player on its cable.
	f = f.limit_length((lift * WEIGHT + (cargo.mass * 1.45 if cargo else 0.0)) * FALL * control)
	f += Vector3.UP * (-cos(_beat * TAU) * _x[BEAT] * 5.0 * m * control)
	_send(f)


## Whatever it wants, it does not fly into a wall or a roof by itself: near one it goes only as
## fast as it can still stop. Three feelers a tick: one of eight all round, one of three the way it
## goes (its middle and both wingtips, or the corner of a house slips through between them), and one
## down or down ahead. The Hornet does the same.
func _keep_off(accel: Vector3, dt: float) -> Vector3:
	var me := core.global_position
	var v := core.linear_velocity
	_feeler = (_feeler + 1) % (FEELERS * 3)
	_whisker(_feeler % FEELERS, Vector3.FORWARD.rotated(Vector3.UP, TAU * (_feeler % FEELERS) / FEELERS), me, v)
	var ahead := Vector3(v.x, 0.0, v.z)
	var fast := ahead.length()
	if fast > 2.0:
		ahead /= fast
		var k := _feeler % 3
		_whisker(FEELERS + k, ahead, me + ahead.cross(Vector3.UP) * (k - 1) * (reach + 0.4), v)
	if _feeler % 2 == 0:
		_whisker(FEELERS + 3, Vector3.DOWN, me, v)
	else:
		# Where it will be in a third of a second: the edge of a roof comes up from below.
		_whisker(FEELERS + 4, Vector3.DOWN, me + ahead * fast * 0.35, v)
	for k in FEELERS + 5:
		if _space[k] == INF:
			continue
		var way := _ways[k]
		var toward := v.dot(way)
		_space[k] -= toward * dt
		var left := _space[k] - (UNDER if k > FEELERS + 2 else reach + 0.8)
		var may := sqrt(16.0 * left) if left > 0.0 else left * 1.5
		if toward > may:
			accel -= way * (maxf(accel.dot(way), 0.0) + (toward - may) * 4.5)
			if k > FEELERS and k < FEELERS + 3:
				# Only one wing would touch: past it on the other side.
				accel -= way.cross(Vector3.UP) * (k - FEELERS - 1) * 7.0
	return accel


func _whisker(k: int, way: Vector3, from: Vector3, v: Vector3) -> void:
	_ways[k] = way
	var r := Phys.ray(self, from, from + way * (reach + 3.0 + maxf(v.dot(way), 0.0) * 1.2), Layers.WORLD)
	_space[k] = from.distance_to(r.position) if r else INF


## Turns the body: nose along its way or toward what it faces, leaning into turns, nose up when it
## hangs in the air and down in a dive.
func _turn(dt: float) -> void:
	var v := core.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	var s := flat.length()
	var f := _toward
	if s > 3.0 and mind != Mind.REAR_UP:
		f = f.slerp(flat / s, clampf((s - 3.0) / 5.0, 0.0, 0.85)).normalized() if f.dot(flat) > -0.98 * s else flat / s
	var up_angle := atan2(v.y, maxf(s, 2.5))
	var nose := clampf(up_angle * 0.75, -1.15, 0.6) + clampf((7.0 - s) / 7.0, 0.0, 1.0) * 0.42
	# Never straight up like a rocket, and flatter still with something in its claws.
	nose = minf(nose, 0.42 if cargo else 0.62) + _nose
	# The strike: it sits up in the air and throws its legs forward.
	if mind == Mind.SWOOP and is_instance_valid(loot) and core.global_position.distance_to(loot.global_position) < 7.5:
		nose = 0.40
	elif mind == Mind.RAKE and is_instance_valid(target) and core.global_position.distance_to(target.global_position) < 11.0:
		nose = 0.34
	var right := f.cross(Vector3.UP).normalized()
	var lean := clampf(_acc.dot(right) / FALL * 1.15, -1.1, 1.1) * clampf(s / 6.0, 0.15, 1.0) + _roll_extra
	var fwd := f.rotated(right, nose)
	var up := right.cross(fwd).rotated(fwd, lean)
	_aim_body(Basis.looking_at(fwd, up), 5.5, 7.0, 38.0 * control, dt)


## Turns the body to `to` with a limited grip, so a pull from outside still swings it round.
func _aim_body(to: Basis, stiff: float, fastest: float, grip: float, dt: float) -> void:
	var q := (to.get_rotation_quaternion() * core.global_basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var angle := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	var want := Vector3.ZERO
	if angle > 0.001:
		want = Vector3(q.x, q.y, q.z).normalized() * minf(angle * stiff, fastest)
	core.angular_velocity += (want - core.angular_velocity).limit_length(grip * dt)


func _hold_perch(dt: float) -> void:
	var to := _perch + Vector3.UP * STAND - core.global_position
	var want := (to * 7.0).limit_length(4.0)
	core.linear_velocity += (want - core.linear_velocity).limit_length(45.0 * control * dt)
	_send(Vector3.UP * FALL * core.mass * minf(control * 1.4, 1.0))
	_acc = _acc.lerp(Vector3.ZERO, 0.1)
	_aim_body(Basis.looking_at(_perch_dir.rotated(_perch_dir.cross(Vector3.UP).normalized(), 0.30)), 5.0, 4.0, 30.0 * control, dt)
	if to.length() > 1.1:
		go(Mind.AWAY)


# --- the cargo -----------------------------------------------------------------------------


## The cargo hangs on the legs: a line of `LEG` metres from the hips that gives a little, and that
## swings but calms down. The bird feels the pull in its middle, with only a little of the turn it
## gives, or a load twice its size would roll it over. Whatever else moves the cargo (a tether,
## the grapple, a wall) shows as `held_back`.
func _carry(dt: float) -> void:
	if not is_instance_valid(cargo) or not cargo.is_inside_tree():
		_blown_up()
		return
	var c := cargo
	_held += dt
	var cv: Vector3 = PhysicsServer3D.body_get_state(c.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var net := (cv - _cargo_was) * c.mass / dt - _cargo_sent - Vector3.DOWN * FALL * c.gravity_scale * c.mass
	held_back = held_back.lerp(net.limit_length(25000.0), 0.15)
	_cargo_was = cv
	var hip := core.global_transform * HIP
	var grip := c.global_transform * _grip
	var com := _middle(c)
	var way := grip - hip
	var far := maxf(way.length(), 0.05)
	var n := way / far
	var rel := cv + c.angular_velocity.cross(grip - com) - core.linear_velocity
	var share := core.mass * c.mass / (core.mass + c.mass)
	# Along the legs: stiff. Across them: only enough to stop the swinging.
	var along := (far - LEG) * 420.0 + rel.dot(n) * 26.0
	var hang := (Vector3.DOWN - core.global_basis.y * 0.6).normalized() * LEG
	var side := (way - hang) - n * n.dot(way - hang)
	var drift := rel - n * rel.dot(n)
	var f := -(n * along + side * 9.0 + drift * 2.4) * share
	f = f.limit_length(lerpf(3500.0, 30000.0 + c.mass * 14.0, clampf((_held - 0.15) / 0.7, 0.0, 1.0)))
	tension = lerpf(tension, f.length(), 0.3)
	c.apply_force(f, grip - c.global_position)
	# Both feet hold it, a stride apart: it hangs as it stood on the street, and falls flat.
	var tilt := c.global_basis.orthonormalized() * _level
	c.apply_torque((tilt.cross(Vector3.UP) * 9.0 - c.angular_velocity * 3.0).limit_length(6.0) * c.mass * _cargo_size * _cargo_size * 0.2)
	_cargo_sent = f
	_send(-f)
	core.apply_torque((hip - core.global_position).cross(-f).limit_length(2600.0) * 0.12)
	_leg_way = core.global_basis.inverse() * way
	if _held < 0.9 or stun_left > 0.0:
		return
	var back := held_back.length()
	if back > maxf(1300.0, c.mass * 4.0) and (held_back.y < -300.0 or held_back.dot(core.linear_velocity) < 0.0):
		_greed += dt
	else:
		_greed = maxf(_greed - dt * 1.5, 0.0)
	# One jerk does not open its claws: 9 kN have to last a third of a second.
	_strain = _strain + dt if back > TEAR * 0.75 or (tension - c.mass * FALL > TEAR and back > TEAR * 0.3) else maxf(_strain - dt, 0.0)
	if _strain > 0.33 or _greed > STUBBORN:
		_torn_out()


# --- perches -------------------------------------------------------------------------------


## Looks for the edge of a flat top 7 to 26 m over the street, near the player, with a drop on their side.
## One it can fly to in a straight line comes first.
func _find_perch() -> bool:
	var found_one := false
	var space := get_world_3d().direct_space_state
	var mid := target.global_position if is_instance_valid(target) else core.global_position
	for i in 30:
		var a := randf() * TAU
		var d := randf_range(12.0, 38.0) if i < 20 else randf_range(38.0, 60.0)
		var at := mid + Vector3(cos(a), 0.0, sin(a)) * d
		var top := _down(space, at, 90.0)
		if top.is_empty() or top.normal.y < 0.96:
			continue
		# Not under the player when they stand on a roof themselves, and never out of their sight up there.
		var y: float = top.position.y
		if y < 7.0 or y < mid.y - 12.0 or y - mid.y > 26.0:
			continue
		# Walk toward the player until the roof ends.
		var dir := Vector3(-cos(a), 0.0, -sin(a))
		var last: Vector3 = top.position
		var found := false
		for k in range(1, 16):
			var next := _down(space, at + dir * k * 1.6, y + 1.5)
			if next.is_empty() or next.position.y < y - 3.0:
				found = true
				break
			if absf(next.position.y - y) > 0.25:
				break
			last = next.position
		if not found:
			continue
		# Close in on the edge.
		var lo := last
		var hi := last + dir * 1.6
		for k in 4:
			var half := (lo + hi) * 0.5
			var r := _down(space, half, y + 1.5)
			if not r.is_empty() and absf(r.position.y - y) < 0.25:
				lo = half
			else:
				hi = half
		var feet := lo - dir * 0.45
		feet.y = y
		# A parapet along the edge: that is what it sits on.
		var rim := Vector3.ZERO
		var hits := 0
		for k in 8:
			var r := _down(space, lo + dir * (0.05 + k * 0.12), y + 2.5)
			if not r.is_empty() and r.position.y > y + 0.25:
				if hits == 0 or absf(r.position.y - rim.y / hits) < 0.1:
					rim += r.position
					hits += 1
		if hits > 0:
			feet = rim / hits
			y = feet.y
		# Something to stand on right there, and room for the wings as it comes down.
		var under := _down(space, feet, y + 1.5)
		if under.is_empty() or absf(under.position.y - y) > 0.25 \
				or not clear(feet + Vector3.UP * 8.0, feet + Vector3.UP * 0.6) \
				or not Phys.around(self, feet + Vector3.UP * 5.3, reach + 0.1, Layers.WORLD, 1).is_empty():
			continue
		feet.y = under.position.y
		_perch = feet
		_perch_dir = dir
		if clear(core.global_position, feet + Vector3.UP * 4.0):
			return true
		found_one = true
	return found_one


func _down(space: PhysicsDirectSpaceState3D, at: Vector3, from: float) -> Dictionary:
	var a := Vector3(at.x, from, at.z)
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, Vector3(at.x, -1.0, at.z), Layers.WORLD))


# --- hurt ----------------------------------------------------------------------------------


## Something threw it out of step: whatever it was about to do is off, and what it carries goes.
func _on_opened(_why: StringName, _seconds: float) -> void:
	if cargo:
		_drop(Vector3.ZERO)
	if mind in [Mind.LINE_UP, Mind.SWOOP, Mind.LIFT, Mind.CARRY, Mind.BOMB, Mind.REAR_UP, Mind.RAKE]:
		go(Mind.AWAY)


func _part_hurt(p: RobotPart, hit: Hit) -> float:
	if dead:
		return 0.0
	if hit.kind == Hit.BLAST:
		return _blasted(hit)
	if p != core and Engine.get_physics_frames() < _spared:
		return 0.0    # one crash, one wing
	if hit.kind == Hit.CRUSH and flung:
		hit.amount = minf(hit.amount, max_hull * CRASH_MOST / (core.armor if p == core else p.weak_scale))
	var points := hit.amount
	if is_open() and hit.by_player() and hit.kind in [Hit.PILE, Hit.SPIKE] and (hit.heavy or points >= HEAVY_BLOW):
		# The blow it was opened for. One is not the end of a whole bird.
		hit.heavy = true
		hit.amount = minf(points, max_hull * OPEN_MOST / OPEN_HEAVY)
	# The cell in the belly shows only while the doors are open.
	var cell := core.global_transform * Vector3(0.0, -0.52, -0.2)
	var lost := 0.0
	if p == core and _x[DOORS] > 0.6 and hit.at.distance_to(cell) < 0.8:
		p.weak = true
		p.weak_scale = 1.8
		lost = super(p, hit)
		p.weak = false
	else:
		if p.hp <= hit.amount and _holds(p):
			p.hp = hit.amount + 1.0
		lost = super(p, hit)
	if dead or hit.in_opening:
		return lost
	if points >= 45.0:
		stun(0.5)
	if points >= 12.0 and hit.by_player() and mind < Mind.SPIRAL:
		# Hit with its claws full it fumbles what it holds; hit on its perch it falls off.
		if cargo:
			open_up(1.6, &"jam")
		elif mind == Mind.PERCH or mind == Mind.TO_PERCH:
			open_up(1.3, &"down")
	elif cargo and points >= 60.0:
		_drop(Vector3.ZERO)
		if mind < Mind.SPIRAL:
			go(Mind.AWAY)
	elif mind == Mind.PERCH or mind == Mind.TO_PERCH:
		go(Mind.AWAY)
	return lost


## A blast reaches the body and both wings in one tick: only the hardest of them counts. When it
## goes off in its claws, the bird takes all of it and more.
func _blasted(hit: Hit) -> float:
	var tick := Engine.get_physics_frames()
	if tick != _blast_tick:
		_blast_tick = tick
		_blast_most = 0.0
	var points := hit.amount
	var claws := core.global_transform * CLAW
	var in_claws := (cargo != null or tick - _lost_tick <= 1) and hit.at.distance_to(claws) < 2.6
	if in_claws or _blast_claws == tick:
		_blast_claws = tick
		points = minf(points * 1.7, max_hull * 0.86)
	else:
		points *= core.armor
	var more := points - _blast_most
	if more <= 0.0:
		return 0.0
	_blast_most = points
	core.push(hit.dir * hit.push * 0.7, hit.at)
	_drop(Vector3.ZERO)
	stun(hit.stun)
	if _in_puck or _thrown > 1.3:
		open_up(1.8, &"dazed")        # greedy, and the puck was flipped under its beak
	var lost := _lose(more, Hit.BLAST, hit.at, hit.dir, hit.by)
	if not dead:
		if points > 40.0:
			stun(1.0 + points * 0.01)
			core.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * points * 0.05
		if mind < Mind.SPIRAL:
			go(Mind.AWAY)
	return lost


## The grapple swings it: that is worth more to it than any loot.
func hauled(on: bool) -> void:
	super(on)
	if on:
		_drop(Vector3.ZERO)
		call_out(1.5)
	elif not dead:
		_thrown = 1.4
		if mind < Mind.SPIRAL:
			go(Mind.AWAY)


## In the puck's lump it beats about but cannot steer; when that lets go or flips it is thrown.
func caught_by_puck(on: bool) -> void:
	super(on)
	_in_puck = on
	if not on:
		_thrown = 1.4


func _hooked(_part: RobotPart, _by: Node, _kind: StringName) -> void:
	call_out(1.2)


## A Resonator shakes its claws open, wears it down and cracks a wing. One fork is one opening: as
## long as it is shaken it is not in step.
func _shaken(p: RobotPart, at: Vector3, power: float, dt: float) -> void:
	_stood = 0.0
	if p.hp <= power * 45.0 * dt and _holds(p):
		p.hp = power * 45.0 * dt + 1.0
	super(p, at, power, dt)
	if p != core or dead:
		return
	hull = maxf(hull - power * 10.0 * dt, minf(hull, hull_floor))
	if power > 0.6:
		_drop(Vector3.ZERO)
	if hull <= 0.0:
		die(Hit.make(Hit.SHAKE, 1.0, at))


## A wing comes off when somebody pulls at it, or when the bird is thrown against something; never
## because it brushed a parked car by itself.
func _part_torn(p: RobotPart) -> void:
	if Engine.get_physics_frames() >= _spared and (flung or is_hooked(p) or is_hooked(core)) and not _holds(p):
		super(p)


## A wing takes two: the first hard blow or pull cracks it. Only when the bird has caught itself again
## does the next one take it off, and never both of them in one go.
func _holds(p: RobotPart) -> bool:
	if p == core or _lost_in < _times and _cracked.get(p.id, _times) < _times:
		return false
	if not _cracked.has(p.id):
		_cracked[p.id] = _times
		p.set_scorch(1.0)
		Fx.play(&"robot_stagger", p.global_position, 0.7)
		call_out(0.8)
	return true


func _on_broken(p: RobotPart) -> void:
	p.mass = p.get_meta(&"loose_mass", p.mass)
	p.collision_mask = Layers.ROBOT_MASK
	if _hands.has(p.id):
		_hands[p.id].disabled = false
	if p.id != &"wing_l" and p.id != &"wing_r" or dead:
		return
	wings -= 1
	_lost_in = _times
	_wing_side = -1.0 if p.id == &"wing_r" else 1.0
	_drop(Vector3.ZERO)
	call_out(1.5)
	if wings <= 0:
		die.call_deferred()
		return
	hull = minf(hull, max_hull / 3.0)
	_spared = Engine.get_physics_frames() + 90
	go(Mind.SPIRAL)


## One wing: it goes round and down like a leaf.
func _spiral(dt: float) -> void:
	var here := core.global_position
	var h := here.y - ground_at(here)
	var v := core.linear_velocity
	var f := -core.global_basis.z * Vector3(1, 0, 1)
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	var sink := -7.0 if h > 5.0 else -4.0
	var want := f * 5.0 + Vector3.UP * sink
	_send((((want - v) * 2.5).limit_length(16.0) + Vector3.UP * FALL) * core.mass * control)
	var turned := f.rotated(Vector3.UP, _wing_side * 0.9)
	var fwd := turned.rotated(turned.cross(Vector3.UP).normalized(), -0.35)
	_aim_body(Basis.looking_at(fwd, Vector3.UP.rotated(fwd, -_wing_side * 0.8)), 6.0, 5.0, 40.0 * control, dt)
	since += dt
	if h < STAND + 0.7 or (since > 1.0 and absf(v.y) < 0.6):
		Fx.thud(here + Vector3.DOWN, WEIGHT, absf(v.y))
		stun(0.8)
		go(Mind.HOP)
		_hop = 1.0


## On its legs: it hops after the player and pecks.
func _hopping(dt: float) -> void:
	var here := core.global_position
	var h := here.y - ground_at(here)
	var v := core.linear_velocity
	since += dt
	if h < STAND + 0.12 and v.y < 1.5:
		# Standing: legs like springs.
		var up := clampf((STAND - h) * 220.0 - v.y * 22.0 + FALL, 0.0, 70.0)
		_send(Vector3.UP * up * core.mass)
		var stop := -Vector3(v.x, 0.0, v.z) * 7.0
		_send(stop.limit_length(18.0) * core.mass)
	var to := aim_point() - here if is_instance_valid(target) else Vector3.FORWARD
	to.y = 0.0
	var far := to.length()
	var dir := to / far if far > 0.1 else -core.global_basis.z
	_look = dir + Vector3.DOWN * 0.15
	_aim_body(Basis.looking_at(dir.rotated(dir.cross(Vector3.UP).normalized(), 0.18)), 6.0, 5.0, 40.0 * (0.2 if stun_left > 0.0 else 1.0), dt)
	if stun_left > 0.0:
		return
	_hop -= dt
	if _peck >= 0.0:
		# The beak goes up, waits, and comes down.
		_peck += dt
		if _peck > 0.7:
			_peck = -1.0
			_hop = 1.4
			if far < 3.4:
				hurt_target(BEAK, Hit.SLAM, aim_point(), dir, 500.0)
				Fx.hit(aim_point(), -dir, 0.6, &"metal")
	elif _hop <= 0.0 and (h < STAND + 0.25 or v.length() < 0.4):
		if far < 2.7 and far > 1.3 and h < STAND + 0.25:
			_peck = 0.0
			call_out(0.8)
		else:
			# Hop to the player; off again when it has landed on somebody's head.
			_hop = randf_range(0.7, 1.2)
			var s := minf(far, 4.2) if far > 1.3 else -3.5
			core.apply_central_impulse((dir.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * s + Vector3.UP * 4.4) * core.mass)


func _die(hit: Hit) -> void:
	_drop(Vector3.ZERO)
	if is_instance_valid(_ring):
		_ring.done()
	if _loop:
		_loop.stop()
	call_out(1.5)
	super(hit)


func weak_points() -> Array[Vector3]:
	var out := super()
	if _x[DOORS] > 0.6 and is_instance_valid(core):
		out.append(core.global_transform * Vector3(0.0, -0.52, -0.2))
	return out


# --- how it looks --------------------------------------------------------------------------


## Works out the posture for what it is doing, lets every joint follow on its spring, and sets the
## pieces and the wings.
func _pose(dt: float) -> void:
	_posture(dt)
	for i in SPRINGS:
		var w := TAU * QUICK[i]
		_v[i] += (w * w * (_want[i] - _x[i]) - 2.0 * DAMP[i] * w * _v[i]) * dt
		_x[i] += _v[i] * dt
	_beat = fposmod(_beat + _rate * dt, 1.0)
	var a := _beat * TAU
	var s := sin(a)
	var c := cos(a)
	var beat := _x[BEAT]
	for side: float in [1.0, -1.0]:
		var w := part(&"wing_r" if side > 0.0 else &"wing_l")
		if w == null or w.loose:
			continue
		# With one wing it beats about for nothing.
		var up := _x[DIHEDRAL] + beat * s
		var sweep := _x[SWEEP] + beat * 0.16 * c
		var twist := _x[TWIST] + beat * 0.42 * c
		w.goal = core.goal * Transform3D(Basis(Vector3.UP, -side * sweep) * Basis(Vector3.BACK, side * up) * Basis(Vector3.RIGHT, twist), w.rest.origin)
		var tip := _m[&"Tip_R" if side > 0.0 else &"Tip_L"]
		var hang := _x[HANG] - beat * 0.62 * c
		var fold := _x[SWEEP_TIP] + beat * 0.55 * maxf(c, 0.0)
		tip.transform = Transform3D(Basis(Vector3.UP, -side * fold) * Basis(Vector3.BACK, side * hang) * Basis(Vector3.RIGHT, twist * 0.5), tip.get_meta(&"hinge"))
		# A folded wing has no hand sticking out into the air.
		var folded := _x[SWEEP] > 0.85
		if _hands[w.id].disabled != folded:
			_hands[w.id].disabled = folded
	_turn_piece(&"Tail_1", Basis(Vector3.UP, _x[TAIL_SIDE] * 0.8) * Basis(Vector3.RIGHT, _x[TAIL_UP]))
	_turn_piece(&"Tail_R", Basis(Vector3.UP, _x[TAIL_SIDE] + _x[FAN]) * Basis(Vector3.RIGHT, _x[TAIL_UP] * 0.9) * Basis(Vector3.BACK, -_x[FAN] * 0.5))
	_turn_piece(&"Tail_L", Basis(Vector3.UP, _x[TAIL_SIDE] - _x[FAN]) * Basis(Vector3.RIGHT, _x[TAIL_UP] * 0.9) * Basis(Vector3.BACK, _x[FAN] * 0.5))
	_turn_piece(&"Head", Basis(Vector3.UP, _x[LOOK_SIDE]) * Basis(Vector3.RIGHT, _x[LOOK_UP]) * Basis(Vector3.BACK, _x[LOOK_ROLL]))
	_turn_piece(&"Jaw", Basis(Vector3.RIGHT, -_x[JAW]))
	_turn_piece(&"Door_R", Basis(Vector3.BACK, _x[DOORS] * 1.5))
	_turn_piece(&"Door_L", Basis(Vector3.BACK, -_x[DOORS] * 1.5))
	var kick := sin(a + 0.8) * beat * 0.10
	for side: float in [1.0, -1.0]:
		var r := side > 0.0
		_turn_piece(&"Leg_R" if r else &"Leg_L", Basis(Vector3.BACK, _x[LEAN] + side * 0.06) * Basis(Vector3.RIGHT, _x[THIGH] + kick))
		_turn_piece(&"Claw_R" if r else &"Claw_L", Basis(Vector3.RIGHT, _x[SHIN]))
		_turn_piece(&"Toes_R" if r else &"Toes_L", Basis(Vector3.RIGHT, _x[TOES]))
		_turn_piece(&"Thumb_R" if r else &"Thumb_L", Basis(Vector3.RIGHT, -_x[TOES]))
	if _loop:
		_loop.set(&"level", clampf(_effort, 0.05, 1.0))


func _turn_piece(piece: StringName, turn: Basis) -> void:
	var p := _m[piece]
	p.transform = Transform3D(turn, p.get_meta(&"hinge"))


func _posture(dt: float) -> void:
	var v := core.linear_velocity
	var s := v.length()
	var flat := Vector2(v.x, v.z).length()
	var need := clampf((_acc.y + 3.0) / 12.0 + _load() * 0.75 + clampf((6.0 - flat) / 9.0, 0.0, 0.6), 0.0, 1.4)
	var wild := stun_left > 0.0 or is_hauled or _in_puck or _greed > 0.1 or _dragged.length() > 1800.0 or is_open()
	_calling = maxf(_calling - dt, 0.0)
	# Flying: beats when it needs lift, holds still and glides when it does not.
	var beat := clampf(need * 0.62, 0.0, 0.80)
	if beat < 0.42 and fposmod(Engine.get_physics_frames() / 60.0 + _angle, 2.6) < 1.5:
		# A magpie travels in bursts: a few beats, then a glide.
		beat = maxf(beat, 0.42)
	elif beat < 0.14:
		beat = 0.03
	var rate := 1.5 + need * 1.5
	_want[DIHEDRAL] = 0.10 + 0.06 * (1.0 - beat)
	_want[SWEEP] = clampf((s - 9.0) * 0.022, 0.02, 0.28)
	_want[SWEEP_TIP] = clampf((s - 8.0) * 0.03, 0.0, 0.40)
	_want[TWIST] = 0.05
	_want[HANG] = -0.05 + 0.10 * (1.0 - beat)
	_want[FAN] = clampf((9.0 - flat) * 0.022, 0.0, 0.16)
	_want[TAIL_UP] = clampf(-_acc.y * 0.018 - 0.05, -0.45, 0.35)
	_want[TAIL_SIDE] = clampf(core.angular_velocity.y * 0.16, -0.35, 0.35)
	# Legs trail under the tail.
	_want[THIGH] = -1.15
	_want[SHIN] = -0.75
	_want[TOES] = -0.55
	_want[DOORS] = 0.0
	_want[JAW] = 0.62 if _calling > 0.0 else 0.0
	_want[LEAN] = 0.0
	if cargo:
		# The legs point where the cargo hangs, and stretch when it is held back.
		var straight := clampf((_leg_way.length() - LEG) * 5.0, 0.0, 1.0)
		_want[THIGH] = clampf(atan2(-_leg_way.z, -_leg_way.y), -1.3, 1.3) + 0.18 + 0.15 * straight
		_want[LEAN] = clampf(atan2(_leg_way.x, -_leg_way.y), -1.0, 1.0)
		_want[SHIN] = -0.45 - 0.35 * straight
		_want[TOES] = -0.62
		_want[DOORS] = 1.0
		_want[SWEEP] = 0.05
	match mind:
		Mind.SWOOP:
			var d := core.global_position.distance_to(loot.global_position) if is_instance_valid(loot) else 0.0
			if d > 9.0:
				# The stoop: wings half shut, legs still in.
				beat = 0.02
				_want[SWEEP] = 0.72
				_want[SWEEP_TIP] = 0.55
				_want[DIHEDRAL] = 0.24
				_want[FAN] = 0.0
			else:
				# The brake: wings up and wide, tail fanned, claws out in front.
				beat = 0.22
				_want[DIHEDRAL] = 0.55
				_want[SWEEP] = -0.12
				_want[TWIST] = 0.35
				_want[FAN] = 0.20
				_want[TAIL_UP] = -0.40
			if d < 13.0:
				_want[THIGH] = 1.35
				_want[SHIN] = -0.95
				_want[TOES] = 0.35
		Mind.SNATCH:
			beat = maxf(beat, 0.35)
			_want[THIGH] = 1.35
			_want[SHIN] = -0.95
			_want[TOES] = 0.35
			_want[FAN] = 0.12
		Mind.REAR_UP:
			if since > 99.0:
				rate = 3.2
				beat = 0.72
				_want[DIHEDRAL] = 0.45
				_want[FAN] = 0.22
				_want[THIGH] = 1.05
				_want[SHIN] = -0.55
				_want[TOES] = 0.35
				_want[JAW] = 0.75
		Mind.RAKE:
			beat = 0.05
			_want[SWEEP] = 0.50
			_want[SWEEP_TIP] = 0.35
			_want[DIHEDRAL] = 0.42
			_want[THIGH] = 1.55
			_want[SHIN] = -0.95
			_want[TOES] = 0.42
			_want[JAW] = 0.6
		Mind.TO_PERCH:
			if core.global_position.distance_to(_perch) < 8.0:
				_want[THIGH] = 0.35
				_want[SHIN] = 0.10
				_want[TOES] = 0.20
				_want[DIHEDRAL] = 0.35
				_want[FAN] = 0.2
		Mind.PERCH:
			beat = 0.0
			rate = 0.5
			var breath := sin(since * 2.1) * 0.02
			# Wings laid back over the body like a roof, the hands along the tail.
			_want[DIHEDRAL] = -0.14 + breath
			_want[SWEEP] = 1.26
			_want[SWEEP_TIP] = -0.05
			_want[HANG] = 0.0
			_want[TWIST] = -0.48 - breath
			_want[FAN] = 0.0
			_want[TAIL_UP] = -0.42 - breath
			_want[THIGH] = -0.28
			_want[SHIN] = 0.10
			_want[TOES] = -0.18
		Mind.SPIRAL:
			beat = 0.7
			rate = 3.6
			_want[FAN] = 0.2
		Mind.HOP:
			var up_in_air := core.linear_velocity.y > 0.5
			beat = 0.55 if up_in_air else 0.08
			rate = 4.0
			_want[DIHEDRAL] = 0.35 if up_in_air else -0.05
			_want[SWEEP] = 0.45 if up_in_air else 1.15
			_want[SWEEP_TIP] = 0.1
			_want[TWIST] = 0.0 if up_in_air else -0.42
			_want[HANG] = 0.0
			_want[TAIL_UP] = -0.38
			_want[THIGH] = -0.35 if up_in_air else -0.22
			_want[SHIN] = 0.05
			_want[TOES] = -0.1 if up_in_air else 0.0
	if stun_left > 0.0 and mind < Mind.SPIRAL:
		# Out cold: the wind of the fall holds the wings up, everything hangs.
		beat = 0.14
		rate = 5.0
		_want[DIHEDRAL] = clampf(0.35 - v.y * 0.07, 0.1, 1.1)
		_want[SWEEP] = 0.35
		_want[SWEEP_TIP] = 0.5
		_want[HANG] = 0.45
		_want[THIGH] = 0.25 + 0.3 * sin(since * 7.0)
		_want[SHIN] = 0.2
		_want[TOES] = 0.05
		_want[JAW] = 0.45
		_want[FAN] = 0.14
		if _low:
			# On its belly, wings flat on the ground; a twitch runs through them now and then.
			beat = 0.10 if fmod(since, 0.9) < 0.22 else 0.0
			_want[DIHEDRAL] = -0.06
			_want[SWEEP] = 0.12
			_want[SWEEP_TIP] = 0.15
			_want[HANG] = -0.04
			_want[THIGH] = -1.3
			_want[SHIN] = -0.5
			_want[TOES] = -0.3
			_want[TAIL_UP] = 0.0
	elif wild and mind < Mind.SPIRAL:
		beat = 0.78
		rate = 4.0
		_want[JAW] = 0.5 if fmod(since, 0.5) < 0.25 else 0.1
		_want[FAN] = 0.22
	_want[BEAT] = beat
	_rate = lerpf(_rate, rate, 1.0 - exp(-5.0 * dt))
	_effort = beat * _rate / 2.6
	# The head keeps level and turns to what it looks at.
	var local := core.global_basis.inverse() * _look.normalized() if _look.length_squared() > 0.001 else Vector3.FORWARD
	var side := atan2(-local.x, -local.z)
	var tilt := atan2(local.y, Vector2(local.x, local.z).length())
	if stun_left > 0.0:
		side = sin(since * 9.0) * 0.5
		tilt = -0.5
	_want[LOOK_SIDE] = clampf(side, -1.25, 1.25)
	_want[LOOK_UP] = clampf(tilt, -0.95, 0.65)
	if _peck >= 0.0:
		_want[LOOK_UP] = 0.75 if _peck < 0.52 else -1.3
	var level := core.global_basis.x.y
	_want[LOOK_ROLL] = clampf(-level * 0.8, -0.7, 0.7)
