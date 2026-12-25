class_name Kites
extends Flyer
## Seven small armoured kites on one steel cable. The first finds the way and the others fly its
## trail, like a dragon kite. Every kite is a body of its own, held up by its own thrust, and the
## cables are real: pull one and the rest come after it, hang enough dead weight on the chain and
## it comes down.
##
## It fights in three ways, picked by the place: a RING that tightens round the player, a TRAWL
## that sweeps the street, and a DART in which the last kite dives and sticks in what it hits.
## A red cable is hot: it hurts whoever it touches. If the Rebound Plate takes it, the jolt runs
## back through the whole line.

enum Doing { SOAR, RING, TRAWL, DART, STRAIN, TANGLED, DOWN, LOOSE }

const COUNT := 7
## Metres of cable between two kites, and of trail from one kite's middle to the next: a little less
## than the cable can give, so it hangs loose while nothing pulls.
const LINK := 6.0
const STEP := 7.0
const LEADER := 1.35  ## how much bigger the first one is
const NOSE := Vector3(0, -0.04, -0.93)  ## its tow ring
const TAIL := Vector3(0, -0.005, 0.90)  ## its cable reel
const NOSE_OUT := 0.86  ## metres from its middle to the front of its shape
const G := 12.0

const HP := 40.0
const POWER := 2.05  ## thrust of a kite in its own weights. Three can carry four dead ones no longer.
const CRUISE := 14.0
const HEAT_UP := 0.8  ## seconds a cable glows before it hurts
const TOUCH := 14.0  ## points for touching a hot cable
const TOUCH_WAIT := 0.6
const RING_HURT := 24.0  ## when the ring shuts: it was red for two seconds before that
const JOLT := 25.0  ## points for every kite when the plate sends it back
const SPARK := 12.0  ## points for the neighbours of one that dies
const SHORT := 15.0  ## points a second in a tangle,
const SHORT_MOST := 27.0  ## until its fuse blows: one tangle alone kills nobody who was whole
const GRIP_BURNS := 2.8  ## seconds the palm can hold one: it charges up, and goes off in the hand
const GRIP_HURT := 8.0
const FASTEST := 29.0  ## faster than this the air holds it back hard
const DART_SPEED := 28.0
const DART_HURT := 12.0
const STUCK := 2.6
## One dive, and if you stay near where it stuck the next ones up the cable come down after it, like
## a needle that sews the street: this many in all, all of them stuck when it is over.
const STITCHES := 3
const REAR := 0.7  ## seconds it stares at its mark before it dives
const REAR_NEXT := 0.5
const LINE_SPEED := 18.0  ## the red line comes at you this fast,
const BRAKES := 4.5  ## and needs so many metres to stop
## A cable that got round something and pulls in vain: after this many seconds it goes red, and then
## it saws, so many points at a time to what it lies round, until it is free or gives up.
const SNAGGED := 1.2
const SAW := 34.0
const SAW_EVERY := 12  ## ticks
const SAW_LONG := 2.6
## While they are out of step (`open_up`) a heavy blow at one of them runs down the cable: so many
## points for the next ones, half as many for those after them, and so on.
const OPEN_JOLT := 30.0
const ALONE := 30.0  ## seconds the last two hold out once the cable is off
const TRAIL_GAP := 0.5
const TRAIL_KEEP := 140


## One of the seven.
class Kite extends RobotPart:
	var swarm: Kites
	var place := 0
	var alive := true
	var grown := 1.0
	## Seconds it only drifts.
	var daze := 0.0
	## The player has it: 1 on the grapple, 2 in the palm. Other people's cables are on it, the
	## puck pulls it.
	var hands := 0
	var on_hook: bool:
		get: return hands != 0
	## It is on its way out of the palm: something stronger has the chain now, or it burnt the hand.
	var slips := false
	var charge := 0.0  ## seconds the palm has had it
	var ropes := 0
	var in_puck := false
	## Newtons somebody pulls it with, smoothed; `tug` collects the N s of this tick.
	var pulled := 0.0
	var tug := 0.0
	## Seconds it still sits in the ground or the wall after a dart that missed.
	var stuck := 0.0
	## A rail spike holds it there for good.
	var pinned := false
	var to := Vector3.ZERO  ## where it wants to be
	var to_v := Vector3.ZERO  ## and how fast it should be going there
	var push01 := 1.0  ## share of its thrust it may use now
	var hurry := 5.0  ## how hard it corrects its speed, 1/s
	var looks := Vector3.ZERO  ## which way it faces; zero: where it flies
	var lean := Vector3.ZERO
	var flap_l: MeshInstance3D
	var flap_r: MeshInstance3D
	var shine := 1.0
	var phase := 0.0
	var floor_y := 0.0
	var sink := 0.0  ## metres its nose still goes into what it hit
	var sink_way := Vector3.DOWN
	var lane := 0.0  ## metres it flies higher in the trawl, for what stands in its way
	var shaken := 0.0  ## points a Resonator has worked into it, not yet dealt
	var brake := 0.0  ## seconds it still stops,
	var brakes := 3.6  ## and with how many of its thrusts
	var shorted := 0.0  ## points this tangle has cost it
	var wary := Vector3.ZERO  ## what keeps it off the wall it flies at, m/s2
	# Alone, and the player is behind something, or shut in:
	var blind := 0.0  ## seconds it has not seen him
	var shut := 0.0  ## seconds it has got nowhere
	var perch := Vector3.INF  ## a place it can see him from
	var leg := Vector3.INF  ## the next stretch of the way there
	var tries := 0

	## Its own weight, not the swarm's: the rest comes along on the cable.
	func push_mass() -> float:
		return INF if freeze or slips else mass

	func held() -> bool:
		return on_hook or ropes > 0 or in_puck

	func push(impulse: Vector3, at := Vector3.INF) -> void:
		super(impulse, at)
		tug += impulse.length()

	func tethered(count: int) -> void:
		var more := count > ropes
		ropes = count
		if alive and is_instance_valid(swarm):
			swarm._held(self, more)

	func trip(at: Vector3, dir: Vector3, power: float) -> void:
		if alive and is_instance_valid(swarm):
			swarm._caught_on_cable(self, at, dir, power)

	func stun(seconds: float) -> void:
		daze = maxf(daze, seconds)


var kites: Array[Kite] = []
## cables[i] joins kites[i] and kites[i + 1]; null once it is cut.
var cables: Array[AirCable] = []
var mode := Doing.SOAR
## Seconds since the last change of mode, and of the step within it.
var mode_time := 0.0
var step := 0
var step_time := 0.0
## True: it only flies and never attacks by itself. For the tests and for pictures.
var peaceful := false
## How often a kite scraped something hard enough to feel it. For the tests.
var brushes := 0

var _live: Array[Kite] = []
## The one that finds the way: the first that still flies. `core` is the same, but for the time
## the grapple holds another one: what swings a robot moves its core.
var _first: Kite
var _ball := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _puck: GravityPuck
## Just let go by the grapple: for a moment it still drags the rest behind it.
var _flung: Kite
var _flung_time := 0.0
var _let_fly := false
var _alone := 0.0
var _shy := 0.0  # seconds no palm gets one of them
var _heat := 0.0
var _heat_to := 0.0
var _touch_wait := 0.0
var _robot_wait := 0.0
var _rest := 2.5
var _last := Doing.SOAR
var _attacking := false
var _trail := PackedVector3Array()
var _head := 0
var _way := Vector3.INF
var _way_time := 0.0
var _round := 1.0
var _swung := 0.0
var _tied := 0.0
## A note, a current or a spark is on its way along the cable: it does not start another one.
var _sings := false
var _felt: Kite
var _tangle_wait := 0.0
var _tangle_time := 0.0
var _clock := 0.0
# Ring
var _disc := CylinderShape3D.new()
var _ring_wide := 9.0
var _ring_high := 1.25
var _mid := Vector3.ZERO
var _angle := 0.0
var _spin := 1.0
var _radius := 9.0
# Trawl
var _line_from := Vector3.ZERO
var _line_dir := Vector3.FORWARD
var _line_left := 0.0
var _line_right := 0.0
var _line_flip := 1.0
var _line_run := 0.0
var _line_far := 0.0
var _line_back := false  # it is on its way back
# Dart
var _dart: Kite
var _dart_dir := Vector3.FORWARD
var _dart_at := Vector3.ZERO
var _dart_from := Vector3.ZERO
var _dart_hit := false
var _stitch := 0
# Sawing, for each cable: seconds it has hung on something, and seconds it still goes through walls.
var _snag := PackedFloat32Array()
var _slip := PackedFloat32Array()
## Seconds the first one has pulled in vain, and seconds they still see to getting free, each by
## itself.
var _stopped := 0.0
var _gather := 0.0
var _spark := 0.0  # seconds until the next one, while they are out of step
## Looks in a row that found no way out of where they are, and the answer to that.
var _no_way := 0
var _burst_out := false
## Seconds the player has stood about: somebody who does that is left less time to breathe.
var _idle := 0.0
var _hum: Array = []


func _init() -> void:
	super()
	hud_name = "KITES"
	size = 0.7
	max_hull = HP * (COUNT + 0.5)
	lift = POWER
	agility = 15.0
	climb = 9.0
	reach = 2.0
	lowest = 5.0
	gain = 2.5
	steers_itself = true
	# Seven small ones: no finishing move ends them all at once, and none makes them reel.
	set_meta(&"no_finish", true)
	_query.shape = _ball
	_query.collision_mask = Layers.WORLD | Layers.FIELD


# --- making them -----------------------------------------------------------------------------


func _ready() -> void:
	super()
	# How it deals with what is done to it (robots/react): it flies, and it has no hands. A fork, a
	# spike or a cable stays on. What the chain does about that is its own business (`_strain`).
	react.walks = false
	react.smash = 0.0
	react.arms = 0.0
	react.patience = INF
	react.stumbles = false
	react.falls = false
	react.limps_at = 0.0
	react.fireproof = true
	react.top_speed = CRUISE
	# As big as one kite, however long the chain is just now.
	react._half = Vector3(1.2, 0.35, 0.95) * LEADER
	react._mid = Vector3.ZERO
	react._size = react._half.length()


func _build() -> void:
	# Before anybody else hears of it: which kite it is that touched something.
	touched.connect(func(p: RobotPart, other: Node3D, _j: float, _at: Vector3, _v: float) -> void:
		_felt = p as Kite
		# They know the force field, and it only gets those that are thrown or dragged into it.
		react.conducts = 1.0 if not other.is_in_group(&"field") or _helpless(_felt) else 0.0)
	for i in COUNT:
		_add_kite(i)


