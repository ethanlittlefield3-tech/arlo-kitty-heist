class_name InsideTower extends RefCounted
## Meridian Tower from inside: a hall two storeys high, eleven floors of work, each its own, and the
## owner's floor on top. A storey is four rows of bays, seen from above, north at the top:
##   D d desks (along x, along z)   M glass meeting room   L sofas   C copier and cabinets   S shelves
##   R servers   T tables   K kitchen   G gym   B boxes, somebody is moving in   P a big desk
##   A arcade   X the desk that watches the servers   # stairs and shaft   . free

const T := preload("res://city/inside/tints.gd")
const NEON := preload("res://city/inside/kit_glow.gd")

const PLAN := {
	2: ["DDCDD", "dL##d", "d...d", "DDLDM"],
	3: ["DSDSD", "d.##d", "d...C", "DDLDD"],
	4: ["MCDDD", "d.##S", "d...S", "DDDLM"],
	5: ["TTKTT", "TA##T", "TL...", "LT..."],
	6: ["DDDDD", "dC##d", "dS...", "DDL.."],
	7: ["RRCRR", "RC##R", "R.X.R", "RRCRR"],
	8: ["MMCMM", "LL##L", "C...C", "MMLMM"],
	9: ["GGGG.", "GG##.", "GG...", "....."],
	10: ["BSBS.", "BB##.", "SB...", "....."],
	11: ["PCPL.", "LP##.", "MP...", "....."],
	12: ["OOOO.", "OO##.", "OO...", "....."],
}

static func code(l: int, i: int, k: int) -> String:
	return PLAN[l][k][i] if PLAN.has(l) and i >= 0 and k >= 0 and i < 5 and k < 4 else "."

static func fill(who: CityInside) -> void:
	var q := InsideRooms.new(who, &"tower", 41)
	_lobby(q); _gallery(q)
	for l: int in PLAN:
		q.storey(l); var cloth: Color = T.CLOTH[(l * 3) % 6]
		for k in 4: for i in 5: _bay(q, code(l, i, k), l, i, k, cloth)
		_core(q, l)
	_gym(q); _top(q)

