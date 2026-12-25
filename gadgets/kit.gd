class_name GadgetKit
## Small questions every gadget asks: what am I looking at, how big and how heavy is it, how fast
## must I throw it to land there.

## Heavier than this does not come to you: you go to it.
const SWING_MAX := 6500.0

static var _gravity := -1.0


## For the loading cover (core/warm.gd): all there is to draw, before the first press needs it.
static func warm_list() -> Array:
	return [GadgetWarm.new()]


static func gravity() -> float:
	if _gravity < 0.0:
		_gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 12.0)
	return _gravity


# ------------------------------------------------------------ robots

## A robot is many bodies held together by its own strength, so three things are asked here once:
## whose part is it, which body carries the rest, and which bodies is it made of.

## The living robot that a body is a part of, or null. A part that was torn off is a loose thing,
## and so is one that says `for_itself`: the Landlord's supports come out without the Landlord.
static func robot_of(n: Variant) -> Node3D:
	return Phys.robot_of(n)


## The one body to move when the whole thing has to move: a robot's core, else the body itself.
static func heart(body: Node3D) -> Node3D:
	var r := robot_of(body)
	if r:
		var core: Variant = r.get(&"core")
		return core if is_instance_valid(core) and core is RigidBody3D else r
	return body


static func bodies(body: Node3D) -> Array[PhysicsBody3D]:
	var out: Array[PhysicsBody3D] = []
	var r := robot_of(body)
	if r and r.get(&"parts") is Array:
		for p: Variant in r.get(&"parts"):
			if is_instance_valid(p) and p is PhysicsBody3D:
				out.append(p)
	elif body is PhysicsBody3D:
		out.append(body)
	return out


## Changes the speed of the whole thing, whatever it weighs.
static func shove(body: Node3D, dv: Vector3) -> void:
	var h := heart(body)
	if h is RigidBody3D and not (h as RigidBody3D).freeze:
		Phys.push(h, dv * (h as RigidBody3D).mass, middle(h))
	else:
		Phys.push(h, dv * minf(Phys.mass(h), 1e6), h.global_position)


## A robot is told that something has taken hold of it, so that it can struggle.
## `kind` is grapple, tether, puck or palm.
static func tell(body: Node3D, by: Node, kind: StringName, on: bool) -> void:
	var r := robot_of(body)
	if r and r.has_method(&"hooked") and r.has_method(&"unhooked"):
		# What a robot carries (the Landlord's house and its walls) is no part of it: the part that
		# holds it feels the pull.
		var part: Node = body
		while part and part != r and not part is RobotPart:
			part = part.get_parent()
		if not part is RobotPart:
			part = r.get(&"core") as RobotPart
		if part:
			r.call(&"hooked" if on else &"unhooked", part, by, kind)


## A gadget has thrown it out of step: for a moment one heavy blow goes through its armour wherever it
## lands (Robot.open_up). `why` is tied, dazed or jam.
static func open_up(who: Variant, seconds: float, why: StringName) -> void:
	if is_instance_valid(who) and who.has_method(&"open_up"):
		who.call(&"open_up", seconds, why)


# ------------------------------------------------------------ things

## Loose pieces of a building are used again after they crumbled (Debris): the same body, another
## piece. This number says which one it is.
static func life(body: Object) -> float:
	return (body as Debris).born if body is Debris else 0.0


## How big it is: the radius of a ball round its middle. Worked out once. A part of a robot is as big
## as the whole of it, and that is kept with the robot: once it came off it is a thing of its own size.
static func radius(body: Node3D) -> float:
	if body is Debris:
		return maxf((body as Debris).reach, 0.2)
	if body.has_meta(&"g_radius"):
		return body.get_meta(&"g_radius")
	var of := robot_of(body)
	if of == null:
		of = body
	elif of.has_meta(&"g_radius"):
		return of.get_meta(&"g_radius")
	var r := 0.0
	var mid := middle(body)
	for co in bodies(body):
		for id in co.get_shape_owners():
			var xf := co.global_transform * co.shape_owner_get_transform(id)
			for i in co.shape_owner_get_shape_count(id):
				r = maxf(r, xf.origin.distance_to(mid) + (xf.basis * _half(co.shape_owner_get_shape(id, i))).length())
	if r <= 0.0:
		var kg := Phys.mass(body)
		r = clampf(pow((kg if kg < 1e6 else 300.0) / 600.0, 1.0 / 3.0) * 0.7, 0.2, 6.0)
	of.set_meta(&"g_radius", r)
	return r