## A hook takes one of them, and that one is light, whatever the swarm weighs.
func swings_for() -> float:
	return INF


func _add_kite(i: int) -> void:
	var k := Kite.new()
	k.swarm = self
	k.robot = self
	k.place = i
	k.name = "Kite%d" % (i + 1)
	k.id = StringName(String(k.name))
	k.grown = LEADER if i == 0 else 1.0
	k.mass = 120.0 if i == 0 else 80.0
	k.max_hp = HP * (1.5 if i == 0 else 1.0)
	k.hp = k.max_hp
	k.phase = i * 0.9
	k.weak = true
	k.weak_scale = 1.0
	k.armor = 1.0
	k.breaks = false
	k.touch_min = 1800.0
	k.hold = RobotPart.Hold.FREE
	k.rest = Transform3D(Basis.IDENTITY, Vector3(sin(i * 1.3) * 1.4, i * 0.8, 0.6 + i * 1.6 if i > 0 else 0.0))
	k.set_meta(&"surface", &"robot")
	var looks := AirModel.pieces(&"kite")
	for piece: StringName in looks:
		var m: MeshInstance3D = looks[piece]
		if piece == &"Crest" and i > 0:
			m.free()
			continue
		m.transform = AirModel.at(&"kite", piece).scaled(Vector3.ONE * k.grown)
		if piece == &"Flap_L":
			k.flap_l = m
		elif piece == &"Flap_R":
			k.flap_r = m
		if piece != &"Body":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.add_child(m)
	for s: Array in [[Vector3(0.78, 0.46, 1.66), Vector3(0, 0, 0)], [Vector3(2.3, 0.16, 0.86), Vector3(0, 0, 0.05)]]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = s[0] * k.grown
		c.shape = b
		c.position = s[1] * k.grown
		k.add_child(c)
	k.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	k.center_of_mass = Vector3.ZERO
	var sq := Vector3(2.0, 0.5, 1.6) * k.grown
	k.inertia = Vector3(sq.y * sq.y + sq.z * sq.z, sq.x * sq.x + sq.z * sq.z, sq.x * sq.x + sq.y * sq.y) * k.mass / 12.0
	for other in parts:
		k.add_collision_exception_with(other)
	parts.append(k)
	_by_id[k.id] = k
	mass_total += k.mass
	kites.append(k)
	_live.append(k)
	if i == 0:
		core = k
		_first = k
	# How big it is for a hook: this one alone, not the seven.
	k.set_meta(&"g_radius", 1.15 * k.grown)
	add_child(k)
	k.contact_monitor = true
	k.max_contacts_reported = 3


func _ready_robot() -> void:
	super()
	for i in COUNT - 1:
		var c := AirCable.link(kites[i], kites[i + 1], LINK, TAIL * kites[i].grown, NOSE * kites[i + 1].grown)
		for k in kites:
			c.ignore.append(k.get_rid())
		cables.append(c)
	_snag.resize(COUNT - 1)
	_slip.resize(COUNT - 1)
	_trail.resize(TRAIL_KEEP)
	_refill_trail()
	_way = core.global_position
	_round = 1.0 if randf() < 0.5 else -1.0
	_hum = [Fx.loop(&"kite_loop", kites[0]), Fx.loop(&"kite_loop", kites[COUNT / 2])]


# --- thinking --------------------------------------------------------------------------------


func _brain(dt: float) -> void:
	_clock += dt
	mode_time += dt
	step_time += dt
	_touch_wait -= dt
	_robot_wait -= dt
	_swung = maxf(_swung - dt, 0.0)
	_tied = maxf(_tied - dt, 0.0)
	if _live.is_empty():
		return
	_lay_trail()
	_watch_tangles(dt)
	_charge_up(dt)
	var hold := _someone_held()
	if hold and mode != Doing.TANGLED and mode != Doing.LOOSE:
		if mode != Doing.STRAIN:
			_go(Doing.STRAIN)
	elif _live.size() <= COUNT - 4 and mode in [Doing.SOAR, Doing.STRAIN, Doing.RING, Doing.TRAWL, Doing.DART]:
		_go(Doing.DOWN)
	match mode:
		Doing.SOAR: _soar(dt)
		Doing.RING: _ring(dt)
		Doing.TRAWL: _trawl(dt)
		Doing.DART: _dive(dt)
		Doing.STRAIN: _strain(hold)
		Doing.TANGLED: _tangled(dt)
		Doing.DOWN: _down()
		Doing.LOOSE: _loose(dt)
	_heat = move_toward(_heat, _heat_to, dt * (1.4 if _heat_to > _heat else 3.0))
	var hot := _heat
	for i in cables.size():
		if cables[i]:
			cables[i].heat = maxf(_heat, _saw(i, dt))
			hot = maxf(hot, cables[i].heat)
	_idle = clampf(_idle + (dt if target_velocity().length() < 2.5 else -2.0 * dt), 0.0, 4.0)
	if hot > 0.6:
		_burn_what_touches()


func _go(to: Doing) -> void:
	if _attacking and (to == Doing.SOAR or to == Doing.STRAIN or to == Doing.TANGLED):
		_attacking = false
		attack_over()
		_rest = lerpf(randf_range(2.6, 4.2), randf_range(0.7, 1.3), _idle / 4.0)
	if to == Doing.SOAR and mode != Doing.SOAR:
		_refill_trail()
		_way_time = 0.0
	if mode == Doing.DART and to != Doing.STRAIN:
		for k in _live:
			if k.stuck > 0.0 and not k.pinned:
				_pull_out(k)
	mode = to
	mode_time = 0.0
	step = 0
	step_time = 0.0
	_heat_to = 0.0
	for k in _live:
		k.push01 = 1.0
		k.hurry = 5.0
		k.looks = Vector3.ZERO


func _next() -> void:
	step += 1
	step_time = 0.0


func _leader() -> Kite:
	return _first


## Round the player, high enough to be out of reach, until it is its turn.
func _soar(dt: float) -> void:
	var lead_kite := _leader()
	if _gather > 0.0:
		_sort_out(dt)
		return
	_way_time -= dt
	if _way_time <= 0.0 or lead_kite.global_position.distance_to(_way) < 5.0:
		_pick_way()
	fly_to(_way, CRUISE, 3.0)
	_follow_trail(CRUISE)
	if sight:
		alert = true
	_rest -= dt
	if _rest <= 0.0 and not peaceful and target and alert and lead_kite.global_position.distance_to(aim_point()) < 60.0:
		if may_attack():
			_attacking = true
			_choose()
		else:
			_rest = 0.6


## The chain lies round houses and through windows: now nobody follows anybody. Each goes up, or out
## to where there is room, until they are over the roofs again. One behind a pane or a thin wall
## beats against it like a wasp, and goes through.
func _sort_out(dt: float) -> void:
	_gather -= dt
	var over := Vector3.ZERO
	for k in _live:
		over += k.global_position / _live.size()
	over.y = maxf(over.y, _first.global_position.y) + 14.0
	var tick := Engine.get_physics_frames()
	for k in _live:
		var at := k.global_position
		if _burst_out:
			var off := (aim_point() if target else _mid) - at
			off.y = clampf(off.y, -2.0, 2.0)
			k.leg = at + off.normalized() * 6.0
		elif k.leg == Vector3.INF or at.distance_to(k.leg) < 2.0 or (tick + k.place * 5) % 40 == 0:
			k.leg = _next_leg(at, Vector3(lerpf(at.x, over.x, 0.3), over.y, lerpf(at.z, over.z, 0.3)))
		k.to = k.leg
		k.to_v = Vector3.ZERO
		k.hurry = 4.0
		k.push01 = 1.25
		k.looks = Vector3.ZERO
		_beat(k, dt)
	if _gather <= 0.0:
		_burst_out = false
		for k in _live:
			k.leg = Vector3.INF
			k.shut = 0.0
		_refill_trail()
		_way_time = 0.0


## What stands right in front of one that gets nowhere gets a knock, twice a second.
func _beat(k: Kite, dt: float) -> void:
	var way := (k.to - k.global_position).normalized()
	k.shut = k.shut + dt if k.linear_velocity.dot(way) < 1.2 and not k.held() else 0.0
	if k.shut < 0.5:
		return
	k.shut = 0.0
	_ball.radius = 0.7
	_query.transform.origin = k.global_position + way * 1.2
	_query.motion = Vector3.ZERO
	var on := get_world_3d().direct_space_state.intersect_shape(_query, 1)
	if on.is_empty():
		return
	var at := k.global_position + way * NOSE_OUT * k.grown
	Fx.hit(at, -way, 0.8, on[0].collider)
	Hit.deal(on[0].collider, Hit.make(Hit.CRUSH, 45.0, at, way, self, k))
	k.push(way * -5.0 * k.mass)


func _pick_way() -> void:
	_way_time = 4.0
	var mid := aim_point() if target else _mid
	var from := _first.global_position
	var flat := from - mid
	flat.y = 0.0
	var a := atan2(flat.z, flat.x)
	var up := maxf(mid.y, ground_at(mid) + 1.0)
	for i in 9:
		var on := randf_range(0.6, 1.3) * _round * (1.0 if i < 5 else -1.0)
		var r := randf_range(12.0, 25.0)
		var p := mid + Vector3(cos(a + on) * r, 0.0, sin(a + on) * r)
		p.y = up + randf_range(8.0, 14.0) + (i % 3) * 3.0
		if _room(p, 3.4) and _way_free(from, p, 1.9):
			_way = p
			_no_way = 0
			if i >= 5:
				_round = -_round
			return
	# Shut in: up and out. And when that leads nowhere either, straight at him through the wall.
	_way = from + Vector3.UP * 12.0
	_way_time = 1.5
	_no_way += 1
	if _no_way >= 3:
		_no_way = 0
		_gather = 3.0
		_burst_out = true


## True when no building is within `free` metres of a place.
func _room(at: Vector3, free: float) -> bool:
	_ball.radius = free
	_query.transform.origin = at
	_query.motion = Vector3.ZERO
	return get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


## True when a ball that thick can go straight from one place to the other.
func _way_free(from: Vector3, to: Vector3, thick: float) -> bool:
	return _far(from, to, thick) >= 1.0


## The share of the way it can go.
func _far(from: Vector3, to: Vector3, thick: float) -> float:
	_ball.radius = thick
	_query.transform.origin = from
	_query.motion = to - from
	var far := get_world_3d().direct_space_state.cast_motion(_query)
	return 1.0 if far.is_empty() else far[1]


