class_name CityPlans extends RefCounted
## Every plan of the city, placed in the world. See docs/calls/city.md.

static var _all: Array[CityPlan] = []

static func all() -> Array[CityPlan]:
	if _all.is_empty():
		_all = [
			_at(CityTower.make(), CityLayout.TOWER, 0.0),
			_at(CityExchange.make(), CityLayout.EXCHANGE, 0.0),
			_at(CityHalden.make(), CityLayout.HALDEN, -PI / 2),
			_at(CityGarage.make(), CityLayout.GARAGE, 0.0),
			_at(CityLot9.make(), CityLayout.LOT9, 0.0),
			CityRail.make(),
			_at(CityCrane.make(), CityLayout.CRANE, 0.0),
			_at(CityWater.make(), CityLayout.WATER_TOWER, 0.0),
		]
	return _all

static func get_plan(id: StringName) -> CityPlan:
	for p in all():
		if p.id == id: return p
	return null

static func rail() -> Curve3D: return CityLayout.rail()

static func _at(p: CityPlan, at: Vector3, turn: float) -> CityPlan:
	p.xf = Transform3D(Basis(Vector3.UP, turn), at)
	return p