## Half its length along each of its own axes. Worked out once.
static func half(body: Node3D) -> Vector3:
	var box := AABB()
	if body is Debris:
		# Its axes are still those of the building it came from.
		var d := body as Debris
		if d.house == null:
			return Vector3.ONE * 0.4
		for p in d.parts:
			box = d.house.box[p] if box.size == Vector3.ZERO else box.merge(d.house.box[p])
		for e in d.bits:
			var b: AABB = d.house._chunk_box(e >> 6, e & 63)
			box = b if box.size == Vector3.ZERO else box.merge(b)
		return box.size * 0.5
	if body.has_meta(&"g_half"):
		return body.get_meta(&"g_half")
	var co := body as CollisionObject3D
	if co:
		for id in co.get_shape_owners():
			var xf := co.shape_owner_get_transform(id)
			for i in co.shape_owner_get_shape_count(id):
				var h := _box(co.shape_owner_get_shape(id, i))
				var b := xf * AABB(-h, h * 2.0)
				box = b if box.size == Vector3.ZERO else box.merge(b)
	var out := box.size * 0.5 if box.size != Vector3.ZERO else Vector3.ONE * radius(body) * 0.6
	body.set_meta(&"g_half", out)
	return out


## Half of the box round a shape, along its own axes.
static func _box(s: Shape3D) -> Vector3:
	if s is SphereShape3D:
		return Vector3.ONE * (s as SphereShape3D).radius
	var h := _half(s)
	if s is CapsuleShape3D or s is CylinderShape3D:
		h.z = h.x
	return h


