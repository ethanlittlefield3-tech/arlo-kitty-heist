class_name LandlordRises
extends SceneShot
## The Landlord's entrance. The square shakes and bulges, a house comes up through it roof first,
## then its deck, then four legs that plant themselves one after the other. It stands up against
## the sun, and calls. The robot is placed by hand all the while (its own processing is off), and
## stands at the end exactly as Game.spawn left it.

const BURST := 1.15            ## The roof breaks through.
const OUT := 3.75              ## The deck is at the street.
const FEET: Array[float] = [3.55, 3.95, 4.30, 4.70]
const STANDS := 6.15
const CALL := 6.25
const BACK := 7.35
const END := 7.9
const DEEP := -20.1            ## The deck's middle while chimney and aerial are still under the paving.
const ROOF := 16.4             ## From the deck's middle to the roof.
const TALL := 11.3             ## The deck's middle when it stands.
const CLEAR := 17.0            ## Nobody stands closer to the hole than this.

var boss: Node3D
var stand := Transform3D.IDENTITY
var hole: SquareHole

var _exo: Node3D
var _boss_mode := Node.PROCESS_MODE_INHERIT
var _exo_mode := Node.PROCESS_MODE_INHERIT
var _spot := Vector3.ZERO
var _sun := Vector3(-0.86, 0, 0.51)
var _order: Array[int] = [0, 1, 2, 3]
var _feet: Array[Vector3] = []
var _away := 29.4
var _shown := false

func _init(who: Node3D) -> void:
	boss = who
	length = END
	hold = 1.0
	in_play = true

func name() -> String:
	return "landlord_arrives"

func begin() -> void:
	_exo = scenes.exo()
	_spot = Vector3(boss.core.global_position.x, 0, boss.core.global_position.z)
	stand = boss.core.global_transform
	_boss_mode = boss.process_mode
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	boss.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for l: LandlordLeg in boss.legs:
		_feet.append(l.at)
	var sun := scenes.get_tree().get_first_node_in_group(&"sun") as Node3D
	if sun:
		_sun = Vector3(sun.global_basis.z.x, 0, sun.global_basis.z.z).normalized()
	var eye := _eye(0.0)
	_order.sort_custom(func(a: int, b: int) -> bool: return _feet[a].distance_to(eye) > _feet[b].distance_to(eye))
	hole = SquareHole.new()
	Game.home().add_child(hole)
	hole.make(_spot, BURST, func(t: float) -> float: return _height(t) + ROOF - SquareHole.TOP)
	_place(_deck(0.0), 0.0)
	scenes.control(false)
	scenes.display(false)
	if _exo:
		_exo_mode = _exo.process_mode
		_clear_the_spot()
		_exo.process_mode = Node.PROCESS_MODE_DISABLED
	scenes.take_view(Transform3D(Basis.IDENTITY, eye).looking_at(_spot + Vector3.UP * 2.0, Vector3.UP), 50.0)
	cue(0.05, func() -> void:
		Sfx.play(&"ground_swell", _spot)
		Fx.shake(0.35))
	for i in 7:
		cue(0.2 + i * 0.15, func() -> void: Fx.play(&"dust_fall", _spot + Vector3(cos(i * 2.4), 0.05, sin(i * 2.4)) * (2.0 + i * 0.8), 0.7, Vector3.UP))
	cue(BURST, func() -> void:
		Sfx.play(&"house_rise", _spot)
		Fx.play(&"collapse", _spot + Vector3.UP, 2.6)
		Fx.shake(0.8))
	# The second and the third heave push the dust out over the square, low and quick: what stands in
	# it at the end has to be seen.
	for t: float in [BURST + 0.85, BURST + 1.72]:
		cue(t, func() -> void:
			Fx.play(&"building_groan", _spot + Vector3.UP * 5.0, 2.0)
			for i in 6:
				Fx.play(&"robot_step", _spot + _around(i * TAU / 6.0 + t, 7.5), 3.2)
			Fx.shake(0.6))
	for i in 4:
		cue(FEET[i], func() -> void: _foot_down(_feet[_order[i]]))
	cue(OUT + 1.25, func() -> void: Fx.play(&"metal_groan", _spot + Vector3.UP * 6.0, 3.0))
	# Getting up it sheds what still lies on its deck: grit in the light under it.
	for i in 11:
		cue(OUT + 0.95 + i * 0.17, func() -> void:
			var rim := _around(i * 2.4, 6.4)
			Fx.play(&"dust_fall", boss.core.global_transform * Vector3(rim.x, -0.8, rim.z), 1.1, Vector3.DOWN))
	cue(STANDS - 0.05, func() -> void: Fx.shake(0.4))
	cue(CALL, func() -> void:
		Fx.play(&"landlord_call", _spot + Vector3.UP * 14.0, 3.0)
		Fx.shake(0.5))
	cue(BACK, _look_at_it)