## Looks at the room there is and picks what fits.
func _choose() -> void:
	var here := aim_point()
	var floor_y := ground_at(here)
	var low := here.y - floor_y < 5.0
	var room := PackedFloat32Array()
	var least := 99.0
	for i in 8:
		var d := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
		var hit := Phys.ray(self, here, here + d * 45.0, Layers.WORLD | Layers.FIELD)
		var far: float = here.distance_to(hit.position) if hit else 45.0
		room.append(far)
		least = minf(least, far)
	var can: Array[Doing] = []
	if _live.size() >= 4 and low:
		if least >= 7.0 and _ring_fits(here, floor_y):
			can.append_array([Doing.RING, Doing.RING])
		if _find_street(here, floor_y, room):
			can.append_array([Doing.TRAWL, Doing.TRAWL])
	can.append(Doing.DART)
	var others := can.filter(func(m: Doing) -> bool: return m != _last)
	var pick: Doing = (others if others else can).pick_random()
	attack(pick)


## Starts an attack. The tests and free play use it too.
func attack(what: Doing) -> void:
	_last = what
	_go(what)
	var here := aim_point()
	if what == Doing.RING:
		_mid = Vector3(here.x, ground_at(here), here.z)
		_ring_fits(here, _mid.y)
		_radius = _ring_wide
	elif what == Doing.TRAWL and _line_far <= 0.0:
		var room := PackedFloat32Array()
		for i in 8:
			var d := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
			var hit := Phys.ray(self, here, here + d * 45.0, Layers.WORLD | Layers.FIELD)
			room.append(here.distance_to(hit.position) if hit else 45.0)
		if not _find_street(here, ground_at(here), room):
			_go(Doing.SOAR)
	elif what == Doing.DART:
		_dart = _live[-1]
		_dart_hit = false
		_stitch = 0


## The grapple or the puck has one, or a cable that somebody tied to it pulls hard. A cable that
## hangs slack is something to live with: they attack as far as the leash lets them.
func _someone_held() -> bool:
	for k in _live:
		if (k.on_hook and not k.slips) or k.in_puck:
			return true
		if k.ropes > 0 and k.pulled > 1200.0:
			_tied = maxf(_tied, 0.7)
	return _tied > 0.0


func _held(k: Kite, on: bool) -> void:
	if on:
		_swung = 3.0
		open_up(2.2, &"tied")
		if k.ropes > 0:
			_tied = 2.5
		_heat_to = 0.0
		if k.stuck > 0.0 and not k.pinned:
			_pull_out(k)


const HANDS: Dictionary[StringName, int] = {&"grapple": 1, &"palm": 2}


## The grapple, the puck and the palm take hold of a robot, and say of which part.
func _hooked(p: RobotPart, _by: Node, kind: StringName) -> void:
	var k := p as Kite
	if k == null or not k.alive or not HANDS.has(kind):
		return  # `tethered`, `_look_for_puck` and `_shaken` see to the rest
	k.hands |= HANDS[kind]
	_let_fly = false
	# What the player holds is moved by the robot's core, and there is only one of those: the hand
	# that came last has the chain.
	core = k
	for o: Variant in kites:
		if is_instance_valid(o) and o != k:
			o.set_meta(&"no_palm", true)
			o.slips = o.on_hook
	# The grapple is stronger than all of them: where this one goes, the chain goes.
	k.set_meta(&"rope_mass", k.mass * 9.0)
	_held(k, true)


func _unhooked(p: RobotPart, _by: Node, kind: StringName) -> void:
	var k := p as Kite
	if k and HANDS.has(kind):
		k.hands &= ~HANDS[kind]
		k.slips = false
		for o: Variant in kites:
			if is_instance_valid(o) and o.on_hook:
				# From one hand to the other, or only one of two let go.
				if o != k:
					k.remove_meta(&"rope_mass")
				return
		_out_of_hand()
		open_up(1.8, &"tied")
		_flung = k
		_flung_time = 1.9
		if kind == &"palm":
			_let_fly = true  # the palm opens first and throws then: until `_move` this is the core
		else:
			_thrown(k)


## A hand that holds one for long is burnt: it glows brighter and brighter, and then the whole
## chain's charge goes off in the palm. Throw it before that.
func _charge_up(dt: float) -> void:
	if _shy > 0.0:
		_shy -= dt
		if _shy <= 0.0 and not kites.any(func(k: Variant) -> bool: return is_instance_valid(k) and k.on_hook):
			_out_of_hand()
	for k in _live:
		if k.hands != HANDS[&"palm"]:
			if k.charge > 0.0:
				k.charge = 0.0
				k.shine = 1.0
			continue
		var was := k.charge
		k.charge += dt
		k.shine = 1.0 + k.charge * 0.7
		if k.charge > GRIP_BURNS * 0.5 and fmod(k.charge, 0.3) < fmod(was, 0.3):
			Fx.play(&"kite_zap", k.global_position, 0.15 + 0.12 * k.charge)
		if was < GRIP_BURNS and k.charge >= GRIP_BURNS:
			Fx.play(&"kite_zap", k.global_position, 1.4)
			hurt_target(GRIP_HURT, Hit.SHOCK, k.global_position, Vector3.UP, 500.0)
			_shy = 2.5
			k.slips = true


## Out of the player's hands. If it was thrown the chain goes after it: the ones next to it are
## helpless, the others pull up.
func _thrown(k: Kite) -> void:
	_let_fly = false
	if is_instance_valid(_first):
		core = _first
	var v: Vector3 = PhysicsServer3D.body_get_state(k.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	if v.length() < 14.0:
		_flung_time = 0.0
		k.remove_meta(&"rope_mass")
		return
	for o: Variant in kites:
		if not is_instance_valid(o) or o.freeze:
			continue
		var far := absi(o.place - k.place)
		o.daze = maxf(o.daze, 1.8 if far == 0 else (1.4 if far == 1 else 0.4))
		if far > 0:
			o.push((v - o.linear_velocity) * o.mass * pow(0.93, far))
		if far > 1:
			o.brake = 1.4
			o.brakes = 1.7


func _out_of_hand() -> void:
	for o: Variant in kites:
		if is_instance_valid(o):
			o.slips = false
			if _shy > 0.0:
				o.set_meta(&"no_palm", true)
			else:
				o.remove_meta(&"no_palm")


## It flew into a cable that somebody strung across its way.
func _caught_on_cable(k: Kite, at: Vector3, dir: Vector3, power: float) -> void:
	k.stun(0.5 + power)
	_swung = 3.0
	open_up(1.6, &"trip")
	Fx.play(&"kite_snag", at, 1.0, dir)
	_part_hurt(k, Hit.make(Hit.TEAR, 10.0 + 26.0 * power, at, dir, Game.exo))


## A gravity puck moves a robot by its core, once, however many parts it has, and leaves the robot
## it sits on alone. Each of these is a body of its own, so the swarm asks for the puck itself.
func _look_for_puck() -> void:
	var belt := get_tree().get_first_node_in_group(&"gadget_belt")
	var p: GravityPuck = belt.get(&"puck") as GravityPuck if belt else null
	var on := p != null and p.state == GravityPuck.Is.PULL
	if on:
		_puck = p
	elif _puck:
		var flipped: bool = is_instance_valid(_puck) and _puck.left > 0.05
		var mid := _puck.at if is_instance_valid(_puck) else Vector3.ZERO
		_puck = null
		for k: Kite in _live.duplicate():
			if flipped and k.in_puck and k != core and k.alive:
				# It blows them apart; the core got its share from the puck.
				var out := k.global_position - mid
				var near := clampf(1.15 - out.length() / GravityPuck.BLOW, 0.0, 1.0)
				k.push((out.normalized() + Vector3.UP * 0.22) * 30.0 * near * k.mass)
				_part_hurt(k, Hit.make(Hit.BLAST, 24.0 * near, k.global_position, out, p.exo if p else null))
			k.in_puck = false


## The pull of the puck on every kite the puck itself does not move.
func _feel_puck(dt: float) -> void:
	var host := GadgetKit.heart(_puck.grip.body) if _puck.grip and _puck.grip.alive() else null
	var on_us := _puck.grip != null and _puck.grip.alive() and _puck.grip.robot == self
	for k in _live:
		# A knot round the puck, slowly turning: each has a place on a ball.
		var y := 1.0 - (k.place + 0.5) * 2.0 / COUNT
		var round_ := k.place * 2.4 + _clock * 2.6
		var spot := Vector3(cos(round_) * sqrt(1.0 - y * y), y, sin(round_) * sqrt(1.0 - y * y)) * 1.7
		var to := _puck.at + spot - k.global_position
		var far := maxf(to.length(), 0.05)
		var was := k.in_puck
		k.in_puck = k.global_position.distance_to(_puck.at) < GravityPuck.REACH
		if k.in_puck and not was:
			_held(k, true)
		if not k.in_puck or k.freeze or (k == core and not on_us) or (on_us and _puck.grip.body == k):
			continue
		var want := to / far * minf(24.0, 3.2 * far)
		if host is RigidBody3D:
			want += (host as RigidBody3D).linear_velocity
		var a := ((want - k.linear_velocity) * 5.5).limit_length(78.0) * clampf(1.25 - far / GravityPuck.REACH, 0.0, 1.0)
		k.apply_central_impulse(a * k.mass * dt)


# --- ring ------------------------------------------------------------------------------------


## A ring needs a free disc round the player. A narrower one will do, and it can fly a little
## higher, over the wall round a roof.
func _ring_fits(here: Vector3, floor_y: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _disc
	q.collision_mask = Layers.WORLD | Layers.FIELD
	_disc.height = 0.7
	var space := get_world_3d().direct_space_state
	for wide: float in [9.0, 7.5, 6.0]:
		for high: float in [1.25, 1.95]:
			_disc.radius = wide + 1.3
			q.transform.origin = Vector3(here.x, floor_y + high, here.z)
			if space.intersect_shape(q, 1).is_empty():
				_ring_wide = wide
				_ring_high = high
				return true
	_ring_wide = 9.0
	_ring_high = 1.25
	return false


func _ring(dt: float) -> void:
	var lead_kite := _leader()
	var n := _live.size()
	var here := aim_point()
	var feet := Vector3(here.x, maxf(ground_at(here), here.y - 1.4), here.z)
	if step <= 1:
		_mid = _mid.lerp(feet, 1.0 - exp(-4.0 * dt))
	elif step == 2:
		_mid += (feet - _mid).limit_length(2.5 * dt)
	match step:
		0:
			var out := lead_kite.global_position - _mid
			out.y = 0.0
			fly_to(_mid + out.normalized() * 11.0 + Vector3.UP * 3.0, 16.0, 3.0)
			_follow_trail(16.0)
			if out.length() < 15.0 or step_time > 4.0:
				if not clear(lead_kite.global_position, _mid + Vector3.UP * 1.5):
					_go(Doing.SOAR)
					return
				_angle = atan2(out.z, out.x)
				_spin = 1.0 if Vector3.UP.cross(out).dot(lead_kite.linear_velocity) < 0.0 else -1.0
				_radius = _ring_wide
				_next()
			return
		1:
			if (step_time > 1.0 and _ready01(3.5) > 0.7) or step_time > 2.6:
				_next()
				_heat_to = 1.0
				Fx.play(&"kite_zap", _mid + Vector3.UP * 1.5, 0.4)
		2:
			# The wire has to glow for a while before anything closes.
			if step_time > HEAT_UP:
				_radius = lerpf(_ring_wide, 3.2, smoothstep(0.0, 1.0, (step_time - HEAT_UP) / 1.6))
			if step_time > HEAT_UP + 1.6:
				_next()
				Fx.play(&"kite_dive", _mid + Vector3.UP * 1.5, 0.8)
		3:
			# It shuts: every kite flies through to the other side.
			_radius = lerpf(3.2, -5.0, step_time / 0.55)
			if step_time > 0.55:
				_next()
				_heat_to = 0.0
		4:
			# Pulled up inside the room the ring had, then in its own way for a moment.
			for i in n:
				var k := _live[i]
				k.to_v = Vector3.ZERO
				if step_time < 0.6:
					k.push01 = 1.5
					k.hurry = 8.0
					k.to = k.global_position
					continue
				k.push01 = 0.62
				k.hurry = 2.0
				k.to = k.global_position + Vector3(sin(_clock * 2.0 + k.phase), 1.2 + sin(_clock * 3.0 + k.phase * 2.0), cos(_clock * 1.7 + k.phase))
			if step_time > 2.3:
				_go(Doing.SOAR)
			return
	var r := absf(_radius)
	var w := minf(16.0 / maxf(r, 1.0), sqrt(20.0 / maxf(r, 1.5)))
	if step < 3:
		_angle += _spin * w * dt
	var part_angle := minf(2.0 * asin(minf(STEP * 0.97 / (2.0 * maxf(r, 0.5)), 1.0)), 2.2)
	for i in n:
		var k := _live[i]
		var a := _angle - _spin * part_angle * (k.place - lead_kite.place)
		var out := Vector3(cos(a), 0.0, sin(a))
		k.to = _mid + out * _radius + Vector3.UP * (_ring_high + 0.08 * i)
		k.to_v = Vector3(-out.z, 0.0, out.x) * (_spin * w * _radius if step < 3 else 0.0)
		if step == 3:
			k.to_v = out * -14.0
		k.hurry = 9.0
		k.push01 = 1.5
		k.looks = Vector3.ZERO


## Share of the living kites that are where they should be.
func _ready01(slack: float) -> float:
	var n := 0
	for k in _live:
		if k.global_position.distance_to(k.to) < slack:
			n += 1
	return float(n) / maxf(_live.size(), 1)


# --- trawl -----------------------------------------------------------------------------------


## A clear way straight at the player, and how wide the line may be on it: a ball flies down every
## lane of it, from its far end to past the player. The best three of eight ways are looked at.
func _find_street(here: Vector3, floor_y: float, room: PackedFloat32Array) -> bool:
	var me := core.global_position - here
	me.y = 0.0
	me = me.normalized()
	var ways: Array[Vector2] = []
	for i in 8:
		var back := (i + 4) % 8
		if room[i] >= 18.0 and room[back] >= 8.0:
			ways.append(Vector2(minf(room[i], 26.0) + minf(room[back], 16.0) * 0.5 + 10.0 * me.dot(Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))), i))
	ways.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x > q.x)
	for w in ways.slice(0, 3):
		var i := int(w.y)
		var d := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
		var side := Vector3(-d.z, 0.0, d.x)
		var far := minf(room[i] - 3.0, 22.0)
		var out := clampf(room[(i + 4) % 8] - 5.0, 3.0, 11.0)
		var from := Vector3(here.x, floor_y + 2.3, here.z) + d * far
		var run := -d * (far + out)
		var free: Array[float] = [0.0, 0.0]
		if not _way_free(from, from + run, 0.9):
			continue
		for s in 2:
			var to := side * (1.0 if s else -1.0)
			for k in range(1, 7):
				if not _way_free(from + to * 3.0 * k, from + to * 3.0 * k + run, 1.0):
					break
				free[s] = 3.0 * k
		if free[0] + free[1] < 9.0:
			continue
		_line_from = Vector3(here.x, floor_y, here.z) + d * far
		_line_dir = d * -1.0
		# Seen the way it flies, left and right change places.
		_line_left = free[1]
		_line_right = free[0]
		_line_far = far
		_line_run = far + out
		_line_back = false
		return true
	return false


