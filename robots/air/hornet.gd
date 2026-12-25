class_name Hornet
extends Flyer
## A big quadcopter with a turret (700 kg, 6.4 m across).
##
## It really flies on its four rotors: each pushes along the body's up at its own place, and the
## body tilts to go anywhere. So everything the player does to it has the consequence it should
## have. A lost rotor makes it spin and limp, two and it falls; a pull on an arm drags it off;
## a weight on one side makes it slide that way.
##
## A fight: it circles, aims with a red laser (0.9 s), fires a burst or two rockets, and then the
## gun has to cool: the hatch on its back opens for 2.5 s and shows the battery. The turret hangs
## under it, so it can never shoot at what is above it. On a hook its gun goes off at nothing,
## and hurts whatever is in the way, other robots too.

enum Do { CIRCLE, AIM, BURST, ROCKETS, COOL, HIDE, DODGE, SHAKE, TOW }

const POD_IDS: Array[StringName] = [&"PodFL", &"PodFR", &"PodBL", &"PodBR"]
## Where the pods sit on the body.
const POD_AT: Array[Vector3] = [Vector3(-2.05, 0.40, -1.28), Vector3(2.05, 0.40, -1.28), Vector3(-2.05, 0.54, 1.38), Vector3(2.05, 0.54, 1.38)]
const ARM_FROM: Array[Vector3] = [Vector3(-0.74, 0.10, -0.66), Vector3(0.74, 0.10, -0.66), Vector3(-0.66, 0.18, 0.06), Vector3(0.66, 0.18, 0.06)]
const OPPOSITE: Array[int] = [3, 2, 1, 0]
const YAW_AT := Vector3(0, -0.64, -0.46)
const PITCH_AT := Vector3(0, -0.38, 0)      ## from the yaw ring
const MUZZLE := Vector3(0.12, 0.02, -1.70)  ## from the pitch axle
const LENS := Vector3(0, -0.11, -0.54)
const HATCH_AT := Vector3(0, 0.635, -0.14)
const BATTERY_AT := Vector3(0, 0.50, 0.30)
const TUBE_AT := Vector3(0.72, -0.24, -0.35)

## In step a rotor bears one full blow, a second one takes it off. Open, one blow does, or his hand.
const POD_HP := 75.0  # less than CRASH_MOST, or no lump of rubble could
## Whatever took a rotor off, the others hold for so long: one opening, one rotor. Two gone, it falls.
const ROTOR_REST := 6.0
## One crash costs at most this much hull (30 %), however many walls and lumps of rubble it goes
## through, and the first one a rotor. It is over when nothing hit it for `CRASH_REST`.
const CRASH_MOST := 78.0
## Swung and thrown on a hook it is all one, and so is the fall after it: at most this (42 %).
const SWING_MOST := 110.0
const CRASH_REST := 0.5
const CRASH_LONG := 1.8
## One heavy blow into an opening takes at most this share of the hull, one into the bare battery that.
const OPEN_MOST := 0.40
const BATTERY_MOST := 0.42
## Each rotor can push this share of the whole weight.
const ROTOR_PUSH := 0.55
const AIM_TIME := 0.9
const COOL_TIME := 2.5
## Few and heavy: each one is seen, heard and can be caught on the plate. All of them: 25 points.
const ROUNDS := 6
const ROUND_GAP := 0.115
const ROUND_SPEED := 75.0
const ROUND_AMOUNT := 4.2
## So long it carries somebody who hangs on its hook, then it rolls over for so long and is rid of him.
const TOW_TIME := 2.4
const TOW_ROLL := 0.8
const YAW_MASS := 1500.0      ## newton metres of turning force, all four rotors together
const DASH_PUSH := 34.0       ## m/s2 for a fifth of a second
const TILT := deg_to_rad(35.0)
const TILT_HARD := deg_to_rad(52.0)
const RIDER_WEIGHT := 3000.0  ## newtons
## It feels for walls all round (`_keep_off`).
const FEELERS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0.7071, 0, 0.7071), Vector3(0, 0, 1), Vector3(-0.7071, 0, 0.7071),
	Vector3(-1, 0, 0), Vector3(-0.7071, 0, -0.7071), Vector3(0, 0, -1), Vector3(0.7071, 0, -0.7071)]
## As thick as this, or they go in at the windows and the rotors do not.
const FEELER := 1.3
## The turret's reach, in the body's frame.
const PITCH_LOW := deg_to_rad(-80.0)
const PITCH_HIGH := deg_to_rad(12.0)

## It hovers where it is, looks at the player and does not attack (tests, the title picture).
var calm := false
var doing := Do.CIRCLE
var since := 0.0
## Rounds and rockets it fired, for tests.
var shots_fired := 0
var rockets_fired := 0

var _pods: Array[RobotPart] = [null, null, null, null]
var _spin: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _push: Array[float] = [0.25, 0.25, 0.25, 0.25]
var _jam: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _rotors: Array[MeshInstance3D] = [null, null, null, null]
var _blurs: Array[MeshInstance3D] = [null, null, null, null]
var _smear: Array[float] = [-1.0, -1.0, -1.0, -1.0]
var _turret: RobotPart
var _pitcher: Node3D
var _barrels: Node3D
var _battery: RobotPart
var _hatch: Node3D
var _beam := AirBeam.new()

var _yaw := 0.0
var _pitch := -0.3
var _aim_at := Vector3.ZERO
var _aimed := 0.0          # how far the laser is off its mark, radians
var _open := 0.0           # the hatch, 0 shut .. 1 open
var _recoil := 0.0
var _left := 0
var _gap := 0.0
var _attacks := 0
var _side := 1.0
var _ring := 24.0
var _high := 12.0
var _spot := Vector3.INF
var _spot_age := 99.0
var _rest := 2.5           # seconds until the next attack may start
var _blind := 0.0
var _dash := Vector3.ZERO
var _dodge_wait := 0.0
var _shake_wait := 0.0
var _ridden := 0.0
var _look_out := 0.0
var _look_at := Vector3.ZERO  # where its nose should point
var _feeler := 0
var _ways: Array[Vector3] = []   # the feelers: which way, and how far to the wall there
var _room: Array[float] = []
var _hum: Variant
var _burning: Variant
var _fall := 0.0
var _was_v := Vector3.ZERO
var _tied := 0             # cables on it
var _leash := Vector3.ZERO # which way they pulled last
var _on_hook: Node3D       # who hangs on it by his hook
var _yank_t := 0.0         # seconds into throwing itself against them; below 0 it rests
var _puck := false         # a gravity puck has hold of it
var _clock := 0.0
var _spark := 0.0          # seconds until the next one, while it stands open
var _ends := false
var _low := false          # it limps, and the street is near
var _bothered := 0.0       # seconds: somebody hit, holds or rides it, so what it runs into now counts
var _crash_age := 9.0      # seconds since the last crash began, and since its last knock
var _crash_rest := 9.0
var _crash_left := 0.0     # what this crash may still cost the hull
var _flew := Vector3.ZERO  # how fast it was a tick ago
var _braced := 0.0         # so long it loses no other rotor
var _crash_pod := false    # it already cost a rotor


