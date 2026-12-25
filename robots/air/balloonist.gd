class_name Balloonist
extends Flyer
## A hunched one-eyed cab with four bombs, under a fat patched gas bag.
##
## Two real bodies on a pin: the bag floats, the cab swings. Gas carries the weight and a burner
## trims it slowly, so everything the player does to the weight or the bag shows at once: cut the
## bombs and it shoots up until the field tears its bag, hang on it and it sinks, make a hole and
## the jet pushes it about while it comes down.
##
## None of that is the end by itself: it costs hull, and it lies in the street for a moment. Then it
## is patched and goes up again, until too little is left of it.
##
## The bombs are `AirBomb`s hung on their clamps by a short stiff link. One that goes off up there
## takes the others with it, and the second time the Balloonist too.

## A bomb is on its way, and this is where it will land.
signal dropped(bomb: AirBomb, spot: Vector3)

enum Mode { DRIFT, AIM, AFTER }

const KG_CAB := 380.0
const KG_BAG := 120.0
const KG_FAN := 14.0
const G := 12.0
const LOADED := KG_CAB + KG_BAG + 2.0 * KG_FAN + 4.0 * AirBomb.KG
const FULL := 1.35 * LOADED * G      ## Newtons with the bag full of hot gas.
const NOMINAL := 1.0 / 1.35          ## Gas that carries it with all four bombs.
const TRIM_UP := 0.14                ## The burner can add this much, the vent can let out more:
const TRIM_DOWN := 0.24              ## two bombs less it can make up for, not four.
const FLAP_DOWN := 0.16              ## With the flap on top open even more goes out,
const FLAP_DRAG := 0.6               ## and the bag loses so much of what makes it a parachute.
const BURN := 0.056                  ## How fast, a second.
const SINK_DRAG := 2000.0            ## N for each m/s: a full bag is a parachute,
const RISE_DRAG := 520.0             ## and slips upwards easily.
const SIDE_DRAG := 230.0
const JET := 2200.0                  ## N out of one hole.
const LEAK := 0.07                   ## Gas a second out of one hole.
const MEND := 6.0                    ## Seconds until a hand has patched the only hole there is. Of two
const REFILL := 0.06                 ## it gets none shut up there. How fast the bag fills up after that,
const FILL_UP := 0.24                ## and how fast when it lies in the street and wants up again.
const LIES := 2.5                    ## Seconds it lies there first, once its bombs have gone off.
const SOFT := 9.0                    ## m/s: whoever comes down faster than this feels it.

const PIVOT := Vector3(0, 1.5, 0)
const BAG_AT := Vector3(0, 5.35, 0)
const HALF := Vector3(3.1, 2.9, 4.75)
const CLAMPS: Array[Vector3] = [Vector3(-0.70, -1.50, -0.86), Vector3(0.70, -1.50, -0.86), Vector3(-0.70, -1.50, 0.86), Vector3(0.70, -1.50, 0.86)]
const HATCH := Vector3(0, -1.20, 0.15)
const SHOULDER := Vector3(1.62, 0.18, -0.12)
const UPPER := 1.55
const FORE := 1.45
const EYE := Vector3(0, -0.02, -1.46)
const CEILING := 62.0
const SPEED := 6.0                   ## m/s over the player,
const FAR_SPEED := 10.0              ## and on its way to somebody who is far off.

const EVERY := 4.5                   ## Seconds between bombs,
const BUILD := 5.0                   ## and to make a new one.
const WINDUP := 0.95
const CLAMP := 3000.0                ## N on a bomb that open its clamp,
const GRIP := 7000.0                 ## and the hand that has taken it.
const TOSS := 6.0                    ## m/s it can throw a bomb sideways when it drops one.
const OPEN_MOST := 0.4               ## What one heavy blow in an opening takes of its hull, at most,
const CRASH_MOST := 0.3              ## what being thrown at a wall takes,
const BLAST_MOST := 0.55             ## and a blast, with all that goes off on its rack in the same moment.
const TWICE := 0.6                   ## With less than so much of its hull left the next one on the rack ends it,
const STAYS := 0.45                  ## and with less than this it does not get up from the street again.
const KEEPS := 2                     ## So many bombs it holds on to when it is shaken, jerked or blown at.
const TOWS := 4.0                    ## Seconds somebody may hang on its cable before he is swatted off.
const LANDS := 16.0                  ## m/s: whoever comes down on the bag slower than this only dents it.
const FRAYS := 40.0                  ## Points of quick punches that wear a hole in the cloth. A heavy one makes it at once.

var bag: RobotPart
var bombs: Array[AirBomb] = [null, null, null, null]
## 0..1: gas in the bag, and the most it can still hold.
var gas := NOMINAL
var gas_cap := 0.92
## {at, n, size, jet}: in the bag's space.
var holes: Array[Dictionary] = []
var mode := Mode.DRIFT
var runaway := false
var grounded := false

var _joint: PinJoint3D
var _slide: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _load: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _pull: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]    # N on a bomb from anybody but its clamp
var _held: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]    # what its clamp did in the tick before,
var _swung: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   # and how fast it went then
var _leaving: Array[Dictionary] = []
var _spared: Array[AirBomb] = []     # they pass through it and through each other
var _t := 0.0
var _t_attack := 2.5
var _t_build := 0.0
var _t_look := 0.0
var _t_mode := 0.0
var _shots := 0
var _pick := -1                      # the bomb the hand is busy with
var _in_hand := false
var _side := 1.0
var _way := Vector3.ZERO             # what the bomb is thrown with
var _spot := Vector3.ZERO
var _fall := 1.8
var _lob := false
var _ring: DangerRing
var _floor := 0.0                    # ground under the player
var _tow := 0.0
var _aside := Vector3.ZERO           # from the place over him to the nearest one with room
var _below := 0.0                    # ground under itself
var _hands: Array[Vector3] = [Vector3(-1.15, -0.8, -1.5), Vector3(1.15, -0.8, -1.5)]
var _arms: Array[MeshInstance3D] = []
var _pupil: MeshInstance3D
var _eye_mat: ShaderMaterial
var _anger := 0.0
var _burn := 0.0
var _eye_at := Vector3.ZERO
var _fans: Array[RobotPart] = []
var _props: Array[MeshInstance3D] = []
var _swivel := 0.0
var _flap := 0.0                     # 0..1: how far the flap on top of the bag is open
var _skin: ShaderMaterial
var _hull: ConvexPolygonShape3D
var _hull_sag := 0.0
var _valves: Array[MeshInstance3D] = []
var _valve_at: Array[Vector3] = []
var _sag := 0.0
var _blow_age := 9.0
var _hole_age := 9.0
var _mending := 0.0
var _lies := 0.0                     # seconds it has lain in the street with nothing left to go off
var _rests := 0.0                    # seconds without gas on something that is not the street
var _sank := 0.0                     # m/s: how fast it was coming down just now
var _fills := 0.0                    # seconds left in which the burner roars to get it up again
var _frayed := 0.0                   # what quick punches did to the cloth since the last hole
var _rack_went := false
var _shock_till := 0                 # until this physics frame all blasts and crashes are one
var _shock_paid := 0.0
var _alight := false                 # it was on fire before that
var _torn_till := 0
var _hang_kg := 0.0                  # the exo standing on the bag
var _free_bag: RobotPart
var _free_for := 0.0
var _home := Vector3.ZERO
var _shake := 0.0
var _singe := 0.0                    # seconds of fire since the last hole it burnt
var _black := 0.0
var _loop: Object