## Its farthest point from its middle.
static func _half(s: Shape3D) -> Vector3:
	if s is BoxShape3D:
		return (s as BoxShape3D).size * 0.5
	if s is SphereShape3D:
		return Vector3.ONE * (s as SphereShape3D).radius * 0.58
	if s is CapsuleShape3D:
		return Vector3((s as CapsuleShape3D).radius, (s as CapsuleShape3D).height * 0.5, 0.0)
	if s is CylinderShape3D:
		return Vector3((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5, 0.0)
	if s is ConvexPolygonShape3D:
		var far := Vector3.ZERO
		for p in (s as ConvexPolygonShape3D).points:
			far = far.max(p.abs())
		return far
	return Vector3.ONE * 0.4


## 0 for something light, 1 for the heaviest thing the exo can swing. It rises early, so a car
## already feels like a car.
static func heft(kg: float) -> float:
	return sqrt(clampf(inverse_lerp(150.0, SWING_MAX, kg), 0.0, 1.0))


## Middle of a thing, by the physics. For a part of a robot: of the robot.
static func middle(body: Node3D) -> Vector3:
	var rb := heart(body) as RigidBody3D
	if rb and not rb.freeze:
		var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
		if st:
			return st.transform.origin + st.center_of_mass
	return body.global_position


static func speed(body: Node3D) -> Vector3:
	var rb := heart(body) as RigidBody3D
	if rb:
		var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
		return st.linear_velocity if st else rb.linear_velocity
	return Phys.velocity_at(body, body.global_position)


## Held, tied or steered things must not be cleaned up under our hands. Wreck counts who holds.
static func keep(body: Node3D, on: bool) -> void:
	var rb := body as RigidBody3D
	if rb and is_instance_valid(rb):
		Wreck.keep(rb, on)


## The player moves this now: what it hits is the player's doing.
static func mine(body: Node3D, exo: Node3D) -> void:
	if is_instance_valid(body):
		body.set_meta(&"by", exo)
		var r := robot_of(body)
		if r:
			r.set_meta(&"by", exo)
		var p := body as RobotPart
		if p and p.loose and not p.has_meta(&"g_solid"):
			p.set_meta(&"g_solid", false)
			_ghosts[p.get_instance_id()] = 240
			_harden(p)


static var _ghosts := {}       # parts that still go through the robot they came from -> ticks to try

## A part that came off goes through the robot it came from, or it could not fall clear of it. Once the
## player moves it, it is a thing like any other: as soon as nothing of that robot is in its way any
## more it hits that one too, and a robot can be beaten with its own arm.
static func _harden(p: RobotPart) -> void:
	var r := p.robot
	if is_instance_valid(r) and not r.dead:
		for n in Phys.around(p, middle(p), radius(p) + 0.15, Layers.ROBOTS, 48):
			if n is RobotPart and (n as RobotPart).robot == r and not (n as RobotPart).loose:
				return
		for q in r.parts:
			if is_instance_valid(q) and q != p:
				q.remove_collision_exception_with(p)
				p.remove_collision_exception_with(q)
	p.set_meta(&"g_solid", true)
	_ghosts.erase(p.get_instance_id())


## Called by the belt every step.
static func harden_parts() -> void:
	for id: int in _ghosts.keys():
		_ghosts[id] -= 1
		var p := instance_from_id(id) as RobotPart
		if p == null or not p.is_inside_tree() or _ghosts[id] <= 0:
			_ghosts.erase(id)
			if p:
				p.remove_meta(&"g_solid")
		elif _ghosts[id] % 2 == 0:
			_harden(p)


static var _ways := {}

## In which way a thing is dangerous right now (flow/ways.gd counts the different ones), for so
## many seconds. An unknown way is left out: the plain one still counts.
static func way(body: Node3D, called: StringName, seconds := 2.0) -> void:
	if is_instance_valid(body) and Ways.WAYS.has(called):
		var id := body.get_instance_id()
		# Some things have a way of their own (the crane's load, the water tower): it comes back later.
		var own: StringName = _ways[id][1] if _ways.has(id) else body.get_meta(&"way", &"")
		body.set_meta(&"way", called)
		_ways[id] = [Engine.get_physics_frames() + int(seconds * Engine.physics_ticks_per_second), own]


## Called by the belt every step: takes the marks away again when their time is up.
static func forget_ways() -> void:
	if _ways.is_empty():
		return
	var now := Engine.get_physics_frames()
	for id: int in _ways.keys():
		if now >= int(_ways[id][0]):
			var own: StringName = _ways[id][1]
			_ways.erase(id)
			var body := instance_from_id(id)
			if body and own != &"":
				body.set_meta(&"way", own)
			elif body:
				body.remove_meta(&"way")


# ------------------------------------------------------------ aiming

## Where the pilot looks at this very tick. The drawn camera is one picture late, so a press in the
## middle of a flick would go to what was there before; it also sways with every step.
static func eye(exo: Node3D) -> Transform3D:
	var head: Object = exo.get(&"eye")
	if head and head.has_method(&"basis_now"):
		return Transform3D(head.call(&"basis_now"), head.call(&"eye_now"))
	var cam: Camera3D = exo.get(&"cam")
	return cam.global_transform if cam else exo.global_transform.translated(Vector3.UP * 2.15)


## What a press of a gadget's button would get: the one answer for tether, puck, resonator and the
## mark at the crosshair. What is right under the crosshair wins. When that is only a wall, a robot
## a little beside it does (or, with `loose`, something heavy that lies there), and what was picked
## stays picked until the view is well off it. Answers like a ray: {collider, position, normal, shape}.
static func aim(exo: Node3D, reach := 60.0, loose := true) -> Dictionary:
	var xf := eye(exo)
	var look := -xf.basis.z
	var skip: Array[RID] = []
	if exo is CollisionObject3D:
		skip.append((exo as CollisionObject3D).get_rid())
	var space := exo.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(xf.origin, xf.origin + look * reach,
			Layers.WORLD | Layers.LOOSE | Layers.ROBOTS | Layers.SHOTS, skip)
	var hit := space.intersect_ray(ray)
	var was: Variant = _aimed
	_aimed = null
	if not hit.is_empty() and moves(hit.collider):
		_aimed = heart(hit.collider)
		return hit
	if is_instance_valid(was) and (loose or robot_of(was)):
		var kept := _in_cone(space, xf, reach, AIM_KEEP, Layers.LOOSE | Layers.ROBOTS, skip).filter(func(b: Node3D) -> bool: return heart(b) == was)
		var again := _best_seen(space, ray, look, kept)
		if not again.is_empty():
			_aimed = was
			return again
	var near := _best_seen(space, ray, look, _in_cone(space, xf, reach, AIM_ROBOT, Layers.ROBOTS, skip))
	if near.is_empty() and loose:
		near = _best_seen(space, ray, look, _in_cone(space, xf, reach, AIM_LOOSE, Layers.LOOSE, skip).filter(
				func(b: Node3D) -> bool: return Phys.mass(b) >= AIM_KG))
	if near.is_empty():
		return hit
	_aimed = heart(near.collider)
	return near


const AIM_ROBOT := 2.4         ## degrees beside the crosshair
const AIM_LOOSE := 1.2
const AIM_KEEP := 4.0
const AIM_KG := 120.0          ## lighter stones do not get in the way of a wall

static var _aimed: Variant     ## the heart of what was picked last
static var _cones := {}


## Every body whose own shape comes this near to the crosshair (degrees).
static func _in_cone(space: PhysicsDirectSpaceState3D, xf: Transform3D, reach: float, deg: float, mask: int, skip: Array[RID]) -> Array[Node3D]:
	var key := Vector2(reach, deg)
	if not _cones.has(key):
		var pts := PackedVector3Array([Vector3.ZERO])
		var r := reach * tan(deg_to_rad(deg))
		for i in 8:
			pts.append(Vector3(cos(i * TAU / 8.0) * r, sin(i * TAU / 8.0) * r, -reach))
		var cone := ConvexPolygonShape3D.new()
		cone.points = pts
		_cones[key] = cone
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cones[key]
	q.transform = xf.orthonormalized()
	q.collision_mask = mask
	q.exclude = skip
	var out: Array[Node3D] = []
	for r in space.intersect_shape(q, 24):
		var n := r.collider as Node3D
		if n and not out.has(n):
			out.append(n)
	return out


## The one nearest to the crosshair that can be seen, and the place on it nearest to the crosshair.
static func _best_seen(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, look: Vector3, list: Array) -> Dictionary:
	var off := func(b: Node3D) -> float: return look.angle_to(b.global_position - ray.from)
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return off.call(a) < off.call(b))
	var reach := ray.from.distance_to(ray.to)
	for i in mini(list.size(), 3):
		var body: Node3D = list[i]
		var h := heart(body)
		var to := ((middle(body) if body == h else body.global_position) - ray.from).normalized()
		for k: float in [0.25, 0.5, 0.75, 1.0]:
			ray.to = ray.from + look.slerp(to, k) * reach
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and is_instance_valid(hit.collider) and heart(hit.collider) == h:
				return hit
	return {}


