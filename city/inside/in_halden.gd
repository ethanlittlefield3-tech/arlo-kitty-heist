class_name InsideHalden extends RefCounted
## Halden Court from inside: 63 flats, 6 m wide and 14 deep, and nobody lives like his neighbour.
## A flat: the door to the gallery and the kitchen at the back (-z), bath in the middle, the room with
## the balcony in front (+z). Every other flat is mirrored, so that the openings in the walls between
## them are always free: in its own (mirrored) space on the right at the back, on the left in front.

const T := preload("res://city/inside/tints.gd")
const HOME := [&"living", &"bed", &"music", &"bed", &"painter", &"student", &"fish", &"living", &"old", &"boxes", &"gym", &"desk", &"bikes"]

static var _q: InsideRooms
static var _x := 0.0
static var _s := 1.0

static func fill(who: CityInside) -> void:
	_q = InsideRooms.new(who, &"halden", 29)
	for l in range(1, 9): for i in 9:
		if CityHalden.gate(i, l): continue
		_q.storey(l); _x = _q.f.mid(i, 0).x; _s = 1.0 if (i + l) % 2 == 0 else -1.0
		_flat(HOME[(i * 5 + l * 3) % HOME.size()], i, l)
	_q = null

static func _p(id: StringName, x: float, z: float, turn := 0.0, color := Color.WHITE, by := 0.0) -> int:
	return _q.drop(id, _x + _s * x, z, _s * turn, color, by)

static func _w(id: StringName, x: float, up: float, z: float, turn: float, color := Color.WHITE) -> int:
	return _q.wall(id, _x + _s * x, up, z, _s * turn, color)

static func _h(id: StringName, x: float, z: float, color := Color.WHITE, turn := 0.0) -> int:
	return _q.hang(id, _x + _s * x, z, _s * turn, color, 4.12)

