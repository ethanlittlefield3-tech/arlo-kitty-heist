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
			CityStreet.make(),
		]
		for id: StringName in CityFrame.made:
			CityRoofs.dress(CityFrame.made[id])
			if ResourceLoader.exists("res://city/inside/inside.gd"): load("res://city/inside/inside.gd").call(&"furnish", CityFrame.made[id])
			(CityFrame.made[id] as CityFrame).p.measure()
	return _all

static func get_plan(id: StringName) -> CityPlan:
	for p in all():
		if p.id == id: return p
	return null

static func rail() -> Curve3D: return CityLayout.rail()

const PAINTS := [Color(0.80, 0.79, 0.76), Color(0.12, 0.13, 0.15), Color(0.36, 0.38, 0.41), Color(0.55, 0.13, 0.09), Color(0.14, 0.22, 0.33), Color(0.62, 0.56, 0.44), Color(0.24, 0.31, 0.27)]

## The cars that stand about: {kind, xf, tint}. xf = middle of the car on the ground, front towards -z.
## Kinds: sedan, hatch, pickup, van, truck, bus.
static func cars() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := 0
	for q in CARS:
		var c: Color = q[5] if q.size() > 5 else PAINTS[(n * 3) % PAINTS.size()]
		out.append({kind = q[0], xf = Transform3D(Basis(Vector3.UP, deg_to_rad(q[4])), Vector3(q[1], q[2], q[3])), tint = c}); n += 1
	return out

const CARS := [      # kind, x, y, z, turn in degrees (0 = looks north), color
	# East Avenue, beside the square
	[&"sedan", 35.4, 0.0, -9.9, 180.0], [&"hatch", 35.5, 0.0, 8.7, 181.0], [&"sedan", 35.3, 0.0, 21.1, 179.0], [&"van", 35.5, 0.0, 39.7, 180.0, Color(0.82, 0.82, 0.80)],
	[&"hatch", 52.6, 0.0, 2.5, 0.0], [&"pickup", 52.5, 0.0, 27.3, 1.0], [&"bus", 52.2, 0.0, 41.0, 0.0, Color(0.78, 0.42, 0.10)],
	[&"sedan", 42.0, 0.0, 14.0, 152.0, Color(0.55, 0.13, 0.09)],                       # left standing in the road
	# West Avenue
	[&"hatch", -35.4, 0.0, -0.7, 0.0], [&"sedan", -35.5, 0.0, 30.3, 1.0], [&"pickup", -52.6, 0.0, 5.5, 180.0], [&"sedan", -52.5, 0.0, 49.0, 180.0], [&"truck", -46.4, 0.0, 25.0, 186.0, Color(0.70, 0.68, 0.62)],
	# South Street
	[&"sedan", -11.5, 0.0, 60.5, 90.0], [&"hatch", 13.3, 0.0, 77.5, -90.0], [&"van", -84.0, 0.0, 60.5, 90.0], [&"sedan", 82.7, 0.0, 77.6, -90.0], [&"hatch", 25.0, 0.0, 66.0, 118.0, Color(0.14, 0.22, 0.33)],
	# North Street: taxis at the station
	[&"sedan", -17.7, 0.0, -48.6, -90.0, Color(0.86, 0.56, 0.08)], [&"sedan", -11.5, 0.0, -48.6, -90.0, Color(0.86, 0.56, 0.08)], [&"sedan", 6.5, 0.0, -48.4, -88.0, Color(0.86, 0.56, 0.08)], [&"hatch", 82.0, 0.0, -63.6, 90.0], [&"pickup", -95.0, 0.0, -63.5, 90.0],
	# Rail Street, the covered street
	[&"truck", 78.0, 0.0, -24.0, -91.0, Color(0.30, 0.36, 0.42)], [&"hatch", 9.0, 0.14, -34.0, 90.0],
	# the garage: decks and roof
	[&"sedan", 76.0, 23.02, -84.0, 90.0], [&"pickup", 101.0, 23.02, -90.0, -90.0], [&"hatch", 79.0, 4.62, -94.0, 90.0], [&"sedan", 101.0, 4.62, -80.0, -90.0], [&"van", 79.0, 9.22, -80.0, 90.0], [&"sedan", 101.0, 13.82, -94.0, -88.0],
	# the car park behind Halden Court, the filling station, the yard
	[&"sedan", 92.0, 0.15, 28.0, 0.0], [&"hatch", 98.4, 0.15, 28.2, 180.0], [&"van", 111.0, 0.15, 44.0, 180.0], [&"pickup", -92.0, 0.15, 98.0, 88.0], [&"truck", -78.0, 0.15, -28.0, 70.0, Color(0.62, 0.30, 0.10)],
]

static func _at(p: CityPlan, at: Vector3, turn: float) -> CityPlan:
	p.xf = Transform3D(Basis(Vector3.UP, turn), at)
	return p
