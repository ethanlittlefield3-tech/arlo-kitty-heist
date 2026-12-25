class_name YardCrane
extends Node3D
## The crane over the scrap yard: two legs, a girder with a sign, and a car on its magnet. The
## sign is what you hook to fly in; the car is yours as soon as you hook it; and with one leg gone
## the whole span comes down on that side.

signal fell(toward: Vector3)

const ROPE := 8.3
const TRUCK := -10.0           ## where the trolley stands on the girder

var body: BigBody
var magnet: BigBody
var car: BigCar
var fallen := false

var _pin: PinJoint3D
var _rope: BigRope

func _ready() -> void:
	body = BigBody.make(YardParts.crane(), true, &"crane")
	body.crash_radius = 3.0
	body.tough = 0.5
	body.cutter = _broken
	body.pieces_made.connect(_leg_out)
	add_child(body)
	magnet = BigBody.make([YardParts.magnet()] as Array[BigPart], false)
	magnet.position = Vector3(0, YardParts.TALL - ROPE, TRUCK)
	magnet.angular_damp = 0.9
	add_child(magnet)
	_rope = BigRope.between(_part(&"trolley"), Vector3(0, -YardParts.DEEP, 0), magnet.parts[0], Vector3.ZERO)
	_rope.length = ROPE
	add_child(_rope)

## The beam across the leg that stands nearest to a point: solid, and in plain sight.
func leg_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for p in body.parts if is_instance_valid(body) else ([] as Array[BigPart]):
		if p.tag == &"leg":
			var foot := body.global_transform * (p.xf * Vector3(0, 5.6, 0))
			if foot.distance_to(at) < best.distance_to(at) or not best.is_finite():
				best = foot
	return best

## Just over the sign.
func sign_at() -> Vector3:
	return global_transform * Vector3(0.3, YardParts.TALL + YardParts.DEEP + 4.0, 6.5)

## A new car on the magnet.
func load_car(kind: StringName, color: Color) -> BigCar:
	if fallen or not is_instance_valid(magnet) or has_car():
		return car
	var look := CarLook.of(kind)
	var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, 0.5), magnet.position + Vector3(0, -2.22 - float(look.high), 0)), color)
	add_child(c)
	c.reset_physics_interpolation()
	c.sleeping = false
	c.add_collision_exception_with(magnet)
	c.hurt.connect(func(_p: BigPart, _a: float, _h: Hit) -> void: let_car_go())
	_pin = PinJoint3D.new()
	_pin.position = magnet.position + Vector3(0, -2.2, 0)
	add_child(_pin)
	_pin.node_a = _pin.get_path_to(magnet)
	_pin.node_b = _pin.get_path_to(c)
	car = c
	Fx.play(&"magnet_catch", _pin.global_position, 2.0, Vector3.DOWN)
	return c

func has_car() -> bool:
	return is_instance_valid(_pin)

func let_car_go() -> void:
	if not is_instance_valid(_pin):
		return
	Fx.play(&"magnet_drop", _pin.global_position, 1.5, Vector3.DOWN)
	_pin.free()
	if is_instance_valid(car):
		car.remove_collision_exception_with(magnet)

func _physics_process(_dt: float) -> void:
	# Whoever takes hold of it (hook, tether, puck) leaves his name on it: the magnet gives it up.
	if is_instance_valid(_pin) and (not is_instance_valid(car) or car.has_meta(&"by")):
		let_car_go()

func _part(tag: StringName) -> BigPart:
	for p in body.parts:
		if p.tag == tag:
			return p
	return null

func _broken(p: BigPart, hit: Hit) -> bool:
	if p.tag == &"leg" and not fallen:
		fallen = true
		let_car_go()
		# The rest stays in one piece until it lands: what still shakes it shall not eat it up.
		for q in body.parts:
			q.hp = maxf(q.hp, q.max_hp * 2.2)
		_tip.call_deferred(signf(p.xf.origin.z), hit)
	return false

## The leg that gave way goes over outwards, out from under the girder.
func _leg_out(made: Array[BigBody]) -> void:
	for b in made:
		for p in b.parts:
			if p.tag == &"leg" and b.parts.size() == 1:
				var out := (b.global_transform * b.center_of_mass - global_transform * Vector3(0, 6, 0)) * Vector3(1, 0, 1)
				b.angular_velocity = Vector3.UP.cross(out.normalized()) * 1.0
				b.linear_velocity = out.normalized() * 6.5 + Vector3.DOWN * 0.5
				return

## It turns over the foot of the leg that still stands.
func _tip(side: float, hit: Hit) -> void:
	if not is_instance_valid(body):
		return
	if hit.by:
		body.set_meta(&"by", hit.by)
	var foot := global_transform * Vector3(0, 0, -side * YardParts.HALF)
	var w := global_basis.x * side * 0.16
	var com := body.global_transform * body.center_of_mass
	Fx.play(&"metal_groan", com, 4.0, Vector3.DOWN)
	body.max_contacts_reported = 16
	body.let_go(w.cross(com - foot), w)
	fell.emit(global_basis.z * side)
	Wreck.let_go.emit(self, com, body.mass)