func _trawl(_dt: float) -> void:
	var lead_kite := _leader()
	var side := Vector3(-_line_dir.z, 0.0, _line_dir.x)
	var gone := 0.0
	match step:
		0:
			fly_to(_line_from + Vector3.UP * 7.0, 17.0, 3.0)
			_follow_trail(17.0)
			var off := lead_kite.global_position - _line_from
			off.y = 0.0
			if off.length() < 9.0 or step_time > 4.5:
				if off.length() > 20.0:
					_line_far = 0.0
					_go(Doing.SOAR)
					return
				# The end the leader is nearer to is its end.
				_line_flip = 1.0 if off.dot(side) > 0.0 else -1.0
				_next()
				_lay_lanes(side)
			return
		1:
			if (step_time > 1.2 and _ready01(2.5) > 0.8) or step_time > 2.6:
				_next()
				_heat_to = 1.0
				Fx.play(&"kite_zap", _line_from + Vector3.UP * 2.0, 0.5)
		2:
			if step_time > HEAT_UP:
				_next()
				Fx.play(&"kite_dive", _line_from + Vector3.UP * 2.0, 1.0, _line_dir)
		3:
			gone = LINE_SPEED * step_time
			if gone > _line_run:
				_next()
				_heat_to = 0.0
		4:
			gone = _line_run + BRAKES
			if step_time > 0.35 and step_time < 1.0 and not _line_back and _ready01(3.0) > 0.7 and _still_on_line(side):
				# And back over him.
				_line_from += _line_dir * gone
				_line_dir = -_line_dir
				_line_flip = -_line_flip
				var was := _line_left
				_line_left = _line_right
				_line_right = was
				_line_far = gone - _line_far
				_line_run = minf(gone, _line_far + 12.0)
				_line_back = true
				step = 2
				step_time = 0.0
				_heat_to = 1.0
				return
			if step_time > 1.8:
				_line_far = 0.0
				_go(Doing.SOAR)
				return
	for i in _live.size():
		var k := _live[i]
		var at := _in_line(i)
		var y := at.y + k.lane
		if step == 1:
			y += 1.5
		elif step == 4 and (step_time > 1.0 or _line_back):
			y += 11.0 * (step_time - (0.0 if _line_back else 1.0))
		k.to = _line_from + side * at.x + _line_dir * gone + Vector3.UP * y
		k.to_v = _line_dir * (LINE_SPEED if step == 3 else 0.0)
		k.hurry = 9.0
		k.push01 = 1.6 if step == 3 else 1.25
		k.looks = _line_dir


## The player still stands where the line comes through, so it is worth turning round.
func _still_on_line(side: Vector3) -> bool:
	if not is_instance_valid(target):
		return false
	var off := aim_point() - _line_from
	var along := off.dot(_line_dir)
	var across := off.dot(side)
	return off.y < 7.0 and along > 0.0 and along < _line_run and across > -_line_left - 2.5 and across < _line_right + 2.5


## Where the kite flies in the line: metres to the side and up. Low, high, low: the player goes
## over it in the low places and under it in the high ones.
func _in_line(i: int) -> Vector2:
	var n := _live.size()
	var wide := minf(_line_left + _line_right, STEP * 0.93 * (n - 1))
	var centre := clampf(0.0, -_line_left + wide * 0.5, _line_right - wide * 0.5)
	var gap := wide / maxf(n - 1, 1)
	var rise := clampf(sqrt(maxf(LINK * LINK * 0.92 - gap * gap, 0.0)), 0.0, 2.2)
	return Vector2(centre + _line_flip * (wide * 0.5 - gap * i), 1.25 + (rise if (i + n / 2) % 2 == 1 else 0.0))


## A kite with a car or a low wall in its lane flies that much higher: next to those the line
## has a gap.
func _lay_lanes(side: Vector3) -> void:
	_query.collision_mask = Layers.WORLD | Layers.FIELD | Layers.LOOSE
	for i in _live.size():
		var k := _live[i]
		var at := _in_line(i)
		var from := _line_from + side * at.x + Vector3.UP * at.y
		k.lane = 0.0
		while k.lane < 4.5 and not _way_free(from + Vector3.UP * k.lane, from + Vector3.UP * k.lane + _line_dir * _line_run, 0.75):
			k.lane += 1.3
	_query.collision_mask = Layers.WORLD | Layers.FIELD


# --- the saw ---------------------------------------------------------------------------------


## A cable that lies round a post or a corner and pulls gets them nowhere. After a moment it goes red
## and saws: through posts, glass and walls. What is too strong for that it slips off. Says how hot
## that makes it. Not while the player has one of them: then the wire is cold.
func _saw(i: int, dt: float) -> float:
	var c := cables[i]
	if _slip[i] > 0.0:
		_slip[i] -= dt
		c.wraps = _slip[i] <= 0.0
	var hangs := not c.bends.is_empty() and c.span() > c.length * 0.96 and not mode in [Doing.STRAIN, Doing.TANGLED] \
			and not (c.a as Kite).held() and not (c.b as Kite).held()
	_snag[i] = _snag[i] + dt if hangs else maxf(_snag[i] - dt * 3.0, 0.0)
	var hot := clampf((_snag[i] - SNAGGED) / HEAT_UP, 0.0, 1.0)
	if hot < 1.0:
		return hot
	if _snag[i] - dt < SNAGGED + HEAT_UP:
		open_up(1.6, &"tied")
	if (Engine.get_physics_frames() + i * 2) % SAW_EVERY != 0:
		return hot
	for at in c.bends:
		_ball.radius = 0.35
		_query.transform.origin = at
		_query.motion = Vector3.ZERO
		var on := get_world_3d().direct_space_state.intersect_shape(_query, 2)
		var way := (c.end_a() + c.end_b() - at * 2.0).normalized()
		Fx.play(&"kite_zap", at, 0.6, -way)
		for r in on:
			Hit.deal(r.collider, Hit.make(Hit.TEAR, SAW, at, way, self, self))
	if _snag[i] > SNAGGED + HEAT_UP + SAW_LONG:
		_snag[i] = 0.0
		_slip[i] = 1.4
		c.wraps = false
		c.bends.clear()
	return hot


