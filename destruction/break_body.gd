class_name BreakBody
extends StaticBody3D
## The solid side of one storey of a breakable building. It only passes questions and blows on to
## the building, which knows which part each shape belongs to.

var house: Breakable
var level := 0
var el := PackedInt32Array()     ## Per shape: part * 64, plus the chunk's number + 1 when it is a chunk.

func take_hit(h: Hit) -> float:
	return house.take_hit(h, self)

## Resonator: call every physics tick with a power of 0 to 1.
func shake(at: Vector3, power: float, delta: float) -> void:
	house.shake_at(at, power, delta, self)

## Pulls one chunk loose, or null while the part is still sound.
func rip(at: Vector3, toward: Vector3) -> RigidBody3D:
	return house.rip_at(at, toward, self)

func has_part(shape: int) -> bool:
	return shape >= 0 and shape < el.size() and house.still_there(el[shape], self)

func part_info(shape: int) -> Dictionary:
	return house.info(el[shape]) if shape >= 0 and shape < el.size() else {}

## Several shape changes at once: out of the space, change, back in. Each change made inside the
## space would rebuild the whole shape, and so does each time back in: 0.3 ms for a full storey.
## Blows come by the dozen, so while `Wreck` goes through its tick (`holding`) a storey stays out
## once it was opened, until `put_back`. Nobody asks the space for anything in between.
static var holding := false
static var _held: Array[BreakBody] = []

var _space := RID()
var _deep := 0

func open() -> void:
	_deep += 1
	if _deep == 1 and is_inside_tree():
		_space = get_world_3d().space
		PhysicsServer3D.body_set_space(get_rid(), RID())
		if holding:
			_deep += 1
			_held.append(self)

func close() -> void:
	_deep -= 1
	if _deep == 0 and _space.is_valid():
		PhysicsServer3D.body_set_space(get_rid(), _space)
		_space = RID()

static func put_back() -> void:
	holding = false
	for b in _held:
		if is_instance_valid(b):
			b.close()
	_held.clear()

func add(rid: RID, xf: Transform3D, element: int) -> int:
	PhysicsServer3D.body_add_shape(get_rid(), rid, xf)
	el.append(element)
	return el.size() - 1

func off(shape: int) -> void:
	PhysicsServer3D.body_set_shape_disabled(get_rid(), shape, true)