func _init() -> void:
	super()
	hud_name = "BALLOONIST"
	max_hull = 240.0
	chain_most = 0.42
	size = 1.4
	agility = 3.0
	climb = 1.6
	reach = 4.2
	lowest = 9.0
	turn_rate = 0.8
	middle = Vector3.UP * 2.5


func _ready() -> void:
	super()
	# How it deals with what is done to it (robots/react): it flies, it goes round walls, and with
	# both hands full of bombs it can not get at a fork or a spike. It tugs at a cable, weakly.
	react.walks = false
	react.smash = 0.0
	react.top_speed = 6.0
	react.arms = 0.0
	react.heaves = 6
	react.heave_every = 1.2
	react.heave_speed = 2.0


func _build() -> void:
	var m := AirModel.pieces(&"balloonist")
	_arms = [m[&"Upper_L"], m[&"Fore_L"], m[&"Upper_R"], m[&"Fore_R"]]
	_pupil = m[&"Pupil"]
	_pupil.position = EYE
	m[&"Rack"].transform = AirModel.at(&"balloonist", &"Rack")
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.3, 2.05, 2.5)
	var rack := BoxShape3D.new()
	rack.size = Vector3(1.8, 0.3, 3.4)
	add_part(&"cab", KG_CAB, null, Transform3D.IDENTITY,
		[m[&"Cab"], m[&"Rack"], _pupil, _arms[0], _arms[1], _arms[2], _arms[3]],
		[[hull, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0))], [rack, Transform3D(Basis.IDENTITY, Vector3(0, -1.25, 0))]])
	core.gravity_scale = 1.0
	core.center_of_mass = Vector3(0, -0.35, 0)
	core.angular_damp = 0.9
	core.armor = 0.35
	core.max_hp = 400.0
	core.hp = 400.0

	_hull = ConvexPolygonShape3D.new()
	_hull.points = _skin_points(0.0)
	var look: Array = [m[&"Bag"], m[&"Frame"]]
	for v: StringName in [&"Valve_T", &"Valve_L", &"Valve_R"]:
		var seat: Vector3 = AirModel.at(&"balloonist", v).origin - BAG_AT
		m[v].position = seat
		_valves.append(m[v])
		_valve_at.append(seat)
		look.append(m[v])
	bag = add_part(&"bag", KG_BAG, core, Transform3D(Basis.IDENTITY, BAG_AT), look, [_hull])
	m[&"Bag"].position = Vector3.ZERO
	m[&"Frame"].position = AirModel.at(&"balloonist", &"Frame").origin - BAG_AT
	bag.hold = RobotPart.Hold.FREE
	bag.gravity_scale = 1.0
	bag.center_of_mass = Vector3(0, -0.3, 0)
	bag.angular_damp = 1.4
	bag.armor = 0.10
	bag.max_hp = 1e6
	bag.hp = 1e6
	bag.breaks = false
	bag.set_meta(&"surface", &"cloth")
	var from: Material = m[&"Bag"].material_override
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://robots/air/bag_skin.gdshader")
	if from is ShaderMaterial:
		for p: StringName in [&"mask", &"grime"]:
			_skin.set_shader_parameter(p, (from as ShaderMaterial).get_shader_parameter(p))
	m[&"Bag"].material_override = _skin

	for s: String in ["L", "R"]:
		var duct := CylinderShape3D.new()
		duct.radius = 0.68
		duct.height = 0.45
		var prop: MeshInstance3D = m[StringName("Prop_" + s)]
		prop.position = Vector3.ZERO
		var f := add_part(StringName("fan_" + s.to_lower()), KG_FAN, core, AirModel.at(&"balloonist", StringName("Fan_" + s)),
			[m[StringName("Fan_" + s)], prop], [[duct, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)]])
		f.set_meta(&"loose_mass", 45.0)
		f.armor = 0.15
		f.max_hp = 45.0
		f.hp = 45.0
		f.tear_force = 5000.0
		_fans.append(f)
		_props.append(prop)

	_eye_mat = ShaderMaterial.new()
	_eye_mat.shader = preload("res://robots/air/balloonist_eye.gdshader")
	_pupil.material_override = _eye_mat


func _ready_robot() -> void:
	_home = global_position
	_joint = PinJoint3D.new()
	_joint.top_level = true
	add_child(_joint)
	_joint.global_position = core.global_transform * PIVOT
	_joint.node_a = _joint.get_path_to(core)
	_joint.node_b = _joint.get_path_to(bag)
	for i in 4:
		_new_bomb(i, 1.0)
	opened.connect(func(_why: StringName, _s: float) -> void: _lock_rack(false))
	closed_up.connect(func(_used: bool) -> void: _lock_rack(true))
	part_broken.connect(func(p: RobotPart) -> void:
		for b: Variant in _spared:
			if is_instance_valid(b):
				b.remove_collision_exception_with(p))
	_floor = ground_at(global_position)
	_loop = Fx.loop(&"balloon_loop", core)
	for i in 2:
		_reach(i, _hands[i])


## Thrown out of step it can not hold its bombs: the player's palm takes them off the rack.
func _lock_rack(on: bool) -> void:
	for b in bombs:
		if is_instance_valid(b):
			if on:
				b.set_meta(&"no_palm", true)
			else:
				b.remove_meta(&"no_palm")


func bomb_count() -> int:
	return bombs.reduce(func(n: int, b: AirBomb) -> int: return n + (1 if b else 0), 0)


func weak_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if is_instance_valid(bag) and not bag.loose:
		for v in _valves:
			out.append(v.global_position)
	return out


# --- thinking ------------------------------------------------------------------------------