static func _bay(q: InsideRooms, c: String, l: int, i: int, k: int, cloth: Color) -> void:
	var m := q.f.mid(i, k); var x := m.x; var z := m.z
	match c:
		"D": q.pod(x, z, 3 if (i + l) % 3 == 0 else 2, cloth)
		"d": q.pod(x, z, 2, cloth, true)
		"M":
			q.meeting(x, z, 0.0 if (i + l) % 2 else PI / 2, cloth); q.hang(&"pendant", x - 1.0, z, 0.0, T.MUSTARD, 4.1); q.hang(&"pendant", x + 1.0, z, 0.0, T.MUSTARD, 4.1)
			q.drop(&"board", x + 1.5 * signf(x + 0.1), z + 2.45 * signf(z), PI if z > 0 else 0.0, Color.WHITE, 0.1); q.put(&"plant", x - 2.4 * signf(x + 0.1), z + 2.5 * signf(z))
		"L": q.lounge(x, z, PI / 2 if k == 1 or k == 2 else 0.0, T.CLOTH[(l * 3 + 2) % 6], q.maybe(0.5)); q.put(&"palm" if q.maybe(0.5) else &"plant", x - 2.6, z - 2.3); q.put(&"lamp", x + 2.5, z - 1.4)
		"C": _corner(q, l, i, k)
		"S":
			for s in [-1.0, 1.0]: for n in 3: q.put(&"shelf", x + (n - 1) * 1.52, z + s * 1.9, 0.0 if s < 0 else PI)
			if q.maybe(0.6): q.drop(&"boxes", x + 0.6, z, 0.4)
		"R":
			for s in [-1.0, 1.0]: for n in 5: q.put(&"rack", x + (n - 2) * 0.84, z + s * 1.75, 0.0 if s < 0 else PI)
			q.lamps(&"tube", x, z, 2, 2.2, 0.0, T.ICE)
		"X":
			for s in [-1.0, 1.0]:
				var a := q.put(&"table_long", x + s * 2.0, z); for n in 3: q.on(a, &"screen", (n - 1) * 1.1, -0.1, (1 - n) * 0.25); q.drop(&"chair", x + s * 2.0 + (n - 1) * 1.1, z + 1.15, PI, cloth)
			q.lamps(&"tube", x, z, 2, 4.0, 0.0, T.ICE)
		"A":
			for n in 4: q.put(&"arcade", -4.22, z - 1.65 + n * 1.0, -PI / 2, [T.RED, T.TEAL * 2.0, T.MUSTARD, T.NAVY * 2.5][n])
			for n in 4: if n != 1: q.drop(&"stool", -5.3, z - 1.65 + n * 1.0, 0.0, T.RED)
			q.cafe_table(x - 1.4, z, 4, cloth); q.hang(&"lantern", x - 1.4, z, 0.0, T.PEACH)
		"T":
			q.cafe_table(x - 1.6, z - 1.4, 3, cloth); q.cafe_table(x + 1.7, z + 1.3, 4, cloth); q.hang(&"lantern", x - 1.6, z - 1.4, 0.0, T.GLOW[(i + k) % 6]); q.hang(&"lantern", x + 1.7, z + 1.3, 0.0, T.GLOW[(i * 2 + k + 1) % 6])
			if q.maybe(0.5): q.put(&"plant", x + 2.4, z - 2.2)
		"K":
			for n in 2: q.put(&"counter" if n else &"counter_sink", x - 1.74 + n * 2.42, -13.55, 0.0, cloth.lerp(Color.WHITE, 0.3))
			q.put(&"fridge", x + 2.5, -13.5); q.put(&"vending", x - 2.2, -7.75, PI); q.put(&"vending_blue", x - 1.0, -7.75, PI); q.put(&"cooler", x + 0.2, -7.6, PI); q.put(&"bin", x + 0.9, -7.6)
			q.cafe_table(x + 0.2, z, 4, cloth); q.lamps(&"pendant", x, z, 3, 1.6, 0.0, T.PEACH)
		"B":
			for n in 7: var a := TAU * n / 7 + q.r.randf_range(-0.2, 0.2); q.put(&"boxes", x + sin(a) * 2.2, z + cos(a) * 2.2, q.r.randf() * 6.0)
			var d := q.put(&"desk", x, z + 0.1, 0.3); q.on(d, &"trays", 0.2, 0.0)
		"P":
			q.put(&"rug", x, z, 0.0, T.RED); var d := q.desk(x, z - 0.6, PI, T.SOOT * 4.0); q.on(d, &"lamp_desk", -0.72, -0.2, 2.6)
			for s in [-0.8, 0.8]: q.drop(&"armchair", x + s, z + 1.3, PI, T.OLIVE)
			q.put(&"shelf", x - 2.0, z - 2.75, 0.0); q.put(&"bust", x + 2.7, z - 2.6); q.put(&"palm", x + 2.6, z + 2.4); q.put(&"safe" if q.maybe(0.6) else &"cabinet", x - 2.8, z + 2.2, PI / 2)