func _init() -> void:
	super()
	hud_name = "HORNET"
	max_hull = 260.0
	chain_most = 0.42
	size = 1.3
	lift = ROTOR_PUSH * 4.0
	agility = 8.0
	climb = 6.5
	reach = 3.4
	lowest = 7.0
	turn_rate = 1.6
	_ways.resize(11)
	_room.resize(11)
	_room.fill(INF)


# --- the body ------------------------------------------------------------------------------


func _build() -> void:
	var look := AirModel.pieces(&"hornet")
	var arms: Array = [
		[_box(Vector3(1.5, 1.1, 1.5)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.32))],
		[_box(Vector3(1.0, 0.8, 1.6)), Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.22))],
		[_box(Vector3(1.0, 0.72, 0.9)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.4))],
	]
	for i in 4:
		var a := ARM_FROM[i]
		var b := POD_AT[i] + Vector3(0, -0.27, 0)
		arms.append([_box(Vector3(0.34, 0.32, a.distance_to(b))), Transform3D(Basis.looking_at(b - a), (a + b) * 0.5)])
	core = add_part(&"Body", 640.0, null, Transform3D.IDENTITY, _at(look, &"Body"), arms)
	core.center_of_mass = Vector3(0, 0.02, 0.05)
	core.gravity_scale = 1.0
	core.armor = 0.35
	core.hp = 400.0
	core.max_hp = 400.0
	core.set_meta(&"surface", &"robot")

	_battery = add_part(&"Battery", 8.0, core, Transform3D(Basis.IDENTITY, BATTERY_AT), _at(look, &"Battery"),
		[[_box(Vector3(0.80, 0.34, 1.02)), Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0))]])
	_battery.armor = 0.35
	_battery.breaks = false
	_battery.set_meta(&"title", "battery")
	_battery.hp = 260.0
	_battery.max_hp = 260.0
	_hatch = look[&"Hatch"]
	_hatch.transform = Transform3D(Basis.IDENTITY, HATCH_AT - BATTERY_AT)
	_battery.add_child(_hatch)

	for i in 4:
		var pod: MeshInstance3D = look[&"Pod"] if i == 0 else look[&"Pod"].duplicate()
		var inward := ARM_FROM[i] - POD_AT[i]
		pod.transform = Transform3D(Basis(Vector3.UP, atan2(-inward.z, inward.x) + PI), Vector3.ZERO)
		var ring := CylinderShape3D.new()
		ring.radius = 1.16
		ring.height = 0.46
		var p := add_part(POD_IDS[i], 15.0, core, Transform3D(Basis.IDENTITY, POD_AT[i]), pod, [ring])
		p.center_of_mass = Vector3.ZERO
		p.weak = true
		p.weak_scale = 1.0
		p.armor = 1.0
		p.set_meta(&"title", "rotor")
		p.hp = POD_HP
		p.max_hp = POD_HP
		p.tear_force = 14000.0
		p.tear_time = 0.05  # a cable that comes taut jerks, it does not pull for long
		p.hold_accel = 1500.0
		p.hold_spin = 1500.0
		p.touch_min = 500.0
		p.set_meta(&"loose_mass", 60.0)
		_pods[i] = p
		var r: MeshInstance3D = look[&"Rotor"] if i == 0 else look[&"Rotor"].duplicate()
		r.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0))
		r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(r)
		_rotors[i] = r
		var b := MeshInstance3D.new()
		var disc := PlaneMesh.new()
		disc.size = Vector2(2.04, 2.04)
		disc.material = preload("res://robots/air/rotor_blur.tres")
		b.mesh = disc
		b.position = Vector3(0, 0.075, 0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(b)
		_blurs[i] = b

	_turret = add_part(&"Turret", 12.0, core, Transform3D(Basis.IDENTITY, YAW_AT), _at(look, &"TurretYaw"),
		[[_box(Vector3(0.78, 0.72, 1.0)), Transform3D(Basis.IDENTITY, Vector3(0, -0.38, 0.05))]])
	_turret.armor = 0.35
	_turret.hp = 90.0
	_turret.max_hp = 90.0
	_turret.tear_force = 16000.0
	_turret.hold_accel = 1500.0
	_turret.set_meta(&"loose_mass", 90.0)
	_turret.set_meta(&"title", "gun")
	var grip := Marker3D.new()
	grip.name = "grip"
	grip.transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(0, -0.62, 0.35))
	_turret.add_child(grip)
	_pitcher = _at(look, &"TurretPitch", PITCH_AT)
	_turret.add_child(_pitcher)
	_barrels = _at(look, &"Barrels")
	_pitcher.add_child(_barrels)
	look[&"Rocket"].queue_free()
	add_child(_beam)


func _ready_robot() -> void:
	super()
	_side = 1.0 if randf() < 0.5 else -1.0
	opened.connect(_out_of_step)
	closed_up.connect(_in_step)
	_hum = Fx.loop(&"hornet_loop", self)
	_aim_at = core.global_position - core.global_basis.z * 20.0


