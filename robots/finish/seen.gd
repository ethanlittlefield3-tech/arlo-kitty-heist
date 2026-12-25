class_name Seen
## Where a thing is drawn. Between two ticks that is not where the physics has it, and a hand that
## holds it must be on the picture.

static func at(n: Node3D) -> Transform3D:
	return n.global_transform if Engine.is_in_physics_frame() else n.get_global_transform_interpolated()


## A hand laid on a place: the fingers point along `ahead`, the back of the hand towards `back`.
static func hand(place: Vector3, ahead: Vector3, back := Vector3.UP) -> Transform3D:
	if absf(ahead.normalized().dot(back.normalized())) > 0.98:
		back = Vector3.RIGHT if absf(ahead.normalized().x) < 0.9 else Vector3.UP
	return Transform3D(Basis.looking_at(ahead, back), place)


## A left hand round something: the thumb along `thumb`, the wrist towards `wrist`. Of the two
## ways round, `thumb` counts exactly and `wrist` as far as it can.
static func grip(place: Vector3, thumb: Vector3, wrist: Vector3) -> Transform3D:
	var x := thumb.normalized()
	var z := wrist - x * wrist.dot(x)
	if z.length_squared() < 0.0001:
		z = x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT)
	z = z.normalized()
	return Transform3D(Basis(x, z.cross(x), z), place)