## Copier and cabinets, on the outer wall or on the wall of the stairs.
static func _corner(q: InsideRooms, l: int, i: int, k: int) -> void:
	var m := q.f.mid(i, k); var a := 0.0; var o := Vector3.ZERO
	if k == 0: a = 0.0; o = Vector3(m.x, 0, -13.55)
	elif k == 3: a = PI; o = Vector3(m.x, 0, 13.55)
	elif i == 4: a = -PI / 2; o = Vector3(17.05, 0, m.z)
	elif i == 0: a = PI / 2; o = Vector3(-17.05, 0, m.z)
	else: a = -PI / 2; o = Vector3(-4.1, 0, m.z)
	var b := Basis(Vector3.UP, a); var tone: Color = [T.GREY, T.CREAM, T.TEAL * 1.6][l % 3]
	for n in 4: var p := o + b * Vector3(-2.7 + n * 0.55, 0, 0); q.put(&"cabinet", p.x, p.z, a, tone)
	var p := o + b * Vector3(0.35, 0, 0.05); q.put(&"copier", p.x, p.z, a); p = o + b * Vector3(1.4, 0, -0.1); q.put(&"cooler", p.x, p.z, a); p = o + b * Vector3(2.1, 0, -0.05); q.put(&"bin", p.x, p.z, a)
	p = o + b * Vector3(-0.2, 0, 2.6); q.drop(&"boxes", p.x, p.z, a, Color.WHITE, 0.5); p = o + b * Vector3(2.75, 0, 0.0); q.put(&"extinguisher", p.x, p.z)

## The outside of the stairs and the shaft: a screen, pictures, something green.
static func _core(q: InsideRooms, l: int) -> void:
	q.wall(&"tv_wall" if l % 2 else &"picture_a", 0.0, 1.9, -7.19, PI); q.wall(&"picture_b", 7.0, 1.8, -7.19, PI)
	if l == 5: q.wall(&"neon_play", -3.69, 2.9, -3.5, -PI / 2)
	elif l == 9: q.wall(&"neon_gym", -3.69, 2.9, -3.5, -PI / 2)
	else: q.wall(&"tv_wall" if l % 2 == 0 else &"picture_c", -3.69, 1.9, -3.5, -PI / 2)
	q.wall(&"fusebox", 9.3, 1.7, -7.19, PI)
	q.put(&"extinguisher", 3.1, 0.75); q.put(&"plant", 4.35 if l % 2 else 2.6, 6.2)
	if l < 9: q.wall(&"picture_c", 10.69, 1.8, -3.5, PI / 2)

static func _lobby(q: InsideRooms) -> void:
	q.storey(0)
	var d := q.put(&"reception", -8.0, 4.4); q.on(d, &"screen", -1.2, 0.15, PI); q.on(d, &"screen", 1.2, 0.15, PI); q.on(d, &"lamp_desk", 1.9, 0.1, 0.4); q.drop(&"chair", -9.2, 3.0, 0.0, T.TEAL); q.drop(&"chair", -6.9, 3.0, 0.0, T.TEAL)
	q.put(&"ring", 7.0, 10.3, -0.35)
	for p in [[-7.0, 10.5], [0.0, 10.5], [7.0, 3.6]]: q.hang(&"rings", p[0], p[1], 0.3, Color.WHITE, 8.6)
	q.lounge(-13.6, 10.4, PI / 2, T.MUSTARD); q.put(&"palm", -16.6, 13.1); q.put(&"palm", -16.6, 7.9); q.put(&"lamp", -11.2, 12.9)
	q.put(&"rug", 14.2, 11.2, 0.0, T.TEAL.lerp(Color.WHITE, 0.3)); q.put(&"table_low", 14.2, 11.2); q.drop(&"armchair", 12.6, 11.2, PI / 2, T.ORANGE); q.drop(&"armchair", 15.8, 11.2, -PI / 2, T.ORANGE); q.drop(&"armchair", 14.2, 12.8, PI, T.ORANGE); q.put(&"palm", 16.6, 13.1); q.put(&"palm", 11.6, 13.1)
	for x in [-3.0, 2.6, 4.0, 9.7]: q.put(&"gate", x, 2.9)
	for x in [-4.6, 3.6]: q.put(&"palm", x, 13.1)
	for n in 3: q.put(&"post", -6.6 + n * 1.62, 8.6)
	q.put(&"vending", -17.0, 4.6, PI / 2); q.put(&"vending_blue", -17.0, 3.4, PI / 2); q.put(&"cooler", -17.1, 2.3, PI / 2); q.put(&"bin", -17.0, 5.7)
	q.wall(&"tv_wall", -7.0, 2.4, 0.1, 0.0); q.wall(&"picture_b", 11.8, 2.1, 0.1, 0.0)
	# the cafe behind the desk, and the post room
	q.put(&"cafe", -7.0, -11.9); q.put(&"fridge", -4.4, -13.3); q.put(&"counter_sink", -7.0, -13.55, 0.0, T.TEAL * 2.0)
	for p in [[-15.0, -11.0], [-12.0, -8.6], [-15.2, -5.2], [-11.8, -3.6], [-7.6, -4.4]]: q.cafe_table(p[0], p[1], 3, T.ORANGE); q.hang(&"pendant", p[0], p[1], 0.0, T.ORANGE, 4.14)
	for n in 3: q.put(&"stool", -8.0 + n, -10.9, 0.0, T.RED)
	for n in 3: q.put(&"shelf", 12.0 + n * 1.52, -13.6)
	q.put(&"cage", 16.4, -9.8, 0.3); q.put(&"cage", 12.4, -5.6, -0.4); q.put(&"rollers", 14.0, -8.0, 0.0); q.drop(&"boxes", 15.6, -4.2); q.drop(&"boxes", 14.9, -3.2); q.put(&"locker", 11.2, -10.4, PI / 2, T.TEAL * 2.0); q.put(&"trolley", 16.0, -1.8, 0.5)
	for n in 3: q.put(&"bicycle", -1.6 + n * 1.0, -13.1, PI / 2, T.CLOTH[n]); q.put(&"locker", 5.0 + n * 1.22, -13.5, 0.0, T.GREY)
	q.put(&"copier", 9.1, -13.5)

