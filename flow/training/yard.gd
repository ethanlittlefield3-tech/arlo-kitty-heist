class_name Yard
extends Node3D
## The scrap yard north of the station, straight below the start roof: where the warm-up is
## learned, and afterwards a heap of ammunition for the fights. It stands from the beginning in
## every way to play. Each station can be put up again (`renew`), for the training.
##
## x east, z south, like the city. The player flies in from the east, over the avenue.

const FLOOR := 0.12
const AREA := Rect2(-30.5, -117.5, 61, 48.5)          ## x, z, width, depth
const CRANE := Vector3(24, FLOOR, -93)
const WALL := Vector3(-11, FLOOR, -93.5)
const PINS := Vector3(-22.5, FLOOR, -78.0)            ## the barrels, to throw a car at
const PINS_WAY := Vector3(0.56, 0, -0.83)             ## they look at whoever stands in the hole of the wall
const THROWER := Vector3(-4, FLOOR + 2.62, -113.4)
const OFFICE := Vector3(6.5, FLOOR, -76.0)            ## between the two cars to tie
const LEFT := Vector3(-7.5, FLOOR, -76.0)
const RIGHT := Vector3(20.5, FLOOR, -76.0)
const HEAP := Vector3(7.5, FLOOR, -105.5)

static var here: Yard

var crane: YardCrane
var wall: Breakable
var thrower: YardThrower
var office: Breakable
var car: BigCar                       ## the one on the magnet
var left: BigCar
var right: BigCar
var pins: Array[Node3D] = []
var heap: Array[Node3D] = []

var _rng := RandomNumberGenerator.new()
var _things := Node3D.new()

func _enter_tree() -> void:
	here = self

func _exit_tree() -> void:
	if here == self:
		here = null

func _ready() -> void:
	name = &"Yard"
	_rng.seed = 7
	_things.name = &"Things"
	add_child(_things)
	_kinds()
	_edge()
	_stock()
	for s: StringName in [&"crane", &"wall", &"pins", &"thrower", &"office", &"cars", &"heap"]:
		renew(s)

static func inside(at: Vector3, more := 0.0) -> bool:
	return AREA.grow(more).has_point(Vector2(at.x, at.z))

# ---------------------------------------------------------------- the stations

## Puts one station up (again). What is left of the old one stays where it lies, but for what
## would stand in the way.
func renew(which: StringName) -> void:
	match which:
		&"crane":
			if is_instance_valid(crane) and not crane.fallen:
				car = crane.load_car(&"sedan", _color())
				return
			if is_instance_valid(crane):
				crane.queue_free()
			crane = YardCrane.new()
			crane.position = CRANE
			add_child(crane)
			car = crane.load_car(&"sedan", Color(0.55, 0.12, 0.08))
		&"wall":
			_clear([wall])
			wall = Breakable.build(_wall_plan(), self)
		&"pins":
			_clear(pins)
			pins = _pins()
		&"thrower":
			_clear([thrower])
			thrower = YardThrower.new()
			thrower.transform = Transform3D(Basis(Vector3.UP, PI), THROWER)
			add_child(thrower)
		&"office":
			_clear([office])
			office = Breakable.build(_office_plan(), self)
		&"cars":
			_clear([left, right])
			left = _junk(&"hatch", LEFT, -PI * 0.5, 2)
			right = _junk(&"pickup", RIGHT, PI * 0.5, 5)
		&"heap":
			_clear(heap)
			heap = _heap()

## The barrels and the car on the magnet go, for whoever puts up something of his own here.
func clear_pins() -> void:
	_clear(pins)
	pins.clear()

func empty_magnet() -> void:
	if is_instance_valid(crane) and crane.has_car():
		crane.let_car_go()
		_clear([car])

## What was pushed about stands in its place again, and what was broken is whole.
func tidy() -> void:
	if crane.fallen:
		renew(&"crane")
		empty_magnet()
	for b: Breakable in [wall, office]:
		if b.stands_kg < b.full_kg:
			renew(&"wall" if b == wall else &"office")
	for n in _things.get_children():
		if n is CityThing and n.has_meta(&"put") and n.global_position.distance_to((n.get_meta(&"put") as Transform3D).origin) > 0.4:
			n.linear_velocity = Vector3.ZERO
			n.angular_velocity = Vector3.ZERO
			n.transform = n.get_meta(&"put")
			n.reset_physics_interpolation()