# --- dart ------------------------------------------------------------------------------------


func _dive(dt: float) -> void:
	if not is_instance_valid(_dart) or not _dart.alive:
		_go(Doing.SOAR)
		return
	var lead_kite := _leader()
	var here := aim_point()
	match step:
		0:
			# Round the player, so that the tail comes by too.
			var out := lead_kite.global_position - here
			out.y = 0.0
			fly_to(here + out.normalized().rotated(Vector3.UP, 0.9 * _round) * 15.0 + Vector3.UP * 9.0, 16.0, 1.0)
			_follow_trail(16.0)
			# Whichever of them hangs right for it: high enough to go in nose first, not to skid.
			for j in range(_live.size() - 1, 0, -1):
				var k := _live[j]
				var far := k.global_position.distance_to(here)
				if far > 8.0 and far < 25.0 and k.global_position.y > here.y + 1.5 + far * 0.2 and not k.held() and k.daze <= 0.0 \
						and _way_free(k.global_position, here + Vector3.UP * 0.8, 0.7):
					_dart = k
					_next()
					_take_aim()
					return
			if step_time > 6.0:
				_go(Doing.SOAR)
			return
		1:
			var back := (_dart.global_position - _dart_at).normalized()
			_rear_up(back)
			# The others draw together behind it, like a snake before it strikes.
			_behind_dart(-back, 3.7, 0.0, 1.5)
			if step_time > (REAR if _stitch == 0 else REAR_NEXT):
				_dart_dir = (_dart_at + Vector3.UP * 0.6 - _dart.global_position).normalized()
				_next()
				Fx.play(&"kite_dive", _dart.global_position, 1.0, _dart_dir)
		2:
			_dart.to = _dart.global_position + _dart_dir * 6.0
			_dart.to_v = _dart_dir * DART_SPEED
			_dart.looks = _dart_dir
			_dart.hurry = 10.0
			_dart.push01 = 4.0
			var gone := DART_SPEED * step_time
			_behind_dart(_dart_dir, minf(3.7 + gone * 0.12, 6.0), DART_SPEED * 0.12, 1.5 * maxf(1.0 - step_time * 2.5, 0.0))
			_dart_flies(dt)
			if step == 2 and step_time > (2.2 if _stitch == 0 else 0.7):
				_next()
		3:
			# Stuck, or on its way up again. The others hang over it on the cable.
			for k in _live:
				if k == _dart or k.stuck > 0.0:
					continue
				var i := absi(k.place - _dart.place)
				var out := signf(k.place - _dart.place) * 1.5 if _dart != _live[-1] else 0.0
				k.to = _dart.global_position + Vector3(sin(_clock * 1.3 + k.phase) * 1.6 + out, STEP * 0.9 * i, cos(_clock * 1.1 + k.phase) * 1.6 - out)
				k.to_v = Vector3.ZERO
				k.hurry = 3.0
				k.push01 = 1.0
			if step_time > 0.12 and step_time < 0.5 and _next_stitch():
				return
			var holds := false
			for k: Kite in _live.duplicate():
				if k.stuck <= 0.0 or k.pinned:
					continue
				k.stuck -= dt
				if k.stuck <= 0.0:
					_pull_out(k)
				else:
					holds = true
			if not holds and step_time > (0.5 if _stitch < STITCHES - 1 else 0.0):
				# Pinned it is held for good: the others fly on, on their leash.
				_go(Doing.SOAR)


## The next one on the cable dives too, when the player is still within its reach of where the last
## one stuck. Never the first: that one leads them out again.
func _next_stitch() -> bool:
	if _stitch >= STITCHES - 1 or _dart.pinned or _dart.held():
		return false
	var here := aim_point()
	if here.distance_to(_dart.global_position) > LINK - 0.4:
		return false
	var next: Kite
	for i: int in [_dart.place - 1, _dart.place + 1]:
		if i < 1 or i >= COUNT or not is_instance_valid(kites[i]):
			continue
		var k := kites[i]
		if k.alive and not k.held() and k.daze <= 0.0 and k.stuck <= 0.0 and _joined(k, _dart) and clear(k.global_position, here):
			next = k
			break
	if next == null:
		return false
	for o in _live:
		if o.stuck > 0.0:
			o.stuck = STUCK + REAR_NEXT + 0.3
	_stitch += 1
	_dart = next
	_dart_hit = false
	step = 1
	step_time = 0.0
	_take_aim()
	return true


## Marks the place it is going to hit. It stops, rises a little and stares at it.
func _take_aim() -> void:
	var from := _dart.global_position
	_dart_at = lead(from, DART_SPEED * 0.8)
	_dart_at.y = ground_at(_dart_at)
	_dart_from = from + Vector3.UP * 2.2 + (from - _dart_at).normalized() * 1.2
	if _stitch > 0:
		# As far as the one before lets it.
		_dart_from = from + (from - _dart_at).normalized() * 0.6
	DangerRing.show_at(_dart_at, 2.2 if _stitch == 0 else 1.7, (REAR if _stitch == 0 else REAR_NEXT) + from.distance_to(_dart_at) / DART_SPEED)
	Fx.play(&"kite_dive", from, 0.6)


func _rear_up(back: Vector3) -> void:
	_dart.shine = 2.5
	_dart.to = _dart_from
	_dart.to_v = Vector3.ZERO
	_dart.looks = -back
	_dart.hurry = 7.0
	_dart.push01 = 2.4


## The others fall in behind the one that dives, `gap` metres from one to the next, like geese; each
## goes `slower` m/s slower than the one before it, so the chain is drawn out like a whip.
func _behind_dart(dir: Vector3, gap: float, slower: float, wave: float) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	for k in _live:
		if k == _dart or k.stuck > 0.0:
			continue
		var i := absi(k.place - _dart.place)
		var out := wave if i % 2 else -wave
		if _dart != _live[-1]:
			out = signf(k.place - _dart.place) * (0.9 + wave) * i
		k.to = _dart.global_position - dir * gap * i + side * out + Vector3.UP * 0.9 * i
		k.to_v = dir * maxf(DART_SPEED - slower * i, 0.0) if slower > 0.0 else Vector3.ZERO
		k.hurry = 7.0
		k.push01 = 2.6
		k.looks = dir


## One tick of a dive: does it hit the player, or stick in the ground or a wall?
func _dart_flies(dt: float) -> void:
	var from := _dart.global_position
	var v := _dart.linear_velocity
	if target and not _dart_hit:
		var here := aim_point()
		var near := Geometry3D.get_closest_points_between_segments(from, from + v * dt, here + Vector3.DOWN * 0.8, here + Vector3.UP * 0.6)
		if near[0].distance_to(near[1]) < 1.35:
			_dart_hit = true
			var got := hurt_target(DART_HURT, Hit.SLAM, near[1], v, _dart.mass * v.length() * 0.5)
			Fx.play(&"robot_hit", near[1], 1.0, -_dart_dir)
			_dart.apply_central_impulse((-_dart_dir * 14.0 + Vector3.UP * 8.0) * _dart.mass)
			if got <= 0.0:
				_dart.stun(1.2)
				_zap(_dart, JOLT, target, Hit.REBOUND)
			_next()
			return
	if v.length() < 9.0 and step_time < 0.35:
		return
	var go := v.normalized()
	var way := go * (v.length() * dt + NOSE_OUT * _dart.grown)
	var own := _own()
	var hit := Phys.ray(self, from - go * 0.4, from + way, Layers.WORLD | Layers.LOOSE, own)
	if not hit and _dart_dir.y < -0.1:
		# Too flat: the belly is down before the nose. It ploughs in all the same.
		hit = Phys.ray(self, from, from + Vector3.DOWN * (0.32 * _dart.grown + maxf(-v.y, 0.0) * dt), Layers.WORLD, own)
		if hit:
			hit.position = from + go * NOSE_OUT * _dart.grown
	if hit:
		var body := hit.collider as Node3D
		if body is RigidBody3D and Phys.mass(body) < 1500.0:
			return
		_stick(_dart, hit.position, go, hit.normal, body)
		# It missed: there it sits, nose down.
		open_up(1.6, &"down")
		_next()


func _own() -> Array[RID]:
	var out: Array[RID] = []
	for k in kites:
		if is_instance_valid(k):
			out.append(k.get_rid())
	return out


func _stick(k: Kite, at: Vector3, dir: Vector3, normal: Vector3, into: Node3D) -> void:
	k.stuck = STUCK
	k.shine = 2.4
	k.linear_velocity = Vector3.ZERO
	k.angular_velocity = Vector3.ZERO
	k.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	k.freeze = true
	# It stops where it would have been anyway, so the cable feels no jump, and digs in from there.
	k.global_position = at - dir * NOSE_OUT * k.grown
	k.sink_way = dir
	k.sink = 0.26 * k.grown
	for o in _live:
		# The rest pull out of the dive.
		o.brake = 0.8
		o.brakes = 3.6
	Fx.play(&"kite_snag", at, 1.0, normal)
	Fx.hit(at, normal, 1.0, into)


func _pull_out(k: Kite) -> void:
	k.stuck = 0.0
	k.shine = 1.0
	if k.pinned or not k.freeze:
		return
	k.freeze = false
	k.sleeping = false
	k.apply_central_impulse((k.global_basis.z * 6.0 + Vector3.UP * 4.0) * k.mass)


# --- held, tangled, alone --------------------------------------------------------------------


## The player has one of them: the wire goes cold and the others pull away.
func _strain(hold: bool) -> void:
	if hold:
		step_time = 0.0
	elif step_time > 1.0:
		_go(Doing.SOAR)
		return
	var from := aim_point() if target else center() + Vector3.DOWN * 10.0
	for k in _live:
		var away := k.global_position - from
		away.y = maxf(away.y, 3.0)
		k.to = k.global_position + away.normalized() * 3.0
		var jerk := 0.65 + 0.35 * sin(_clock * 9.0 + k.phase * 2.1)
		k.to_v = away.normalized() * 5.0 * jerk
		k.hurry = 1.6
		k.push01 = 0.35 if k.held() else 0.52
		k.looks = away


