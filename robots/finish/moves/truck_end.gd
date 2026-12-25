extends FinishMove
## What the Hive Truck's own ends share: the way round it.
##
## Places are said in the truck's own space as it stands on the street: X to its right, Y up, Z to
## its tail, zero under its middle.

const STREET := Vector3(0, -1.3, 0)  ## on its chassis


static func space(r: Robot) -> Transform3D:
	return Seen.at(r.core) * Transform3D(Basis.IDENTITY, STREET)


## Where he is in its space, or INF when it does not stand on its wheels.
static func he_is_at(r: Robot, who: Exo) -> Vector3:
	return space(r).affine_inverse() * who.eye.eye_now() if r.core.global_basis.y.y > 0.75 else Vector3.INF


func at(x: float, y: float, z: float) -> Callable:
	return func() -> Vector3: return space(robot) * Vector3(x, y, z)


## One leap to `to`, by way of `corner` (on his side of the truck) or over `edge` when he stands on its
## roof. Answers the second he is there.
func leap(to: Vector3, corner: Vector3, edge: Vector3) -> float:
	var from := space(robot).affine_inverse() * exo.eye.eye_now()
	var via := Vector3.INF
	if from.y > 4.0:
		via = edge
	elif absf(from.x) > 2.1:
		# Where his way crosses the line of its flank.
		var k := (absf(from.x) - 2.1) / absf(from.x - to.x)
		if absf(lerpf(from.z, to.z, k)) < absf(corner.z) - 0.4:
			via = corner * Vector3(signf(from.x), 1, 1)
	elif absf(from.z) < absf(corner.z) - 0.4 and signf(from.z) == signf(corner.z):
		via = corner * Vector3(signf(from.x + 0.01), 1, 1)
	var far := from.distance_to(to) if via == Vector3.INF else from.distance_to(via) + via.distance_to(to)
	var there := clampf(far / 21.0, 0.13, 0.4)
	key(&"eye", 0.0, exo.eye.eye_now())
	if via != Vector3.INF:
		key(&"eye", there * from.distance_to(via) / far, at(via.x, via.y, via.z))
	return there