## Where a station is, for whoever wants to know how far it is.
func place(which: StringName) -> Vector3:
	match which:
		&"crane": return CRANE
		&"wall": return WALL
		&"pins": return PINS
		&"thrower": return THROWER
		&"heap": return HEAP
	return OFFICE

func moved(body: Variant, from: Vector3) -> bool:
	return not is_instance_valid(body) or (body as Node3D).global_position.distance_to(from) > 2.5

## A third of them gone, or lying somewhere else than they were put.
func fallen(some: Array[Node3D]) -> bool:
	var n := 0
	for i in some.size():
		if moved(some[i], some[i].get_meta(&"stood") if is_instance_valid(some[i]) else Vector3.ZERO):
			n += 1
	return n * 3 > some.size()

func _clear(what: Array) -> void:
	for i in what.size():
		if is_instance_valid(what[i]):
			(what[i] as Node).queue_free()

## Three bays, two storeys, the painted target in the middle below.
func _wall_plan() -> CityPlan:
	var p := CityPlan.new()
	p.id = &"yard_wall"
	p.title = "The wall"
	p.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), WALL)
	var low := PackedInt32Array()
	for i in 3:
		low.append(p.add(YardParts.wall(i == 1), Transform3D(Basis.IDENTITY, Vector3((i - 1) * YardParts.BAY, 0, 0)), CityPart.WALL))
	for i in 3:
		p.add(YardParts.wall(false), Transform3D(Basis.IDENTITY, Vector3((i - 1) * YardParts.BAY, 2.9, 0)), CityPart.WALL, 1, PackedInt32Array([low[i]]))
	p.measure()
	return p

## A tin office on the ground: two cars are going to meet in it.
func _office_plan() -> CityPlan:
	var p := CityPlan.new()
	p.id = &"yard_office"
	p.title = "The office"
	p.xf = Transform3D(Basis.IDENTITY, OFFICE)
	var tint := Color(0.86, 0.80, 0.66)
	var walls := PackedInt32Array()
	walls.append(p.add(YardParts.light(CityKit.wall(7.0, 3.0, 0.14, &"corrugated", tint, Vector2(1.4, 2.4), -2.2), 34.0, 190.0), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -1.7)), CityPart.WALL))
	walls.append(p.add(YardParts.light(CityKit.wall(7.0, 3.0, 0.14, &"corrugated", tint), 34.0, 210.0), Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.7)), CityPart.WALL))
	for s: float in [-1.0, 1.0]:
		walls.append(p.add(YardParts.light(CityKit.wall(3.4, 3.0, 0.14, &"corrugated", tint, Vector2(2.2, 2.3)), 14.0, 60.0), Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 3.5, 0, 0)), CityPart.WALL))
		p.add(CityKit.glass(2.2, 2.3, 2, 1, CityKit.DARK), Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 3.5, 0, 0)), CityPart.GLASS, 0, PackedInt32Array([walls[walls.size() - 1]]))
	p.add(YardParts.light(CityKit.slab(7.5, 3.9, &"roof", Color.WHITE, &"bare", 0.24), 40.0, 900.0), Transform3D(Basis.IDENTITY, Vector3(0, 3.26, 0)), CityPart.SLAB, 1, walls, 3)
	p.measure()
	return p

## Fifteen barrels in a pyramid, two deep. The red ones in front are what to aim at.
func _pins() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var side := PINS_WAY.cross(Vector3.UP).normalized()
	for row in 5:
		for deep in 2:
			for i in 5 - row:
				var fuel := deep == 1 and ((row == 0 and i in [1, 3]) or (row == 1 and i in [1, 2]) or (row == 2 and i == 1) or (row == 4))
				var at := PINS + PINS_WAY * (deep - 0.5) * 0.72 + Vector3.UP * row * 0.925 + side * (i - (4 - row) * 0.5) * 0.72
				out.append(_put(&"yard_fuel" if fuel else &"barrel", at, _rng.randf() * TAU))
	return out

