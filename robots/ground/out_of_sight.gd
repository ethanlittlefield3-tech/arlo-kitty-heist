class_name OutOfSight
extends RefCounted
## Old wrecks and walls are cleared away where the player cannot see it happen.

const FAR := 130.0


## True when a thing of that size at that place is behind the player, beside his view or far off.
static func is_there(asks: Node, at: Vector3, reach: float) -> bool:
	var cam := asks.get_viewport().get_camera_3d() if asks.is_inside_tree() else null
	if cam == null:
		return true
	var to := at - cam.global_position
	var d := to.length()
	if d > FAR + reach:
		return true
	if d < reach + 6.0:
		return false
	# Half the picture from corner to corner, the size of the thing, and a little for a quick turn.
	var tall := tan(deg_to_rad(cam.fov) * 0.5)
	var half := atan(tall * Vector2(1.78, 1.0).length()) + asin(minf(reach / d, 1.0)) + 0.25
	return (-cam.global_basis.z).angle_to(to) > half