func _brain(dt: float) -> void:
	_t_look -= dt
	if _t_look <= 0.0:
		_t_look = 0.15
		_below = ground_at(core.global_position)
		if target:
			_floor = ground_at(aim_point())
			_aside = _room_beside(_over_him())
		grounded = core.global_position.y - _below < 3.0
	var hurtling := holes.size() >= 3 or runaway or (gas_cap < 0.25)
	if runaway or holes.size() >= 2:
		_stood = 0.0                             # until it has itself in hand again all of this is one opening
	_make_bombs(dt, hurtling)
	_towed(dt)
	if hurtling:
		_end_attack()
		brake()
		return
	var me := core.global_position
	if target == null:
		fly_to(_home + Vector3(sin(_t * 0.2) * 6.0, sin(_t * 0.25) * 0.6, cos(_t * 0.2) * 6.0), 2.5)
		return
	var at := aim_point()
	var flat := Vector3(at.x - me.x, 0, at.z - me.z)
	var spot: Vector3
	if at.y > me.y + 1.5:
		# The player is over it: get out from under, and up.
		spot = me - flat.normalized() * 14.0
		spot.y = minf(at.y + 3.0, _top() - 14.0)
	elif at.y > me.y - 6.0:
		spot = at - flat.normalized() * 20.0
		spot.y = at.y + 4.0
	else:
		spot = _over_him() + _aside
	fly_to(spot, lerpf(SPEED, FAR_SPEED, clampf((flat.length() - 16.0) / 16.0, 0.0, 1.0)), 1.0)
	if flat.length() > 2.0:
		face(flat)
	_attack(dt, at, flat.length())


## In step it is too heavy for the hook: he hangs on it, and it goes up with him, the burner full on.
## Time enough to reel himself in; then a long arm strikes the hook off.
func _towed(dt: float) -> void:
	var hook := _his_hook() if not is_open() else null
	_tow = _tow + dt if hook else 0.0
	if _tow < TOWS:
		return
	_tow = 0.0
	hook.call(&"let_go", &"lost")
	var way := aim_point() - core.global_position
	Fx.play(&"balloon_cut", core.global_position + way.normalized() * 1.6, 1.0, way)
	if way.length() < 7.0:
		hurt_target(8.0, Hit.SLAM, aim_point(), way + Vector3(way.x, 0.0, way.z), 2600.0)


## The player's grapple while it holds on to this.
func _his_hook() -> Node:
	var g: Variant = target.get(&"grapple") if is_instance_valid(target) else null
	if not g is ExoGrapple or (g as ExoGrapple).state != ExoGrapple.State.HELD or (g as ExoGrapple).grip == null:
		return null
	return g if g.grip.get(&"robot") == self else null


## Where it wants to hang: over the player, a little ahead of a runner.
func _over_him() -> Vector3:
	var v := target_velocity()
	var spot := aim_point() + Vector3(v.x, 0, v.z).limit_length(10.0) * 1.4
	spot.y = _floor + 18.0 + 2.5 * sin(_t * 0.3)
	return spot


## Under a crane, a bridge or an eave there is no place for a bag like that: then the nearest one
## beside it from which it still sees him. Else it would push at the thing for ever.
func _room_beside(spot: Vector3) -> Vector3:
	var wide := reach + 0.5
	if fits(spot, wide):
		return Vector3.ZERO
	var me := core.global_position - spot
	var from := atan2(me.z, me.x)
	for far: float in [6.0, 11.0, 16.0]:
		for i in 8:
			var a := from + (1.0 if i % 2 else -1.0) * float((i + 1) >> 1) * TAU / 8.0
			var off := Vector3(cos(a), 0.0, sin(a)) * far
			if fits(spot + off, wide) and clear(spot + off, aim_point()):
				return off
	return Vector3.UP * 9.0


func _attack(dt: float, at: Vector3, away: float) -> void:
	_t_mode += dt
	match mode:
		Mode.DRIFT:
			_t_attack -= dt
			if _t_attack > 0.0 or bomb_count() < 2 or is_hauled:
				return
			# Level with it or higher: it throws. It also throws when it can not get over someone.
			# Whoever stands on its bag gets nothing: it drops one to be lighter.
			var high := at.y > core.global_position.y - 5.0
			_lob = away > 13.0 or (high and away > 8.0)
			if not _lob and core.global_position.y - _below + minf(core.linear_velocity.y, 0.0) * 1.5 < 9.0:
				return  # so low that it would blow itself up
			if away > 35.0 or (_lob and not sight) or (_lob and not high and _t_attack > -2.0) or not may_attack():
				return
			_pick = _best_bomb()
			if _pick < 0:
				attack_over()
				return
			_side = -1.0 if CLAMPS[_pick].x < 0.0 else 1.0
			mode = Mode.AIM
			_t_mode = 0.0
			_in_hand = false
			_aim(at)
			_ring = DangerRing.show_at(_spot, AirBomb.REACH, WINDUP + _fall)
		Mode.AIM:
			var b := bombs[_pick]
			if b == null:
				_end_attack()
				return
			if _t_mode > 0.32 and not _in_hand:
				_in_hand = true
			if _t_mode < WINDUP - 0.12:
				_aim(at)
				if is_instance_valid(_ring):
					_ring.move_to(_spot)
			if _t_mode >= WINDUP:
				_aim_solve(_spot)
				_open(_pick, _way, self)
				Fx.play(&"balloon_drop", b.global_position, 1.0, _way.normalized())
				dropped.emit(b, _spot)
				_in_hand = false
				_pick = -1
				_ring = null
				_shots += 1
				mode = Mode.AFTER
				_t_mode = 0.0
				_t_attack = EVERY - WINDUP
		Mode.AFTER:
			if _t_mode > 0.7:
				attack_over()
				mode = Mode.DRIFT


func _end_attack() -> void:
	if mode != Mode.DRIFT:
		attack_over()
	mode = Mode.DRIFT
	_t_attack = maxf(_t_attack, 1.5)
	_in_hand = false
	_pick = -1
	if is_instance_valid(_ring):
		_ring.done()
	_ring = null


func _best_bomb() -> int:
	for i in 4:
		if bombs[i] and _slide[i] >= 1.0:
			return i
	return -1


## Chooses where the next bomb lands: mostly a little behind someone who keeps running, now and
## then ahead of them, so that they have to turn. Never exactly on a runner.
func _aim(at: Vector3) -> void:
	var ahead: float = [0.62, 0.62, 1.3][_shots % 3]
	var v := target_velocity()
	var spot := at + Vector3(v.x, 0, v.z).limit_length(12.0) * (WINDUP - _t_mode + _fall) * ahead
	# Dragged at, burning, dazzled: it misses, and the ring says so.
	spot += Vector3(sin(_t * 2.1), 0, cos(_t * 1.7)) * react.aim_off * 16.0
	spot.y = _floor if not _lob else ground_at(at)
	_aim_solve(spot)


