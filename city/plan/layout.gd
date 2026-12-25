class_name CityLayout extends RefCounted
## Where everything stands. x east, z south, streets at y = 0, 240 x 240 m round the origin.
## The sun stands in the west-south-west, over the water. The railway comes from there on a long
## bend, runs straight through the station and out to the east.

const EDGE := 118.0                                    # the force field
const FIELD_TOP := 96.0
const SQUARE := Rect2(-33, -8, 66, 66)                 # Foundry Square (x, z, width, depth)
const SUN_FROM := Vector3(-0.80, 0.37, 0.47)           # towards the sun

const RAIL_Z := -30.0
const RAIL_Y := 9.2                                    # top of the deck; the rails are 0.35 higher
const RAIL_TOP := 9.55
const BEND_X := -42.0                                  # west of here the line bends south
const BEND_R := 175.0

const EXCHANGE := Vector3(0, 0, -30)
const TOWER := Vector3(-80, 0, -86)
const HALDEN := Vector3(66, 0, 25)
const GARAGE := Vector3(90, 0, -86)
const LOT9 := Vector3(-83, 0, 30)
const CRANE := Vector3(-60, 0, 34)
const WATER_TOWER := Vector3(23, 0, 47)
const SHOPS := Vector3(86, 0, 93)
const FUEL := Vector3(-86, 0, 112)

static var _plans: Array[CityPlan] = []

## Top of the rail in the world, out past the field at both ends, from west to east.
static func rail() -> Curve3D:
	var c := Curve3D.new(); c.bake_interval = 0.5
	var pts := rail_points(4.0, -330.0, 330.0)
	for p in pts: c.add_point(p)
	return c

## Points on the line each `step` metres of track, from x = x0 to x1.
static func rail_points(step: float, x0: float, x1: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var s := -400.0
	while s < 400.0:
		var p := rail_at(s)
		if p.x >= x0 and p.x <= x1: out.append(p)
		s += step
	return out

## The line by its length: s = 0 where the bend begins (x = BEND_X), s > 0 to the east.
static func rail_at(s: float) -> Vector3:
	if s >= 0.0: return Vector3(BEND_X + s, RAIL_TOP, RAIL_Z)
	var a := minf(-s / BEND_R, 0.52); var rest := maxf(0.0, -s - 0.52 * BEND_R)
	return Vector3(BEND_X - sin(a) * BEND_R - cos(a) * rest, RAIL_TOP, RAIL_Z + (1.0 - cos(a)) * BEND_R + sin(a) * rest)

static func rail_dir(s: float) -> Vector3:
	return (rail_at(s + 0.05) - rail_at(s - 0.05)).normalized()
