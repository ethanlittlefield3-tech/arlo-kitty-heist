class_name CarParts
extends RefCounted
## What can be torn off a car: two doors, the hood, the wheels. A piece is cut out of the car's
## skin as it is at that moment, dents and all, and gets the back the car never showed: a door
## its card, handle and window frame, the hood its ribs. Behind the hole the car gets a cabin
## or an engine.

const CARD := Color(0.15, 0.125, 0.11)
const SEAT := Color(0.24, 0.17, 0.12)
const LINING := Color(0.075, 0.072, 0.07)
const INK := Color(0.035, 0.037, 0.042)
const GREY := Color(0.42, 0.43, 0.45)

static var _made := {}
static var _simpler := {}


## Makes what is behind the doors and the hood now, so that nothing waits when one is torn off.
static func warm(kind: StringName) -> void:
	var look := CarLook.of(kind)
	if look.has("door"):
		cabin(kind, look)
		door_back(kind, look, -1.0)
		door_back(kind, look, 1.0)
		for id: StringName in [&"door_l", &"door_r"]:
			whole_cut(kind, id)
	if look.has("hood"):
		bay(kind, look)
		hood_back(kind, look)
		whole_cut(kind, &"hood")
	for d: Dictionary in look.get("panels", []):
		whole_cut(kind, d.id)


## {car, piece}: a door or the hood cut out of a car that has everything and no dent, with the room
## behind it already in the car. Made once for a kind while the game loads: most cars are torn at new.
static func whole_cut(kind: StringName, id: StringName) -> Dictionary:
	var key := "cut_%s_%s" % [kind, id]
	if not _made.has(key):
		_made[key] = cut(MeshCut.arrays(BigCar.with_wheels(kind, CarLook.of(kind))), kind, id, true)
	var d: Dictionary = _made[key]
	return {"car": MeshCut.copy(d.car), "piece": MeshCut.copy(d.piece)}


## Cuts `id` out of `car` (arrays, changed). `open`: nobody has seen what is behind it yet.
## (What one sees through the windows, `look.seen`, is there from the start.)
## `dents`: what was hidden has to be as crumpled as the skin around it.
static func cut(car: Array, kind: StringName, id: StringName, open: bool, dents: Array[Array] = []) -> Dictionary:
	var look := CarLook.of(kind)
	var piece: Array
	var back: Array
	var room: Array
	if id == &"hood":
		piece = cut_hood(car, look)
		back = hood_back(kind, look)
		if open:
			open_up(car, look, look.hood.z0, look.hood.z1)
			room = bay(kind, look)
	elif not panel(look, id).is_empty():
		var d := panel(look, id)
		piece = cut_panel(car, d)
		back = panel_back(kind, d)
		if open and d.has("room") and not &"hold" in look.seen:
			room = hold(kind, look)
	else:
		var s := -1.0 if id == &"door_l" else 1.0
		piece = cut_door(car, look, s)
		back = door_back(kind, look, s)
		if open and not &"cabin" in look.seen:
			open_up(car, look, look.cabin.z0, look.cabin.z1)
			room = cabin(kind, look)
	# Both are kept for every car of the kind: a copy gets the dents.
	if not dents.is_empty():
		back = MeshCut.copy(back)
		BigShape.press(back, dents)
	MeshCut.add(piece, back)
	if room:
		if not dents.is_empty():
			room = MeshCut.copy(room)
			BigShape.press(room, dents)
		MeshCut.add(car, room)
	return {"car": car, "piece": piece}


# ---------------------------------------------------------------- where

