class_name InsideSway extends RefCounted
## What hangs from a ceiling swings when something shakes it: a blast, a blow to the house, a heavy
## step, the exo rushing by, a push too weak to bring it down. One pendulum each, worked out only
## while it moves and only for what is drawn near, at most MOST at once: a room at rest costs
## nothing. A hard jolt also makes the lamps flicker.

const MOST := 48
const OUT := 1.0                      ## rad: never farther out than this
const FAST := 3.4                     ## rad/s
const CALMS := 0.9                    ## how much of its swing it loses in a second
const G := 12.0

## How freely a kind goes to its own sides, and forth and back. Whatever is not named hangs on two
## rods or is a long string: it only goes forth and back.
const FORTH := Vector2(0.0, 1.0)
const WAYS := {
	&"pendant": Vector2.ONE, &"lantern": Vector2.ONE, &"shade": Vector2.ONE, &"bag": Vector2.ONE, &"rings": Vector2(0.4, 0.4), &"chandelier": Vector2(0.7, 0.7),
	&"clock": Vector2(0.3, 0.3), &"departures": Vector2(0.0, 0.4), &"spot": Vector2.ZERO}

var ins: CityInside
var _i := PackedInt32Array()          # the things that move or flicker just now
var _out := PackedVector2Array()      # rad, towards its own +x and +z
var _v := PackedVector2Array()        # rad/s
var _beat := PackedFloat32Array()     # gravity over length
var _flick := PackedFloat32Array()    # seconds it still flickers
var _place := {}                      # thing -> its place in the lists
var _t := 0.0

func _init(inside: CityInside) -> void: ins = inside

func count() -> int: return _i.size()

## Metres from the ceiling to its lowest point.
static func long(k: InsideKind) -> float: return maxf(k.half.y * 2.0 - k.top, 0.3)

func _take(i: int) -> int:
	var n: int = _place.get(i, -1)
	if n >= 0 or _i.size() >= MOST: return n
	var k := ins.kind[i]
	n = _i.size(); _place[i] = n
	_i.append(i); _out.append(Vector2.ZERO); _v.append(Vector2.ZERO); _flick.append(0.0); _beat.append(G / maxf(long(k) - k.half.y * 0.6, 0.2))
	return n

func _drop(n: int) -> void:
	var i := _i[n]; var last := _i.size() - 1
	_place.erase(i)
	if n != last: _i[n] = _i[last]; _out[n] = _out[last]; _v[n] = _v[last]; _beat[n] = _beat[last]; _flick[n] = _flick[last]; _place[_i[n]] = n
	_i.resize(last); _out.resize(last); _v.resize(last); _beat.resize(last); _flick.resize(last)
	var t := ins.body[i]
	if t and t.freeze: t.transform = ins.at[i]

## It fell, broke or is no longer hers.
func forget(i: int) -> void:
	if _place.has(i): _drop(_place[i])

## Its lower end gets this much speed, m/s in the world.
func push(i: int, v: Vector3) -> void:
	var k := ins.kind[i]
	if k.hold != InsideKind.CEILING or ins.hung[i] == 0: return
	var way: Vector2 = WAYS.get(k.id, FORTH)
	if way == Vector2.ZERO: return
	var n := _take(i)
	if n < 0: return
	var b := ins.at[i].basis
	_v[n] = (_v[n] + Vector2(b.x.dot(v) * way.x, b.z.dot(v) * way.y) / long(k)).limit_length(FAST)

func flicker(i: int, secs: float) -> void:
	if ins.kind[i].lamp.is_empty(): return
	var n := _take(i)
	if n >= 0: _flick[n] = maxf(_flick[n], secs)

## Where a thing hangs just now.
func pose(i: int) -> Transform3D:
	var n: int = _place.get(i, -1)
	return ins.at[i] if n < 0 else ins.at[i] * Transform3D(_turn(_out[n]), Vector3.ZERO)

static func _turn(a: Vector2) -> Basis:
	var far := a.length()
	return Basis.IDENTITY if far < 0.0005 else Basis(Vector3(-a.y, 0.0, a.x) / far, far)

## Every picture: on they swing, and are drawn where they are.
func draw(dt: float) -> void:
	if _i.is_empty(): return
	dt = minf(dt, 0.05); _t += dt
	var keep := exp(-CALMS * dt)
	for n in range(_i.size() - 1, -1, -1):
		var i := _i[n]; var r := ins.row[i]
		if r < 0: _drop(n); continue
		var mm := (ins._rows[ins.kind[i].id] as InsideRows).mm
		var a := _out[n]; var v := (_v[n] - a * (_beat[n] * dt)) * keep
		a = (a + v * dt).limit_length(OUT)
		var rests := a.length_squared() < 2e-5 and v.length_squared() < 4e-4
		if rests: a = Vector2.ZERO; v = Vector2.ZERO
		_out[n] = a; _v[n] = v
		if ins.hung[i] == 1:
			var x := ins.at[i] * Transform3D(_turn(a), Vector3.ZERO)
			mm.set_instance_transform(r, x)
			if ins.shade_row[i] >= 0: ins._shade.lay(ins.shade_row[i], ins.kind[i].stand, x)
		if _flick[n] > 0.0:
			_flick[n] -= dt
			var c := ins.tint[i]
			if _flick[n] > 0.0 and sin(_t * 61.0 + i * 1.7) + sin(_t * 37.0 + i * 0.9) + sin(_t * 11.0 + i) > 0.25: c = Color(c.r * 0.12, c.g * 0.12, c.b * 0.12, c.a)
			mm.set_instance_color(r, c)
		elif rests: _drop(n)

## Every step: whoever hangs near the exo has a body, and that goes along.
func follow() -> void:
	for n in _i.size():
		var t := ins.body[_i[n]]
		if t and t.freeze: t.transform = pose(_i[n])