func _box(s: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = s
	return b


func _at(look: Dictionary, id: StringName, to := Vector3.ZERO) -> MeshInstance3D:
	var m: MeshInstance3D = look[id]
	m.transform = Transform3D(Basis.IDENTITY, to)
	return m


func rotors_left() -> int:
	var n := 0
	for i in 4:
		if has(POD_IDS[i]):
			n += 1
	return n


func _runs(i: int) -> bool:
	return has(POD_IDS[i]) and _jam[i] <= 0.0


## A rotor with rubble in it stands still for a while: it counts as lost until it runs again.
func rotors_running() -> int:
	var n := 0
	for i in 4:
		if _runs(i):
			n += 1
	return n


func limping() -> bool:
	return rotors_running() == 3


## Two rotors gone: nothing holds it up any more.
func falling() -> bool:
	return rotors_left() < 3


func tied() -> bool:
	return _tied > 0 or is_hauled or is_hooked()


# --- thinking ------------------------------------------------------------------------------


func _brain(dt: float) -> void:
	since += dt
	_clock += dt
	_rest -= dt
	_dodge_wait -= dt
	_shake_wait -= dt
	_blind = 0.0 if sight else _blind + dt
	if falling() or not is_instance_valid(target):
		return
	if is_hauled:
		_panic(dt)
		return
	_watch(dt)
	if _on_hook and doing in [Do.CIRCLE, Do.HIDE, Do.COOL]:
		_dash = Vector3.ZERO
		_begin(Do.TOW)
	if calm and doing == Do.CIRCLE:
		brake()
		face(aim_point() - core.global_position)
		_aim_turret(dt, 1.6, 0.0)
		return
	match doing:
		Do.CIRCLE:
			_circle(dt)
			if limping():
				if _rest <= 0.0 and sight and not is_hauled:
					_begin(Do.BURST if has(&"Turret") else Do.ROCKETS)
			elif _puck:
				pass
			elif _rest <= 0.0 and sight and has(&"Turret") and not is_hauled and _in_reach() and may_attack():
				_attacks += 1
				_begin(Do.AIM)
			elif _rest <= 0.0 and sight and not has(&"Turret") and may_attack():
				_begin(Do.ROCKETS)
		Do.AIM:
			fly_at(_drift(4.0))
			face(aim_point() - core.global_position)
			_aim_turret(dt, 2.6, 0.0)
			_show_beam(clampf(since / AIM_TIME, 0.15, 1.0))
			if _blind > 0.45 or not _in_reach():
				attack_over()
				_begin(Do.CIRCLE, 0.8)
			elif since >= AIM_TIME:
				_begin(Do.ROCKETS if _attacks % 3 == 0 else Do.BURST)
		Do.BURST:
			fly_at(_drift(3.0))
			face(aim_point() - core.global_position)
			_aim_turret(dt, 1.15 if not limping() else 0.9, 0.5)
			_burst(dt)
		Do.ROCKETS:
			fly_at(_drift(3.0))
			face(aim_point() - core.global_position)
			_fire_rockets(dt)
		Do.COOL:
			fly_at(_drift(1.6) + Vector3.DOWN * (0.6 if core.global_position.y > ground_at(core.global_position) + lowest else 0.0))
			face(aim_point() - core.global_position)
			_aim_turret(dt, 0.8, 0.0)
			if since >= COOL_TIME:
				if randf() < 0.35:
					_begin(Do.HIDE)
				else:
					_begin(Do.CIRCLE, randf_range(0.7, 1.4))
		Do.HIDE:
			if _spot == Vector3.INF or since > 2.6 or fly_to(_spot, 13.0, 2.5):
				_begin(Do.CIRCLE, randf_range(0.6, 1.4))
			face(core.linear_velocity if core.linear_velocity.length() > 5.0 else aim_point() - core.global_position)
			_aim_turret(dt, 1.5, 0.0)
		Do.DODGE:
			fly_at(_dash)
			if since > 0.55:
				_begin(Do.CIRCLE, 1.0)
		Do.SHAKE:
			_shake_off()
		Do.TOW:
			_tow()


func _begin(what: Do, rest := 1.4) -> void:
	var was := doing
	doing = what
	since = 0.0
	if what != Do.AIM and _beam.on:
		_beam.off()
	match what:
		Do.CIRCLE:
			_rest = rest
			_spot_age = 99.0
			if was in [Do.AIM, Do.BURST, Do.ROCKETS]:
				attack_over()
		Do.AIM:
			Fx.play(&"hornet_spin", _turret.global_position, 1.0)
		Do.BURST:
			_left = ROUNDS if not limping() else 7
			_gap = 0.0
		Do.ROCKETS:
			_left = 2
			_gap = 0.25
		Do.COOL:
			attack_over()
		Do.HIDE:
			_spot = _cover()
			_spot_age = 0.0


## The turret hangs under the body: only what is level with it or lower can be shot at.
func _in_reach() -> bool:
	var to := aim_point() - (core.global_transform * YAW_AT)
	return atan2(to.y, Vector2(to.x, to.z).length()) < deg_to_rad(8.0) and to.length() < 60.0


## Keeps going round while it does something else.
func _drift(speed: float) -> Vector3:
	var out := core.global_position - aim_point()
	out.y = 0.0
	return out.cross(Vector3.UP).normalized() * speed * _side


## Goes round the player from place to place, and turns about now and then.
func _circle(dt: float) -> void:
	_spot_age += dt
	if _tied > 0 and _yank():
		return
	if _spot_age > 3.2 or _spot == Vector3.INF:
		_pick_spot()
	if fly_to(_spot, 11.0 if not limping() else 5.0, 3.0):
		_pick_spot()
	face(aim_point() - core.global_position)
	_aim_turret(dt, 1.6, 0.0)


## On a cable: every few seconds it drops back to get some slack, and then throws all it has against
## it. That may tear off its own rotor. False while it does something else.
func _yank() -> bool:
	var tug := Vector3.ZERO
	for p in parts:
		if p != core and p.pull.length_squared() > 1.0e6:
			tug += p.pull
	if tug.length_squared() > 1.0e6:
		_leash = tug.normalized()
	if _leash == Vector3.ZERO:
		return false
	_yank_t += get_physics_process_delta_time()
	if _yank_t < 0.0:
		return false
	if _yank_t < 0.9:
		fly_at(_leash * 10.0 + Vector3.UP * 1.0)
	elif _yank_t < 3.2 and not (tug.length() > 3000.0 and _yank_t > 1.3):
		fly_at(-_leash * 24.0 + Vector3.UP * 2.0)
	else:
		if _yank_t < 3.2:
			# Brought up short: that leaves it hanging in its harness for a moment.
			open_up(1.5, &"tied")
		_yank_t = -1.8
	face(aim_point() - core.global_position)
	return true


func _pick_spot() -> void:
	_spot_age = 0.0
	var p := aim_point()
	var out := core.global_position - p
	var now := atan2(out.z, out.x)
	if randf() < 0.3:
		_side = -_side
	_ring = randf_range(20.0, 27.0)
	_high = randf_range(9.0, 15.0) if not limping() else randf_range(6.0, 8.0)
	if not clear(p, p + Vector3.UP * 25.0) and _window(p, now):
		return
	var best := Vector3.INF
	for k in 4:
		var a := now + _side * randf_range(0.35, 0.75) * (1.0 + k * 0.5)
		var at := p + Vector3(cos(a) * _ring, 0.0, sin(a) * _ring)
		at.y = maxf(p.y + _high, lowest)
		if not fits(at, reach + 1.6) or not clear(at, p):
			continue
		if clear(core.global_position, at):
			_spot = at
			return
		if best == Vector3.INF:
			best = at
		if k == 1:
			_side = -_side
	_spot = best if best != Vector3.INF else p + Vector3(cos(now) * _ring, maxf(p.y + _high, 16.0) - p.y, sin(now) * _ring)


## The player is under a roof: down to the windows, and in the one it sees them through.
func _window(p: Vector3, now: float) -> bool:
	for k in 14:
		var a := now + _side * 0.32 * k * (1.0 if k % 2 == 0 else -1.0)
		var r := randf_range(12.0, 26.0)
		var at := Vector3(p.x + cos(a) * r, p.y + randf_range(0.2, 2.2), p.z + sin(a) * r)
		if at.y > ground_at(at) + 2.6 and fits(at, reach + 0.8) and sees(at, p) and clear(core.global_position, at):
			_spot = at
			return true
	return false


## A place the player does not see, not far off. INF when there is none.
func _cover() -> Vector3:
	var p := aim_point()
	for k in 6:
		var a := randf() * TAU
		var at := core.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(9.0, 20.0)
		at.y = clampf(core.global_position.y + randf_range(-4.0, 3.0), lowest, 26.0)
		if clear(core.global_position, at) and not clear(at, p) and fits(at, reach + 1.6):
			return at
	return Vector3.INF


## Looks for things thrown at it and for a player on its back.
func _watch(dt: float) -> void:
	var exo := target
	var on := core.global_transform.affine_inverse() * (exo.global_position + Vector3.UP * 0.6)
	var near := absf(on.x) < 2.6 and absf(on.z) < 2.4 and on.y > 0.2 and on.y < 3.4
	_ridden = _ridden + dt if near else maxf(_ridden - dt * 2.0, 0.0)
	if near and exo.has_method(&"is_on_floor") and exo.is_on_floor():
		# It carries most of the exo's weight, and tips to the side it stands on: a rider steers.
		core.apply_force(Vector3.DOWN * RIDER_WEIGHT, exo.global_position - core.global_position)
	if _ridden > 1.5 and _shake_wait <= 0.0 and doing != Do.SHAKE and not limping():
		if doing in [Do.AIM, Do.BURST, Do.ROCKETS]:
			attack_over()
		_begin(Do.SHAKE)
		return
	_look_out -= dt
	if _look_out > 0.0:
		return
	_look_out = 0.1
	_low = limping() and core.global_position.y - ground_at(core.global_position) < 3.6 and core.linear_velocity.y < 1.0
	if _dodge_wait > 0.0 or not doing in [Do.CIRCLE, Do.HIDE] or limping() or tied():
		return
	var me := core.global_position
	for n in Phys.around(self, me, 14.0, Layers.LOOSE | Layers.SHOTS, 24):
		var b := n as RigidBody3D
		if b == null or b.mass < 60.0:
			continue
		var to := me - b.global_position
		var v := b.linear_velocity - core.linear_velocity
		if v.dot(to.normalized()) < 9.0:
			continue
		# Would it come near at all?
		var miss := (to - v * clampf(to.dot(v) / v.length_squared(), 0.0, 2.0)).length()
		if miss > 3.6:
			continue
		var aside := v.cross(Vector3.UP).normalized()
		if aside.dot(core.global_position - b.global_position) < 0.0:
			aside = -aside
		if not clear(me, me + aside * 8.0):
			aside = -aside
		_dash = aside * 15.0 + Vector3.UP * 2.0
		_dodge_wait = 4.0
		_begin(Do.DODGE)
		Fx.play(&"hornet_dodge", me, 1.0, aside)
		return


## Somebody rides it: it rolls from side to side and brushes along the nearest wall.
func _shake_off() -> void:
	var me := core.global_position
	if since < 0.05 or _dash == Vector3.ZERO:
		_dash = core.global_basis.x * 9.0
		for k in 8:
			var d := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
			if not clear(me, me + d * 14.0):
				_dash = d * 7.0
				break
	fly_at(_dash * (1.0 if since < 1.0 else -0.8) + Vector3.UP * 2.0)
	if since > 1.9:
		_shake_wait = 4.5
		_ridden = 0.0
		_dash = Vector3.ZERO
		_begin(Do.CIRCLE, 1.0)


## Somebody hangs on it by his hook, and it is in step: it takes him for a ride. Up and away with
## him past the houses, its gun silent, until it rolls over so hard that the hook comes out.
func _tow() -> void:
	var me := core.global_position
	if _on_hook == null or not is_instance_valid(_on_hook):
		_dash = Vector3.ZERO
		_begin(Do.CIRCLE, _rest)
		return
	var away := me - _on_hook.global_position
	if _dash == Vector3.ZERO:
		away.y = 0.0
		away = away.normalized() if away.length() > 2.0 else -core.global_basis.z
		_dash = away
		for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			if clear(me, me + away.rotated(Vector3.UP, turn) * 26.0):
				_dash = away.rotated(Vector3.UP, turn)
				break
	fly_at(_dash * 18.0 + Vector3.UP * (5.0 if me.y - ground_at(me) < 22.0 else 0.0))
	face(_dash)
	if since < TOW_TIME + TOW_ROLL:
		return
	var off := (_on_hook.global_position - me).normalized()
	var hook: Variant = _on_hook.get(&"grapple")
	if hook is Object and (hook as Object).has_method(&"let_go"):
		(hook as Object).call(&"let_go", &"lost")
	_on_hook.set(&"velocity", (_on_hook.get(&"velocity") as Vector3) + off * 7.0)
	Fx.play(&"hornet_dodge", me, 1.0, -off)
	_on_hook = null
	_dash = Vector3.ZERO
	_begin(Do.CIRCLE, 0.4)


## Not by the wall he swings or throws it into: that crash is what the last opening was good for.
func open_up(seconds: float, why: StringName) -> void:
	if not is_hauled and _wary < SWING_REST - 2.0:
		super(seconds, why)


## Something threw it out of step (`open_up`): what it was about to do comes to nothing.
func _out_of_step(_why: StringName, seconds: float) -> void:
	if doing in [Do.AIM, Do.BURST, Do.ROCKETS]:
		_begin(Do.CIRCLE, 1.0)
	_rest = maxf(_rest, seconds + 0.5)
	_by_hand(true)


func _in_step(_used: bool) -> void:
	_by_hand(false)


## Whoever is near it while it stands open can tear its gun or a rotor off it.
func _by_hand(on: bool) -> void:
	for id: StringName in [&"Turret"] + POD_IDS:
		if not has(id):
			continue
		if _braced > 0.0 and id != &"Turret":
			part(id).set_meta(&"rip", &"never")
		elif on:
			part(id).set_meta(&"rip", &"always")
		else:
			part(id).remove_meta(&"rip")


func _hooked(_part: RobotPart, by: Node, kind: StringName) -> void:
	if kind == &"grapple" and by == target and swings_for() == 0.0:
		# It does not let that spoil its aim: a hook now and then would keep it from ever firing.
		_on_hook = target
	elif doing == Do.AIM:
		_begin(Do.CIRCLE, 1.5)


func _unhooked(_part: RobotPart, _by: Node, kind: StringName) -> void:
	if kind == &"grapple":
		_on_hook = null


## A cable on it: it goes on fighting on its leash, but the shock spoils its aim.
func _tethered(_part: RobotPart, count: int) -> void:
	if count > _tied and doing == Do.AIM:
		_begin(Do.CIRCLE, 1.2)
	_tied = count
	if count == 0:
		_leash = Vector3.ZERO
		_yank_t = 0.0


func hauled(on: bool) -> void:
	var was := is_hauled
	super(on)
	if on:
		if doing != Do.CIRCLE:
			_begin(Do.CIRCLE, 2.0)
		_left = 0
		_gap = 0.2
		if not was:
			_crash_left = SWING_MOST
			_crash_pod = rotors_left() < 4
	elif was:
		# It has to find its balance first. That is no new opening: being swung was what the last one
		# was good for.
		_down_used = true
		open_left = 0.0
		_begin(Do.CIRCLE, 1.6)


func caught_by_puck(on: bool) -> void:
	super(on)
	_puck = on
	if on:
		open_up(2.4, &"tied")


func stun(seconds: float) -> void:
	super(seconds)
	if stun_left > 0.0 and doing in [Do.AIM, Do.BURST, Do.ROCKETS]:
		_begin(Do.CIRCLE, 2.0)


# --- the gun -------------------------------------------------------------------------------


## Turns the turret toward the player, `rate` radians a second at most. `ahead` 0..1 is how much
## of the player's running it allows for.
func _aim_turret(dt: float, rate: float, ahead: float) -> void:
	if not has(&"Turret"):
		return
	var pivot := core.global_transform * (YAW_AT + PITCH_AT)
	var at := aim_point()
	if ahead > 0.0:
		at += target_velocity() * (pivot.distance_to(at) / ROUND_SPEED) * ahead
	_aim_at = _aim_at.lerp(at, 1.0 - exp(-14.0 * dt)) if _aim_at.distance_to(at) < 30.0 else at
	var to := core.global_basis.orthonormalized().transposed() * (_aim_at - pivot)
	var yaw := atan2(-to.x, -to.z)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), PITCH_LOW, PITCH_HIGH)
	_yaw = rotate_toward(_yaw, yaw, rate * dt)
	_pitch = move_toward(_pitch, pitch, rate * dt)
	_aimed = maxf(absf(angle_difference(_yaw, yaw)), absf(_pitch - pitch))