func _heap() -> Array[Node3D]:
	var out: Array[Node3D] = []
	# wheels of rubber round the foot, then what is heavy, then what is light on top
	for i in 9:
		var a := TAU * i / 9.0
		out.append(_put(&"tyre", HEAP + Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5), a))
	for q: Array in [[&"crate", -0.7, 0.0, -0.7, 0.2], [&"crate", 0.8, 0.0, -0.4, 0.9], [&"barrel", -0.5, 0.0, 0.9, 0.0], [&"barrel", 0.35, 0.0, 1.0, 0.0], [&"crate", 0.0, 1.22, -0.5, 0.5],
			[&"tyre", -0.4, 0.94, 0.9, 0.0], [&"tyre", 0.4, 0.94, 1.0, 0.0], [&"tyre", 0.0, 2.44, -0.5, 0.0], [&"brick_block", 1.9, 0.22, 1.5, 0.3], [&"brick_block", -1.7, 0.22, -2.0, 1.1], [&"brick_block", 2.0, 0.22, -1.6, 0.7]]:
		out.append(_put(q[0], HEAP + Vector3(q[1], q[2], q[3]), q[4]))
	return out

# ---------------------------------------------------------------- everything round them

## A fence of tin with a way in on two sides, and lamps in the corners.
func _edge() -> void:
	var p := CityPlan.new()
	p.id = &"yard_edge"
	p.title = "The fence"
	var y := FLOOR
	for i in 20:
		var x := -28.5 + i * 3.0
		if x < 9.0 or x > 17.0:
			p.add(YardParts.fence(), Transform3D(Basis.IDENTITY, Vector3(x, y, -69.7)), CityPart.PROP)
	for i in 15:
		var z := -71.4 - i * 3.0
		p.add(YardParts.fence(), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30.0, y, z)), CityPart.PROP)
		if z > -84.0 or z < -100.0:
			p.add(YardParts.fence(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(30.0, y, z)), CityPart.PROP)
	for q: Array in [[-28.3, -71.6, 0.8], [-28.3, -115.4, 2.3], [28.6, -115.4, -2.3], [9.0, -71.2, -0.3]]:
		p.add(YardParts.lamp(), Transform3D(Basis(Vector3.UP, PI + float(q[2])), Vector3(q[0], y, q[1])), CityPart.PROP)
	p.measure()
	Breakable.build(p, self)

## Pressed cars, containers, hulks: to hide behind, to stand on, to throw.
func _stock() -> void:
	# a wall of pressed cars all along the back
	for row in 3:
		for i in 8 - row:
			_bale(Vector3(-28.4 + row * 0.12, row * 1.08, -101.8 + i * 2.06 + row * 1.03), PI * 0.5 * (i % 2) * 0.0)
	for q: Array in [[17.0, 0.0, -115.0, 0.1], [19.2, 0.0, -115.2, 0.0], [18.1, 1.08, -115.1, 0.05], [14.8, 0.0, -114.9, 0.0], [15.9, 1.08, -115.0, -0.06], [17.0, 2.16, -115.0, 0.3],
			[-28.6, 0.0, -80.4, 0.05], [-28.6, 0.0, -78.2, 0.0], [-28.5, 1.08, -79.3, 0.1]]:
		_bale(Vector3(q[0], q[1], q[2]), q[3])
	for q: Array in [[-4.0, 0.0, -113.4, 0.0, 0], [2.6, 0.0, -113.6, 0.03, 1], [2.3, 2.62, -113.5, -0.04, 2], [-10.6, 0.0, -113.5, -0.02, 3], [22.0, 0.0, -71.6, 0.02, 1]]:
		_put(StringName("container_%d" % q[4]), Vector3(q[0], FLOOR + q[1], q[2]), q[3])
	_junk(&"bus", Vector3(-22.5, FLOOR, -110.0), 1.25, 3)
	_junk(&"van", Vector3(-20.5, FLOOR, -100.5), 1.9, 4)
	_junk(&"sedan", Vector3(27.6, FLOOR, -103.0), 0.15, 6)
	for i in 5:
		_put(&"tyre", Vector3(-9.6, FLOOR + i * 0.31, -105.2), i * 0.4)
	for i in 3:
		_put(&"tyre", Vector3(-8.5, FLOOR + i * 0.31, -105.8), i * 0.7)
	for q: Array in [[&"drum", 1.5, -84.5, 0.4], [&"iron_ball", 15.5, -97.0, 0.0], [&"beams", 14.5, -108.0, 0.35], [&"barrel", -17.0, -103.6, 0.0], [&"barrel", -16.2, -103.9, 0.0], [&"gas", -13.5, -72.0, 0.0], [&"skip", 27.0, -84.5, 1.4], [&"generator", -15.0, -105.5, 0.3]]:
		_put(q[0], Vector3(q[1], FLOOR + (1.0 if q[0] == &"iron_ball" else 0.02), q[2]), q[3])