func _aim_solve(spot: Vector3) -> void:
	var from := core.global_transform * _hold_out() - Vector3.UP * AirBomb.LUG.y
	var own := core.linear_velocity
	var flat := Vector3(spot.x - from.x, 0, spot.z - from.z)
	if _lob:
		_fall = clampf(flat.length() / 15.0, 0.9, 2.3)
		_way = flat / _fall
		_way.y = (spot.y + 0.6 - from.y) / _fall + 0.5 * G * _fall
		_way = _way.limit_length(28.0)
		_spot = spot
		return
	var drop := maxf(from.y - spot.y - 0.55, 1.0)
	_fall = (own.y + sqrt(own.y * own.y + 2.0 * G * drop)) / G
	var side := Vector3(own.x, 0, own.z)
	side += (flat / _fall - side).limit_length(TOSS)
	_way = Vector3(side.x, own.y, side.z)
	_spot = Vector3(from.x, spot.y, from.z) + side * _fall


## Where the hand holds the bomb before it lets go, in the cab's space.
func _hold_out() -> Vector3:
	return Vector3(_side * 1.75, 1.35, -1.1) if _lob else Vector3(_side * 1.5, -0.75, -1.95)


func _top() -> float:
	return arena.end.y if arena.size.y > 20.0 else CEILING


# --- bombs ---------------------------------------------------------------------------------


func _new_bomb(i: int, slide: float) -> void:
	var at := core.global_transform * HATCH.lerp(CLAMPS[i], slide)
	var b := AirBomb.put(Transform3D(core.global_basis.orthonormalized(), at - core.global_basis.y * AirBomb.LUG.y))
	b.by = self
	b.linear_velocity = core.linear_velocity
	for p in parts:
		b.add_collision_exception_with(p)
	for o: Variant in _spared:
		if is_instance_valid(o):
			b.add_collision_exception_with(o)
			o.add_collision_exception_with(b)
	_spared.append(b)
	b.went_off.connect(_rack_blast.bind(b))
	if not is_open():
		b.set_meta(&"no_palm", true)         # its clamps hold: until it is thrown out of step
	bombs[i] = b
	mass_total += b.mass
	_slide[i] = slide
	_load[i] = Vector3.ZERO
	_pull[i] = Vector3.ZERO
	_held[i] = Vector3.UP * b.mass * G
	_swung[i] = b.linear_velocity


func _make_bombs(dt: float, no: bool) -> void:
	if no or bomb_count() == 4:
		_t_build = 0.0
		return
	_t_build += dt
	if _t_build >= BUILD:
		_t_build = 0.0
		_new_bomb(bombs.find(null), 0.0)


## Lets go of a bomb, with a speed or with the one it has.
func _open(i: int, v := Vector3.INF, who: Node = null) -> void:
	var b := bombs[i]
	if b == null:
		return
	b.let_go(b.linear_velocity if v == Vector3.INF else v, who)
	_gone(i)


func _gone(i: int) -> void:
	var b := bombs[i]
	bombs[i] = null
	mass_total -= AirBomb.KG
	if is_instance_valid(b):
		_leaving.append({"b": b, "t": 0.7})
	if i == _pick:
		_in_hand = false
	if bomb_count() == 0 and not dead and gas * FULL - mass_total * G > 0.2 * LOADED * G:
		runaway = true


## The links: a stiff short spring from each lug to its clamp, or to the hand that took the bomb.
func _hang(dt: float) -> void:
	var soft := 1.0 - exp(-dt / 0.09)
	for i in 4:
		var b := bombs[i]
		if b == null:
			continue
		if not is_instance_valid(b) or b.state != AirBomb.State.RACK:
			_gone(i)
			continue
		var place := CLAMPS[i]
		if _slide[i] < 1.0:
			_slide[i] = minf(_slide[i] + dt / 1.3, 1.0)
			place = HATCH.lerp(CLAMPS[i], smoothstep(0.0, 1.0, _slide[i]))
			b.grow(_slide[i])
		if i == _pick and _in_hand:
			place = _hands[0 if _side < 0.0 else 1]
		var at := core.global_transform * place
		var lug := b.lug()
		var x := lug - at
		var v := b.linear_velocity + b.angular_velocity.cross(lug - b.global_position) - core.velocity_at(at)
		var k := 26000.0
		var c := 1000.0
		var f := -(x * k + v * (c + k * dt)) / (1.0 + dt * (c + k * dt) / 34.0)
		f = f.limit_length(16000.0)
		b.apply_force(f, lug - b.global_position)
		core.apply_force(-f, at - core.global_position)
		# What its speed did in the last tick, less what the clamp and its weight did: somebody
		# else has hold of it, a palm or the gravity puck.
		_pull[i] = _pull[i].lerp((b.linear_velocity - _swung[i]) * b.mass / dt - _held[i] + Vector3.UP * b.mass * G, soft)
		_swung[i] = b.linear_velocity
		_held[i] = f
		var most := GRIP if i == _pick and _in_hand else CLAMP
		if control < 1.0:
			# Swung about on the exo's cable: what is still on the rack is held for dear life.
			most = lerpf(14000.0, CLAMP, control)
			var hold := -v * b.mass * 18.0 * (1.0 - control)
			b.apply_central_force(hold)
			_held[i] += hold
		_load[i] = _load[i].lerp(f - Vector3.UP * b.mass * G, soft)
		# Pulled at, a bomb comes off. When it is the cab that is knocked about, the last two hold.
		if _load[i].length() > most and _slide[i] >= 1.0 and (bomb_count() > KEEPS or _pull[i].length() > most * 0.5):
			Fx.play(&"balloon_cut", at, 1.0, -f.normalized())
			b.let_go(b.linear_velocity, null)
			_gone(i)
	for l in _leaving.duplicate():
		l.t -= dt
		if l.t <= 0.0:
			_leaving.erase(l)
			if is_instance_valid(l.b):
				_solid(l.b)


## A bomb is as solid as any again. Before anything of this is freed: a freed body on somebody's
## list of what to pass through is an error for whoever reads that list.
func _solid(b: AirBomb) -> void:
	_spared.erase(b)
	for p in parts:
		if is_instance_valid(p):
			b.remove_collision_exception_with(p)
	for o: Variant in _spared:
		if is_instance_valid(o):
			b.remove_collision_exception_with(o)
			o.remove_collision_exception_with(b)


func _rack_blast(_at: Vector3, b: AirBomb) -> void:
	_solid(b)
	var i := bombs.find(b)
	if i < 0 or dead:
		return
	bombs[i] = null
	mass_total -= AirBomb.KG
	if hull01() < TWICE and Engine.get_physics_frames() > _shock_till:
		_rack_went = true
		_finish_off(b.global_position, b.credit(), b)
		return
	# The floor of the cab holds, once. All the gas it had for them goes with them, or it would be
	# off into the sky.
	gas = minf(gas, 0.5)
	_end_attack()
	open_up(2.4, &"down")


# --- floating ------------------------------------------------------------------------------