func muzzle(side := 1.0) -> Vector3:
	return _gun_frame() * Vector3(MUZZLE.x * side, MUZZLE.y, MUZZLE.z)


func gun_dir() -> Vector3:
	return -_gun_frame().basis.z


func _gun_frame() -> Transform3D:
	return core.global_transform * Transform3D(Basis(Vector3.UP, _yaw), YAW_AT) * Transform3D(Basis(Vector3.RIGHT, _pitch), PITCH_AT)


func _show_beam(level: float) -> void:
	if not has(&"Turret"):
		return
	var f := _gun_frame()
	var from := f * LENS
	var dir := -f.basis.z
	var r := Phys.ray(self, from, from + dir * 90.0, Layers.WORLD | Layers.LOOSE | Layers.PLAYER, _rids())
	var blink := 1.0 if since < AIM_TIME - 0.28 else 0.45 + 0.55 * float(int(since * 24.0) % 2)
	_beam.aim(from, r.position if r else from + dir * 90.0, level * blink)


func _rids() -> Array[RID]:
	var out: Array[RID] = []
	for p in parts:
		out.append(p.get_rid())
	return out


func _burst(dt: float) -> void:
	if not has(&"Turret"):
		_begin(Do.COOL)
		return
	_gap -= dt
	while _gap <= 0.0 and _left > 0:
		_gap += ROUND_GAP
		_left -= 1
		var dir := gun_dir()
		# It cannot shoot upwards, however the body leans.
		if dir.y > 0.14:
			continue
		_shoot(dir, 0.011 if not limping() else 0.10, ROUND_AMOUNT)
	if _left <= 0 and _gap <= 0.02:
		if limping():
			_begin(Do.CIRCLE, 1.6)
		else:
			_begin(Do.COOL)


