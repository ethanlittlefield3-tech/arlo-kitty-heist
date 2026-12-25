class_name BigCrane
extends Node3D
## The tower crane. Its load hangs on a real cable and swings; the arm turns by itself, slowly,
## and gives way when something pulls at it. Ways to use it:
## - Snap the cable, or knock out the hook or the trolley: the load drops.
## - Break the mast: everything above the break topples, away from the blow and towards the arm.
## - Break the arm: what is beyond the break comes down.
## - Knock off the counterweight: the crane falls over forwards by itself.

const TURN_MASS := 1200000.0  ## kg m2: how hard the arm is to turn
const GRIP := 90000.0         ## N m of friction in the ring
const MOTOR := 260000.0       ## N m the motor has
const SWEEP := 0.34           ## rad to both sides
const SWEEP_TIME := 64.0
const NOD := 0.011          ## rad the arm dips for a load of twice the weight it is used to
const FALL_START := 0.16      ## rad/s the fall begins with

signal toppled(toward: Vector3)
signal dropped(load_body: BigBody)

var mast: BigBody
var top: BigBody
var hung: BigBody             ## the hook and what hangs on it
var rope: BigRope
var falling: BigBody
var _torn := false
var motor := true

var angle := 0.0
var spin := 0.0

var _torque := 0.0
var _dip := 0.0               # the arm nods with its load, and springs up when that is gone
var _dip_v := 0.0
var _ring := 0.0              # how high it turns
var _jib_dir := Vector3.RIGHT
var _t := 0.0
var _trolley: BigPart
var _hook: BigPart
var _hinge: HingeJoint3D
var _hinge_t := 0.0
var _tips := -1.0


static func from(plan: CityPlan) -> BigCrane:
	var c := BigCrane.new()
	c.transform = plan.xf
	var below: Array[BigPart] = []
	var above: Array[BigPart] = []
	var hang: Array[BigPart] = []
	for p in BigThings.parts_of(plan):
		match p.tag:
			&"hook", &"hook_load", &"sling": hang.append(p)
			&"head", &"jib", &"counter", &"counterweight", &"ties", &"trolley": above.append(p)
			_: below.append(p)
		if p.tag == &"trolley":
			c._trolley = p
		elif p.tag == &"hook":
			c._hook = p
			p.mesh = _hook_look()
			if p.box_xf.is_empty():
				p.box(Vector3(1.0, 1.7, 1.2), Vector3(0, 0.8, 0))
		elif p.tag == &"head":
			p.grounded = true
			c._ring = p.xf.origin.y
	c._jib_dir = (plan.marks.get("jib_dir", Vector3.RIGHT) as Vector3).normalized()
	c.mast = BigBody.make(below, true, &"crane")
	c.top = BigBody.make(above, true, &"crane")
	c.top.stand(true)
	c.hung = BigBody.make(hang, false, &"crane")
	c._hang_up(plan.marks)
	return c


## The hook block without the city's drawn cables: the rope draws its own.
static func _hook_look() -> Mesh:
	var s := BigShape.new()
	s.paint(BigShape.PAINT, Color(0.85, 0.42, 0.06)).box(Vector3(0.95, 1.5, 0.6), Vector3(0, 0.9, 0), Basis.IDENTITY, 0.08)
	s.paint(BigShape.TRIM, Color(0.04, 0.04, 0.045)).round_bar(0.62, 0.72, Vector3(0, 1.1, 0), Vector3.RIGHT, 16, 0.05)
	for k in 4:
		s.box(Vector3(0.1, 1.2, 0.62), Vector3(-0.36 + k * 0.24, 0.9, 0), Basis(Vector3.BACK, 0.5), 0.0)
	s.paint(BigShape.STEEL, Color(0.45, 0.45, 0.47)).round_bar(0.13, 0.55, Vector3(0, -0.05, 0), Vector3.UP, 10, 0.02)
	return s.mesh()


func _hang_up(marks: Dictionary) -> void:
	var cable_top: Vector3 = marks.get("cable_top", _trolley.xf.origin)
	var hook_top := _hook.xf * Vector3(0, 1.65, 0)
	rope = BigRope.between(_trolley, _trolley.xf.affine_inverse() * cable_top, _hook, Vector3(0, 1.65, 0))
	rope.length = cable_top.distance_to(hook_top)
	rope.strongest = hung.mass * 12.0 * 4.2
	rope.brake = hung.mass * 12.0 * 2.0
	rope.longest = rope.length + 16.0