## Three or more on one spot, in the puck or just swung about: the cables short out.
func _watch_tangles(dt: float) -> void:
	_tangle_wait -= dt
	if _tangle_wait > 0.0:
		return
	_tangle_wait = 0.2
	var puck := false
	for k in _live:
		puck = puck or k.in_puck
	if not puck and _swung <= 0.0 and mode != Doing.TANGLED:
		for k in _live:
			k.shorted = maxf(k.shorted - 4.0, 0.0)
		return
	var knot: Array[Kite] = []
	for k in _live:
		var near := 0
		for o in _live:
			if o != k and o.global_position.distance_squared_to(k.global_position) < 3.5 * 3.5:
				near += 1
		if near >= 2:
			knot.append(k)
	if knot.size() < 3:
		if mode == Doing.TANGLED and mode_time > 0.6:
			_go(Doing.STRAIN if _someone_held() else Doing.SOAR)
		return
	if mode != Doing.TANGLED and mode != Doing.LOOSE:
		_go(Doing.TANGLED)
		open_up(2.4, &"tied")
	_tangle_time += 0.2
	Fx.play(&"kite_zap", knot.pick_random().global_position, 0.6)
	for k in knot.duplicate():
		k.daze = maxf(k.daze, 0.35)
		if k.alive and k.shorted < SHORT_MOST:
			k.shorted += SHORT * 0.2
			_zap(k, SHORT * 0.2, target)


func _tangled(_dt: float) -> void:
	# It flickers, and stays under what burns: whoever dragged them together stands next to it.
	_heat = 0.33 + 0.24 * absf(sin(_clock * 23.0)) * absf(sin(_clock * 7.0))
	_heat_to = 0.0
	for k in _live:
		k.to = k.global_position + Vector3.UP
		k.to_v = Vector3.ZERO
		k.push01 = 0.5
	if mode_time > 4.0 and not _someone_held():
		for k in _live:
			k.apply_central_impulse((k.global_position - center()).normalized() * k.mass * 6.0)
		_swung = 0.0
		_go(Doing.SOAR)


## Four of them hang dead on the cable: the rest can only just hold themselves up, and jerk at
## their chain close over the street. Now and then the wire glows once more.
func _down() -> void:
	_heat_to = 1.0 if fmod(mode_time, 3.6) > 2.0 else 0.0
	for k in _live:
		if (Engine.get_physics_frames() + k.place) % 10 == 0 or mode_time < 0.05:
			k.floor_y = ground_at(k.global_position)
		var tug := sin(mode_time * 2.1 + k.phase * 2.0)
		k.to = Vector3(k.global_position.x, k.floor_y + 2.3 + tug * 0.9, k.global_position.z)
		k.to_v = Vector3(sin(mode_time * 0.9 + k.phase), 0.0, cos(mode_time * 1.1 + k.phase)) * 3.0
		k.hurry = 3.0
		k.push01 = 0.8


## The last two let go of the cable and dive by themselves, one after the other.
func _loose(dt: float) -> void:
	var here := aim_point()
	_alone += dt
	if _alone > ALONE - 4.0 and _run_dry():
		return
	if step == 0:
		_dart = _live[int(_clock * 0.37) % _live.size()]
	var i := 0
	for k in _live:
		k.push01 = 1.3
		k.hurry = 3.5
		if k.stuck > 0.0 and not k.pinned:
			k.stuck -= dt
			if k.stuck <= 0.0:
				_pull_out(k)
		if k != _dart or step == 0 or step == 3:
			var a := _clock * 0.75 * _round + i * PI
			k.to = here + Vector3(cos(a) * 15.0, 9.0 + i * 1.5, sin(a) * 15.0)
			k.to_v = Vector3(-sin(a), 0.0, cos(a)) * 11.0 * _round
			k.looks = Vector3.ZERO
			_seek(k, here, dt)
			if k == core:
				fly_to(k.to, 15.0, 1.0)
		i += 1
	if not is_instance_valid(_dart) or not _dart.alive:
		step = 0
		return
	match step:
		0:
			if step_time > 1.6 and not peaceful and _dart.stuck <= 0.0 and not _dart.held() and _dart.global_position.distance_to(here) < 28.0 \
					and clear(_dart.global_position, here) and may_attack():
				_attacking = true
				_dart_hit = false
				_dart.perch = Vector3.INF
				_take_aim()
				_next()
		1:
			_rear_up((_dart.global_position - _dart_at).normalized())
			if step_time > 0.7:
				_dart_dir = (_dart_at + Vector3.UP * 0.6 - _dart.global_position).normalized()
				_next()
		2:
			_dart.to = _dart.global_position + _dart_dir * 6.0
			_dart.to_v = _dart_dir * DART_SPEED
			_dart.looks = _dart_dir
			_dart.hurry = 10.0
			_dart.push01 = 4.0
			_dart_flies(dt)
			if step == 2 and step_time > 1.7:
				_next()
		3:
			_dart.shine = 2.2 if _dart.stuck > 0.0 else 1.0
			if _dart.stuck <= 0.0 or _dart.pinned:
				_attacking = false
				attack_over()
				step = 0
				step_time = 0.0


## Alone it does not wait outside for the player to come out: once it has lost sight of him it
## looks for a place it can see him from, one look a tick, also low through a gate or between two
## floors, and goes there.
func _seek(k: Kite, here: Vector3, dt: float) -> void:
	var at := k.global_position
	k.blind = 0.0 if clear(at, here) else k.blind + dt
	var tick := Engine.get_physics_frames() + k.place
	if k.perch != Vector3.INF:
		if tick % 30 == 0 and not clear(k.perch, here):
			k.perch = Vector3.INF
			k.leg = Vector3.INF
	elif k.blind < 1.0:
		return
	else:
		k.tries += 1
		var a := k.tries * 2.4
		var out: float = [14.0, 9.0, 18.0, 23.0][k.tries % 4]
		var up: float = [8.0, 4.0, 12.0, 1.8, 0.8][k.tries % 5]
		var p := here + Vector3(cos(a) * out, up, sin(a) * out)
		# One it can come down on from above, or go to straight.
		if _room(p, 1.5) and clear(p, here) and (_way_free(p, p + Vector3.UP * 14.0, 0.9) or _way_free(at, p, 0.9)):
			k.perch = p
			k.leg = Vector3.INF
	if k.leg == Vector3.INF or at.distance_to(k.leg) < 2.0 or tick % 45 == 0:
		k.leg = _next_leg(at, k.perch if k.perch != Vector3.INF else here + Vector3.UP * 16.0)
	k.to = k.leg
	k.to_v = Vector3.ZERO


## Straight there, or over it and down, or up, or out to where there is the most room, best under
## open sky.
func _next_leg(from: Vector3, to: Vector3) -> Vector3:
	if _way_free(from, to, 0.9):
		return to
	var over := Vector3(to.x, maxf(from.y, to.y + 3.0), to.z)
	if _way_free(from, over, 0.9) and _way_free(over, to, 0.9):
		return over
	var up := from + Vector3.UP * maxf(to.y - from.y, 0.0) + Vector3.UP * 6.0
	if from.y < to.y + 40.0 and _way_free(from, up, 0.9):
		return up
	var best := from + Vector3.UP
	var most := 0.0
	for i in 8:
		var d := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * 18.0
		var share := _far(from, from + d, 0.9) - 0.06
		var end := from + d * share
		if share > 0.1 and _way_free(end, end + Vector3.UP * 14.0, 0.9):
			share += 1.0
		if share > most:
			most = share
			best = end
	return best


## What they have in their own cells is soon used up: they crackle, and then drop out of the air.
func _run_dry() -> bool:
	for k: Kite in _live.duplicate():
		if k.held() or k.pinned or (k == _dart and step in [1, 2]):
			continue
		k.shine = 0.4 + 0.8 * absf(sin(_clock * 19.0 + k.phase)) * absf(sin(_clock * 5.0))
		if randf() < 0.05:
			Fx.play(&"kite_zap", k.global_position, 0.25)
		if _alone > ALONE:
			_zap(k, k.hp + 1.0, target)
			_alone = ALONE - 2.5
			return dead or _live.is_empty()
	return false


# --- the trail -------------------------------------------------------------------------------


func _lay_trail() -> void:
	var p := _first.global_position
	var last := _trail[_head]
	var d := p - last
	var far := d.length()
	if far > 14.0:
		_refill_trail()
		return
	d = d / maxf(far, 0.001) * TRAIL_GAP
	while far >= TRAIL_GAP:
		far -= TRAIL_GAP
		last += d
		_head = (_head + 1) % TRAIL_KEEP
		_trail[_head] = last


## The place `metres` back along the way the leader came.
func _behind(metres: float) -> Vector3:
	var f := maxf(metres - _trail[_head].distance_to(_first.global_position), 0.0) / TRAIL_GAP
	var i := int(f)
	if i >= TRAIL_KEEP - 2:
		return _trail[(_head + 1) % TRAIL_KEEP]
	return _trail[posmod(_head - i, TRAIL_KEEP)].lerp(_trail[posmod(_head - i - 1, TRAIL_KEEP)], f - i)


## Lays the trail anew through where the kites are now.
func _refill_trail() -> void:
	var way := PackedVector3Array()
	for k in kites:
		if is_instance_valid(k) and k.place >= _leader().place:
			way.append(k.global_position)
	if way.size() < 2:
		way.append(way[0] - _first.global_basis.z * -20.0)
	way.append(way[-1] + (way[-1] - way[-2]).normalized() * 40.0)
	_head = TRAIL_KEEP - 1
	var seg := 0
	var at := way[0]
	for i in TRAIL_KEEP:
		_trail[_head - i] = at
		var left := TRAIL_GAP
		while seg < way.size() - 1:
			var to_next := way[seg + 1] - at
			var l := to_next.length()
			if l > left:
				at += to_next / l * left
				break
			left -= l
			at = way[seg + 1]
			seg += 1


func _follow_trail(speed: float) -> void:
	var lead_kite := _leader()
	var v := maxf(lead_kite.linear_velocity.length(), 4.0)
	for k in _live:
		if k == lead_kite or k.stuck > 0.0:
			continue
		var back := STEP * (k.place - lead_kite.place)
		var p := _behind(back)
		var ahead := _behind(back - 1.0)
		var way := (ahead - p).normalized()
		var side := way.cross(Vector3.UP)
		k.to = p + side * sin(_clock * 1.7 + k.phase * 1.6) * 0.55 + Vector3.UP * cos(_clock * 1.3 + k.phase * 1.3) * 0.4
		k.to_v = way * minf(v, speed * 1.2)
		k.hurry = 4.0
		k.push01 = 1.0
		k.looks = Vector3.ZERO