func _shoot(dir: Vector3, wild: float, amount: float) -> void:
	dir = (dir + Vector3(randfn(0.0, wild), randfn(0.0, wild * 0.8), randfn(0.0, wild))).normalized()
	var from := muzzle(1.0 if _left % 2 == 0 else -1.0)
	AirShots.fire(from, dir * ROUND_SPEED, amount, self)
	shots_fired += 1
	_recoil = 1.0
	Fx.play(&"hornet_shot", from, 1.0, dir)
	core.apply_impulse(-dir * 60.0, from - core.global_position)
	motion.kick(&"Turret", -dir * 0.11, Vector3.ZERO)


## On the hook it fires in short bursts at nothing: whoever swings it has a gun that points
## wherever the thing happens to point, at other robots too.
func _panic(dt: float) -> void:
	if not has(&"Turret") or stun_left > 0.0:
		return
	_gap -= dt
	_yaw = wrapf(_yaw + sin(_clock * 2.3) * 3.0 * dt, -PI, PI)
	_pitch = move_toward(_pitch, -0.1, dt)
	if _gap > 0.0:
		return
	if _left <= 0:
		_left = 5
		_gap = 0.55
		return
	_left -= 1
	_gap = 0.09
	_shoot(gun_dir(), 0.05, ROUND_AMOUNT)