func _ready() -> void:
	add_to_group(&"crane")
	for b: BigBody in [mast, top]:
		b.crash_radius = 3.5
		b.pieces_stay = 90.0
		add_child(b)
	mast.cutter = _mast_broken
	top.push_as = 6000.0
	top.on_push = _pushed
	top.on_velocity = _top_speed
	top.part_cut.connect(_top_broken)
	hung.top_level = true
	hung.transform = global_transform
	hung.can_sleep = false
	hung.angular_damp = 0.8       # long slings: it swings, but it does not turn over
	hung.linear_damp = 0.03
	hung.tough = 0.12
	add_child(hung)
	hung.reset_physics_interpolation()
	hung.part_cut.connect(func(p: BigPart, _h: Hit) -> void:
		if p == _hook:
			rope.snap())
	add_child(rope)
	rope.snapped.connect(_on_snapped)
	Wreck.keep(hung, true)


# ---------------------------------------------------------------- turning

func _pushed(impulse: Vector3, at: Vector3) -> void:
	var r := at - global_position
	_torque += r.x * 0.0 + (r.z * impulse.x - r.x * impulse.z)


func _top_speed(at: Vector3) -> Vector3:
	return Vector3(0, spin, 0).cross(at - global_position)


func _physics_process(dt: float) -> void:
	if _tips > 0.0:
		_tips -= dt
		if _tips <= 0.0:
			var h := Hit.make(Hit.TEAR, 100.0, global_position + Vector3.UP * 20.0, _arm())
			_topple(_mast_part(3), h)
	if is_instance_valid(top) and falling == null:
		_turn(dt)
		if not is_instance_valid(mast) or mast.is_queued_for_deletion():
			# Nothing under it any more: it comes down as it is.
			falling = top
			top = null
			falling.let_go()
	if _hinge:
		_hinge_t += dt
		if not is_instance_valid(falling) or _hinge_t > 1.0 and (falling.global_basis.y.y < 0.42 or falling.angular_velocity.length() < 0.02):
			_let_hinge_go()


func _turn(dt: float) -> void:
	_t += dt
	var push := _torque / dt
	_torque = 0.0
	if motor:
		var goal := SWEEP * sin(_t * TAU / SWEEP_TIME)
		push += clampf(((goal - angle) * 0.35 - spin) * TURN_MASS * 1.2, -MOTOR, MOTOR)
	var grip := GRIP + absf(spin) * 60000.0
	var s := spin + push / TURN_MASS * dt
	spin = move_toward(s, 0.0, grip / TURN_MASS * dt) if not motor or absf(push) > MOTOR else s
	spin = clampf(spin, -0.9, 0.9)
	angle += spin * dt
	var usual := hung.mass * 12.0 if is_instance_valid(hung) else 1.0
	var pulled := 0.0 if rope.cut else rope.tension
	_dip_v += ((clampf(pulled / usual - 1.0, -1.2, 2.5) * NOD - _dip) * 32.0 - _dip_v * 1.5) * dt
	_dip += _dip_v * dt
	var up := Vector3.UP * _ring
	var nod := Basis(_jib_dir.cross(Vector3.DOWN).normalized(), _dip)
	var level := global_transform * Transform3D(Basis(Vector3.UP, angle))
	top.global_transform = level * Transform3D(nod, up - nod * up)
	# Only to look at: the load swings as if the arm were stiff, or a well aimed throw would miss.
	rope.level = level * top.global_transform.affine_inverse()


func _arm() -> Vector3:
	return (global_basis * (Basis(Vector3.UP, angle) * _jib_dir)).normalized()


# ---------------------------------------------------------------- coming down

func _mast_part(k: int) -> BigPart:
	if not is_instance_valid(mast):
		return null
	var some: Array[BigPart] = mast.parts.filter(func(p: BigPart) -> bool: return p.tag == &"mast")
	some.sort_custom(func(a: BigPart, b: BigPart) -> bool: return a.xf.origin.y < b.xf.origin.y)
	return some[clampi(k, 0, some.size() - 1)] if some else null


func _mast_broken(p: BigPart, hit: Hit) -> bool:
	if falling or not is_instance_valid(top):
		return false
	if p.tag != &"mast":
		p = _mast_part(0)
	_topple.call_deferred(p, hit)
	return true