static func _around(a: float, r: float) -> Vector3:
	return Vector3(cos(a) * r, 0.05, sin(a) * r)

func _foot_down(at: Vector3) -> void:
	Fx.play(&"landlord_step", at, 1.5)
	Fx.shake(0.75)

# ---------------------------------------------------------------- where the robot is

## Up to the street in three jerks, a breath, then to its full height with a little too much swing.
static func _height(t: float) -> float:
	var y := DEEP
	y += 7.8 * _heave(t, BURST - 0.16, BURST + 0.78)
	y += 6.2 * _heave(t, BURST + 0.72, BURST + 1.66)
	y += 6.3 * _heave(t, BURST + 1.58, OUT)
	var k := part(t, OUT + 1.0, STANDS)
	y += (TALL - DEEP - 20.3) * k * k * (3.0 - 2.0 * k)
	if t > STANDS:
		y += 0.55 * exp(-(t - STANDS) * 3.0) * sin((t - STANDS) * 7.0)
	return y

static func _heave(t: float, a: float, b: float) -> float:
	var k := part(t, a, b)
	return (1.0 - pow(1.0 - k, 2.6)) * smoothstep(0.0, 0.10, k)

func _deck(t: float) -> Transform3D:
	var up := part(t, OUT + 1.0, STANDS)
	var free := part(t, BURST, BURST + 0.6) * (1.0 - up)
	# It works its shoulders loose, then gets up with the back legs first.
	var nod := 0.055 * sin(t * 5.3) * free - 0.085 * sin(PI * up)
	var roll := 0.065 * sin(t * 3.9 + 0.8) * free + 0.02 * sin(TAU * up)
	var b := stand.basis * Basis(Vector3.RIGHT, nod) * Basis(Vector3.BACK, roll)
	return Transform3D(b, Vector3(stand.origin.x, _height(t), stand.origin.z))

func _place(deck: Transform3D, t: float) -> void:
	for n in 4:
		var i: int = _order[n]
		var l: LandlordLeg = boss.legs[i]
		var fold := deck * Vector3(l.home.x * 0.62, 0.4, l.home.z * 0.66)
		var k := part(t, FEET[n] - 0.62, FEET[n])
		if k >= 1.0:
			l.at = _feet[i]
		else:
			l.at = fold.lerp(_feet[i], smoothstep(0.0, 1.0, k))
			l.at.y += 5.2 * sin(PI * pow(k, 0.72))
		l.yaw = stand.basis.get_euler().y
		l.pose(deck)
	for p: RobotPart in boss.parts:
		if p == boss.core:
			p.goal = deck
		elif not boss._is_leg(p):
			p.goal = deck * (boss._on_deck(p) as Transform3D)
		p.global_transform = p.goal

# ---------------------------------------------------------------- the camera

## Low on the side away from the sun, where the light comes through under the house at the end.
func _eye(t: float) -> Vector3:
	var side := _sun.cross(Vector3.UP)
	return _spot - _sun * (_away + 1.4 * ease_in_out(t, 3.2, 5.2)) + side * (1.6 - 1.1 * part(t, 0.0, END)) + Vector3.UP * 1.75