func _fire_rockets(dt: float) -> void:
	_gap -= dt
	if _gap > 0.0:
		return
	if _left <= 0:
		_begin(Do.COOL)
		return
	var side := 1.0 if _left % 2 == 1 else -1.0
	var from := core.global_transform * Vector3(TUBE_AT.x * side, TUBE_AT.y, TUBE_AT.z - 0.5)
	var dir := (-core.global_basis.z + core.global_basis.x * side * 0.25 + (aim_point() - from).normalized() * 0.6).normalized()
	# Not into a wall right in front of it: the blast would be its own.
	if not clear(core.global_position, from + dir * 10.0):
		_gap = 0.1
		if since > 1.8:
			_begin(Do.CIRCLE, 0.8)
		return
	_left -= 1
	_gap = 0.4 if _left > 0 else 0.3
	AirRocket.launch(from, dir, target, self, core.linear_velocity)
	rockets_fired += 1


# --- flying --------------------------------------------------------------------------------


## The wished change of speed becomes a lean and four pushes.
func _thrust(accel: Vector3, dt: float) -> void:
	var g := _gravity()
	var up := core.global_basis.y
	var most := TILT_HARD if doing in [Do.DODGE, Do.SHAKE, Do.TOW] or (_tied > 0 and _yank_t > 0.0) else TILT
	var live := rotors_running()
	if live > 2 and not is_hauled and doing != Do.SHAKE:
		accel = _keep_off(accel, dt)
	if live < 4:
		# It sinks and wanders, and just keeps itself off the street.
		accel.x *= 0.4
		accel.z *= 0.4
		accel.y = minf(accel.y, 1.0) - 0.5 if not _low else maxf(accel.y, 3.0)
	var all := accel + Vector3.UP * g
	all.y = maxf(all.y, g * 0.25)
	var flat := Vector2(all.x, all.z)
	var limit := all.y * tan(most)
	if flat.length() > limit:
		flat = flat.normalized() * limit
		all.x = flat.x
		all.z = flat.y
	var lean := all.normalized()
	if doing == Do.SHAKE:
		lean = (lean + core.global_basis.x * sin(since * 7.0) * 1.25).normalized()
	elif doing == Do.TOW and since > TOW_TIME:
		lean = (up + core.global_basis.x * 2.0).normalized()  # over and over, as fast as it can
	var weight := core.mass * g
	var total := core.mass * maxf(all.dot(up), g * 0.2)

	# How it should turn, from how far its up is off the wished lean.
	var w := core.angular_velocity
	var off := up.cross(lean)
	if up.dot(lean) < 0.0 and off.length_squared() < 0.01:
		off = core.global_basis.x
	var flat_w := w - up * w.dot(up)
	var turn := off * 30.0 - flat_w * 8.5
	var inertia := core.get_inverse_inertia_tensor().inverse()
	var torque := core.global_basis.transposed() * (inertia * turn)

	# Four pushes that give this lift and this torque.
	var com := core.center_of_mass
	var xx := 0.0
	var zz := 0.0
	for p in POD_AT:
		xx += (p.x - com.x) * (p.x - com.x)
		zz += (p.z - com.z) * (p.z - com.z)
	var power := control * (1.0 if stun_left <= 0.0 else 0.45)
	var top := weight * ROTOR_PUSH * power
	var yaw_grip := 0.0
	for i in 4:
		var on := _runs(i)
		_jam[i] = maxf(_jam[i] - dt, 0.0)
		var r := POD_AT[i] - com
		var f := 0.0
		if on:
			var share := 0.25
			if live == 3:
				# The one across from the lost rotor eases off, the other two carry.
				share = 0.08 if not _runs(OPPOSITE[i]) else 0.46
			elif live < 3:
				share = 0.12
			f = clampf(total * share - torque.x * r.z / zz + torque.z * r.x / xx, 0.0, top)
			if live < 3:
				f = minf(f, weight * 0.12)
		# Motors need a moment.
		_push[i] = lerpf(_push[i], f, 1.0 - exp(-22.0 * dt))
		if on:
			yaw_grip += 0.25
			core.apply_force(up * _push[i], core.global_basis * POD_AT[i])
		_spin[i] = move_toward(_spin[i], (0.55 + 0.45 * _push[i] / maxf(top, 1.0)) if on and live >= 3 else (0.25 if on else 0.0), dt * (3.0 if on else 2.2))

	# Turning about its own up: the rotors' drag, so it is weak, and with a rotor lost it wins.
	var yaw_want := 0.0
	if live == 3:
		yaw_want = 2.6 * _side - w.dot(up)
		# A spinning top stays up better than its three rotors could manage.
		core.apply_torque(inertia * (turn * 0.42))
	elif live < 3:
		yaw_want = 5.0 * _side - w.dot(up)
		core.apply_torque(inertia * (core.global_basis.x * 0.9 + core.global_basis.z * 0.6 * _side) * 2.0)
		yaw_grip = 1.0
	else:
		yaw_want = -w.dot(up)
		if _look_at.length_squared() > 0.01:
			yaw_want += clampf((-core.global_basis.z).signed_angle_to(_look_at, Vector3.UP) * 2.2, -turn_rate, turn_rate)
	core.apply_torque((inertia * up * yaw_want * 6.0).limit_length(YAW_MASS * maxf(yaw_grip, 0.0) * 1.6))
	# A lean takes too long to get out of the way: jets on its sides do the first bit.
	if doing == Do.DODGE and since < 0.2 and live == 4:
		core.apply_central_force(_dash.normalized() * core.mass * DASH_PUSH * power)
	# Air on a body this size.
	core.apply_central_force(-core.linear_velocity * core.mass * 0.12)