## [{id, at, out, kg}] of a car that still has everything, in its own space. `at`: where a hand
## takes it.
static func spots(look: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if look.has("door"):
		var d: Dictionary = look.door
		var g: Vector2 = d.grip
		for s: float in [-1.0, 1.0]:
			out.append({"id": &"door_l" if s < 0.0 else &"door_r", "at": Vector3(s * (d.skin.call(g.y) + 0.02), g.y, g.x), "out": Vector3(s, 0, 0), "kg": d.kg})
	if look.has("hood"):
		var h: Dictionary = look.hood
		out.append({"id": &"hood", "at": Vector3(0, h.y[0].y, h.z0), "out": Vector3(0, 0.8, -0.6), "kg": h.kg})
	for d: Dictionary in look.get("panels", []):
		out.append({"id": d.id, "at": d.at, "out": d.out, "kg": d.kg})
	for i: int in look.wheels.size():
		var w: Vector3 = look.wheels[i]
		out.append({"id": StringName("wheel_%d" % i), "at": w, "out": Vector3(signf(w.x), 0, 0), "kg": 40.0 if look.wheel_r < 0.45 else 80.0})
	return out


# ---------------------------------------------------------------- cutting

## Cuts a door out of `car` (arrays, changed). `s`: -1 left, 1 right. Answers its arrays, still in the
## car's space, and what is added to it later has no dents: see `BigCar`.
static func cut_door(car: Array, look: Dictionary, s: float) -> Array:
	var d: Dictionary = look.door
	var side: PackedVector2Array = d.side
	var mid := Vector2.ZERO
	var box := Rect2(side[0], Vector2.ZERO)
	for p in side:
		mid += p / side.size()
		box = box.expand(p)
	var planes: Array[Plane] = []
	for k in side.size():
		var a := side[k]
		var e := side[(k + 1) % side.size()] - a
		var n := Vector2(e.y, -e.x).normalized()
		if n.dot(a - mid) < 0.0:
			n = -n
		planes.append(Plane(Vector3(0, n.y, n.x), Vector3(0, a.y, a.x)))
	var wide: float = look.wide
	var near := wide * 0.25
	var area := AABB(Vector3(near if s > 0.0 else -wide, box.position.y, box.position.x), Vector3(wide - near, box.size.y, box.size.x))
	var got := MeshCut.take(car, planes, area, func(_kind: int, a: Vector3, b: Vector3, c: Vector3, _n: Vector3) -> bool:
		return a.x * s > near and b.x * s > near and c.x * s > near)
	# The glass breaks, the filling under the car is not the door's: only the skin stays on it.
	var deep: float = wide * 0.5 - 0.2
	var belt: float = d.belt
	var v: PackedVector3Array = got[Mesh.ARRAY_VERTEX]
	var u: PackedVector2Array = got[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = got[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		var c := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0
		if int(u[idx[i]].x + 0.5) != BigShape.GLASS and c.x * s > deep and (c.y < belt + 0.02 or c.x * s > (d.house as Callable).call(c.y) + 0.05):
			keep.append_array(PackedInt32Array([idx[i], idx[i + 1], idx[i + 2]]))
	got[Mesh.ARRAY_INDEX] = keep
	return got


## A flat piece with square corners: {id, box: AABB of what comes out, out: Vector3, at, kg}, `room`
## when there is something to see behind it, `pane`: from which height it is a window.
static func panel(look: Dictionary, id: StringName) -> Dictionary:
	for d: Dictionary in look.get("panels", []):
		if d.id == id:
			return d
	return {}


static func cut_panel(car: Array, d: Dictionary) -> Array:
	var b: AABB = d.box
	var planes: Array[Plane] = [Plane(Vector3.RIGHT, b.end.x), Plane(Vector3.LEFT, -b.position.x), Plane(Vector3.UP, b.end.y),
		Plane(Vector3.DOWN, -b.position.y), Plane(Vector3.BACK, b.end.z), Plane(Vector3.FORWARD, -b.position.z)]
	return MeshCut.take(car, planes, b, func(_kind: int, _a: Vector3, _b: Vector3, _c: Vector3, _n: Vector3) -> bool: return true)


static func cut_hood(car: Array, look: Dictionary) -> Array:
	var h: Dictionary = look.hood
	var planes: Array[Plane] = [Plane(Vector3.RIGHT, h.half), Plane(Vector3.LEFT, h.half), Plane(Vector3.BACK, h.z1), Plane(Vector3.FORWARD, -h.z0)]
	var low: float = h.y[0].y - 0.35
	var area := AABB(Vector3(-h.half, low, h.z0), Vector3(h.half * 2.0, 1.0, h.z1 - h.z0))
	return MeshCut.take(car, planes, area, func(kind: int, a: Vector3, _b: Vector3, _c: Vector3, n: Vector3) -> bool:
		return kind == BigShape.PAINT and n.y > 0.3 and a.y > low)


## Takes the lid off the dark filling of a car, over a stretch of it, so that there is a room. The
## filling is the first thing `CarLook` draws, so only the start of the mesh is searched.
static func open_up(car: Array, look: Dictionary, z0: float, z1: float) -> void:
	var y: float = look.under
	if y < 0.0:
		return
	var planes: Array[Plane] = [Plane(Vector3.BACK, z1), Plane(Vector3.FORWARD, -z0)]
	MeshCut.take(car, planes, AABB(Vector3(-2, y - 0.4, z0), Vector3(4, 0.6, z1 - z0)), func(kind: int, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> bool:
		return kind == BigShape.TRIM and n.y > 0.5 and maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) < look.wide * 0.5 - 0.2 and maxf(a.x, maxf(b.x, c.x)) > 0.4, 300)


# ---------------------------------------------------------------- what was never seen

## Faces turned inwards: a floor, four walls. The walls stop at `top`.
static func _room(s: BigShape, z0: float, z1: float, half: float, low: float, top: float) -> void:
	s.quad(Vector3(-half, low, z0), Vector3(half, low, z0), Vector3(half, low, z1), Vector3(-half, low, z1), Vector3.UP)
	s.quad(Vector3(-half, low, z0), Vector3(half, low, z0), Vector3(half, top, z0), Vector3(-half, top, z0), Vector3.BACK)
	s.quad(Vector3(-half, low, z1), Vector3(half, low, z1), Vector3(half, top, z1), Vector3(-half, top, z1), Vector3.FORWARD)
	for x: float in [-1.0, 1.0]:
		s.quad(Vector3(x * half, low, z0), Vector3(x * half, low, z1), Vector3(x * half, top, z1), Vector3(x * half, top, z0), Vector3(-x, 0, 0))


static func cabin(kind: StringName, look: Dictionary) -> Array:
	var key := "cabin_" + kind
	if _made.has(key):
		return _made[key]
	var s := BigShape.new()
	s.inside = true
	_furnish(s, look.cabin)
	if look.has("cab"):
		_furnish(s, look.cab)
	_made[key] = s.arrays()
	_simpler[key] = s.simpler()
	return _made[key]


static func _furnish(s: BigShape, c: Dictionary) -> void:
	var cargo: bool = c.has("cargo")
	s.paint(BigShape.WOOD if cargo else BigShape.TRIM, Color(0.33, 0.25, 0.17) if cargo else LINING)
	_room(s, c.z0, c.z1, c.half, c.floor, c.belt + (0.04 if c.has("sill") else 0.0))
	if c.has("lintel"):
		# A cab: a wall behind the seats, and lining over the side windows.
		s.quad(Vector3(-c.half, c.belt, c.z1), Vector3(c.half, c.belt, c.z1), Vector3(c.half, c.roof, c.z1), Vector3(-c.half, c.roof, c.z1), Vector3.FORWARD)
		for x: float in [-1.0, 1.0]:
			s.quad(Vector3(x * c.half, c.lintel, c.roof_z.x), Vector3(x * c.half, c.lintel, c.z1), Vector3(x * c.half, c.roof, c.z1), Vector3(x * c.half, c.roof, c.roof_z.x), Vector3(-x, 0, 0))
	# The roof from below.
	s.paint(BigShape.TRIM, Color(0.20, 0.19, 0.175))
	var rz: Vector2 = c.roof_z
	s.quad(Vector3(-c.roof_half, c.roof, rz.x), Vector3(c.roof_half, c.roof, rz.x), Vector3(c.roof_half, c.roof, rz.y), Vector3(-c.roof_half, c.roof, rz.y), Vector3.DOWN)
	if cargo:
		# Ribs and somebody's boxes.
		for k in 5:
			var z: float = lerpf(c.z0 + 0.2, c.z1 - 0.2, k / 4.0)
			for x: float in [-1.0, 1.0]:
				s.paint(BigShape.STEEL, GREY).box(Vector3(0.05, c.belt - c.floor, 0.07), Vector3(x * (c.half - 0.03), (c.belt + c.floor) * 0.5, z), Basis.IDENTITY, 0.0)
		s.paint(BigShape.WOOD, Color(0.52, 0.38, 0.22))
		s.box(Vector3(0.7, 0.6, 0.8), Vector3(-0.4, c.floor + 0.3, 1.7), Basis(Vector3.UP, 0.1), 0.01).box(Vector3(0.6, 0.45, 0.6), Vector3(0.4, c.floor + 0.23, 1.9), Basis(Vector3.UP, -0.2), 0.01)
		s.box(Vector3(0.55, 0.4, 0.5), Vector3(-0.35, c.floor + 0.8, 1.75), Basis(Vector3.UP, 0.4), 0.01)
	# From 90 m there is only the room.
	s._to = BigShape.NEAR | BigShape.FAR
	for z: float in c.seats:
		var y: float = c.floor + 0.24
		var xs := [-c.half * 0.5, c.half * 0.5]
		for x: float in xs:
			var w: float = c.half * 0.78
			if z > 0.5:
				# Between the wheels: wider, it would look out of their arches.
				x *= 0.88
				w *= 0.88
			s.paint(BigShape.RUBBER, SEAT).box(Vector3(w, 0.18, 0.5), Vector3(x, y, z), Basis(Vector3.RIGHT, 0.1), 0.05)
			if z > 0.5:
				# The bench in the back stays under the window's slope.
				s.box(Vector3(w * 1.1, 0.42, 0.15), Vector3(x, y + 0.24, z + 0.27), Basis(Vector3.RIGHT, 0.22), 0.05)
				continue
			s.box(Vector3(w * 0.94, 0.62, 0.15), Vector3(x, y + 0.32, z + 0.3), Basis(Vector3.RIGHT, 0.22), 0.05)
			s.box(Vector3(w * 0.5, 0.15, 0.09), Vector3(x, y + 0.72, z + 0.38), Basis(Vector3.RIGHT, 0.22), 0.035)
	if c.dash > c.z0:
		s.paint(BigShape.RUBBER, CARD).box(Vector3(c.half * 1.96, 0.24, 0.36), Vector3(0, c.belt - 0.14, c.dash), Basis.IDENTITY, 0.05)
		s.paint(BigShape.LIGHT, Color(1.0, 0.6, 0.25), 2.0).box(Vector3(0.24, 0.07, 0.01), Vector3(-c.half * 0.5, c.belt - 0.09, c.dash + 0.185), Basis.IDENTITY, 0.0)
		var hub := Vector3(-c.half * 0.5, c.belt - 0.08, c.dash + 0.32)
		var turn := Basis(Vector3.RIGHT, -0.45)
		s.paint(BigShape.TRIM, INK)
		for k in 12:
			var a0 := TAU * k / 12.0
			var a1 := TAU * (k + 1) / 12.0
			s.bar(hub + turn * Vector3(cos(a0), sin(a0), 0) * 0.18, hub + turn * Vector3(cos(a1), sin(a1), 0) * 0.18, 0.028)
		s.bar(hub + turn * Vector3(-0.17, 0, 0), hub + turn * Vector3(0.17, 0, 0), 0.03).bar(hub, hub + turn * Vector3(0, 0, -0.25), 0.05)
	s._to = BigShape.NEAR | BigShape.FAR | BigShape.FARTHER


## Glass one can look through needs something behind it: takes the skin away behind the windows
## and puts the seats in. `look.windows`: [{out, planes, area}], `look.seen`: the rooms behind them.
static func see_through(kind: StringName, look: Dictionary) -> void:
	if look.seen.is_empty():
		return
	var a := MeshCut.arrays(look.body)
	# The same holes in the simpler shapes: they are other triangles on the same points.
	var lists: Array = [a[Mesh.ARRAY_INDEX]]
	lists.append_array(look.body.get_meta(&"simpler"))
	for k in lists.size():
		a[Mesh.ARRAY_INDEX] = lists[k]
		_cut_windows(a, look)
		lists[k] = a[Mesh.ARRAY_INDEX]
	a[Mesh.ARRAY_INDEX] = lists.pop_front()
	for id: StringName in look.seen:
		var room := cabin(kind, look) if id == &"cabin" else hold(kind, look)
		join(lists, _simpler[("cabin_" if id == &"cabin" else "hold_") + kind], (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		MeshCut.add(a, room)
	look.body = BigShape.car_mesh(a, [], lists)


## Puts lists of triangles behind others, for points that now begin at `first`.
static func join(lists: Array, more: Array, first: int) -> void:
	for k in lists.size():
		var l: PackedInt32Array = lists[k]
		for i: int in more[k]:
			l.append(i + first)
		lists[k] = l


static func _cut_windows(a: Array, look: Dictionary) -> void:
	if &"cabin" in look.seen:
		var c: Dictionary = look.cabin
		open_up(a, look, c.z0, c.z1)
		if c.has("sill"):
			# The skin runs through under the windows like a lid.
			var planes: Array[Plane] = [Plane(Vector3.RIGHT, c.half), Plane(Vector3.LEFT, c.half), Plane(Vector3.BACK, c.z1), Plane(Vector3.FORWARD, -c.z0)]
			MeshCut.take(a, planes, AABB(Vector3(-c.half, c.belt - 0.35, c.z0), Vector3(c.half * 2.0, 0.5, c.z1 - c.z0)), func(k: int, _p: Vector3, _q: Vector3, _r: Vector3, n: Vector3) -> bool:
				return k == BigShape.PAINT and n.y > 0.5)
	for w: Dictionary in look.get("windows", []):
		var out: Vector3 = w.out
		MeshCut.take(a, w.planes, w.area, func(k: int, _p: Vector3, _q: Vector3, _r: Vector3, n: Vector3) -> bool:
			return k == BigShape.PAINT and n.dot(out) > 0.7)


## The inside of a big one: `look.hold` = {z0, z1, half, low, top}, a truck's boxes or a bus's seats.
static func hold(kind: StringName, look: Dictionary) -> Array:
	var key := "hold_" + kind
	if _made.has(key):
		return _made[key]
	var c: Dictionary = look.hold
	var s := BigShape.new()
	var bus: bool = c.has("seats")
	s.paint(BigShape.TRIM if bus else BigShape.WOOD, Color(0.17, 0.18, 0.19) if bus else Color(0.33, 0.25, 0.17))
	s.inside = true
	_room(s, c.z0, c.z1, c.half, c.low, c.get("sill", c.top))
	s.paint(BigShape.TRIM, Color(0.30, 0.30, 0.29))
	if bus:
		# Over the windows, and the driver's place.
		for x: float in [-1.0, 1.0]:
			s.quad(Vector3(x * c.half, c.lintel, c.z0), Vector3(x * c.half, c.lintel, c.z1), Vector3(x * c.half, c.top, c.z1), Vector3(x * c.half, c.top, c.z0), Vector3(-x, 0, 0))
		_furnish(s, c.driver)
		s.paint(BigShape.TRIM, Color(0.30, 0.30, 0.29))
	s.quad(Vector3(-c.half, c.top, c.z0), Vector3(c.half, c.top, c.z0), Vector3(c.half, c.top, c.z1), Vector3(-c.half, c.top, c.z1), Vector3.DOWN)
	if bus:
		s._to = BigShape.NEAR | BigShape.FAR
		for z: float in c.seats:
			for x: float in [-0.92, -0.48, 0.92]:
				s.paint(BigShape.RUBBER, Color(0.10, 0.20, 0.36)).box(Vector3(0.40, 0.10, 0.40), Vector3(x, c.low + 0.42, z), Basis.IDENTITY, 0.03)
				s.box(Vector3(0.40, 0.55, 0.08), Vector3(x, c.low + 0.72, z + 0.2), Basis(Vector3.RIGHT, 0.12), 0.03)
			s.paint(BigShape.STEEL, Color(0.85, 0.62, 0.08)).bar(Vector3(0.45, c.low, z), Vector3(0.45, c.top, z), 0.035)
	else:
		for k in 5:
			var z: float = lerpf(c.z0 + 0.2, c.z1 - 0.3, k / 4.0)
			for x: float in [-1.0, 1.0]:
				s.paint(BigShape.STEEL, GREY).box(Vector3(0.05, c.top - c.low, 0.07), Vector3(x * (c.half - 0.03), (c.top + c.low) * 0.5, z), Basis.IDENTITY, 0.0)
		var r := RandomNumberGenerator.new()
		r.seed = 11
		for k in 7:
			var side := r.randf_range(0.55, 0.95)
			var at := Vector3(-0.62 + 0.62 * (k % 3), c.low + side * 0.5 + (0.95 if k > 5 else 0.0), c.z1 - 1.1 - 1.05 * (k / 3))
			s.paint(BigShape.WOOD, Color(0.52, 0.38, 0.22) * r.randf_range(0.8, 1.1)).box(Vector3(minf(side, 0.6), side, side), at, Basis(Vector3.UP, r.randf_range(-0.12, 0.12)), 0.01)
	_made[key] = s.arrays()
	_simpler[key] = s.simpler()
	return _made[key]


## The side of a panel nobody saw: its thickness, ribs, and the frame and the back of its window.
static func panel_back(kind: StringName, d: Dictionary) -> Array:
	var key := "panel_%s_%s" % [kind, d.id]
	if _made.has(key):
		return _made[key]
	var b: AABB = d.box
	var s := BigShape.new()
	# As if it looked to +Z and was `wide` across: turned to where it belongs at the end.
	var out: Vector3 = d.out
	var wide: float = b.size.x if absf(out.z) > 0.5 else b.size.z
	var face: float = d.face
	s.at = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(b.get_center().x, 0, b.get_center().z) * (Vector3.ONE - out.abs()) + out * face)
	var y0 := b.position.y + 0.005
	var y1: float = d.get("pane", b.end.y - 0.005)
	s.paint(BigShape.PAINT).box(Vector3(wide - 0.01, y1 - y0, 0.05), Vector3(0, (y0 + y1) * 0.5, -0.035), Basis.IDENTITY, 0.01)
	s.paint(BigShape.STEEL, GREY)
	for k in 3:
		s.box(Vector3(wide * 0.92, 0.05, 0.03), Vector3(0, lerpf(y0, y1, 0.15 + 0.35 * k), -0.07), Basis.IDENTITY, 0.008)
	if d.has("pane"):
		var top := b.end.y - 0.005
		s.paint(BigShape.RUBBER, INK)
		for x: float in [-1.0, 1.0]:
			s.box(Vector3(0.06, top - y1, 0.05), Vector3(x * (wide * 0.5 - 0.035), (top + y1) * 0.5, -0.035), Basis.IDENTITY, 0.01)
		s.box(Vector3(wide - 0.01, 0.07, 0.05), Vector3(0, top - 0.035, -0.035), Basis.IDENTITY, 0.01)
		s.paint(BigShape.GLASS, Color(0.06, 0.09, 0.10)).quad(Vector3(-wide * 0.5 + 0.06, y1, -0.03), Vector3(wide * 0.5 - 0.06, y1, -0.03), Vector3(wide * 0.5 - 0.06, top - 0.07, -0.03), Vector3(-wide * 0.5 + 0.06, top - 0.07, -0.03), Vector3(0, 0, -1))
	_made[key] = s.arrays()
	return _made[key]


static func bay(kind: StringName, look: Dictionary) -> Array:
	var key := "bay_" + kind
	if _made.has(key):
		return _made[key]
	var h: Dictionary = look.hood
	var top: float = h.y[0].y
	var low := top - 0.42
	var mid: float = (h.z0 + h.z1) * 0.5
	var long: float = h.z1 - h.z0
	var s := BigShape.new()
	s.paint(BigShape.TRIM, INK)
	_room(s, h.z0, h.z1, h.half, low, top)
	s.paint(BigShape.STEEL, Color(0.36, 0.37, 0.39)).box(Vector3(0.62, 0.3, long * 0.6), Vector3(0, top - 0.2, mid), Basis.IDENTITY, 0.03)
	s.paint(BigShape.PAINT, Color(0.55, 0.12, 0.06)).box(Vector3(0.3, 0.07, long * 0.5), Vector3(0, top - 0.03, mid), Basis.IDENTITY, 0.02)
	s.paint(BigShape.STEEL, GREY)
	for k in 4:
		s.round_bar(0.035, 0.34, Vector3(0.36, top - 0.14, mid - long * 0.22 + k * long * 0.14), Vector3(1, -0.4, 0), 8, 0.0)
	s.paint(BigShape.TRIM, Color(0.09, 0.09, 0.1)).box(Vector3(0.3, 0.2, 0.22), Vector3(-h.half + 0.2, top - 0.14, h.z1 - 0.18), Basis.IDENTITY, 0.02)
	s.paint(BigShape.STEEL, Color(0.6, 0.6, 0.6)).round_bar(0.02, 0.05, Vector3(-h.half + 0.12, top - 0.03, h.z1 - 0.18), Vector3.UP, 6, 0.0)
	s.paint(BigShape.TRIM, INK).round_bar(0.13, 0.03, Vector3(0, top - 0.22, mid - long * 0.34), Vector3.BACK, 12, 0.0)
	s.paint(BigShape.STEEL, Color(0.22, 0.22, 0.23)).box(Vector3(h.half * 1.5, 0.3, 0.06), Vector3(0, top - 0.2, h.z0 + 0.06), Basis.IDENTITY, 0.0)
	_made[key] = s.arrays()
	return _made[key]


## The rest of a door: its body, the card inside, the frame of the window.
static func door_back(kind: StringName, look: Dictionary, s: float) -> Array:
	var key := "door_%s_%d" % [kind, int(s)]
	if _made.has(key):
		return _made[key]
	var d: Dictionary = look.door
	var side: PackedVector2Array = d.side
	var z0 := INF
	var z1 := -INF
	for p in side:
		z0 = minf(z0, p.x)
		z1 = maxf(z1, p.x)
	var y0 := side[0].y
	var belt: float = d.belt
	var windowed := belt < side[2].y - 0.1
	var top := belt if windowed else side[2].y
	var x: float = minf(d.skin.call(y0), d.skin.call(top)) - 0.02
	var long := z1 - z0
	var mid := (z0 + z1) * 0.5
	var b := BigShape.new()
	b.paint(BigShape.PAINT).box(Vector3(0.1, top - y0 - 0.01, long - 0.01), Vector3(s * (x - 0.05), (y0 + top) * 0.5, mid), Basis.IDENTITY, 0.015)
	# The card, from the seat's side.
	var cx := x - 0.105
	b.paint(BigShape.RUBBER, CARD).box(Vector3(0.03, (top - y0) * 0.86, long * 0.90), Vector3(s * cx, (y0 + top) * 0.5 + 0.01, mid), Basis.IDENTITY, 0.012)
	if windowed:
		b.paint(BigShape.RUBBER, SEAT).box(Vector3(0.035, (top - y0) * 0.34, long * 0.78), Vector3(s * (cx - 0.012), lerpf(y0, top, 0.70), mid), Basis.IDENTITY, 0.015)
		b.paint(BigShape.RUBBER, INK).box(Vector3(0.09, 0.05, long * 0.42), Vector3(s * (cx - 0.045), lerpf(y0, top, 0.50), mid + long * 0.06), Basis.IDENTITY, 0.02)
		b.paint(BigShape.STEEL, Color(0.65, 0.65, 0.66)).box(Vector3(0.02, 0.035, 0.12), Vector3(s * (cx - 0.035), lerpf(y0, top, 0.80), z0 + long * 0.26), Basis.IDENTITY, 0.008)
		b.paint(BigShape.TRIM, INK).round_bar(0.085, 0.03, Vector3(s * (cx - 0.012), lerpf(y0, top, 0.24), z0 + long * 0.24), Vector3.RIGHT, 14, 0.008)
		b.paint(BigShape.STEEL, GREY).round_bar(0.055, 0.012, Vector3(s * (cx - 0.03), lerpf(y0, top, 0.24), z0 + long * 0.24), Vector3.RIGHT, 12, 0.0)
		# The frame goes along the window's edge, a hand's width inside the hole.
		b.paint(BigShape.PAINT)
		var rim: Array[Vector3] = []
		rim.append(_edge(d, s, Vector2(z0 + 0.025, belt - 0.02)))
		for k in range(side.size() - 1, 1, -1):
			var p := side[k]
			rim.append(_edge(d, s, Vector2(clampf(p.x, z0 + 0.025, z1 - 0.025), p.y - 0.025)))
		rim.append(_edge(d, s, Vector2(z1 - 0.025, belt - 0.02)))
		for k in rim.size() - 1:
			if rim[k].distance_to(rim[k + 1]) > 0.08:
				b.paint(BigShape.PAINT).bar(rim[k], rim[k + 1], 0.05, 0.012)
				var into := Vector3(s * 0.028, 0, 0)
				b.paint(BigShape.RUBBER, INK).bar(rim[k] - into, rim[k + 1] - into, 0.03)
		# What is left of the pane, in the slot.
		b.paint(BigShape.RUBBER, INK).box(Vector3(0.05, 0.03, long * 0.94), Vector3(s * (x - 0.05), belt + 0.005, mid), Basis.IDENTITY, 0.0)
		b.paint(BigShape.GLASS, Color(0.10, 0.15, 0.16))
		var xg: float = x - 0.05
		var r := RandomNumberGenerator.new()
		r.seed = 7
		var z := z0 + 0.06
		while z < z1 - 0.12:
			var w := r.randf_range(0.05, 0.13)
			var hi := belt + r.randf_range(0.02, 0.085)
			for f: float in [-1.0, 1.0]:
				b.face(PackedVector3Array([Vector3(s * xg, belt, z), Vector3(s * xg, belt, z + w), Vector3(s * xg, hi, z + w * r.randf_range(0.2, 0.8))]), Vector3(f, 0, 0))
			z += w * 0.9
	else:
		b.paint(BigShape.STEEL, GREY)
		for k in 3:
			b.box(Vector3(0.05, 0.07, long * 0.9), Vector3(s * (cx - 0.02), lerpf(y0, top, 0.2 + 0.3 * k), mid), Basis.IDENTITY, 0.01)
		b.paint(BigShape.TRIM, INK).box(Vector3(0.05, 0.3, 0.05), Vector3(s * (cx - 0.05), lerpf(y0, top, 0.42), z1 - 0.12), Basis.IDENTITY, 0.01)
	# Hinges, and the cable that went to the window.
	for f: float in [0.2, 0.75]:
		b.paint(BigShape.STEEL, GREY).box(Vector3(0.05, 0.09, 0.07), Vector3(s * (x - 0.05), lerpf(y0, top, f), z0 - 0.02), Basis.IDENTITY, 0.01)
	var y := lerpf(y0, minf(top, y0 + 0.7), 0.6)
	var c0 := Vector3(s * (x - 0.06), y, z0)
	for k in 3:
		var a := Color(0.75, 0.10, 0.05) if k == 0 else Color(0.85, 0.65, 0.10) if k == 1 else INK
		var c1 := c0 + Vector3(s * -0.02 * k, -0.05 - 0.03 * k, -0.08)
		b.paint(BigShape.TRIM, a).bar(c0, c1, 0.012).bar(c1, c1 + Vector3(s * 0.02, -0.09 + 0.03 * k, -0.02 - 0.02 * k), 0.012)
	_made[key] = b.arrays()
	return _made[key]


static func _edge(d: Dictionary, s: float, p: Vector2) -> Vector3:
	return Vector3(s * ((d.house as Callable).call(p.y) - 0.02), p.y, p.x)


static func hood_back(kind: StringName, look: Dictionary) -> Array:
	var key := "hood_" + kind
	if _made.has(key):
		return _made[key]
	var h: Dictionary = look.hood
	var b := BigShape.new()
	var t := 0.035
	var last: int = h.y.size() - 1
	for k in last:
		var p: Vector2 = h.y[k]
		var q: Vector2 = h.y[k + 1]
		var a := Vector3(0, p.y - t, p.x)
		var c := Vector3(0, q.y - t, q.x)
		var w := Vector3(h.half, 0, 0)
		b.paint(BigShape.TRIM, Color(0.10, 0.10, 0.105)).quad(a - w, a + w, c + w, c - w, Vector3.DOWN)
		b.paint(BigShape.PAINT)
		for x: float in [-1.0, 1.0]:
			b.quad(a + w * x, c + w * x, c + w * x + Vector3(0, t, 0), a + w * x + Vector3(0, t, 0), Vector3(x, 0, 0), 0.6)
			b.bar(a + w * x * 0.9, c + w * x * 0.9, 0.05)
			b.bar(a + w * x * 0.12, c + w * x * (0.12 if k == 0 else 0.7), 0.045)
	for k: int in [0, last]:
		var p: Vector2 = h.y[k]
		b.quad(Vector3(-h.half, p.y - t, p.x), Vector3(h.half, p.y - t, p.x), Vector3(h.half, p.y, p.x), Vector3(-h.half, p.y, p.x), Vector3.FORWARD if k == 0 else Vector3.BACK, 0.6)
		b.bar(Vector3(-h.half * 0.9, p.y - t, p.x + (0.05 if k == 0 else -0.05)), Vector3(h.half * 0.9, p.y - t, p.x + (0.05 if k == 0 else -0.05)), 0.05)
	_made[key] = b.arrays()
	return _made[key]