func _move(dt: float) -> void:
	super(dt)
	if dead:
		return
	_hang(dt)
	_scorch(dt)
	_leak(dt)
	_ride()
	_steady(dt)
	_t += dt
	_blow_age += dt
	_hole_age += dt
	if core.global_position.y + BAG_AT.y + HALF.y > _top():
		_burst_high()
	elif gas_cap < 0.3:
		_stood = 0.0
		_come_down(dt)
		_rests = _rests + dt if core.linear_velocity.length() < 0.6 else 0.0
		if dead:
			return
		if core.global_position.y - _below < 3.4 or _rests > 2.0:
			_touch_down(dt)


func _thrust(accel: Vector3, dt: float) -> void:
	accel *= control
	var kg := mass_total
	var up := Vector3.UP
	# Sideways: two small fans.
	var share := _fans.reduce(func(n: float, f: RobotPart) -> float: return n + (0.5 if is_instance_valid(f) and not f.loose else 0.0), 0.0) as float
	if holes.size() > 0:
		share *= 0.35
	var push := Vector3(accel.x, 0, accel.z).limit_length(agility) * kg * share
	bag.apply_force(push * 0.6)
	core.apply_central_force(push * 0.4)
	_swivel = lerpf(_swivel, clampf((core.global_basis.inverse() * push).x / 900.0, -1.0, 1.0), 0.08)
	# Up and down: only gas, and the air it hangs in.
	var v := bag.linear_velocity
	var full := clampf(gas_cap / NOMINAL, 0.0, 1.0)
	# Down by itself: the operator pulls the flap on top open. Whoever hangs on it or stands on it
	# has the whole parachute over them.
	var down := clampf((-want_vel.y - 0.6) / 2.0, 0.0, 1.0) if can_act() and not is_hooked() and _hang_kg == 0.0 and not runaway else 0.0
	_flap = move_toward(_flap, down, dt * 2.0)
	var drag := lerpf(240.0, SINK_DRAG * (1.0 - FLAP_DRAG * _flap), full * full) if v.y < 0.0 else RISE_DRAG
	# Something has hold of it: it burns all it has to get away.
	var up_ := accel.y if not is_hooked() else climb
	var want := (kg * (G + up_) + drag * v.y) / FULL
	var was := gas
	gas = move_toward(gas, clampf(want, NOMINAL * (1.0 - TRIM_DOWN - FLAP_DOWN * _flap), NOMINAL * (1.0 + TRIM_UP)),
		(FILL_UP if _fills > 0.0 else BURN * (1.0 + _flap)) * dt)
	gas = minf(gas, gas_cap)
	# The fire: on while it makes gas, and a puff every few seconds to stay up.
	var fire := clampf((gas - was) / (BURN * dt) * 1.6, 0.0, 1.0)
	fire = maxf(fire, 0.55 if fmod(_t, 3.1) < 0.7 else 0.0)
	if gas_cap < NOMINAL or runaway or is_hauled:
		fire = 1.0 if fmod(_t, 0.23) < 0.13 else 0.3
	_burn = lerpf(_burn, fire, 1.0 - exp(-dt * (16.0 if fire > _burn else 5.0)))
	var side := SIDE_DRAG * (0.4 + 0.6 * full)
	var carry := gas * FULL
	if is_hauled:
		# On the exo's cable: the hook carries the cab, the bag only itself and the bombs, and it
		# comes along at once instead of braking the swing.
		carry = minf(carry, (kg - KG_CAB) * G)
		drag *= 0.1
		side *= 0.1
		var along := core.velocity_at(bag.global_transform * bag.center_of_mass) - v
		bag.apply_central_force(along * bag.mass * 14.0)
	bag.apply_force(up * carry, bag.global_basis * Vector3(0, 0.8, 0))
	bag.apply_central_force(Vector3(-v.x, 0, -v.z) * side - up * drag * v.y)


func _turn(dt: float) -> void:
	# The bag turns to where it looks; the cab is twisted along by the ropes.
	var turn := 0.0
	var ahead := -bag.global_basis.z
	if holes.size() < 3 and want_dir.length_squared() > 0.01 and can_act():
		turn = wrapf(atan2(-want_dir.x, -want_dir.z) - atan2(-ahead.x, -ahead.z), -PI, PI)
	var spin := clampf(turn * 1.2, -turn_rate, turn_rate) if holes.size() < 3 else bag.angular_velocity.y
	bag.apply_torque(Vector3.UP * (spin - bag.angular_velocity.y) * 1400.0)
	# Righting: gas on top, ropes below.
	var tilt := bag.global_basis.y.cross(Vector3.UP)
	bag.apply_torque(tilt * 5200.0 * clampf(gas_cap, 0.15, 1.0))
	var twist := wrapf(bag.global_rotation.y - core.global_rotation.y, -PI, PI) if absf(core.global_basis.z.y) < 0.9 else 0.0
	var t := Vector3.UP * (twist * 1500.0 + (bag.angular_velocity.y - core.angular_velocity.y) * 520.0)
	core.apply_torque(t)
	bag.apply_torque(-t)
	if dt > 0.0 and absf(core.global_basis.x.y) > 0.02:
		core.apply_torque(core.global_basis.y.cross(Vector3.UP) * 900.0)


## Gas out of the holes: each one is a jet that pushes the bag the other way.
func _leak(dt: float) -> void:
	_fills = maxf(_fills - dt, 0.0) if holes.is_empty() else 0.0
	if holes.is_empty():
		if (gas_cap > 0.3 or _fills > 0.0) and not runaway:
			gas_cap = move_toward(gas_cap, maxf(gas_cap, 0.92), (FILL_UP if _fills > 0.0 else REFILL) * dt)
		return
	var press := clampf(gas_cap * 1.6, 0.0, 1.0)
	var rush := 1.7 if holes.size() >= 3 else 1.0
	for h in holes:
		var out: Vector3 = bag.global_basis * h.n
		bag.apply_force(-out * JET * rush * minf(h.size, 1.5) * press, bag.global_basis * h.at)
		gas_cap -= LEAK * rush * h.size * dt
		if h.jet:
			h.jet.level = press
	gas_cap = maxf(gas_cap, 0.0)
	# One hole costs it height: down into reach. Then a hand is up there and slaps a patch on it.
	_mending = _mending + dt if holes.size() == 1 and can_act() and not is_hauled and react.fire <= 0.0 else 0.0
	if _mending > MEND and gas_cap > 0.3:
		_patch()


## A hand slaps a patch on every hole there is.
func _patch() -> void:
	_mending = 0.0
	_frayed = 0.0
	for h in holes:
		if h.jet:
			h.jet.stop()
		Fx.play(&"balloon_cut", bag.global_transform * h.at, 0.7, bag.global_basis * h.n)
		_strike(h.at, 0.3)
	holes.clear()
	_show_holes()