## The gallery over the lobby.
static func _gallery(q: InsideRooms) -> void:
	q.storey(1)
	for x in [-14.0, -7.0]: q.lounge(x, -3.9, 0.0, T.TEAL if x < -10 else T.ROSE, x < -10)
	q.lounge(14.0, -4.0, PI / 2, T.OLIVE); q.meeting(-14.0, -10.6, 0.0, T.SKY); q.meeting(-7.0, -10.6, 0.0, T.SKY)
	q.put(&"shelf", 0.8, -13.6); q.put(&"shelf", -0.8, -13.6); q.pod(7.0, -10.6, 2, T.MUSTARD); q.pod(14.0, -10.6, 2, T.MUSTARD)
	for x in [-16.8, -11.2, 11.3, 16.8]: q.put(&"palm", x, -0.95)
	q.put(&"grand", -10.5, -1.9, 2.6); q.put(&"stool", -9.8, -0.9, 0.0, T.RED)

## A gym with a ring in the middle: the lamp hangs low over it, the rest is mats and iron.
static func _gym(q: InsideRooms) -> void:
	q.storey(9); var rubber := T.SOOT * 2.2
	for n in 4: q.put(&"treadmill", -16.1 + n * 1.4, -12.1, PI)
	q.put(&"rug", -7.0, -9.6, 0.0, rubber); q.put(&"weights", -7.4, -13.1); q.put(&"weights", -5.2, -13.1); q.put(&"barbell", -7.8, -10.3); q.put(&"barbell", -6.4, -9.0, 0.1)
	for n in 5: q.drop(&"kettle", -9.4 + n * 0.5, -8.0, 0.0, Color.WHITE, 0.4)
	for n in 3: q.hang(&"bag", -1.9 + n * 1.9, -10.6, 0.0, Color.WHITE, 4.12)
	q.put(&"rug", 0.0, -10.6, 0.0, rubber); q.line(&"locker", 7.0, -13.3, 4, 1.22, 0.0, T.ORANGE); q.put(&"bench", 7.0, -11.6); q.put(&"cooler", 9.7, -13.3); q.put(&"vending_blue", 9.6, -9.0, -PI / 2)
	q.boxing(-7.0, -3.5); q.hang(&"shade", -7.0, -3.5, 0.0, Color.WHITE, 4.12)
	for s in [-1.0, 1.0]: q.hang(&"spot", -7.0 + s * 2.6, -0.9, PI, NEON.GREEN if s < 0 else NEON.CYAN, 4.12)
	for k in 2: q.line(&"seat", -12.6 - k * 1.1, -3.5, 4, 0.95, PI / 2, T.RED if k else T.NAVY * 2.0)
	q.put(&"speaker", -16.6, -6.0, 0.9); q.put(&"speaker", -16.6, -1.0, 2.2)
	for n in 2: q.put(&"rug", -14.6 + n * 3.9, 3.2, 0.0, [T.TEAL, rubber][n]); q.hang(&"bag", -15.2 + n * 2.0, 4.8, 0.0, Color.WHITE, 4.12)
	q.put(&"weights", -6.0, 6.3, PI); q.put(&"barbell", -11.0, 3.0, 0.2); q.put(&"barbell", -6.6, 3.9, 1.2); q.put(&"fridge", -4.4, 6.2, PI); q.drop(&"kettle", -9.0, 5.2); q.drop(&"kettle", -8.4, 5.6)
	q.lamps(&"tube", -11.6, -9.0, 3, 4.9, 0.0, T.COOL, 4.12); q.lamps(&"tube", -10.6, 3.4, 2, 6.8, 0.0, T.COOL, 4.12)