# --- flying ----------------------------------------------------------------------------------


func _move(dt: float) -> void:
	if _live.is_empty():
		return
	if _let_fly and is_instance_valid(_flung):
		_thrown(_flung)
	_look_for_puck()
	if _puck:
		_feel_puck(dt)
	if _flung_time > 0.0:
		_flung_time -= dt
		if is_instance_valid(_flung) and (_flung_time <= 0.0 or not _flung.alive) and not _flung.on_hook:
			_flung.remove_meta(&"rope_mass")
			_flung_time = 0.0
	var lead_kite := _leader()
	# While it soars or comes closer the base finds the leader's way round the buildings.
	var free_way := (mode == Doing.SOAR or mode == Doing.LOOSE or (step == 0 and (mode == Doing.RING or mode == Doing.TRAWL or mode == Doing.DART)))
	if mode == Doing.LOOSE and lead_kite == _dart and step in [1, 2]:
		free_way = false
	if _gather > 0.0 and mode == Doing.SOAR:
		free_way = false
	elif free_way and mode != Doing.LOOSE and want_vel.length() > 5.0 and lead_kite.linear_velocity.length() < 1.6 and not is_hauled and stun_left <= 0.0:
		_stopped += dt
		if _stopped > 1.5:
			_stopped = 0.0
			_go(Doing.SOAR)
			_gather = 2.6
	else:
		_stopped = maxf(_stopped - dt, 0.0)
	# (Asleep the first one holds still too: the place it was going to may be an old one.)
	if (free_way or dozes > 0.0) and lead_kite.stuck <= 0.0 and not lead_kite.pinned:
		super(dt)
	else:
		_push_to_goal(lead_kite, dt)
	for k: Variant in kites:
		# Air: a whirled chain would crack its tail like a whip.
		if is_instance_valid(k) and not k.freeze:
			k.pulled += (k.tug / dt - k.pulled) * 0.08
			k.tug = 0.0
			var v: Vector3 = k.linear_velocity
			var fast := v.length()
			if fast > FASTEST:
				k.apply_central_impulse(v * (FASTEST / fast - 1.0) * k.mass * 0.3)
	var now := Engine.get_physics_frames()
	for k in _live:
		if (now + k.place) % 7 == 0:
			_look_out(k)
		if k != lead_kite:
			_push_to_goal(k, dt)


## One kite a tick looks where it is going, as wide as it is, and brakes for a wall just as hard as
## it takes. In the trawl there is no time for that: it goes over what is in its way.
func _look_out(k: Kite) -> void:
	k.wary = Vector3.ZERO
	var v := k.linear_velocity
	var fast := v.length()
	if fast < 3.0 or k.freeze or k.on_hook or (k == _dart and (mode == Doing.DART or mode == Doing.LOOSE) and step == 2):
		return
	var at := k.global_position
	var way := v / fast
	var ahead := way * (1.6 + fast * 0.45)
	_ball.radius = 1.0
	_query.transform.origin = at
	_query.motion = ahead
	var space := get_world_3d().direct_space_state
	var far := space.cast_motion(_query)
	if far.is_empty() or far[1] >= 1.0:
		return
	_query.transform.origin = at + ahead * far[1] + way * 0.05
	_query.motion = Vector3.ZERO
	var hit := space.get_rest_info(_query)
	if not hit:
		return
	var n: Vector3 = hit.normal
	var into := -v.dot(n)
	if into > 5.0 and mode == Doing.TRAWL and step == 3 and k.lane < 6.0:
		var up := at + Vector3.UP * 4.0
		if _way_free(up, up + ahead * far[1] + way * 2.0, 0.8):
			k.lane += 1.6
			k.wary = Vector3.UP * 24.0
			return
	if into > 0.5:
		k.wary = n * minf(into * into * 0.5 / maxf((at - hit.point).dot(n) - 1.4, 0.4), 45.0)


## What the base wants the leader to do.
func _thrust(accel: Vector3, dt: float) -> void:
	_drive(_leader(), accel + _leader().wary, dt)


func _turn(_dt: float) -> void:
	pass


func _push_to_goal(k: Kite, dt: float) -> void:
	if k.sink > 0.0:
		var in_ := minf(k.sink, 0.05)
		k.sink -= in_
		k.global_position += k.sink_way * in_
	if k.brake > 0.0:
		k.brake -= dt
		var pull_up := k.push01
		k.push01 = k.brakes
		_drive(k, (Vector3.UP * 5.0 - k.linear_velocity) * 9.0, dt)
		k.push01 = pull_up
		return
	var off := k.to - k.global_position
	var want := k.to_v + (off * 2.6).limit_length(14.0)
	_drive(k, (want - k.linear_velocity) * k.hurry + k.wary, dt)


## Thrust, as much as it has, and the lean that goes with it.
func _drive(k: Kite, accel: Vector3, dt: float) -> void:
	if k.freeze:
		return
	var power := POWER * G * k.push01
	if k.daze > 0.0:
		k.daze -= dt
		power *= 0.25
	elif is_open() and not is_hauled:
		power *= 0.6  # just enough to stay up
	var thrust := accel + Vector3.UP * G
	if thrust.length_squared() > power * power:
		# Too much asked: holding itself up comes first, what is left goes sideways.
		var hold := minf(thrust.y, minf(G, power * 0.97))
		thrust = thrust.limit_length(power)
		if thrust.y < hold:
			thrust.y = 0.0
			thrust = thrust.limit_length(sqrt(power * power - hold * hold)) + Vector3.UP * hold
	k.apply_central_impulse((thrust + Vector3.DOWN * G) * (k.mass * dt))
	k.lean = k.lean.lerp(thrust, minf(dt * 9.0, 1.0))
	var f := k.looks
	var v := k.linear_velocity
	if f == Vector3.ZERO:
		f = v if v.length_squared() > 6.0 else -k.global_basis.z
	f = f.normalized()
	var up := (Vector3.UP * G * 0.8 + k.lean * 0.9).normalized()
	if absf(f.dot(up)) > 0.97:
		up = k.global_basis.y if absf(f.dot(k.global_basis.y)) < 0.97 else (Vector3.RIGHT if absf(f.x) < 0.9 else Vector3.BACK)
	var now := k.global_basis
	var q := (Basis.looking_at(f, up).get_rotation_quaternion() * now.get_rotation_quaternion().inverse())
	if q.w < 0.0:
		q = -q
	var spin := Vector3(q.x, q.y, q.z) * 2.0 * 7.0  # near enough the angle, for a kite
	var grip := 34.0 if k.daze <= 0.0 else 3.0
	var dw := (spin.limit_length(9.0) - k.angular_velocity).limit_length(grip * dt * 2.0)
	k.apply_torque_impulse(now * (k.inertia * (dw * now)))


func _pose(dt: float) -> void:
	var out_of_step := is_open()
	if out_of_step:
		_spark -= dt
		if _spark <= 0.0 and not _live.is_empty():
			_spark = randf_range(0.1, 0.22)
			var k: Kite = _live.pick_random()
			Fx.play(&"kite_zap", k.global_position, 0.35, k.global_basis.y)
	for k in _live:
		var local := k.lean * k.global_basis
		var flutter := sin(_clock * 21.0 + k.phase * 3.0) * (0.05 if k.daze <= 0.0 else 0.35)
		var pitch := clampf(-local.z * 0.022 + 0.06, -0.5, 0.5)
		var roll := clampf(local.x * 0.03, -0.45, 0.45)
		k.flap_l.rotation.x = pitch + roll + flutter
		k.flap_r.rotation.x = pitch - roll - flutter
		var shine := k.shine if k.daze <= 0.0 else 0.35 + 0.5 * absf(sin(_clock * 31.0 + k.phase))
		if out_of_step:
			shine = 0.6 + 3.0 * absf(sin(_clock * 19.0 + k.phase))
		k.set_glow(shine * glow)
	if _hum:
		for h: Variant in _hum:
			if h:
				h.level = clampf(core.linear_velocity.length() / 22.0, 0.15, 1.0)


# --- what it does to others ------------------------------------------------------------------


func _burn_what_touches() -> void:
	if target and _touch_wait <= 0.0:
		var here := aim_point()
		for c in cables:
			if not c or c.heat < 0.6:
				continue
			if c.a.global_position.distance_squared_to(here) > 100.0:
				continue
			var near := c.closest(here + Vector3.DOWN * 1.0, here + Vector3.UP * 0.7)
			if near.distance < 0.66:
				_touch_wait = TOUCH_WAIT
				var way: Vector3 = here - near.at
				way.y = 0.0
				if way.length() < 0.1:
					way = c.a.linear_velocity
				Fx.play(&"kite_zap", near.at, 1.0, way.normalized())
				if hurt_target(RING_HURT if mode == Doing.RING and step == 3 else TOUCH, Hit.SHOCK, near.at, way.normalized() + Vector3.UP * 0.35, 1900.0) <= 0.0:
					_jolt_back()
				break
	if _robot_wait <= 0.0:
		_robot_wait = 0.25
		for r in Game.robots():
			if r == self or not r is Node3D:
				continue
			var at: Vector3 = r.center() if r.has_method(&"center") else r.global_position
			if at.distance_squared_to(core.global_position) > 2500.0:
				continue
			for c in cables:
				if c and c.heat > 0.6 and c.closest(at + Vector3.DOWN, at + Vector3.UP).distance < 1.6:
					Fx.play(&"kite_zap", at, 0.8)
					Hit.deal(r, Hit.make(Hit.SHOCK, 9.0, at, Vector3.UP, self))
					_robot_wait = 0.6
					break


## The Rebound Plate took it: the jolt runs back down the line.
func _jolt_back() -> void:
	_heat = 0.0
	Fx.play(&"kite_snag", core.global_position, 1.5)
	for k in _live.duplicate():
		# Out goes the light, and they drop where they are: time to go and get them.
		k.stun(1.5)
		k.push(k.linear_velocity * k.mass * -0.7)
		Fx.play(&"kite_zap", k.global_position, 0.8)
		_zap(k, JOLT, target, Hit.REBOUND)
	open_up(2.0, &"guard")
	if not _live.is_empty() and mode != Doing.LOOSE:
		_go(Doing.SOAR)
		_rest = 4.5


# --- what is done to it ----------------------------------------------------------------------