func _put(kind: StringName, at: Vector3, turn := 0.0) -> CityThing:
	var t := CityThings.put(kind, Transform3D(Basis(Vector3.UP, turn), at), _things)
	t.set_meta(&"stood", at)
	t.set_meta(&"put", t.transform)
	return t

func _bale(at: Vector3, turn: float) -> void:
	var b := _put(&"bale_sedan" if _rng.randf() < 0.6 else &"bale_van", at + Vector3(0, FLOOR + YardParts.BALE.y * 0.5 + 0.01, 0), turn + _rng.randf_range(-0.05, 0.05))
	(b.get_child(b.get_child_count() - 1) as MeshInstance3D).set_instance_shader_parameter(&"paint", _color())
	(b.get_child(b.get_child_count() - 1) as MeshInstance3D).set_instance_shader_parameter(&"seed", _rng.randf())

## A car that has seen better days: dented all round, rusty, no alarm left in it.
func _junk(kind: StringName, at: Vector3, turn: float, dents: int) -> BigCar:
	var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, turn), at), _color())
	c._alarmed = true
	var look := CarLook.of(kind)
	for i in mini(dents, 3):
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot := Vector3(side * float(look.wide) * 0.5, float(look.high) * _rng.randf_range(0.4, 0.95), float(look.long) * _rng.randf_range(-0.42, 0.42))
		var m := BigShape.dented(c._whole.mesh, spot, Vector3(-side, _rng.randf_range(-0.7, 0.1), 0).normalized(), _rng.randf_range(0.2, 0.42), _rng.randf_range(0.9, 1.5))
		if m:
			c._whole.mesh = m
	c._whole.set_instance_shader_parameter(&"scorch", _rng.randf_range(0.16, 0.24))
	_things.add_child(c)
	return c

func _color() -> Color:
	return YardParts.CAR_COLORS[_rng.randi() % YardParts.CAR_COLORS.size()]

## The yard's own kinds of loose things, put next to the city's.
static func _kinds() -> void:
	var all := CityThings.kinds()
	if all.has(&"tyre"):
		return
	for k: StringName in [&"sedan", &"van"]:
		all[StringName("bale_" + k)] = {mesh = YardParts.bale(k), stuff = &"metal", mass = 950.0, hp = 1000.0, shapes = [CityThings._bs(Vector3.ZERO, YardParts.BALE)]}
	# Old fuel in a rusty barrel: one good knock is enough.
	all[&"yard_fuel"] = (all[&"fuel_barrel"] as Dictionary).merged({hp = 4.0}, true)
	all[&"tyre"] = {mesh = YardParts.tyre(), stuff = &"wood", mass = 34.0, hp = 1000.0, shapes = [CityThings._cy(Vector3(0, 0.15, 0), 0.47, 0.3)]}
	var tints := [Color(0.78, 0.30, 0.12), Color(0.16, 0.36, 0.42), Color(0.80, 0.62, 0.22), Color(0.70, 0.70, 0.66)]
	for i in tints.size():
		var k := CityKit.piece(CityCrane.container(tints[i]))
		all[StringName("container_%d" % i)] = {mesh = k.mesh, stuff = &"metal", mass = 3800.0, hp = 1000.0, shapes = [CityThings._bs(k.box_xf[0].origin, k.box_size[0])]}