## Everything from this part up goes over, turning on the edge of the break.
func _topple(p: BigPart, hit: Hit) -> void:
	if falling or p == null or not is_instance_valid(top) or not is_instance_valid(mast):
		return
	var arm := _arm()
	var side := Vector3(hit.dir.x, 0, hit.dir.z)
	var lean := (side.normalized() * 1.0 if side.length() > 0.2 else Vector3.ZERO) + arm * 0.7
	lean = lean.normalized() if lean.length() > 0.1 else arm
	var foot: Vector3 = mast.global_transform * p.xf.origin
	mast._draw_parts()
	var y0 := p.xf.origin.y - 0.01
	var over: Array[BigPart] = []
	for q: BigPart in mast.parts.duplicate():
		if q.tag == &"mast" and q.xf.origin.y >= y0:
			mast._drop_part(q)
			over.append(q)
	var turn := top.transform
	for q: BigPart in top.parts.duplicate():
		q.xf = turn * q.xf
		over.append(q)
	p.hp = p.max_hp
	falling = mast._new_piece(over, Vector3.ZERO, Vector3.ZERO, 5.0)
	top.queue_free()
	top = null
	if mast.parts:
		mast._weigh()
	falling.crash_radius = 4.5
	falling.crash_scale = 3.0
	falling.crashed.connect(_over_the_edge.bind(foot.y))
	falling.tough = 0.5
	falling.max_contacts_reported = 16
	falling.angular_damp = 0.0
	falling.linear_damp = 0.0
	falling.can_sleep = true
	if hit.by:
		falling.set_meta(&"by", hit.by)
		if is_instance_valid(hung):
			hung.set_meta(&"by", hit.by)
	var axis := Vector3.UP.cross(lean).normalized()
	var edge := foot + lean * 1.1
	var com := falling.global_transform * falling.center_of_mass
	falling.angular_velocity = axis * FALL_START
	falling.linear_velocity = falling.angular_velocity.cross(com - edge)
	_hinge = HingeJoint3D.new()
	add_child(_hinge)
	_hinge.global_transform = Transform3D(Basis.looking_at(axis, Vector3.UP), edge)
	_hinge.node_a = _hinge.get_path_to(falling)
	Fx.play(&"crane_fall", foot, 3.0, lean)
	Fx.play(&"metal_groan", foot + Vector3.UP * 12.0, 3.0, lean)
	toppled.emit(lean)
	Wreck.let_go.emit(self, com, falling.mass)


## The mast has fallen against something tall. It bends there and tears, and all that is above
## goes on over the edge: without this a crane beside a building only leans on it.
func _over_the_edge(_points: float, at: Vector3, other: Node3D, foot: float) -> void:
	if _torn or not is_instance_valid(falling) or not other is CollisionObject3D:
		return
	if (other as CollisionObject3D).collision_layer & Layers.WORLD == 0 or at.y < foot + 9.0:
		return
	var p := falling.part_near(at)
	if p == null or p.tag != &"mast":
		return
	_torn = true
	_tear.call_deferred(p, at, falling._was_v, falling._was_w)


func _tear(p: BigPart, at: Vector3, v: Vector3, w: Vector3) -> void:
	if not is_instance_valid(falling) or not falling.parts.has(p):
		return
	if _hinge:
		_let_hinge_go()
	falling.linear_velocity = v
	falling.angular_velocity = w
	Fx.play(&"metal_groan", at, 3.0, v)
	falling._cut(p, Hit.make(Hit.CRUSH, p.hp, at, v.normalized()))


func _let_hinge_go() -> void:
	_hinge.queue_free()
	_hinge = null
	if is_instance_valid(falling):
		falling.angular_damp = 0.08


## Something came off the top while it still stands.
func _top_broken(p: BigPart, hit: Hit) -> void:
	if falling:
		return
	match p.tag:
		&"head":
			_topple.call_deferred(_mast_part(99), hit)
		&"counter":
			_tips = 1.6
			Fx.play(&"metal_groan", global_position + Vector3.UP * 40.0, 3.0)
		&"counterweight":
			var left := top.parts.filter(func(q: BigPart) -> bool: return q.tag == &"counterweight").size()
			if left < 2 and _tips < 0.0:
				_tips = 2.2


# ---------------------------------------------------------------- the load

## Lets the load go. Also what a tether, a wrecking ball or a hard pull ends in.
func drop() -> void:
	rope.snap()


func _on_snapped(_at: Vector3) -> void:
	if not is_instance_valid(hung):
		return
	hung.can_sleep = true
	hung.linear_damp = 0.0
	hung.angular_damp = 0.1
	hung.tough = 0.2
	hung.crash_radius = 2.0
	hung.crash_scale = 3.0       # what everybody waits for has to be worth it
	dropped.emit(hung)
