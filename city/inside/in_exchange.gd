class_name InsideExchange extends RefCounted
## Union Exchange from inside: a covered street with a cafe and a flower stall, the platforms, the
## sorting hall for parcels, an archive whose shelves fall like dominoes, and a club under the glass roof.

const T := preload("res://city/inside/tints.gd")

static func fill(who: CityInside) -> void:
	var q := InsideRooms.new(who, &"exchange", 17)
	_street(q); _rooms(q); _platforms(q); _galleries(q); _parcels(q); _archive(q); _club(q)

## The covered street and the arcades on both sides of it.
static func _street(q: InsideRooms) -> void:
	q.storey(0)
	q.put(&"newsstand", -10.5, 0.0); q.put(&"bin", -8.4, 0.6)
	q.put(&"bench", -3.5, 0.42); q.put(&"bench", -3.5, -0.42, PI); q.line(&"tickets", 3.5, 0.34, 3, 1.05); q.line(&"tickets", 3.5, -0.34, 3, 1.05, PI)
	q.put(&"flowers", 10.5, 0.55); q.put(&"flowers", 10.5, -0.55, PI); q.put(&"postbox", 16.2, 0.0); q.put(&"phonebox", 18.3, 0.0)
	q.hang(&"departures", -10.5, 0.0, PI / 2, Color.WHITE, 8.6); q.hang(&"clock", 3.5, 0.0, PI / 2, Color.WHITE, 8.6); q.hang(&"rings", -17.5, 0.0, 0.4, Color.WHITE, 8.6); q.hang(&"rings", 17.5, 0.0, 0.9, Color.WHITE, 8.6)
	# towards the square: the cafe, tickets, bicycles
	q.put(&"cafe", -10.5, 8.7); q.put(&"fridge_mint", -13.0, 8.7); q.line(&"stool", -10.5, 9.6, 3, 0.8, 0.0, T.RED)
	for p in [[-18.3, 9.9], [-16.4, 11.8], [-13.4, 11.2], [-10.2, 11.9], [-7.4, 10.6]]: q.cafe_table(p[0], p[1], 3, T.TEAL * 1.8)
	q.put(&"palm", -20.0, 12.8); q.put(&"palm", -7.0, 12.9); q.put(&"palm", 7.0, 12.9); q.put(&"palm", 0.0, 12.9)
	q.line(&"tickets", 3.5, 8.6, 4, 1.05); _luggage(q, -0.6, 9.6); _luggage(q, 5.6, 10.6)
	q.put(&"bench", 10.5, 10.8); q.put(&"bench", 10.5, 9.9, PI); q.put(&"bin", 12.4, 10.4)
	for n in 6: q.drop(&"bicycle", 15.4 + n * 0.75, 9.4, PI / 2, T.CLOTH[n], 0.12)
	# the north side: lockers, a piano for everybody, lost property
	q.line(&"lockers", -10.5, -8.75, 3, 1.82, PI); q.line(&"lockers", -10.5, -9.5, 3, 1.82, 0.0)
	q.put(&"rollers", -18.0, -10.2, PI / 2); q.put(&"cage", -16.2, -11.8, 0.4); q.put(&"cage", -19.6, -12.2, -0.3); q.heap(&"sack", -16.0, -9.4, 4, 0.8)
	q.put(&"piano", 3.5, -8.7, PI); q.put(&"stool", 3.4, -9.8); q.put(&"bench", 0.0, -12.6, 0.0); q.put(&"bench", 7.0, -12.6, 0.0); _luggage(q, -2.4, -10.0)
	q.line(&"shelf", 12.0, -8.6, 3, 1.52, PI); q.put(&"trunk", 13.6, -10.2, 0.3); q.put(&"trunk", 11.4, -11.0, -0.5); q.put(&"suitcase_red", 12.6, -9.6, 0.4)
	q.put(&"vending", 17.0, -8.8, PI); q.put(&"vending_blue", 18.2, -8.8, PI); q.put(&"bin", 19.3, -8.9); q.put(&"phonebox", 19.8, -12.6, -PI / 2)

static func _luggage(q: InsideRooms, x: float, z: float) -> void:
	q.put(&"cart", x, z, q.r.randf() * TAU); var c := q.r.randf() * TAU
	for n in 3: q.put(q.pick([&"suitcase", &"suitcase_red", &"suitcase_blue", &"trunk"]), x + sin(c + n * 1.5) * 1.25, z + cos(c + n * 1.5) * 1.25, q.r.randf() * TAU)