## Whatever it wants, it does not fly into a wall by itself: near one it may only go as fast as
## it can still stop. Two feelers a tick: one of eight all round, one of three the way it goes
## (its middle and both sides, or the corner of a house slips through between them).
func _keep_off(accel: Vector3, dt: float) -> Vector3:
	var me := core.global_position
	var v := core.linear_velocity
	_feeler = (_feeler + 1) % 24
	_probe(_feeler % 8, FEELERS[_feeler % 8], me, v)
	var ahead := Vector3(v.x, 0.0, v.z)
	if ahead.length_squared() > 4.0:
		ahead = ahead.normalized()
		var k := _feeler % 3
		_probe(8 + k, ahead, me + ahead.cross(Vector3.UP) * (k - 1) * (reach + 0.6), v)
	for k in 11:
		if _room[k] == INF:
			continue
		var way := _ways[k]
		var toward := v.dot(way)
		_room[k] -= toward * dt
		var left := _room[k] - reach - 1.0
		var may := sqrt(9.0 * left) if left > 0.0 else left * 1.5
		if toward > may:
			accel -= way * (maxf(accel.dot(way), 0.0) + (toward - may) * 4.0)
			if k > 7:
				# Only one side would touch: slide past on the other.
				accel -= way.cross(Vector3.UP) * (k - 9) * 6.0
	return accel


func _probe(k: int, way: Vector3, from: Vector3, v: Vector3) -> void:
	_ways[k] = way
	var far := reach + 3.0 + maxf(v.dot(way), 0.0) * 1.3
	var open := room_to(from, way, far, FEELER)
	_room[k] = open + FEELER if open < far - 0.05 else INF


## The rotors do the turning (`_thrust`).
func _turn(_dt: float) -> void:
	pass


func face(dir: Vector3) -> void:
	super(dir)
	_look_at = Vector3(dir.x, 0.0, dir.z)


func _move(dt: float) -> void:
	# Full power against a cable.
	climb = 12.0 if _yank_t > 0.0 and _tied > 0 else 6.5
	# On three rotors it drops all by itself, and could not stop in time.
	sags = 0.0 if rotors_left() < 4 else (3.4 if rotors_running() < 4 else 5.0)
	super(dt)
	if _braced > 0.0:
		_braced -= dt
		if _braced <= 0.0:
			_by_hand(is_open())
	_flew = core.linear_velocity
	_crash_age += dt
	_crash_rest += dt
	_bothered = maxf(_bothered - dt, 5.0 if tied() or _ridden > 0.0 or _puck else 0.0)
	# Nothing in this city can throw it faster than this (two bodies that overlap might).
	core.linear_velocity = core.linear_velocity.limit_length(75.0)
	if is_hauled or flung:
		# Six metres of machine on a hook swing, they do not whirl.
		core.angular_velocity = (core.angular_velocity * exp(-2.0 * dt)).limit_length(8.0)
	if falling():
		_go_down(dt)


## Falling with two rotors gone: whatever it meets at speed ends it.
func _go_down(dt: float) -> void:
	_fall += dt
	if _burning == null:
		_burning = Fx.loop(&"robot_burn", self)
		Fx.play(&"hornet_crash", core.global_position, 1.0)
	var jolt := (core.linear_velocity - _was_v).length()
	_was_v = core.linear_velocity
	if _fall > 0.3 and (jolt > 5.0 or (core.linear_velocity.length() < 1.5 and _fall > 1.0)) or _fall > 9.0:
		die()


func _pose(dt: float) -> void:
	# At its end it reels low over the street, and only what is under the hatch is left to take.
	var ends := hull01() < 0.2 and stun_left > 0.0
	if ends != _ends:
		_ends = ends
		for p in _pods:
			if is_instance_valid(p) and not p.loose:
				p.weak = not ends
	var cools := ends or doing == Do.COOL and since < COOL_TIME - 0.25
	var out_of_step := is_open()
	_open = move_toward(_open, 1.0 if cools else 0.0, dt * 4.0)
	if out_of_step and not cools:
		# The hatch claps, and what is under it flares.
		_open = 0.12 + 0.3 * absf(sin(_clock * 16.0))
		_spark -= dt
		if _spark <= 0.0:
			_spark = randf_range(0.08, 0.2)
			_throw_sparks()
	_hatch.rotation.x = -deg_to_rad(74.0) * smoothstep(0.0, 1.0, _open)
	var bare := cools and _open > 0.5
	if _battery.weak != bare:
		_battery.weak = bare
		_battery.weak_scale = 2.5
	_battery.set_glow(0.35 + 2.4 * _open + (4.0 * absf(sin(_clock * 23.0)) if out_of_step else 0.0))
	_recoil = move_toward(_recoil, 0.0, dt * 9.0)
	if has(&"Turret"):
		_turret.goal = _turret.goal * Transform3D(Basis(Vector3.UP, _yaw), Vector3.ZERO)
		_pitcher.rotation.x = _pitch
		_barrels.position.z = 0.14 * _recoil
	if _hum:
		_hum.level = clampf(0.45 + 0.03 * core.linear_velocity.length() + 0.25 * _push.max() / (core.mass * _gravity() * ROTOR_PUSH), 0.0, 1.0)


## From the rotor that jams or is gone, else out of the clapping hatch.
func _throw_sparks() -> void:
	var at := core.global_transform * HATCH_AT
	for i in 4:
		if _jam[i] > 0.0 or not has(POD_IDS[i]):
			at = core.global_transform * POD_AT[i]
			break
	Fx.play(&"spark", at, 0.6, (Vector3.UP + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))).normalized())


func _process(dt: float) -> void:
	for i in 4:
		if not is_instance_valid(_rotors[i]):
			continue
		var s := _spin[i]
		if s > 0.01:
			_rotors[i].rotate_y((1.0 if i == 0 or i == 3 else -1.0) * s * 27.0 * dt)
		var smear := snappedf(clampf((s - 0.2) * 1.5, 0.0, 1.0), 0.05)
		if smear != _smear[i]:
			_smear[i] = smear
			_blurs[i].visible = smear > 0.0
			_blurs[i].set_instance_shader_parameter(&"level", smear)


# --- being hurt ----------------------------------------------------------------------------