## Fire and a gas bag: every second and a half it eats a hole in the cloth, from the bottom up.
func _scorch(dt: float) -> void:
	if react.fire <= 0.0:
		_singe = 0.0
		return
	_black = minf(_black + dt * 0.16, 0.9)
	bag.set_scorch(_black)
	_singe += dt
	if _singe > 1.5:
		_singe = 0.0
		var a := _t * 2.4
		_puncture(Vector3(sin(a) * HALF.x * 0.8, -HALF.y * 0.5 + _black * HALF.y, cos(a) * HALF.z * 0.7), 0.8)


## Somebody stands on the bag: it carries them, and feels it.
func _ride() -> void:
	_hang_kg = 0.0
	if not (is_instance_valid(target) and target is CharacterBody3D):
		return
	var l := bag.global_transform.affine_inverse() * target.global_position
	if l.y > 0.0 and (l / HALF).length() < 1.16 and target.is_on_floor():
		_hang_kg = 450.0
		bag.apply_force(Vector3.DOWN * _hang_kg * G, target.global_position - bag.global_position)


## Cloth and eyes: what the state looks like.
func _steady(dt: float) -> void:
	_skin.set_shader_parameter(&"burn", _burn * (0.9 + 0.1 * sin(_t * 41.0)))
	if _loop:
		_loop.level = 0.45 + 0.55 * _burn
	var s := 1.0 - clampf(gas_cap / 0.62, 0.0, 1.0)
	_sag = move_toward(_sag, s, dt * 0.5)
	if _blow_age < 1.6:
		_skin.set_shader_parameter(&"blow_age", _blow_age)
	if holes.size() > 0 or _hull_sag > 0.0:
		_skin.set_shader_parameter(&"sag", _sag)
		_skin.set_shader_parameter(&"flutter", clampf(holes.size() * 0.4, 0.0, 1.0) * clampf(gas_cap * 2.0, 0.0, 1.0))
		_drop_valves()


## Where a place on the full bag has gone: the same sum as in the shader.
static func _sunk(p: Vector3, sag: float) -> Vector3:
	var down := sag * sag * (3.0 - 2.0 * sag)
	var low := -HALF.y * 0.86
	p.y = lerpf(p.y, low + (p.y - low) * 0.2, down)
	p.x *= 1.0 - 0.1 * sin(sag * PI) + 0.1 * down
	p.z *= 1.0 - 0.1 * sag
	return p


## The valves sit on cloth that comes down, and what stands on it comes down with it.
func _drop_valves() -> void:
	for i in 3:
		_valves[i].position = _sunk(_valve_at[i], _sag)
	if absf(_sag - _hull_sag) > 0.14:
		_hull_sag = _sag
		_hull.points = _skin_points(_sag)


# --- what is done to it --------------------------------------------------------------------


## One accident hurts it once: a crash, a blast, and the bombs that go off with it. It takes two or
## three good ones to end nine hundred kilos.
func _part_hurt(part: RobotPart, hit: Hit) -> float:
	if dead:
		return 0.0
	if hit.kind != Hit.BLAST and not (hit.kind == Hit.CRUSH and flung):
		return _take(part, hit)
	var now := Engine.get_physics_frames()
	if now > _shock_till:
		_shock_paid = 0.0
		_alight = react.fire > 0.0
	_shock_till = now + 40
	var left := max_hull * (BLAST_MOST if hit.kind == Hit.BLAST else CRASH_MOST) - _shock_paid
	if left <= 1.0:
		return 0.0
	# So much of a wide wave gets round the cab's armour, and so much of a crash through it.
	hit.amount = minf(hit.amount, left / (0.8 if hit.kind == Hit.BLAST else part.armor))
	var was := hull
	var lost := _take(part, hit)
	_shock_paid += was - hull
	if hit.kind == Hit.BLAST and not _alight and not dead:
		react.fire = minf(react.fire, 1.2)       # singed: the blast itself does not leave it burning
	return lost


func _take(part: RobotPart, hit: Hit) -> float:
	if hit.by and hit.by_player():
		set_meta(&"by", hit.by)
	if is_open() and hit.by_player() and hit.kind in [Hit.PILE, Hit.SPIKE] and (hit.heavy or hit.amount >= HEAVY_BLOW):
		# The blow it was opened for. One is not the end of nine hundred kilos.
		hit.heavy = true
		hit.amount = minf(hit.amount, max_hull * OPEN_MOST / OPEN_HEAVY)
	if part != bag:
		return super._part_hurt(part, hit)
	if hit.kind == Hit.SLAM and hit.by_player() and hit.speed < LANDS:
		# He came down on it: a cushion. Up there he may stand.
		_strike(bag.global_transform.affine_inverse() * hit.at, clampf(hit.speed / 24.0, 0.2, 0.7))
		return 0.0
	# Cloth gives way: most of a blow on it is lost, and the ropes hand the rest to the cab.
	if hit.push > 0.0:
		var j := hit.dir * minf(hit.push, 9000.0) * 0.5
		bag.push(j * 0.25, hit.at)
		core.push(j * 0.75, core.global_transform * PIVOT)
		hit.push = 0.0
	var l := bag.global_transform.affine_inverse() * hit.at
	for v in _valves:
		if v.position.distance_to(l) < 1.05 and hit.kind != Hit.SHOT and hit.amount >= 8.0:
			_puncture(l, 2.0)
			hit.amount = maxf(hit.amount, 60.0)
			part.weak = true
			part.weak_scale = 0.5
			var lost := super._part_hurt(part, hit)
			part.weak = false
			return lost
	_strike(l, clampf(hit.amount / 220.0, 0.10, 0.6))
	match hit.kind:
		Hit.PILE, Hit.SPIKE, Hit.TEAR, Hit.SHAKE:
			# The spike that only stands in the cloth bleeds it with tiny hits: no new hole for those.
			if hit.kind == Hit.PILE and not hit.heavy and hit.amount < HEAVY_BLOW:
				_frayed += hit.amount
				if _frayed >= FRAYS:
					_puncture(l, 0.7)
			elif hit.amount >= 8.0:
				_puncture(l, clampf(0.62 + hit.amount / 260.0, 0.7, 1.5))
		Hit.CRUSH, Hit.SLAM:
			if hit.amount >= 11.0:
				_tear(l, 1.0)
		Hit.BLAST:
			if hit.amount >= 50.0:
				_tear(l, 1.2)
		Hit.SHOT:
			gas_cap = maxf(gas_cap - 0.006, 0.0)
	return super._part_hurt(part, hit)


