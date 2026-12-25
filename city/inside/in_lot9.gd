class_name InsideLot9 extends RefCounted
## Lot 9 from inside: everything a building site is made of, none of it tied down. The gap in the
## middle (x -7 to 0, z 0 to 7) and the other missing slabs stay free, so does the door of the core.

const T := preload("res://city/inside/tints.gd")

static func fill(who: CityInside) -> void:
	var q := InsideRooms.new(who, &"lot9", 71)
	_yard(q)
	for l in range(1, CityLot9.DECK): _floor(q, l)      # the deck on top is the street's: the game begins there

static func open(l: int, i: int, k: int) -> bool:
	return i < 0 or k < 0 or i > 3 or k > 3 or CityLot9.core(i, k) or [i, k] in CityLot9.GAPS.get(l, [])

static func _yard(q: InsideRooms) -> void:
	q.storey(0)
	q.put(&"mixer", -10.6, 8.4, 0.6); q.put(&"mixer", -8.6, 10.6, 2.0); q.put(&"cement", -12.6, 9.6, 0.1); q.put(&"cement", -12.6, 11.0, -0.1); q.put(&"cement", -11.2, 12.4, 0.3); q.put(&"barrow", -8.8, 7.6, 1.4); q.put(&"tank", -12.6, 6.6)
	q.line(&"blocks", 9.6, 12.4, 3, 1.5); q.put(&"blocks", 12.4, 9.4, PI / 2); q.put(&"sheets", 4.2, 12.2, 0.1); q.put(&"sheets", 4.4, 9.0, -0.2); q.put(&"rebar", -4.4, 12.4); q.put(&"rebar", -4.2, 11.6, 0.05); q.put(&"rebar", -4.6, 10.9, -0.04)
	q.line(&"loo", -12.7, -11.6, 3, 1.25, PI / 2); q.put(&"tank", -12.5, -7.6); q.put(&"worklight", -6.2, 9.4, 2.4); q.put(&"worklight", 8.4, 6.6, 3.6); q.put(&"gas", 12.8, 6.4, -PI / 2); q.put(&"gas", 12.8, 5.6, -PI / 2); q.put(&"compressor", 10.4, 6.0, 0.4)
	q.put(&"forklift", 1.6, 9.8, 2.6, T.MUSTARD); q.put(&"pallets", 6.8, 12.0, 0.1); q.put(&"pallets", 6.9, 9.6, 1.6); q.heap(&"crate", -1.4, 9.6, 3, 1.0); q.lamps(&"bulbs", -7.0, -10.5, 2, 7.0, 0.0, Color.WHITE, 4.1); q.put(&"crate", 6.0, -6.4, 0.2); q.put(&"crate", 6.2, -5.1, -0.1)
	# the office on site
	q.put(&"desk", -9.4, -12.4, 0.0); q.put(&"chair", -9.6, -11.4, PI, T.ORANGE); q.put(&"board", -6.6, -12.6, 0.2); q.put(&"cooler", -7.8, -13.0); q.line(&"locker", -3.4, -13.1, 3, 1.22, 0.0, T.ORANGE); q.cafe_table(-4.4, -9.6, 4, T.ORANGE); q.put(&"heater", -8.6, -9.4, 0.6)
	q.put(&"scaffold", 10.4, -12.6); q.put(&"scaffold", 7.9, -12.6); q.put(&"scaffold", 12.8, -9.6, PI / 2); q.heap(&"cone", 9.0, 2.6, 4, 1.2); q.put(&"toolchest", 9.8, -4.0, PI / 2); q.put(&"paint", 9.6, -6.2, PI / 2); q.put(&"extinguisher", 8.0, 0.8)

static func _floor(q: InsideRooms, l: int) -> void:
	q.storey(l); var r := q.r
	for i in 4: for k in 4:
		if open(l, i, k): continue
		var m := q.f.mid(i, k); var x := m.x; var z := m.z
		if not open(l + 1, i, k) and (i + k * 2 + l) % 3 == 0: q.hang(&"bulbs", x, z + 2.2, 0.0, Color.WHITE, 4.1)
		if l < 5:
			# props under the slab above, where there is one
			if not open(l + 1, i, k) and (i + k + l) % 2 == 0: for a in [-2.0, 2.0]: for b in [-2.2, 0.0, 2.2]: if r.randf() < 0.85: q.put(&"prop", x + a, z + b)
			match (i * 3 + k * 5 + l * 7) % 8:
				0: q.put(&"blocks", x + 0.4, z - 0.6, r.randf()); q.drop(&"block", x - 1.0, z + 1.2, 1.0); q.drop(&"block", x - 0.6, z + 1.6, 0.3); q.put(&"barrow", x - 0.6, z - 1.4, r.randf() * TAU)
				1: q.put(&"sheets", x, z, 0.2); q.put(&"worklight", x + 1.2, z + 1.4, r.randf() * TAU)
				2: q.put(&"scaffold", x, z, 0.0 if i % 2 else PI / 2); q.drop(&"cone", x + 1.5, z + 1.5); q.put(&"tin", x - 1.4, z + 1.0, 0.0, T.MUSTARD)
				3: q.put(&"cement", x - 0.5, z, 0.1); q.put(&"cement", x + 0.9, z + 0.2, -0.1); q.put(&"mixer", x, z + 2.2, r.randf() * TAU)
				4: q.put(&"rebar", x, z - 0.6, 0.1); q.put(&"rebar", x, z + 0.2, 0.0); q.put(&"gas", x + 1.6, z + 1.6, 0.4)
				5: q.put(&"tank", x, z, 0.3); q.put(&"paint", x + 1.4, z - 1.3, 0.2); q.put(&"heater", x - 1.4, z + 1.2, 2.0)
				6: q.put(&"workbench", x, z, 0.2); q.put(&"toolchest", x + 1.6, z + 1.0, -0.6); q.drop(&"cone", x - 1.6, z + 1.4)
				7: q.cafe_table(x, z, 3, T.ORANGE); q.put(&"cooler", x + 1.8, z - 1.6)
		else:
			match (i * 3 + k * 5 + l) % 6:
				0: q.put(&"rebar", x, z, 0.0)
				1: q.put(&"sheets", x, z, PI / 2)
				2: q.put(&"gas", x, z, 0.6); q.put(&"compressor", x + 1.4, z + 0.8, 0.2)
				3: q.put(&"worklight", x, z, r.randf() * TAU); q.drop(&"cone", x + 1.0, z + 1.0)
				4: q.put(&"toolchest", x, z, 0.4); q.put(&"barrow", x + 1.6, z + 1.0, 2.0)
				5: q.put(&"scaffold", x, z, PI / 2)