## Over the arcades: the lounge and the restaurant to the square, the station's own rooms to the north.
static func _rooms(q: InsideRooms) -> void:
	q.storey(1)
	q.lounge(-17.4, 10.6, 0.0, T.NAVY * 1.6); q.lounge(-10.6, 10.6, 0.0, T.RED); q.put(&"tallclock", -14.0, 13.2, PI); q.put(&"palm", -14.0, 8.0); q.put(&"palm", -7.0, 12.8); q.put(&"grand", -4.2, 10.4, 2.4); q.put(&"stool", -3.4, 11.5, 0.0, T.SOOT * 3.0)
	for p in [[1.8, 9.0], [4.8, 11.9], [8.6, 9.2], [11.6, 11.8], [15.4, 9.2]]: q.cafe_table(p[0], p[1], 4, T.OLIVE * 1.5); q.hang(&"pendant", p[0], p[1], 0.0, T.OLIVE * 1.5, 4.05)
	q.put(&"bar", 18.4, 12.9, PI); q.line(&"stool", 18.4, 11.9, 4, 0.8, 0.0, T.RED); q.put(&"cask", 20.3, 9.0)
	q.pod(-17.5, -10.5, 2, T.TEAL * 1.6); q.line(&"cabinet", -12.4, -13.4, 4, 0.55); q.put(&"safe", -10.4, -13.2); q.pod(-10.6, -9.9, 2, T.TEAL * 1.6); q.put(&"board", -8.5, -12.9, 0.1)
	q.line(&"rack", 0.0, -12.8, 5, 0.84); q.line(&"rack", 0.0, -9.6, 5, 0.84, PI); q.put(&"extinguisher", 2.6, -8.0)
	q.line(&"locker", 10.1, -13.4, 4, 1.22, 0.0, T.ORANGE); q.put(&"bench", 10.4, -11.6); q.cafe_table(15.6, -10.2, 4, T.ORANGE); q.put(&"counter_sink", 18.0, -13.4, 0.0, T.TEAL * 2.0); q.put(&"fridge", 20.0, -13.3); q.put(&"cooler", 15.8, -13.4)

## Where the trains stop. Nothing within reach of the track.
static func _platforms(q: InsideRooms) -> void:
	q.storey(2)
	for s in [1.0, -1.0]:
		var to_track := PI if s > 0 else 0.0
		for x in [-17.5, -3.5, 10.5]: q.put(&"bench", x, s * 13.0, to_track)
		q.hang(&"sign_1" if s > 0 else &"sign_3", -14.0, s * 9.9, PI / 2, Color.WHITE, 4.05); q.hang(&"sign_2" if s > 0 else &"sign_4", 14.0, s * 9.9, PI / 2, Color.WHITE, 4.05)
		q.put(&"tickets", -12.6, s * 13.2, to_track); q.put(&"vending" if s > 0 else &"vending_blue", -11.3, s * 13.1, to_track); q.put(&"bin", -10.2, s * 13.2)
		q.put(&"bin", 8.6, s * 13.1); q.put(&"extinguisher", 6.4, s * 13.3); q.put(&"palm", 14.0, s * 13.0); q.put(&"palm", -7.0, s * 13.0)
		_luggage(q, -7.4, s * 10.4); _luggage(q, 4.0, s * 9.9); _luggage(q, 17.0, s * 11.0)
	q.put(&"newsstand", 3.5, 12.4, PI); q.put(&"cafe", 3.5, -12.6); q.cafe_table(6.6, -11.2, 3, T.RED); q.put(&"phonebox", 19.8, 12.9, PI); q.put(&"cage", 18.6, -12.4, 0.2); q.put(&"cage", 19.9, -12.0, 0.1)

static func _galleries(q: InsideRooms) -> void:
	q.storey(3)
	q.put(&"cafe", -17.5, 12.9, PI); q.line(&"stool", -17.5, 11.9, 3, 0.8, 0.0, T.RED); q.put(&"fridge_red", -14.9, 13.1, PI)
	for n in 6: var x := -12.4 + n * 4.6; q.cafe_table(x, 9.8 + (n % 2) * 1.8, 4, T.MUSTARD); q.hang(&"pendant", x, 9.8 + (n % 2) * 1.8, 0.0, T.MUSTARD, 4.05)
	q.put(&"palm", -7.0, 13.0); q.put(&"palm", 7.0, 13.0); q.lounge(17.4, 10.8, PI / 2, T.TEAL * 1.6)
	for n in 5: q.line(&"bookcase", -16.4 + n * 2.3, -11.0, 3, 1.3, PI / 2, T.CLOTH[n].lerp(Color.WHITE, 0.4))
	q.put(&"cards", -3.6, -12.8); q.put(&"reading", -2.6, -9.8); q.line(&"seat", -2.6, -8.9, 3, 0.9, PI, T.OAK); q.put(&"globe", 1.2, -12.2); q.lounge(6.0, -10.6, 0.0, T.OLIVE * 1.6, false)
	for n in 3: q.line(&"bookcase", 11.4 + n * 2.4, -11.0, 3, 1.3, -PI / 2, T.CLOTH[n + 5].lerp(Color.WHITE, 0.4))
	q.put(&"flowers", 18.8, -12.4)