func _part_hurt(part: RobotPart, hit: Hit) -> float:
	if hit.by == Game.exo and hit.by:
		_bothered = 5.0
	var amount := hit.amount
	if hit.kind == Hit.SLAM and hit.stun < 1.0:
		# Flying into it with the plate up shakes it, and no more: it takes a slam from above.
		hit.stun = minf(hit.stun, OPENS_FROM - 0.05)
	if hit.kind == Hit.CRUSH or hit.kind == Hit.SHOCK and (is_hauled or _wary > SWING_REST - 2.5):
		hit.amount = _of_crash(part, amount)
	elif is_open() and hit.by_player() and hit.kind in [Hit.PILE, Hit.SPIKE] and (hit.heavy or amount >= HEAVY_BLOW):
		var most := BATTERY_MOST if part == _battery and part.weak else OPEN_MOST
		var share := maxf(OPEN_HEAVY, part.weak_scale * 1.3 if part.weak else part.armor)
		hit.heavy = true
		hit.amount = minf(amount, max_hull * most / share)
		if POD_IDS.has(part.id) and _braced <= 0.0:
			part.hp = minf(part.hp, hit.amount * 0.9)  # that rotor is gone
	elif POD_IDS.has(part.id):
		# A rotor takes only what it has: losing it is worse than the hull it costs.
		hit.amount = minf(amount, minf(maxf(part.hp, 1.0), POD_HP * 0.6))
	elif part == _battery and part.weak:
		hit.amount = minf(amount, max_hull * BATTERY_MOST / part.weak_scale)
	if hit.via is AirRocket and hit.by_player():
		open_up(2.0, &"guard")  # its own rocket, sent back
	if _braced > 0.0 and POD_IDS.has(part.id):
		part.hp = maxf(part.hp, hit.amount + 1.0)
	var lost := super(part, hit)
	hit.amount = amount
	return lost


## What a part takes of a crash that is going on, or starts now.
func _of_crash(part: RobotPart, amount: float) -> float:
	var swung := is_hauled or _wary > SWING_REST - 2.5 or (_wary > 0.0 and flung)
	if (_crash_rest > CRASH_REST or _crash_age > CRASH_LONG) and not swung:
		_crash_age = 0.0
		_crash_left = CRASH_MOST
		# On three rotors it nurses them: a crash never takes the one that keeps it up.
		_crash_pod = rotors_left() < 4
	_crash_rest = 0.0
	var share := part.weak_scale if part.weak else part.armor
	if POD_IDS.has(part.id):
		amount = minf(amount, maxf(part.hp, 1.0))
		if amount >= part.hp:
			if _crash_pod:
				amount = maxf(part.hp - 6.0, 0.0)
			_crash_pod = true
	amount = minf(amount, _crash_left / maxf(share, 0.05))
	_crash_left -= amount * share
	return amount


## Hard knocks: rubble in a rotor stops it or breaks it off, a wall at speed hurts whatever
## part met it. (What rubble does to the rest of it comes from `Wreck`.)
func _part_hit(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	if dead or part.loose:
		return
	if not other.is_in_group(&"loose"):
		# A blow sends a light part off its place much faster than the machine it hangs on.
		speed = minf(speed, _flew.length() + 10.0)
	var i := POD_IDS.find(part.id)
	var dir := (part.global_position - at).normalized()
	if other.is_in_group(&"player"):
		# Feet first into a rotor.
		if i >= 0 and speed > 7.0 and _jam[i] <= 0.0:
			_jam_rotor(i, 3.0, at)
			_part_hurt(part, Hit.make(Hit.SLAM, speed * 2.5, at, dir, other, other))
		return
	if other.is_in_group(&"loose"):
		if i >= 0 and impulse > 900.0:
			_jam_rotor(i, 3.0, at)
			# Blades that run into concrete chew themselves up.
			var points := Hit.crush_points(minf(Phys.mass(other), 600.0), speed) * 8.0
			if points > 6.0:
				var by: Node = other.get_meta(&"by") if other.has_meta(&"by") else null
				_part_hurt(part, Hit.make(Hit.CRUSH, points, at, dir, by if is_instance_valid(by) else null, other))
		return
	if other is RobotPart:
		super(part, other, impulse, at, speed)
		return
	if speed < 4.0:
		return
	if not flung and _bothered <= 0.0 and not limping():
		# It brushed against a house all by itself. The rings round the rotors are there for that.
		Fx.thud(at, 80.0, speed, &"robot")
		return
	var by := _thrower()
	# And what it does to itself with nobody near it does not end it.
	var h := Hit.make(Hit.CRUSH, minf((speed - 4.0) * 8.5, 170.0) * (1.0 if flung or _bothered > 0.0 else 0.2), at, dir, by, other)
	h.speed = speed
	_part_hurt(part, h)
	if speed > 7.0:
		Hit.deal(other, Hit.make(Hit.CRUSH, Hit.crush_points(mass_total, speed) * 1.5, at, -dir, by if by else self, self, impulse))
	if not dead and i >= 0 and has(part.id) and speed > 6.0:
		_jam_rotor(i, 1.2, at)


## Who swung or threw it: the gadgets leave their mark on the part they hold.
func _thrower() -> Node:
	if not flung:
		return null
	for n: Node in [self] + parts:
		if n.has_meta(&"by") and is_instance_valid(n.get_meta(&"by")):
			return n.get_meta(&"by")
	return null


func _jam_rotor(i: int, seconds: float, at: Vector3) -> void:
	if _jam[i] <= 0.0:
		Fx.play(&"hornet_jam", at, 1.0)
	_jam[i] = maxf(_jam[i], seconds)
	if seconds >= 1.0:
		open_up(clampf(seconds, 1.2, 2.2), &"jam")


## Only what pulls at it (a cable, a swing) tears a part off, not somebody's boots and no wall.
func _part_torn(part: RobotPart) -> void:
	if part == _battery or not (_tied > 0 or is_hauled) or (_braced > 0.0 and POD_IDS.has(part.id)):
		return
	super(part)


func _lost(p: RobotPart) -> void:
	super(p)
	if p.has_meta(&"loose_mass"):
		p.mass = p.get_meta(&"loose_mass")
	var i := POD_IDS.find(p.id)
	if i >= 0:
		_spin[i] = 0.35
		var smoke: Variant = Fx.loop(&"robot_burn", core, POD_AT[i] + Vector3(0, -0.2, 0))
		if smoke:
			smoke.level = 0.45
		if not dead:
			_braced = ROTOR_REST
			_by_hand(is_open())
			_beam.off()
			if doing in [Do.AIM, Do.BURST, Do.ROCKETS]:
				attack_over()
			doing = Do.CIRCLE
			since = 0.0
			_rest = 1.6
			_was_v = core.linear_velocity
			open_up(2.2, &"jam")
	elif p == _turret:
		_beam.off()


func _die(hit: Hit) -> void:
	_beam.off()
	if _hum:
		_hum.stop()
	if _burning:
		_burning.stop()
	super(hit)


## Only what is open to a blow now: the rotors always, the battery while it cools.
func weak_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in parts:
		if p.weak and not p.loose:
			out.append(p.global_position + p.global_basis.y * 0.15)
	return out