## The owner's floor: a bar, billiards, a grand piano, fish, and a very good view.
static func _top(q: InsideRooms) -> void:
	q.storey(12)
	q.put(&"bar", -14.4, -12.6); for n in 4: q.put(&"stool", -15.6 + n * 0.8, -11.5, 0.0, T.RED)
	q.put(&"cask", -17.0, -10.6); q.put(&"cask", -17.0, -9.8)
	q.put(&"billiards", -7.0, -10.4); q.hang(&"pendant", -7.7, -10.4, 0.0, T.TEAL * 2.0, 4.1); q.hang(&"pendant", -6.3, -10.4, 0.0, T.TEAL * 2.0, 4.1)
	q.put(&"grand", 0.6, -10.8, 0.5); q.put(&"stool", 1.1, -9.3, 0.0, T.SOOT * 3.0); q.put(&"bust", 3.9, -13.2); q.put(&"bust", -2.4, -13.2)
	q.lounge(7.0, -10.5, PI / 2, T.RED); q.put(&"palm", 9.6, -13.1)
	q.put(&"aquarium", -16.9, -3.5, PI / 2); q.put(&"aquarium", -16.9, -5.0, PI / 2); q.lounge(-13.0, -3.6, 0.0, T.CREAM, false); q.hang(&"chandelier", -13.0, -3.6, 0.0, Color.WHITE, 4.12)
	q.put(&"rug", -7.0, -3.6, 0.0, T.RED); var d := q.desk(-7.0, -4.2, PI, T.RED); q.on(d, &"lamp_desk", -0.72, -0.2, 2.6); q.put(&"safe", -4.3, -5.6, -PI / 2); q.put(&"globe", -9.4, -5.6)
	q.hang(&"hung_bar", -14.4, -12.0, 0.0); q.hang(&"chandelier", 7.0, -10.5, 0.0, Color.WHITE, 4.12); q.hang(&"spot", 1.0, -7.6, PI, T.PEACH, 4.12)
	q.meeting(-13.4, 3.5, PI / 2, T.SOOT * 4.0); q.put(&"tallclock", -9.4, 6.5, PI); q.put(&"bed", -6.2, 4.2, PI / 2, T.WHITE); q.put(&"nightstand", -7.0, 2.6, PI / 2); q.put(&"palm", -4.7, 6.2)