## For throwing at: a thin ray first; when that finds only a wall, or nothing, a fat one looks for
## something loose or a robot close to the crosshair. `help` is how fat, in metres.
static func pick(exo: Node3D, reach := 60.0, mask := Layers.WORLD | Layers.LOOSE | Layers.ROBOTS | Layers.SHOTS,
		help := 0.9, skip: Array[RID] = []) -> Dictionary:
	var xf := eye(exo)
	var from := xf.origin
	var dir := -xf.basis.z
	var out := skip.duplicate()
	if exo is CollisionObject3D:
		out.append((exo as CollisionObject3D).get_rid())
	var space := exo.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * reach, mask, out)
	var hit := space.intersect_ray(ray)
	if help <= 0.0 or (not hit.is_empty() and moves(hit.collider)):
		return hit
	var far := from.distance_to(hit.position) if not hit.is_empty() else reach
	var ball := SphereShape3D.new()
	ball.radius = help
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, from + dir * (help + 0.6))
	q.motion = dir * far
	q.collision_mask = mask & ~Layers.WORLD
	q.exclude = out
	if q.collision_mask == 0:
		return hit
	var part := space.cast_motion(q)
	if part.is_empty() or part[1] >= 1.0:
		return hit
	q.transform.origin += q.motion * part[1]
	q.margin = 0.05
	var rest := space.get_rest_info(q)
	if rest.is_empty():
		return hit
	var body := instance_from_id(rest.collider_id) as Node3D
	if body == null:
		return hit
	ray.to = rest.point + (rest.point - from).normalized() * 0.3
	var see := space.intersect_ray(ray)
	if not see.is_empty() and see.collider != body:
		return hit
	return {collider = body, position = rest.point, normal = rest.normal, shape = rest.shape, rid = rest.rid}