static func _flat(home: StringName, i: int, l: int) -> void:
	var r := _q.r; var cloth: Color = T.CLOTH[(i * 3 + l * 2) % 10]; var wood: Color = [T.OAK, T.WALNUT, T.WHITE, T.PINE][(i + l * 2) % 4]; var paint: Color = [T.TEAL * 2.2, T.WHITE, T.OLIVE * 2.0, T.ROSE, T.CREAM, T.NAVY * 2.4][(i + l) % 6]
	# the kitchen on the closed side
	_p(&"counter_sink", -2.55, -5.15, PI / 2, paint); _p(&"stove", -2.57, -3.6, PI / 2); _p([&"fridge", &"fridge_red", &"fridge_mint"][(i * 2 + l) % 3], -2.52, -2.88, PI / 2); _w(&"cupboard", -2.88, 1.78, -5.15, PI / 2, paint)
	if home != &"bikes": _p(&"table", 0.85, -1.3, 0.0, Color.WHITE, 0.1); for q in [[0.35, -0.5, PI], [1.35, -0.5, PI], [0.35, -2.1, 0.0], [1.35, -2.1, 0.0]]: if r.randf() < 0.85: _p(&"chair_wood", q[0], q[1], q[2], wood, 0.2)
	# light: a lamp over the table, another where one sits
	var warm: Color = T.GLOW[(i * 2 + l) % 6]
	_h([&"lantern", &"pendant", &"lantern", &"shade"][(i + l * 3) % 4], 0.85, -1.3 if home != &"bikes" else 0.6, warm if (i + l * 3) % 4 != 3 else Color.WHITE)
	if home in [&"bikes", &"student", &"painter"]: _h(&"bulbs" if home != &"student" else &"bulbs_party", 0.2, 3.5, Color.WHITE, PI / 2)
	elif home != &"living": _h(&"lantern", 0.3, 3.4, T.GLOW[(i + l * 2 + 3) % 6])
	# the bath
	_p(&"tub", -2.45, -1.1, PI / 2); _p(&"toilet", -1.65, -0.5, PI); _p(&"basin", -1.0, -0.4, PI)
	if home == &"bikes": pass
	elif (i + l) % 3 == 0: _p(&"washer", 2.5, -1.0, -PI / 2)
	elif (i + l) % 3 == 1: _p(&"bin", 2.55, -1.6)
	for x in [-2.05, 2.05]: _p(&"curtain", x, 6.72, 0.0, cloth.lerp(Color.WHITE, 0.35))
	match home:
		&"living":
			_sofa(cloth); _p(&"tv", -1.9, 5.5, PI * 0.72); _w(&"shelf_wall", 2.88, 2.0, 1.2, -PI / 2); _p(&"bookcase", 2.75, 5.7, -PI / 2, wood); _p(&"plant", 2.45, 0.9); _p(&"lamp", 2.4, 4.75)
		&"bed":
			_bed(cloth, wood); _p(&"drawers", -2.6, 5.5, PI / 2, wood); _w(&"mirror", -2.88, 1.6, 5.5, PI / 2); _w(&"shelf_wall", 2.88, 2.2, 5.6, -PI / 2)
		&"music":
			if l % 2: _p(&"piano", 2.55, 3.0, -PI / 2, wood); _p(&"stool", 1.6, 3.0, 0.0, cloth)
			else: _p(&"grand", 1.6, 3.2, -PI / 2); _p(&"stool", 0.1, 3.2, 0.0, cloth)
			_p(&"drums", -1.7, 5.6, 2.4); _p(&"armchair", 2.2, 5.6, -2.2, cloth); _p(&"rug", 0.0, 3.4, PI / 2, cloth); _w(&"picture_c", 2.88, 2.0, 1.2, -PI / 2); _w(&"poster_live", 2.88, 2.2, 5.0, -PI / 2); _p(&"speaker", -0.5, 1.0, 0.2)
		&"painter":
			_p(&"easel", 0.9, 5.2, 2.6); _p(&"easel", 2.0, 4.2, -1.9); _p(&"easel", -0.4, 3.2, 2.2); _p(&"paint", 2.55, 2.2, -PI / 2); _p(&"tin", 1.3, 3.6, 0.0, T.RED); _p(&"tin", 0.4, 4.6, 0.0, T.MUSTARD); _p(&"tin", 1.7, 5.4, 0.0, T.TEAL * 2.0); _p(&"stool", 0.4, 3.9, 0.0, cloth); _p(&"mattress", -1.9, 5.7, 0.0); _w(&"picture_a", 2.88, 2.0, 3.6, -PI / 2); _w(&"picture_b", 2.88, 2.0, 5.2, -PI / 2)
		&"student":
			_p(&"bed_single", 1.75, 1.5, -PI / 2, cloth); _p(&"bed_single", 1.75, 5.6, -PI / 2, T.CLOTH[(i + l * 5) % 10]); _p(&"desk_white", 2.42, 3.55, -PI / 2); _p(&"chair", 1.6, 3.5, PI / 2, cloth, 0.4); _p(&"bicycle", -2.6, 5.7, PI / 2, cloth); _p(&"rug_small", 0.2, 3.5, 0.0, cloth); _w(&"poster_robot", 2.88, 2.3, 1.5, -PI / 2); _w(&"poster_live", 2.88, 2.3, 5.6, -PI / 2); _w(&"shelf_wall", 2.88, 2.1, 3.5, -PI / 2)
		&"fish":
			for z in [1.6, 3.2, 4.8]: _p(&"aquarium", 2.62, z, -PI / 2)
			_p(&"armchair", -0.2, 3.2, PI / 2, cloth, 0.2); _p(&"armchair", -0.4, 4.7, PI * 0.6, cloth, 0.2); _p(&"plant", -2.4, 5.9); _p(&"plant", 2.4, 6.2)
		&"old":
			_p(&"armchair", 1.9, 2.0, -PI / 2, cloth, 0.2); _p(&"armchair", 1.9, 3.8, -PI / 2, cloth, 0.2); _p(&"table_round", 0.9, 2.9); _p(&"tallclock", 2.72, 5.3, -PI / 2); _p(&"piano", -1.5, 0.5, 0.0, T.WALNUT); _p(&"bookcase", -2.75, 5.5, PI / 2, T.WALNUT); _p(&"rug", 0.4, 3.2, PI / 2, T.RED); _p(&"palm", 2.4, 6.3); _p(&"plant", -0.4, 6.3); _w(&"picture_a", 2.88, 1.9, 2.0, -PI / 2); _w(&"picture_b", 2.88, 1.9, 3.8, -PI / 2)
		&"boxes":
			for q in [[-0.5, 1.0], [0.7, 0.8], [0.2, 2.3], [1.2, 1.9], [0.9, 3.4], [1.1, 5.2], [2.2, 5.6]]: _p(&"boxes", q[0], q[1], r.randf() * TAU, Color.WHITE, 0.2)
			_p(&"mattress", -1.7, 5.5, 0.4); _p(&"wardrobe", 2.6, 3.0, -PI / 2, wood); _p(&"lamp", 0.1, 6.3)
		&"gym":
			_p(&"treadmill", 1.9, 5.4, PI); _p(&"weights", 2.55, 2.4, -PI / 2); _p(&"barbell", 0.2, 3.4, 0.3); _p(&"kettle", -0.6, 4.6); _p(&"kettle", -0.2, 5.0); _p(&"rug_small", 0.2, 5.4, PI / 2, cloth); _p(&"tv", -1.9, 5.6, PI * 0.7); _w(&"poster_robot", 2.88, 2.2, 3.8, -PI / 2); _w(&"poster_towers", 2.88, 2.2, 5.2, -PI / 2); _q.hang(&"bag", _x - _s * 0.9, 2.4, 0.0, Color.WHITE, 4.1)
		&"desk":
			for z in [1.4, 3.4]: var d := _p(&"desk_white", 2.42, z, -PI / 2); _q.on(d, &"screen", 0.0, -0.1); _q.on(d, &"lamp_desk", 0.7, -0.2); _p(&"chair", 1.5, z, PI / 2, cloth, 0.4)
			_q.line(&"bookcase", _x + _s * 0.6, 0.4, 2, 1.3, 0.0, wood); _p(&"sofa", -0.3, 6.1, PI, cloth); _p(&"plant", 2.5, 5.9); _w(&"picture_c", 2.88, 1.9, 5.2, -PI / 2)
		&"bikes":
			for n in 4: _p(&"bicycle", 0.4 + n * 0.62, 5.2, PI / 2, T.CLOTH[(n + i) % 10], 0.1)
			_p(&"workbench", 2.5, 2.2, -PI / 2); _w(&"tools", 2.88, 1.75, 2.2, -PI / 2); _p(&"bicycle", 0.2, 2.6, 0.5, cloth); _p(&"tyres", -2.4, 5.8); _p(&"bed_single", 1.7, -1.25, -PI / 2, cloth); _w(&"poster_train", 2.88, 2.2, 4.4, -PI / 2)
	if home in [&"living", &"bed", &"student", &"desk", &"fish", &"gym"]: _w(&"radiator", -2.0, 0.75, 0.08, 0.0)
	if home != &"boxes": _w(&"picture_%s" % "abc"[(i + l) % 3], 2.88, 1.9, -1.7, -PI / 2)

static func _sofa(cloth: Color) -> void:
	_p(&"rug", 0.3, 3.0, PI / 2, cloth.lerp(Color.WHITE, 0.5)); _p(&"sofa", 2.35, 3.0, -PI / 2, cloth); _p(&"table_low", 0.9, 3.0, PI / 2); _w(&"picture_b", 2.88, 2.0, 3.0, -PI / 2)

static func _bed(cloth: Color, wood: Color) -> void:
	_p(&"rug", 0.1, 3.2, PI / 2, cloth.lerp(Color.WHITE, 0.5)); _p(&"bed", 1.76, 3.2, -PI / 2, wood); _p(&"nightstand", 2.6, 1.95, -PI / 2, wood); _p(&"nightstand", 2.6, 4.45, -PI / 2, wood); _p(&"wardrobe", 0.9, 0.55, 0.0, wood); _w(&"picture_a", 2.88, 2.0, 3.2, -PI / 2)
