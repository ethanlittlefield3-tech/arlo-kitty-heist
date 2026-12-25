class_name InsideGarage extends RefCounted
## Kessler Garage from inside: a workshop on the ground, a flea market, a hideout and a rehearsal room
## on its decks. The lanes stay free: x -10.5 and 10.5 and z -7 on the ground, z 10.5 to the ramp.

const T := preload("res://city/inside/tints.gd")

static func fill(who: CityInside) -> void:
	var q := InsideRooms.new(who, &"garage", 53)
	_ground(q)
	for l in range(1, 5): _deck(q, l)
	_market(q); _hideout(q); _band(q)

static func _ground(q: InsideRooms) -> void:
	q.storey(0)
	# the workshop
	q.put(&"lift", -3.5, 3.4); q.put(&"lift", 3.5, 3.4); q.line(&"workbench", -2.4, 16.6, 3, 2.42, PI); q.line(&"toolchest", 3.0, 16.7, 2, 1.15, PI)
	for p in [[-5.6, 8.2], [5.2, 9.0]]: q.put(&"engine_stand", p[0], p[1], 0.5)
	for p in [[-6.0, 14.4], [-6.0, 13.6], [-5.2, 14.1], [5.8, 13.6], [6.0, 14.5], [6.0, 5.8]]: q.put(&"tyres", p[0], p[1], q.r.randf() * 3.0)
	q.heap(&"tyre", 1.2, 12.6, 4, 1.4); q.put(&"compressor", 6.0, 11.6, PI / 2); q.put(&"compressor", -6.1, 5.8, PI / 2); q.put(&"gas", -6.1, 11.6, PI / 2); q.put(&"gas", -6.1, 10.8, PI / 2); q.put(&"gas", 6.1, 2.4, -PI / 2)
	q.put(&"jack", -1.0, 4.4, 0.6); q.put(&"jack", 1.8, 7.6, 2.2); q.put(&"toolchest", 0.0, 6.4, 0.3); q.put(&"worklight", -0.8, 9.6, 0.4); q.put(&"worklight", 5.6, 0.2, 3.6); q.put(&"extinguisher", 0.0, 17.0); q.drop(&"cone", -4.8, -1.4); q.drop(&"cone", 0.4, -1.8); q.drop(&"cone", 4.6, -1.2)
	# the desk, where one waits
	q.put(&"booth", -7.2, -13.6, -PI / 2); q.put(&"booth", 15.6, 15.2, -PI / 2); q.put(&"paydesk", 14.4, 12.6, -PI / 2); q.put(&"paydesk", -7.0, -11.9, -PI / 2)
	var d := q.desk(17.8, 4.4, PI, T.ORANGE); q.on(d, &"trays", 0.4, 0.05); q.line(&"cabinet", 18.4, 0.8, 3, 0.55); q.put(&"sofa", 20.0, 7.4, -PI / 2, T.SOOT * 4.0); q.put(&"table_low", 18.2, 7.4, PI / 2); q.put(&"vending", 20.2, 9.3, -PI / 2); q.put(&"vending_blue", 20.2, 11.7, -PI / 2); q.put(&"cooler", 20.3, 5.6)
	for n in 4: q.put(&"motorcycle", 17.6, -16.0 + n * 1.35, 0.25, [T.RED, T.WHITE, T.MUSTARD, T.WHITE][n])
	q.line(&"trolley", -18.0, -15.6, 4, 0.72, PI / 2, Color.WHITE, 0.1); q.put(&"cage", -19.6, -12.6, 0.2); q.put(&"cage", -18.0, -12.2, -0.3); q.heap(&"boxes", -1.0, -14.4, 5, 1.9); q.line(&"shelf", 2.6, -16.8, 3, 1.52)
	q.put(&"paint", -18.6, 0.6, PI / 2); q.put(&"paint", -18.6, 1.6, PI / 2); q.put(&"paint", -18.6, 2.6, PI / 2); q.heap(&"tin", -16.6, 1.8, 6, 1.0, T.RED); q.put(&"heater", -15.4, 3.4, 0.8); q.put(&"bin", -20.0, 4.6)
	for x in [-10.5, 10.5]: q.hang(&"sign_exit", x, 13.0, 0.0, Color.WHITE, 4.05); q.hang(&"sign_pay", x, -13.0, 0.0, Color.WHITE, 4.05)