## The point under the crosshair, however far, for throwing at.
static func far_point(exo: Node3D, reach := 160.0, skip: Array[RID] = []) -> Vector3:
	var hit := pick(exo, reach, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS, 1.3, skip)
	if not hit.is_empty():
		return hit.position
	var xf := eye(exo)
	return xf.origin - xf.basis.z * reach


## A loose thing or a robot, not a wall.
static func moves(n: Object) -> bool:
	return n is RigidBody3D or robot_of(n) != null


## Radians a thing may be thrown higher than the straight way there: down a street, at a wall that
## is meant, at a robot or something loose.
const RISE := 0.17
const RISE_WALL := 0.42
const RISE_AT := 0.5

## The speed that takes something from where it is now to what is under the crosshair. Too far off
## for that, or nothing there at all, it still goes through the crosshair, as far out as it gets
## without a high arc: what is thrown down a street flies down the street.
## Is it a hole in a robot that he looks at (`mouth()`, controls/drop_in.gd), `thing` goes down there.
static func throw_at(exo: Node3D, from: Vector3, fast: float, skip: Array[RID] = [], g := gravity(), thing: Node3D = null) -> Vector3:
	var hit := pick(exo, 160.0, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS, 1.3, skip)
	var down := DropIn.aim(exo, hit, from, thing, g, skip)
	if down != Vector3.INF:
		return down
	var xf := eye(exo)
	var goal := xf.origin - xf.basis.z * 160.0
	var most := RISE
	if not hit.is_empty():
		goal = hit.position
		if moves(hit.collider):
			# It is led by most of the time it takes to get there.
			goal += speed(hit.collider) * minf(from.distance_to(goal) / fast, 1.2) * 0.85
			most = RISE_AT
		elif (goal - from).dot(xf.basis.z) > 0.0:
			# It hangs behind that wall already: on, away from you, not back through the wall.
			goal = xf.origin - xf.basis.z * 160.0
		elif hit.normal.y < 0.6 and from.distance_to(goal) < 80.0:
			most = RISE_WALL
	var v := lob(from, goal, fast, g)
	for i in 12:
		if asin(clampf(v.normalized().y, -1.0, 1.0)) - asin(clampf((goal - from).normalized().y, -1.0, 1.0)) <= most:
			break
		goal = xf.origin + (goal - xf.origin) * 0.86
		v = lob(from, goal, fast, g)
	return v


## The speed to throw with so that it lands at a point: the low arc, or as far as it goes.
## `g` is how fast it falls, when that is not the world's gravity.
static func lob(from: Vector3, to: Vector3, fast: float, g := gravity()) -> Vector3:
	var d := to - from
	var x := Vector2(d.x, d.z).length()
	if x < 0.5 or g < 0.1:
		return d.normalized() * fast
	var v2 := fast * fast
	var root := v2 * v2 - g * (g * x * x + 2.0 * d.y * v2)
	var rise := (v2 - sqrt(root)) / (g * x) if root >= 0.0 else 1.0
	return Vector3(d.x / x, rise, d.z / x).normalized() * fast