## Parcels: roller lines on both sides of the well, cages, sacks.
static func _parcels(q: InsideRooms) -> void:
	q.storey(4)
	for s in [-1.0, 1.0]:
		for x in [18.0, 11.0]:
			for n in 5:
				var a := q.put(&"rollers", s * x, -8.2 + n * 3.5, PI / 2)
				for m in 2 - n % 2: q.on(a, &"box", -0.9 + m * 1.4 + q.r.randf() * 0.4, 0.0, q.r.randf_range(-0.3, 0.3))
		for n in 4: q.put(&"cage", s * (15.3 + q.r.randf_range(-0.2, 0.3)), -4.9 + n * 3.9, q.r.randf_range(-0.5, 0.5))
		q.heap(&"sack", s * 16.2, 12.0, 6, 1.3); q.heap(&"sack", s * 8.9, -11.8, 5, 1.2); q.line(&"shelf", s * 17.4, -13.4, 4, 1.52)
	for x in [-3.6, 0.0, 3.6]: var t := q.put(&"table_long", x, -10.6); q.on(t, &"trays", -1.2, 0.2); q.on(t, &"trays", 0.4, -0.2, 0.3); q.on(t, &"box", 1.2, 0.0, 0.2); q.drop(&"chair", x, -9.4, 0.0, T.ORANGE)
	q.line(&"cards", 0.0, -13.3, 4, 1.55); q.line(&"locker", 0.0, 13.3, 6, 1.22, PI, T.TEAL * 2.0); q.heap(&"boxes", 0.0, 10.4, 7, 2.6); q.put(&"trolley", -4.8, 9.4, 0.5); q.put(&"trolley", 4.9, 10.0, 2.0); q.put(&"extinguisher", 6.6, 13.2)

## Files up to the ceiling, 1.6 m apart: push one.
static func _archive(q: InsideRooms) -> void:
	q.storey(5)
	for s in [-1.0, 1.0]:
		for k in 4: for n in 4: for a in 2: q.put(&"stack", s * (16.15 + a * 2.7), q.f.mid(0, k).z - 2.4 + n * 1.6)
		for k in 4:
			var z := q.f.mid(0, k).z
			if k % 2 == 0: q.put(&"reading", s * 10.6, z, PI / 2); q.drop(&"seat", s * 9.4, z - 0.7, PI / 2, T.OAK); q.drop(&"seat", s * 9.4, z + 0.7, PI / 2, T.OAK); q.drop(&"seat", s * 11.8, z, -PI / 2, T.OAK)
			else: q.line(&"cards", s * 11.0, z, 2, 1.55, PI / 2); q.heap(&"boxes", s * 9.0, z + 1.4, 2, 0.6)
	q.put(&"globe", -3.5, -10.6); q.put(&"globe", 3.5, 10.6); q.line(&"bust", 0.0, -13.0, 4, 3.0); q.put(&"reading", 3.0, -10.4); q.put(&"reading", -2.6, 10.6, PI); q.line(&"seat", 3.0, -9.4, 3, 0.9, PI, T.OAK); q.line(&"bookcase", 0.0, 13.4, 6, 1.32, PI, T.WALNUT)
	q.put(&"safe", 6.2, 13.0, PI); q.put(&"extinguisher", -6.4, 13.3)

## The club under the roof.
static func _club(q: InsideRooms) -> void:
	q.storey(6)
	for z in [-3.5, 3.5]: q.put(&"billiards", -14.2, z); q.hang(&"pendant", -15.0, z, 0.0, T.OLIVE * 2.0, 4.0); q.hang(&"pendant", -13.4, z, 0.0, T.OLIVE * 2.0, 4.0)
	q.put(&"bar", -14.0, -12.6); q.put(&"bar", -10.4, -12.6); q.line(&"stool", -12.2, -11.5, 8, 0.85, 0.0, T.RED); q.line(&"cask", -18.8, -13.2, 3, 0.8)
	q.lounge(-17.0, 10.4, 0.0, T.RED); q.lounge(-10.2, 10.4, 0.0, T.OLIVE * 1.6); q.hang(&"chandelier", -13.8, 10.6, 0.0, Color.WHITE, 4.05); q.put(&"tallclock", -13.7, 13.2, PI)
	q.put(&"grand", 13.8, -2.2, -0.7); q.put(&"stool", 13.0, -0.8, 0.0, T.SOOT * 3.0); q.hang(&"chandelier", 17.0, 0.6, 0.0, Color.WHITE, 4.05); q.put(&"drums", 17.2, -3.2, -1.0); q.line(&"seat", 11.4, 3.6, 4, 1.0, PI, T.RED); q.line(&"seat", 14.6, 4.6, 5, 1.0, PI, T.RED)
	for x in [-3.0, 3.0]: q.meeting(x, 10.6, 0.0, T.RED); q.hang(&"chandelier", x, 10.6, 0.0, Color.WHITE, 4.05)
	q.line(&"bookcase", 0.0, -13.4, 7, 1.32, 0.0, T.WALNUT); q.lounge(-0.2, -10.4, 0.0, T.TEAL * 1.6, false); q.put(&"globe", 5.6, -11.0); q.put(&"bust", -5.6, -12.8)
	q.lounge(12.2, -10.6, PI / 2, T.NAVY * 1.6); q.put(&"aquarium", 18.8, -13.2); q.put(&"aquarium", 17.2, -13.2); q.lounge(17.0, 10.6, PI / 2, T.MUSTARD); q.put(&"bust", 20.0, 7.2, -PI / 2); q.put(&"palm", 20.0, 13.0); q.put(&"palm", -20.0, 13.0); q.put(&"palm", -20.0, -8.4)