func _part_hit(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	if part == bag:
		# Swung or thrown into a wall, or another robot's beak in the cloth: it tears.
		if speed > 9.0 and not other.is_in_group(&"loose") and not other is AirBomb and not other is CharacterBody3D:
			_tear(bag.global_transform.affine_inverse() * at, 1.0)
			super(part, other, impulse, at, speed)
		return
	super(part, other, impulse, at, speed)
	if part != core or dead or other is RigidBody3D or other is CharacterBody3D:
		return
	if speed > 9.0:
		for i in 4:
			if bombs[i]:
				bombs[i].set_off(0.03 + 0.05 * i)
	if speed > 6.0 and not flung and gas_cap >= 0.3:
		_part_hurt(core, Hit.make(Hit.FALL, (speed - 5.0) * 32.0, at, Vector3.UP, _blame()))


## Whoever of the player's things last had a hand in it.
func _blame() -> Node:
	var who: Variant = get_meta(&"by") if has_meta(&"by") else null
	return who if is_instance_valid(who) else null


## The Resonator. On the bag it works a seam open; on the cab it shakes the bombs off the rack.
func _shaken(part: RobotPart, at: Vector3, power: float, dt: float) -> void:
	if part != bag and part != core:
		super(part, at, power, dt)
		return
	_shake += power * dt
	if fmod(_t, 0.12) < dt:
		_strike(bag.global_transform.affine_inverse() * at, 0.16 * power)
	if part == bag and _shake > 1.8:
		_shake = 0.0
		_part_hurt(bag, Hit.make(Hit.SHAKE, 40.0, at, Vector3.ZERO, _blame()))
	elif part == core and _shake > 0.7:
		_shake = 0.0
		var i := _best_bomb() if bomb_count() > KEEPS else -1
		if i >= 0:
			Fx.play(&"balloon_cut", bombs[i].lug(), 1.0, Vector3.DOWN)
			_open(i, bombs[i].linear_velocity, _blame())
		else:
			super(part, at, power, 0.7)


## Thrown at something, blown at: one accident, one hole, however often it bounces.
func _tear(l: Vector3, big: float) -> void:
	if Engine.get_physics_frames() > _torn_till:
		_torn_till = Engine.get_physics_frames() + 60
		_puncture(l, big)


## A tear in the cloth at a place in the bag's space.
func _puncture(l: Vector3, big: float) -> void:
	if _hole_age < 0.12:
		return
	_hole_age = 0.0
	_frayed = 0.0
	var q := (l / HALF).normalized()
	var at := q * HALF * 0.97
	var n := (q / HALF).normalized()
	if holes.size() >= 6:
		holes[randi() % 6].size += big * 0.5
	else:
		holes.append({"at": at, "n": n, "size": big, "jet": Fx.loop(&"balloon_leak", bag, at)})
	Fx.play(&"balloon_pop", bag.global_transform * at, 0.45 * big, bag.global_basis * n)
	_strike(at, 0.5)
	_show_holes()
	_end_attack()


func _show_holes() -> void:
	var cuts := PackedVector4Array()
	for h in holes:
		cuts.append(Vector4(h.at.x, h.at.y, h.at.z, 0.42 * sqrt(h.size)))
	while cuts.size() < 6:
		cuts.append(Vector4.ZERO)
	_skin.set_shader_parameter(&"holes", cuts)
	_skin.set_shader_parameter(&"hole_count", holes.size())


## The cloth wobbles out from where it was struck.
func _strike(l: Vector3, deep: float) -> void:
	_blow_age = 0.0
	_skin.set_shader_parameter(&"blow", Vector4(l.x, l.y, l.z, deep))
	_skin.set_shader_parameter(&"blow_age", 0.0)


## It falls with an empty bag. What it lands on stops it at once: that hurts, and it lies there.
func _come_down(dt: float) -> void:
	var sinks := -core.linear_velocity.y
	_sank = maxf(sinks, _sank * exp(-3.0 * dt))
	if is_hauled or _sank < SOFT or sinks > _sank * 0.4:
		return
	var fell := _sank
	_sank = 0.0
	Fx.thud(core.global_position + Vector3.DOWN * 1.5, mass_total, fell)
	_part_hurt(core, Hit.make(Hit.FALL, (fell - SOFT) * 12.0, core.global_position, Vector3.UP, _blame()))
	open_up(2.4, &"down")


## Empty and down: the bombs touch the street, and the operator looks at them. Then the holes are
## patched, the burner roars and it goes up again. With not much left of it, it stays down.
func _touch_down(dt: float) -> void:
	for i in 4:
		if bombs[i]:
			bombs[i].set_off(1.1 + 0.07 * i)
	_lies = _lies + dt if bomb_count() == 0 and not is_hauled and react.fire <= 0.0 else 0.0
	if _lies < LIES:
		return
	_lies = 0.0
	if hull01() < STAYS:
		_finish_off(core.global_position, _blame(), null)
		return
	_patch()
	runaway = false
	_fills = 5.0


## A bomb it had dropped is in somebody's hand, or on its way back: it did not see that coming.
func robbed() -> void:
	if not dead:
		_end_attack()
		open_up(1.7, &"guard")


## It rose into the field: that tears the bag open, and from up there it is a long way down.
func _burst_high() -> void:
	Fx.play(&"field_touch", bag.global_position + Vector3.UP * HALF.y, 2.0, Vector3.DOWN)
	Fx.play(&"balloon_pop", bag.global_position, 2.5, Vector3.UP)
	_hole_age = 9.0
	_puncture(Vector3(0, HALF.y, 0), 4.0)
	gas_cap = minf(gas_cap, 0.3)
	runaway = false
	if hull01() <= NEARLY_DONE:
		_finish_off(bag.global_position, _blame(), null)
		return
	bag.linear_velocity.y = -4.0
	core.linear_velocity.y = -4.0
	open_up(2.4, &"down")


## Nothing is left of it, whatever armour it had.
func _finish_off(at: Vector3, who: Node, with: Node) -> void:
	die(Hit.make(Hit.BLAST, max_hull, at, Vector3.UP, who, with))


## The hook takes hold: the first jerk throws two bombs off the rack. The other two stay on it,
## for whoever it is thrown at.
func hauled(on: bool) -> void:
	super(on)
	if not on or dead:
		return
	_end_attack()
	for i in 4:
		if bomb_count() > KEEPS and bombs[i]:
			Fx.play(&"balloon_cut", bombs[i].lug(), 1.0, Vector3.DOWN)
			_open(i, bombs[i].linear_velocity * 0.4, _blame())


# --- the end -------------------------------------------------------------------------------


func _die(hit: Hit) -> void:
	_end_attack()
	for b: Variant in _spared.duplicate():
		if is_instance_valid(b):
			_solid(b)
	_eye_mat.set_shader_parameter(&"lit", 0.0)
	_skin.set_shader_parameter(&"burn", 0.0)
	for i in 4:
		var b := bombs[i]
		if b == null:
			continue
		bombs[i] = null
		mass_total -= AirBomb.KG
		if not is_instance_valid(b):
			continue
		if _rack_went:
			b.set_off(0.05 + 0.07 * i)
		else:
			b.let_go(b.linear_velocity, null, 0.4)
	_cut_bag()
	if _loop:
		_loop.stop()
	super(hit)


## The bag is on its own: it flies off, whirling, until the gas is out of it.
func _cut_bag() -> void:
	if not is_instance_valid(bag) or bag.loose:
		return
	if is_instance_valid(_joint):
		_joint.queue_free()
	if holes.is_empty():
		_hole_age = 9.0
		_puncture(Vector3(0.8, -1.2, 4.4), 2.0)
	_free_bag = bag
	bag.break_off()
	bag.remove_from_group(&"loose")  # cloth: it hurts nobody
	bag.collision_layer = Layers.SCRAPS
	bag.collision_mask = Layers.WORLD


func _physics_process(dt: float) -> void:
	super(dt)
	if is_instance_valid(_free_bag):
		_fly_bag(dt)


func _fly_bag(dt: float) -> void:
	_free_for += dt
	var b := _free_bag
	gas_cap = maxf(gas_cap - dt * 0.24, 0.0)
	gas = minf(gas, gas_cap)
	var v := b.linear_velocity
	var press := clampf(gas_cap * 2.0, 0.0, 1.0)
	for h in holes:
		b.apply_force(-(b.global_basis * h.n) * 1500.0 * press, b.global_basis * h.at)
		if h.jet:
			h.jet.level = press
			if press <= 0.0:
				h.jet.stop()
				h.jet = null
	if press > 0.0:
		b.apply_torque(Vector3(sin(_free_for * 5.0), cos(_free_for * 3.1), sin(_free_for * 4.3)) * 2600.0 * press)
	b.apply_central_force(Vector3.UP * minf(gas * FULL, KG_BAG * G * 1.7) - v * (90.0 + 260.0 * (1.0 - press)))
	_sag = move_toward(_sag, 1.0 - press * 0.7, dt * 0.6)
	_blow_age += dt
	_skin.set_shader_parameter(&"sag", _sag)
	_skin.set_shader_parameter(&"flutter", press)
	_drop_valves()
	if _free_for > 14.0:
		_free_bag = null
		b.queue_free()


# --- how it moves --------------------------------------------------------------------------


func _pose(dt: float) -> void:
	# The bag is nobody's servo part: say where it really is, for what hangs on it.
	bag.goal = bag.global_transform
	for i in _fans.size():
		var f := _fans[i]
		if not is_instance_valid(f) or f.loose:
			continue
		f.goal = f.goal * Transform3D(Basis(Vector3.UP, -_swivel * 0.9), Vector3.ZERO)
		_props[i].rotate_object_local(Vector3.FORWARD, dt * (14.0 if i == 0 else -14.0))
	# Hands: busy with a bomb, waving in panic, or drumming at the chin.
	var panic := runaway or holes.size() > 0 or is_hauled or is_hooked() or _hang_kg > 0.0 or stun_left > 0.0 or react.fire > 0.0
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var want := Vector3(s * (1.12 + 0.10 * sin(_t * 1.7 + i)), -0.72 + 0.12 * sin(_t * 2.3 + i * 1.4), -1.62)
		if panic:
			want = Vector3(s * (1.7 + 0.4 * sin(_t * 13.0 + i * 2.0)), 1.35 + 0.5 * cos(_t * 11.0 + i), -0.9)
		elif mode == Mode.AIM and s == _side:
			if not _in_hand and _pick >= 0:
				want = CLAMPS[_pick] + Vector3(s * 0.15, 0.05, 0)
			else:
				want = _hold_out()
		elif mode == Mode.AFTER and s == _side:
			want = Vector3(s * 1.9, -0.2, -1.9)
		elif not _in_hand and _t_build > BUILD - 1.0:
			want.y -= 0.5
		_hands[i] = _hands[i].lerp(want, 1.0 - exp(-dt * (14.0 if panic else 9.0)))
		_reach(i, _hands[i])
	# The eye looks at the player, and goes red when a bomb is in the hand.
	var look := Vector3.ZERO
	if is_instance_valid(target) or react.looks_at.is_finite():
		var at := react.looks_at if react.looks_at.is_finite() else aim_point()
		var to := (core.global_basis.inverse() * (at - core.global_transform * EYE)).normalized()
		look = Vector3(to.x, to.y, 0).limit_length(1.0) * 0.19
	if panic:
		look = Vector3(cos(_t * 9.0), sin(_t * 9.0), 0) * 0.17
	_eye_at = _eye_at.lerp(look, 1.0 - exp(-dt * 9.0))
	_pupil.position = EYE + _eye_at + Vector3(0, 0, _eye_at.length() * 0.42)
	_anger = move_toward(_anger, 1.0 if mode == Mode.AIM else 0.0, dt * 6.0)
	_eye_mat.set_shader_parameter(&"anger", _anger)
	# A blink now and then; wide open when it panics, half shut when it is stunned.
	var blink := maxf(1.0 - absf(fmod(_t, 3.7) - 0.09) / 0.09, 0.0) if not panic else 0.0
	_eye_mat.set_shader_parameter(&"lid", maxf(blink, 0.55 if stun_left > 0.0 else 0.12 * (1.0 - _anger)))


## Two-bone arm: the hand goes to a place in the cab's space, elbows out and back.
func _reach(i: int, hand: Vector3) -> void:
	var s := -1.0 if i == 0 else 1.0
	var from := Vector3(SHOULDER.x * s, SHOULDER.y, SHOULDER.z)
	var to := hand - from
	var d := clampf(to.length(), 0.4, UPPER + FORE - 0.03)
	var way := to.normalized()
	var a := acos(clampf((UPPER * UPPER + d * d - FORE * FORE) / (2.0 * UPPER * d), -1.0, 1.0))
	var axis := way.cross(Vector3(s * 0.9, -0.35, 0.75)).normalized()
	var up_way := way.rotated(axis, a)
	var elbow := from + up_way * UPPER
	_arms[i * 2].transform = _limb(from, up_way, axis)
	_arms[i * 2 + 1].transform = _limb(elbow, (from + way * d - elbow).normalized(), axis)


func _limb(at: Vector3, down: Vector3, x: Vector3) -> Transform3D:
	var y := -down
	var side := (x - y * x.dot(y)).normalized()
	return Transform3D(Basis(side, y, side.cross(y)), at)


static func _skin_points(sag: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t: float in [-0.98, -0.82, -0.5, 0.0, 0.5, 0.82, 0.98]:
		var r := pow(1.0 - pow(absf(t), 2.5), 1.0 / 2.1) * 0.97
		for j in 12:
			var a := TAU * j / 12.0
			out.append(_sunk(Vector3(sin(a) * HALF.x * r, cos(a) * HALF.y * r, -t * HALF.z), sag))
	return out


func _exit_tree() -> void:
	for b in bombs:
		if is_instance_valid(b) and b.state == AirBomb.State.RACK:
			b.queue_free()
	if is_instance_valid(_ring):
		_ring.done()