func frame(t: float, _dt: float) -> void:
	if t < BACK:
		_place(_deck(t), t)
		hole.at_time(t, BURST, func(at: Vector3, kg: float, speed: float) -> void: Fx.thud(at, kg, speed, &"concrete"))
		_sign(t)
		var eye := _eye(t)
		var top := maxf(_height(t) + ROOF, 1.0)
		var look := _spot + Vector3.UP * lerpf(2.2, 13.0, ease_in_out(top, 3.0, 27.0))
		var hand := Vector3(sin(t * 1.9) * 0.05 + sin(t * 4.7) * 0.02, sin(t * 2.3 + 1.0) * 0.045, 0)
		var shot := Transform3D(Basis.IDENTITY, eye + hand).looking_at(look, Vector3.UP)
		scenes.cam.global_transform = shot * Fx.shake_transform()
		scenes.cam.fov = lerpf(44.0, 64.0, ease_in_out(t, BURST, STANDS))
	var wipe := (1.0 - part(t, 0.06, 0.26)) + maxf(part(t, BACK - 0.16, BACK), 0.0) * float(t <= BACK) + (1.0 - part(t, BACK, BACK + 0.22)) * float(t > BACK)
	scenes.glass.put(&"cut", clampf(wipe, 0.0, 1.0))
	scenes.glass.put(&"smear", 0.10 * clampf(wipe, 0.0, 1.0))
	scenes.glass.put(&"bars", ease_in_out(t, 0.0, 0.3) * (1.0 - ease_in_out(t, BACK, BACK + 0.4)))
	scenes.glass.put(&"dust", 0.42 * fade_from(t, OUT + 0.4, 0.9) * part(t, OUT + 0.4, OUT + 0.7) if t < BACK else 0.0)

## The sign on its corner comes on while it stands up.
func _sign(t: float) -> void:
	var tube := boss.house.get(&"_on") as StandardMaterial3D
	var no := boss.house.get(&"_no") as StandardMaterial3D
	var lit := t > CALL or (t > BURST + 0.5 and sin(t * 43.0) + sin(t * 17.0) > 0.7)
	for m: StandardMaterial3D in [tube, no]:
		if m:
			m.emission_energy_multiplier = 3.2 if lit else 0.12
	var heart := smoothstep(OUT + 1.0, CALL, t)
	for p: RobotPart in boss.parts:
		p.set_glow(heart * (1.0 + 0.7 * fade_from(t, CALL, 0.35)))

## Back in the helmet, with the head already turned to it.
func _look_at_it() -> void:
	if _shown:
		return
	_shown = true
	scenes.give_back()
	scenes.display(true)
	if _exo:
		_exo.process_mode = _exo_mode
		if _exo.get(&"eye"):
			var from := _exo.global_position + Vector3.UP * 2.12
			var to := (_spot + Vector3.UP * 13.0) - from
			_exo.eye.yaw = atan2(-to.x, -to.z)
			_exo.eye.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.75)

## Whoever stands over the hole is put on the nearest free ground outside it.
func _clear_the_spot() -> void:
	var off := _exo.global_position - _spot
	off.y = 0.0
	if off.length() > CLEAR or _exo.global_position.y > 32.0:
		return
	var out := off.normalized() if off.length() > 0.5 else -_sun
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var p := _spot + out.rotated(Vector3.UP, turn) * (CLEAR + 4.0)
		var ground := SceneSpot.ground(boss, p)
		if ground and SceneSpot.room(boss, ground.position):
			if _exo.has_method(&"put"):
				_exo.call(&"put", Transform3D(Basis.IDENTITY, ground.position + Vector3.UP * 0.05))
			else:
				_exo.global_position = ground.position + Vector3.UP * 0.05
				_exo.set(&"velocity", Vector3.ZERO)
				if _exo.get(&"grapple") and _exo.grapple.has_method(&"let_go"):
					_exo.grapple.let_go(&"moved")
			_exo.reset_physics_interpolation()
			return

func finish() -> void:
	_sign(CALL + 9.0)
	for i in 4:
		boss.legs[i].stand(_feet[i], stand.basis.get_euler().y)
	_place(stand, 99.0)
	for p: RobotPart in boss.parts:
		p.snap(p.goal)
	# The house goes with them, and the physics server is told at once: left where the entrance
	# had it, its storeys cross the square in one tick and shoot away whatever they touch.
	var live: Breakable = boss.house.live
	if live and live.frame:
		var m: Transform3D = live.frame.global_transform * live.frame_inv
		for b in live.storeys:
			b.global_transform = m
			b.force_update_transform()
	boss.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	boss.reset_physics_interpolation()
	boss.process_mode = _boss_mode
	hole.finish(BURST)
	if _exo:
		_exo.process_mode = _exo_mode
	_look_at_it()
	scenes.display(true)
	scenes.give_back()
	scenes.control(true)
