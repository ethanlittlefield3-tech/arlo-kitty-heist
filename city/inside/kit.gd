class_name InsideKit extends RefCounted
## Every kind of thing in the rooms, by name. Made all at once, while the city is built.

static var _k := {}

static func kinds() -> Dictionary:
	if _k.is_empty():
		InsideOffice.make(); InsideHome.make(); InsideStation.make(); InsideWorks.make(); InsideGlow.make(); InsidePlay.make(); InsideShop.make()
	return _k

static func kind(id: StringName) -> InsideKind:
	assert(kinds().has(id), "no such thing for a room: " + id)
	return _k[id]

static func has(id: StringName) -> bool: return kinds().has(id)

static func keep(k: InsideKind) -> InsideKind:
	_k[k.id] = k
	return k
