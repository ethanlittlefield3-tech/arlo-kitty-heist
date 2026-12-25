class_name SceneSpot
## Where somebody can stand and see it all: used when a scene has to put the exo or a camera
## somewhere in a block that may be half broken by then.

const EYE := 2.12
const WIDE := 9.5              ## What is this close to the middle of the thing is the thing itself.
const TURNS: Array[float] = [0.0, 0.3, -0.3, 0.62, -0.62, 0.95, -0.95, 1.35, -1.35, 1.8, -1.8, 2.3, -2.3, 2.8, -2.8, PI]

## The street under a point, or an empty dictionary: flat enough to stand on, no higher than a car.
static func ground(node: Node3D, p: Vector3, up := 2.6) -> Dictionary:
	var r := Phys.ray(node, Vector3(p.x, up, p.z), Vector3(p.x, -2.0, p.z), Layers.WORLD | Layers.LOOSE)
	return r if r and r.normal.y > 0.8 else {}

## Room for the exo to stand at `at`.
static func room(node: Node3D, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.7
	s.height = 2.3
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.35)
	q.collision_mask = Layers.WORLD | Layers.LOOSE | Layers.ROBOTS
	return node.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Nothing of the block stands between the eye and the thing at `spot`, low and high.
static func sees(node: Node3D, eye: Vector3, spot: Vector3, heights: Array[float] = [4.0, 16.0]) -> bool:
	for h in heights:
		if not _open(node, eye, Vector3(spot.x, h, spot.z), spot):
			return false
	return true

## Nothing of the block between two points. What belongs to the thing itself does not count.
static func _open(node: Node3D, a: Vector3, b: Vector3, spot: Vector3) -> bool:
	var r := Phys.ray(node, a, b, Layers.WORLD)
	return r.is_empty() or Vector2(r.position.x - spot.x, r.position.z - spot.z).length() < WIDE

## No lamp, tree or pole stands in the middle of the picture.
static func clear_view(node: Node3D, eye: Vector3, spot: Vector3) -> bool:
	var way := Vector3(spot.x - eye.x, 0, spot.z - eye.z)
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.1
	q.shape = s
	q.collision_mask = Layers.WORLD
	q.transform = Transform3D(Basis.IDENTITY, eye + Vector3.UP * 0.6)
	q.motion = way.normalized() * maxf(way.length() - WIDE, 0.1)
	var r := node.get_world_3d().direct_space_state.cast_motion(q)
	return not r.is_empty() and r[0] >= 1.0

## A way through the air from `a` to `b`: `k` from 0 to 1. Fast away, then the fall takes over.
static func arc(a: Vector3, b: Vector3, rise: float, k: float) -> Vector3:
	var p := a.lerp(b, 1.0 - pow(1.0 - k, 1.45))
	p.y = lerpf(a.y, b.y, k * k) + 4.0 * rise * k * (1.0 - k)
	return p

static func arc_free(node: Node3D, a: Vector3, b: Vector3, rise: float, spot: Vector3) -> bool:
	var was := a + Vector3.UP * EYE * 0.6
	for i in range(1, 11):
		var p := arc(a, b, rise, i / 10.0) + Vector3.UP * EYE * 0.6
		if not _open(node, was, p, spot):
			return false
		was = p
	return true

## The best place round `spot` to see it fall, on the side `out` points to; Vector3.INF when the
## block leaves none. With `from` it must also be in reach of a leap from there. `away` is a way
## something heavy will go: not there.
static func find(node: Node3D, spot: Vector3, out: Vector3, from := Vector3.INF, rise := 2.0, away := Vector3.ZERO) -> Vector3:
	var second := Vector3.INF
	for far: float in [26.0, 30.0, 23.0, 35.0]:
		for turn in TURNS:
			var way := out.rotated(Vector3.UP, turn)
			if away != Vector3.ZERO and way.dot(away) > 0.75 and far < 30.0:
				continue
			var under := ground(node, spot + way * far)
			if under.is_empty() or not room(node, under.position):
				continue
			var at: Vector3 = under.position
			if not sees(node, at + Vector3.UP * EYE, spot):
				continue
			if from != Vector3.INF and not arc_free(node, from, at, rise, spot):
				continue
			if clear_view(node, at + Vector3.UP * EYE, spot):
				return at
			if second == Vector3.INF:
				second = at
	return second