## What every deck has: chargers by the wall, a pay desk by the ramp, cones, a trolley left behind.
static func _deck(q: InsideRooms, l: int) -> void:
	q.storey(l)
	for i in 6: if (i + l) % 2 == 0: q.put(&"charger", q.f.mid(i, 0).x, -16.95)
	for k in 5: if (k + l) % 2 == 0: q.put(&"charger", 20.45, q.f.mid(0, k).z, -PI / 2)
	q.put(&"paydesk", -17.2, 6.4, PI / 2); q.put(&"bin", -17.2, 7.4); q.put(&"extinguisher", -13.3, 3.0); q.put(&"extinguisher", 7.6, -2.9)
	for n in 5: if l != 3 or n != 2: q.drop(&"cone", -17.2 + n * 7.0, 0.4 + (n + l) % 3 * 1.2, 0.0, Color.WHITE, 1.0)
	q.drop(&"trolley", -4.0 + l * 3.0, 11.4, l * 1.3); q.drop(&"trolley", 16.8 - l * 2.2, -1.0, l * 2.1)
	q.hang(&"sign_exit", -14.0 + 0.6, 10.5, PI / 2, Color.WHITE, 4.05); q.hang(&"sign_pay", 0.0 + 0.6, 0.0, PI / 2, Color.WHITE, 4.05)
	if l == 1: for n in 5: q.put(&"motorcycle", -2.6 + n * 1.35, -15.4, PI / 2 + 0.2, [T.WHITE, T.RED, T.WHITE, T.TEAL * 2.0, T.MUSTARD][n])
	if l == 2: for n in 3: q.put(&"motorcycle", 17.6, 3.0 + n * 1.4, 0.2, [T.MUSTARD, T.WHITE, T.RED][n])

## Deck 2: Sunday's flea market was never cleared away.
static func _market(q: InsideRooms) -> void:
	q.storey(2)
	for n in 4:
		var x := -3.4 + n * 2.9; var a := q.put(&"table", x, -12.6, 0.0); q.on(a, &"trays", 0.4, 0.0, 0.4); q.on(a, &"lamp_desk", -0.5, 0.1); q.drop(&"seat", x, -13.7, 0.0, T.CLOTH[n])
		var b := q.put(&"table", x, -9.6, PI); q.on(b, &"screen", 0.2, 0.0, 2.8); q.drop(&"boxes", x + (1.4 if n < 3 else 0.2), -10.0 if n < 3 else -11.1, 0.4, Color.WHITE, 0.3)
	q.put(&"wardrobe", -6.2, -14.0, PI / 2, T.WALNUT); q.put(&"tallclock", -6.3, -12.2, PI / 2); q.put(&"piano", -5.6, -10.2, PI / 2 - 0.3, T.WALNUT); q.line(&"bookcase", 9.6, -13.2, 2, 1.32, -PI / 2, T.OAK); q.put(&"globe", 8.0, -14.6); q.put(&"bicycle", 7.2, -8.0, 0.3, T.RED); q.put(&"bicycle", 5.6, -7.4, 0.5, T.SKY); q.put(&"drums", 11.4, -9.4, -1.2); q.put(&"bust", 1.0, -15.6); q.put(&"sofa", 3.6, -15.8, 0.0, T.OLIVE * 1.6); q.put(&"easel", 6.6, -15.4, 0.3)

## Deck 3: somebody lives here.
static func _hideout(q: InsideRooms) -> void:
	q.storey(3)
	q.lounge(-3.2, 4.0, 0.0, T.OLIVE * 1.6); q.put(&"tv", -3.2, 7.2, PI); q.put(&"fridge_red", -6.0, 7.2, PI); q.put(&"mattress", 2.6, 6.4, 0.3); q.put(&"mattress", 4.6, 5.6, -0.2); q.put(&"heater", 1.2, 4.4, -0.5); q.put(&"cask", 0.8, 7.4); q.put(&"cask", 0.0, 7.9); q.heap(&"boxes", 5.8, 8.6, 4, 1.1)
	q.put(&"weights", -6.2, 0.6, PI / 2); q.put(&"barbell", -4.0, 0.2, 0.4); q.hang(&"bag", -1.6, 0.8, 0.0, Color.WHITE, 4.05); q.put(&"worklight", 3.4, 1.0, 2.4); q.put(&"billiards", 3.6, -3.0, 0.1); q.heap(&"tyre", 0.0, -5.0, 5, 1.3); q.put(&"gas", 6.0, 3.6, -PI / 2)

## Deck 4: a band, and room to shout.
static func _band(q: InsideRooms) -> void:
	q.storey(4)
	q.put(&"rug", 0.0, 0.0, 0.0, T.RED); q.put(&"drums", 0.0, -1.4); q.put(&"piano", -3.0, -0.6, 0.7, T.WALNUT); q.put(&"grand", 3.6, -0.8, -0.8); q.line(&"seat", 0.0, 4.4, 6, 1.0, PI, T.ORANGE); q.line(&"seat", 0.4, 5.6, 6, 1.0, PI, T.ORANGE); q.put(&"sofa", 0.0, 7.4, PI, T.MUSTARD); q.put(&"worklight", -4.6, 2.4, 2.2); q.put(&"worklight", 4.6, 2.6, 4.0); q.line(&"vending", 6.0, 8.4, 1, 1.0, -PI / 2); q.put(&"bar", -3.5, 12.2, PI); q.line(&"stool", -3.5, 11.2, 4, 0.8, 0.0, T.RED); q.line(&"cask", 2.6, 12.2, 3, 0.8)