## A kite that flies into something hard is hurt by its speed. What is loose and hits it does the
## hurting itself (`Wreck`).
func _part_hit(part_: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	var k := part_ as Kite
	_felt = null
	if k == null or not k.alive or k.freeze or other.is_in_group(&"player"):
		return
	if speed > 3.0:
		brushes += 1
	if other.is_in_group(&"loose"):
		return
	# One that is in control has its own wings under it, and does not kill itself in one go; swung,
	# thrown or limp it takes it all.
	var slam := pow(maxf(speed - 7.0, 0.0), 2.0) * 0.4 if _helpless(k) else minf(pow(maxf(speed - 12.0, 0.0), 2.0) * 0.25, 14.0)
	if slam < 1.0:
		return
	# The whole chain is the player's doing while it is swung or has just been thrown.
	var by: Node = null
	for n: Node in [k, self]:
		if by == null and n.has_meta(&"by") and is_instance_valid(n.get_meta(&"by")) and (n == k or is_hauled or _flung_time > 0.0):
			by = n.get_meta(&"by")
	var dir := (k.global_position - at).normalized()
	if speed > 8.0:
		var back := Hit.make(Hit.CRUSH, Hit.crush_points(k.mass, speed) * 3.0, at, -dir, by if by else self, k, impulse)
		back.speed = speed
		Hit.deal(other, back)
	if by == null and not _helpless(k):
		return  # its own doing: the wall has the worst of it
	var h := Hit.make(Hit.CRUSH, slam, at, dir, by, other)
	h.speed = speed
	_part_hurt(k, h)


## Swung, thrown, dragged or dazed: not where it wants to be.
func _helpless(k: Kite) -> bool:
	return k.daze > 0.0 or k.held() or _tied > 0.0 or is_hauled \
		or (_flung_time > 0.0 and is_instance_valid(_flung) and absi(k.place - _flung.place) < 2)


func _part_hurt(part_: RobotPart, hit: Hit) -> float:
	var k := part_ as Kite
	if dead or k == null or not k.alive:
		return 0.0
	if hit.push > 0.0 and not k.freeze:
		k.push(hit.dir * hit.push, hit.at)
	if hit.stun > 0.0:
		k.stun(hit.stun)
	if hit.amount <= 0.0:
		return 0.0
	if k.stuck > 0.0 and (hit.kind == Hit.SPIKE or hit.kind == Hit.PILE):
		# Driven into what it sits in: from now on it is a peg, and the others hang on it.
		k.pinned = true
		Fx.play(&"kite_snag", hit.at, 1.4, -hit.dir)
	if (hit.kind == Hit.SHAKE or hit.kind == Hit.SHOCK) and hit.amount > 12.0 and not _sings:
		# The burst of a Resonator runs on along the cable, and so does a current from outside.
		_sings = true
		for o: Kite in _live.duplicate():
			if o != k and o.alive and _joined(o, k):
				var share := pow(0.5, absi(o.place - k.place))
				if hit.kind == Hit.SHOCK:
					Fx.play(&"kite_zap", o.global_position, share)
				_part_hurt(o, Hit.make(hit.kind, hit.amount * share, o.global_position, hit.dir, hit.by, null, 0.0, hit.stun * share))
		_sings = false
		if dead or not k.alive:
			return hit.amount
	var points := hit.amount * _in_the_opening(k, hit, 1.0)
	var lost := minf(points, k.hp)
	k.hp -= points
	hull = maxf(hull - lost, 0.0)
	k.set_scorch(clampf(1.0 - k.hp / k.max_hp, 0.0, 1.0) * 0.7)
	Fx.play(&"robot_weak_hit", hit.at, clampf(points / 60.0, 0.3, 2.0), -hit.dir)
	hurt_taken.emit(hit)
	if hit.in_opening:
		_use_opening()
		lost += _runs_on(k, hit)
	if k.alive and k.hp <= 0.0:
		hit.broke = true
		_kite_dies(k, hit)
	return lost


## The one heavy blow into an opening does not stop at the one it lands on.
func _runs_on(k: Kite, hit: Hit) -> float:
	var before := hull
	for o: Kite in _live.duplicate():
		if o != k and o.alive and k.alive and _joined(o, k):
			var far := absi(o.place - k.place)
			o.push(hit.dir * o.mass * 16.0 / far)
			Fx.play(&"kite_zap", o.global_position, 1.4 / far)
			_zap(o, OPEN_JOLT * pow(0.5, far - 1), hit.by, Hit.SHAKE)
	return before - hull


## A Resonator sings on one of them: that one is shaken to pieces, and the cable carries the note
## to the others, weaker from kite to kite. They flutter and lose height.
func _shaken(part_: RobotPart, _at: Vector3, power: float, dt: float) -> void:
	var from := part_ as Kite
	if from == null or not from.alive:
		return
	for k: Kite in _live.duplicate():
		if not k.alive or not _joined(from, k):
			continue
		var far := absi(k.place - from.place)
		var share := power * pow(0.35, far)
		k.shaken += 20.0 * share * dt
		if randf() < power * pow(0.8, far) * dt * 5.0:
			k.stun(0.22)
		if k.shaken >= 4.0:
			_part_hurt(k, Hit.make(Hit.SHAKE, k.shaken, k.global_position, Vector3.UP, Game.exo))
			k.shaken = 0.0
	for i in cables.size():
		if cables[i]:
			cables[i].ring = maxf(cables[i].ring, power * pow(0.8, absf(i + 0.5 - from.place) - 0.5))


## True when the cable still runs from the one to the other.
func _joined(a: Kite, b: Kite) -> bool:
	for i in range(mini(a.place, b.place), maxi(a.place, b.place)):
		if cables[i] == null:
			return false
	return true


## A hit of its own making: a spark, a jolt. It stays with the one it is meant for.
func _zap(k: Kite, points: float, by: Node, kind := Hit.SHOCK) -> void:
	var was := _sings
	_sings = true
	_part_hurt(k, Hit.make(kind, points, k.global_position, Vector3.ZERO, by))
	_sings = was


## What hits no kite in particular hits the nearest one. A current from the force field goes in at
## the one that touched it.
func take_hit(hit: Hit) -> float:
	if hit.kind == Hit.SHOCK and is_instance_valid(_felt) and _felt.alive:
		hit.at = _felt.global_position
		return _felt.take_hit(hit)
	return super(hit)


## It goes dark and hangs on the cable; a spark runs to its neighbours.
func _kite_dies(k: Kite, hit: Hit) -> void:
	var fast := k.linear_velocity.length()
	k.alive = false
	_live.erase(k)
	Fx.play(&"robot_die_small", k.global_position, 1.0, hit.dir)
	Fx.play(&"kite_zap", k.global_position, 1.0)
	k.set_scorch(0.85)
	k.set_glow(0.0)
	if k.on_hook:
		# The player goes on swinging a dead weight, and the others are their own masters again.
		k.hands = 0
		k.remove_meta(&"rope_mass")
		_out_of_hand()
		hauled(false)
	var was_leader := k == _first
	if was_leader and not _live.is_empty():
		_first = _live[0]
	if (k == core or was_leader) and not _live.is_empty():
		core = _first
	if k.pinned:
		# It stays where the spike holds it, and the chain with it.
		part_broken.emit(k)
		parts.erase(k)
		mass_total = maxf(mass_total - k.mass, 1.0)
		k.collision_layer = Layers.WORLD
	else:
		if k.freeze:
			k.freeze = false
		k.stuck = 0.0
		k.break_off()
		Wreck.keep(k)
	if hit.kind == Hit.CRUSH and fast > 10.0:
		Wreck.blast(hit.at, 3.0, 22.0, 700.0, hit.by if is_instance_valid(hit.by) else self)
	for i: int in [k.place - 1, k.place + 1]:
		if i < 0 or i >= COUNT or not is_instance_valid(kites[i]) or not kites[i].alive:
			continue
		if cables[mini(i, k.place)] == null:
			continue
		var n := kites[i]
		n.stun(0.4)
		Fx.play(&"kite_zap", n.global_position, 0.5)
		_zap(n, SPARK, hit.by)
	if dead:
		return
	if _live.is_empty():
		die(hit)
		return
	if was_leader:
		if _hum and _hum[0]:
			_hum[0].stop()
			_hum[0] = Fx.loop(&"kite_loop", _first)
		_refill_trail()
		_way_time = 0.0
	if _live.size() <= 2 and mode != Doing.LOOSE:
		_cut_loose()


func _cut_loose() -> void:
	for i in cables.size():
		if cables[i] and (kites[i].alive or kites[i + 1].alive):
			Fx.play(&"kite_snag", cables[i].end_a(), 0.7)
			cables[i].cut()
			cables[i] = null
	for k in _live:
		if k.pinned:
			k.hp = 0.0
			_kite_dies(k, Hit.make(Hit.SPIKE, 0.0, k.global_position, Vector3.UP, Game.exo))
			if dead:
				return
	_go(Doing.LOOSE)


func _die(_hit: Hit) -> void:
	if _attacking:
		_attacking = false
		attack_over()
	# Whoever ends the swarm and not its kites ends them all.
	for k: Kite in _live.duplicate():
		k.alive = false
		k.set_scorch(0.85)
		k.freeze = k.freeze and k.pinned
		k.break_off()
	_live.clear()
	for h: Variant in _hum:
		if h:
			h.stop()
	_hum.clear()
	for c in cables:
		if c:
			c.wraps = false
			c.heat = 0.0
	# Kept by the base for the clean-up.
	parts.clear()
	for k in kites:
		if is_instance_valid(k):
			Wreck.keep(k, false)
			parts.append(k)


func _part_torn(_part: RobotPart) -> void:
	pass


# --- for the display -------------------------------------------------------------------------


func hull01() -> float:
	var left := 0.0
	var all := 0.0
	for k in kites:
		if is_instance_valid(k):
			all += k.max_hp
			left += maxf(k.hp, 0.0) if k.alive else 0.0
	return left / maxf(all, 1.0)


func weak_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in _live:
		out.append(k.global_position)
	return out


func living() -> Array[Kite]:
	return _live


func center() -> Vector3:
	return core.global_position if is_instance_valid(core) else global_position


func stun(seconds: float) -> void:
	for k in _live:
		k.stun(seconds)
	if seconds >= OPENS_FROM and not _from_pile:
		open_up(seconds, &"stun")


func hauled(on: bool) -> void:
	# One hand let go, and the other still has the chain.
	if on or not kites.any(func(k: Variant) -> bool: return is_instance_valid(k) and k.on_hook):
		super(on)

