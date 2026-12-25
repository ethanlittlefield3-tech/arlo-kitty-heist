class_name CityMesher extends RefCounted
## Builds the city's meshes from beveled boxes, tubes and cut-out shapes.
## Corner data, which the solid shader reads:
##   COLOR.rgb tint, COLOR.a wear (1 on beveled edges)
##   UV2.x surface layer + 32 if turned a quarter + 64 if it uses UV as given, UV2.y glow
## Every shape is made three times at once, from the same corners: as it is, as it looks from about
## 25 m (no cut edges, half the sides), and from about 60 m (no thin bars, a quarter of the sides).
## The engine picks by distance, for all pieces of one kind in one house together. Triangles added by
## hand (`b.i`) are the same in all three.

const LAYER := {
	&"concrete": 0, &"board": 1, &"plaster": 2, &"brick": 3, &"stone": 4, &"metal": 5, &"steel": 6, &"rust": 7,
	&"corrugated": 8, &"asphalt": 9, &"paving": 10, &"gravel": 11, &"tiles": 12, &"wood": 13, &"carpet": 14, &"rubble": 15,
	&"dirt": 16, &"roof": 17, &"leaves": 18, &"tread": 19, &"rubble_brick": 20, &"slab": 21, &"panels": 22, &"cracked": 23,
	&"old_plaster": 24, &"grass": 25, &"herringbone": 26, &"linoleum": 27,
	&"lacquer": 28,                 # smooth paint on doors, furniture and machines: it has no picture, only its tint
}
const TURN := 32.0
const OWN_UV := 64.0

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	var far := PackedInt32Array()       # the same from some way off
	var farther := PackedInt32Array()   # and from far away
	var done := 0                       # so many of `i` are in both

## How far off a shape may be, in metres. It is used from where that is a point and a half of the
## picture (1080p: from 25 and 60 m on).
const FAR := 0.06
const FARTHER := 0.14
const POINTS := 1.5
const THIN := 0.09                  ## Bars and tubes thinner than this and shorter than SHORT are left out from far away.
const SHORT := 1.0

var bufs := {}                      # &"solid" / &"glass" / &"foliage" / &"screen" / &"cloth" / &"net" -> Buf
var b: Buf
var xf := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
var _layer := 0.0
var _glow := 0.0
var _col := Color.WHITE
var box_xf: Array[Transform3D] = []
var box_size := PackedVector3Array()
var lamps: Array[Array] = []        # what glows: [middle, size, color, surface, glow], for the light volume
var _paint := Color(0, 0, 0, 0)     # what it looks like from afar, by area (a = the area so far)
var shade: Array[Transform3D] = []  # the blocks a shadow shows: a unit cube, put in its place
var hand: Array[Transform3D] = []   # the same, given by hand with `sun`: then only these count
var panes := []                     # windows and railings: the sun sees one sheet of each with the bars cut out
var odd := false                    # has cut-out or round shapes that must cast with the mesh itself
var sun_thin := 0.16                # blocks thinner and smaller than this throw no shadow
var sun_area := 0.35

static var _bi: PackedInt32Array    # index template of a beveled box: faces, then edges and corners
static var _pi: PackedInt32Array    # index template of a plain box

func _init() -> void:
	use(&"solid")
	if _bi.is_empty(): _templates()

# ---- what the next shapes are made of

func use(buf: StringName) -> CityMesher:
	if not bufs.has(buf): bufs[buf] = Buf.new()
	b = bufs[buf]
	return self

## Surface, tint, glow. `turn` runs planks and boards the other way.
func mat(layer: StringName, tint := Color.WHITE, glow := 0.0, turn := false) -> CityMesher:
	use(&"solid")
	_layer = float(LAYER[layer]) + (TURN if turn else 0.0)
	_col = tint; _col.a = 0.0; _glow = glow
	return self

func glass(tint := Color(0.55, 0.62, 0.62), glow := 0.0) -> CityMesher:
	use(&"glass"); _layer = 0.0; _col = tint; _glow = glow
	return self

func push(t: Transform3D) -> void:
	_stack.append(xf); xf = xf * t
func move(p: Vector3, turn_y := 0.0) -> void:
	push(Transform3D(Basis(Vector3.UP, turn_y), p))
func pop() -> void:
	xf = _stack.pop_back()

# ---- shapes

static func _templates() -> void:
	# corner k = (x, y, z) bits; its three points lie on the x, y and z face
	var pos := func(q: int) -> Vector3:
		var k := q / 3; var a := q % 3
		var s := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
		var p := s * 0.8
		p[a] = s[a]
		return p
	var tri := func(out: PackedInt32Array, a: int, c: int, d: int, off: int) -> void:
		var pa: Vector3 = pos.call(a); var pc: Vector3 = pos.call(c); var pd: Vector3 = pos.call(d)
		var nn := (pc - pa).cross(pd - pa)
		if nn.dot(pa + pc + pd) < 0.0: out.append_array([a + off, c + off, d + off])
		else: out.append_array([a + off, d + off, c + off])
	var faces := PackedInt32Array(); var rest := PackedInt32Array()
	for a in 3:
		var u := (a + 1) % 3; var w := (a + 2) % 3
		for s in 2:
			var k0 := s << a
			var q := [k0, k0 | 1 << u, k0 | 1 << u | 1 << w, k0 | 1 << w].map(func(k: int) -> int: return k * 3 + a)
			tri.call(faces, q[0], q[1], q[2], 0); tri.call(faces, q[0], q[2], q[3], 0)
	for e in 3:                      # edges along axis e, between faces f and g
		var f := (e + 1) % 3; var g := (e + 2) % 3
		for s in 4:
			var k0 := ((s & 1) << f) | ((s >> 1) << g); var k1 := k0 | 1 << e
			tri.call(rest, k0 * 3 + f, k1 * 3 + f, k1 * 3 + g, 24); tri.call(rest, k0 * 3 + f, k1 * 3 + g, k0 * 3 + g, 24)
	for k in 8: tri.call(rest, k * 3, k * 3 + 1, k * 3 + 2, 24)
	_pi = faces.duplicate()
	faces.append_array(rest)
	_bi = faces

## A box round `c`, with its edges cut at 45 degrees. bevel 0 = sharp and cheap (12 triangles, else 44).
func box(c: Vector3, s: Vector3, bevel := 0.03) -> CityMesher:
	var h := s * 0.5
	var bv := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var base := b.v.size()
	_even()
	for pass_ in (3 if bv > 0.0 else 1):                                 # faces, cut edges, and once more with sharp edges
		var col := _col
		var cut := bv if pass_ < 2 else 0.0
		if pass_ == 1: col.a = 1.0
		for k in 8:
			var g := Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
			for a in 3:
				var p := g; var n := Vector3.ZERO
				for o in 3:
					if o != a: p[o] -= signf(g[o]) * cut
				n[a] = signf(g[a])
				b.v.append(xf * (c + p)); b.n.append(xf.basis * n); b.c.append(col); b.uv.append(Vector2.ZERO); b.uv2.append(Vector2(_layer, _glow))
	for i in (_bi if bv > 0.0 else _pi): b.i.append(base + i)
	var plain := base + (48 if bv > 0.0 else 0); var mid := s.x + s.y + s.z - maxf(s.x, maxf(s.y, s.z)) - minf(s.x, minf(s.y, s.z))
	b.far.append_array(_sides(plain, s, mid, FAR))
	if mid >= THIN or _glow > 0.0 or maxf(s.x, maxf(s.y, s.z)) >= SHORT: b.farther.append_array(_sides(plain, s, mid, FARTHER))
	b.done = b.i.size()
	_note(c, s, s.x * s.y + s.y * s.z + s.z * s.x)
	_cast(Transform3D(Basis.from_scale(s), c))
	return self

## The sides of a sharp box that are seen from afar: of a thin sheet only its two faces, of a thin bar not its ends.
static func _sides(base: int, s: Vector3, mid: float, off: float) -> PackedInt32Array:
	var out := PackedInt32Array(); var thin := minf(s.x, minf(s.y, s.z)); var long := maxf(s.x, maxf(s.y, s.z))
	for a in 3:
		if (thin >= off) or (mid >= off and s[a] == thin) or (mid < off and s[a] != long): for i in range(a * 12, a * 12 + 12): out.append(base + _pi[i])
	return out

## A band of `seg` steps between two rows of corners (0, 2, 4 ... and 1, 3, 5 ...), with every `k`-th
## of them; 0 = none. `round_`: the way a lathe runs, else the way a tube does.
static func _band(base: int, seg: int, k: int, round_: bool) -> PackedInt32Array:
	var out := PackedInt32Array(); var e := k * 2
	if k > 0: for n in range(0, seg, k):
		var q := base + n * 2
		if round_: out.append_array([q, q + e, q + e + 1, q, q + e + 1, q + 1])
		else: out.append_array([q, q + 1, q + 1 + e, q, q + 1 + e, q + e])
	return out

## A flat end: a middle and `seg` corners round it.
static func _lid(m: int, seg: int, k: int, up: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	if k > 0: for n in range(0, seg, k):
		var a := m + 1 + n; var c := m + 1 + (n + k) % seg
		out.append_array([m, c, a] if up else [m, a, c])
	return out

## Which points of a closed outline are enough to keep it within `off` metres.
static func _fewer(pts: PackedVector2Array, off: float) -> PackedInt32Array:
	var n := pts.size(); var best := 0; var keep := PackedByteArray(); keep.resize(n)
	for i in n: if pts[i].distance_squared_to(pts[0]) > pts[best].distance_squared_to(pts[0]): best = i
	keep[0] = 1; keep[best] = 1
	var todo := [[0, best], [best, n]]
	while not todo.is_empty():
		var q: Array = todo.pop_back(); var a := pts[q[0]]; var c := pts[int(q[1]) % n]; var far_ := -1; var most := off
		for i in range(int(q[0]) + 1, int(q[1])):
			var d := pts[i].distance_to(Geometry2D.get_closest_point_to_segment(pts[i], a, c))
			if d > most: most = d; far_ = i
		if far_ >= 0: keep[far_] = 1; todo.append([q[0], far_]); todo.append([far_, q[1]])
	var out := PackedInt32Array()
	for i in n: if keep[i]: out.append(i)
	return out

## What was added by hand since the last shape looks the same from everywhere.
func _even() -> void:
	if b.done >= b.i.size(): return
	var rest := b.i.slice(b.done); b.far.append_array(rest); b.farther.append_array(rest); b.done = b.i.size()

## A round thing of `seg` sides over the angle `turn`, drawn with every how-many-th of them: as few as
## keep its outline within `off` metres.
static func _skip(seg: int, r: float, off: float, turn := TAU) -> int:
	var best := 1
	for k in range(2, seg):
		if seg % k == 0 and (turn < TAU - 0.01 or seg / k >= 3) and r * (1.0 - cos(turn / seg * k * 0.5)) <= off: best = k
	return best

## Keeps a block for the sun (CityShade), if its shadow can be seen: not glass, lamps or thin bars.
func _cast(q: Transform3D) -> void:
	if b != bufs.get(&"solid") or _glow > 0.0: return
	var s := [q.basis.x.length(), q.basis.y.length(), q.basis.z.length()]; s.sort()
	if s[1] >= sun_thin and s[1] * s[2] >= sun_area: shade.append(xf * q)

## A block that only the sun sees, for shapes that are not made of boxes.
func sun(c: Vector3, s: Vector3, turn := Basis.IDENTITY) -> CityMesher:
	hand.append(xf * Transform3D(turn * Basis.from_scale(s), c))
	return self

func sun_bar(p0: Vector3, p1: Vector3, w: float) -> CityMesher:
	var y := (p1 - p0).normalized(); var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return sun((p0 + p1) * 0.5, Vector3(w, (p1 - p0).length(), w), Basis(x, y, x.cross(y)))

## A window or a railing, for the sun: `nx` by `ny` panes with bars `wide` between them and round
## them. `ny` below 0: one bar across, at that share of the height.
func sun_bars(c: Vector3, w: float, h: float, nx: int, ny: float, wide: float) -> CityMesher:
	panes.append([xf * Transform3D(Basis.from_scale(Vector3(w, h, 1.0)), c), Color(nx, ny, wide / w, wide / h)])
	return self

## The sun sees the solid boxes.
func sun_solid() -> CityMesher:
	for i in box_xf.size(): hand.append(box_xf[i] * Transform3D(Basis.from_scale(box_size[i]), Vector3.ZERO))
	return self

## Small things throw shadows too (street furniture).
func fine(thin := 0.05, area := 0.06) -> CityMesher:
	sun_thin = thin; sun_area = area
	return self

## Keeps in mind what glows and what color the whole of it has: look/light_volume.gd asks.
func _note(c: Vector3, s: Vector3, area: float) -> void:
	if b == bufs.get(&"glass"): return
	var l := int(_layer) & 31
	if _glow > 0.0: lamps.append([xf * c, (xf.basis.x * s.x).abs() + (xf.basis.y * s.y).abs() + (xf.basis.z * s.z).abs(), _col, l, _glow])
	else:
		var q := LightVolume.SURFACE[l]
		_paint += Color(q.r * _col.r, q.g * _col.g, q.b * _col.b, 1.0) * area

## Marks a box as solid (collision).
func solid(c: Vector3, s: Vector3, turn := Basis.IDENTITY) -> CityMesher:
	box_xf.append(Transform3D(xf.basis.orthonormalized() * turn, xf * c)); box_size.append(s)
	return self

## A box that is seen and solid.
func block(c: Vector3, s: Vector3, bevel := 0.03) -> CityMesher:
	return box(c, s, bevel).solid(c, s)

func vert(p: Vector3, n: Vector3, uv := Vector2.ZERO, wear := 0.0) -> int:
	var col := _col
	if b == bufs.get(&"solid"): col.a = wear
	b.v.append(xf * p); b.n.append((xf.basis * n).normalized()); b.c.append(col); b.uv.append(uv); b.uv2.append(Vector2(_layer, _glow))
	return b.v.size() - 1

## Four corners, clockwise as you look at it. own_uv: 0..1 over the quad, else metres by position.
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, own_uv := false, uv_size := Vector2.ONE) -> CityMesher:
	var n := -(p1 - p0).cross(p2 - p0).normalized()
	if n == Vector3.ZERO: n = -(p2 - p0).cross(p3 - p0).normalized()
	var keep := _layer
	if own_uv: _layer += OWN_UV
	var q := vert(p0, n, Vector2(0, 0) * uv_size)
	vert(p1, n, Vector2(1, 0) * uv_size); vert(p2, n, Vector2(1, 1) * uv_size); vert(p3, n, Vector2(0, 1) * uv_size)
	_layer = keep
	b.i.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	_note((p0 + p2) * 0.5, (p2 - p0).abs().max((p3 - p1).abs()), (p1 - p0).length() * (p2 - p1).length() * 0.5)
	return self

func tri(p0: Vector3, p1: Vector3, p2: Vector3) -> CityMesher:
	var n := -(p1 - p0).cross(p2 - p0).normalized()
	var q := vert(p0, n); vert(p1, n); vert(p2, n)
	b.i.append_array([q, q + 1, q + 2])
	return self

## A tube or cone from p0 to p1. Round (smooth) sides, flat caps.
func tube(p0: Vector3, p1: Vector3, r0: float, r1 := -1.0, seg := 10, caps := true, flat := false) -> CityMesher:
	if r1 < 0.0: r1 = r0
	var ax := (p1 - p0); var ln := ax.length()
	if ln < 0.0001: return self
	ax /= ln
	if not flat: _note((p0 + p1) * 0.5, (p1 - p0).abs() + Vector3.ONE * (r0 + r1), 1.6 * ln * (r0 + r1))
	var sx := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized(); var sy := ax.cross(sx).normalized()
	var slope := (r0 - r1) / ln; var rm := (r0 + r1) * 0.5 * 1.414
	if rm > 0.14:                    # two square blocks across each other
		for k in 2: _cast(Transform3D(Basis(sx, sy, -ax).rotated(ax, PI / 4 * k) * Basis.from_scale(Vector3(rm, rm, ln)), (p0 + p1) * 0.5))
	var dir := func(k: float) -> Vector3: var a := TAU * k / seg; return sx * cos(a) + sy * sin(a)
	var big := maxf(r0, r1); var few := 1 if flat else _skip(seg, big, FAR); var least := 1 if flat else (_skip(seg, big, FARTHER) if big * 2.0 >= THIN or _glow > 0.0 or ln >= SHORT else 0)
	if flat:
		for k in seg:
			var d0: Vector3 = dir.call(k); var d1: Vector3 = dir.call(k + 1)
			quad(p1 + d0 * r1, p1 + d1 * r1, p0 + d1 * r0, p0 + d0 * r0)
	else:
		var base := b.v.size()
		_even()
		for k in seg + 1:
			var d: Vector3 = dir.call(k); var n := (d + ax * slope).normalized()
			vert(p0 + d * r0, n); vert(p1 + d * r1, n)
		b.i.append_array(_band(base, seg, 1, false)); b.far.append_array(_band(base, seg, few, false)); b.farther.append_array(_band(base, seg, least, false)); b.done = b.i.size()
	_even()
	if caps:
		for e in 2:
			var r := r0 if e == 0 else r1
			if r < 0.001: continue
			var o := p0 if e == 0 else p1; var n := -ax if e == 0 else ax
			var m := vert(o, n)
			for k in seg: vert(o + dir.call(k) * r, n)
			b.i.append_array(_lid(m, seg, 1, e == 1)); b.far.append_array(_lid(m, seg, few, e == 1)); b.farther.append_array(_lid(m, seg, least if r > 0.12 else 0, e == 1)); b.done = b.i.size()
	return self

## Turns a line of (radius, height) points round the y axis. Sharp where two pieces meet at more than `crease` degrees.
func lathe(line: PackedVector2Array, seg := 20, from := 0.0, to := TAU, crease := 35.0) -> CityMesher:
	if b == bufs.get(&"solid"): odd = true
	_even(); var big := 0.0
	for p in line: big = maxf(big, p.x)
	var few := _skip(seg, big, FAR, to - from); var least := _skip(seg, big, FARTHER, to - from)
	for s in line.size() - 1:
		var a := line[s]; var c := line[s + 1]
		var d := (c - a).normalized(); var nf := Vector2(d.y, -d.x)
		var na := nf; var nc := nf
		if s > 0:
			var dp := (a - line[s - 1]).normalized(); var np := Vector2(dp.y, -dp.x)
			if np.dot(nf) > cos(deg_to_rad(crease)): na = (nf + np).normalized()
		if s < line.size() - 2:
			var dq := (line[s + 2] - c).normalized(); var nq := Vector2(dq.y, -dq.x)
			if nq.dot(nf) > cos(deg_to_rad(crease)): nc = (nf + nq).normalized()
		var base := b.v.size()
		for k in seg + 1:
			var t := from + (to - from) * k / seg; var r := Vector3(cos(t), 0, sin(t))
			vert(r * a.x + Vector3.UP * a.y, r * na.x + Vector3.UP * na.y); vert(r * c.x + Vector3.UP * c.y, r * nc.x + Vector3.UP * nc.y)
		b.i.append_array(_band(base, seg, 1, true)); b.far.append_array(_band(base, seg, few, true)); b.farther.append_array(_band(base, seg, least, true)); b.done = b.i.size()
	return self

## A flat outline (x right, y up), pulled from z0 to z1 (z1 > z0), front towards +z. Holes: cut the outline yourself.
func plate(outline: PackedVector2Array, z0: float, z1: float, sides := true) -> CityMesher:
	var pts := outline
	if b == bufs.get(&"solid"): odd = true
	if Geometry2D.is_polygon_clockwise(pts): pts = pts.duplicate(); pts.reverse()
	var all := PackedInt32Array(range(pts.size())); var few := _fewer(pts, FAR); var least := _fewer(pts, FARTHER)
	var t := Geometry2D.triangulate_polygon(pts); var t_few := _cut(pts, few, t); var t_least := _cut(pts, least, t_few)
	if t_few == t: few = all
	if t_least == t_few: least = few
	_even()
	for f in 2:
		var z := z1 if f == 0 else z0; var n := Vector3(0, 0, 1 if f == 0 else -1); var base := b.v.size()
		for p in pts: vert(Vector3(p.x, p.y, z), n)
		b.i.append_array(_flat(pts, t, base, f == 0)); b.far.append_array(_flat(pts, t_few, base, f == 0)); b.farther.append_array(_flat(pts, t_least, base, f == 0)); b.done = b.i.size()
	if sides:
		var base := b.v.size(); var n := pts.size()
		for k in n:
			var a := pts[k]; var c := pts[(k + 1) % n]
			quad(Vector3(a.x, a.y, z1), Vector3(c.x, c.y, z1), Vector3(c.x, c.y, z0), Vector3(a.x, a.y, z0))
		b.done = b.i.size()
		for w: Array in [[few, FAR], [least, FARTHER]]:                  # from corner to corner of what is left
			var on: PackedInt32Array = w[0]; var out := PackedInt32Array()
			for j in on.size():
				var p := base + on[j] * 4; var q := base + posmod(on[(j + 1) % on.size()] - 1, n) * 4
				out.append_array([p, q + 1, q + 2, p, q + 2, p + 3])
			if w[1] == FAR: b.far.append_array(out)
			else: b.farther.append_array(out)
	return self

## The triangles of an outline of which only the points `on` are left; `or_else` when that does not work out.
static func _cut(pts: PackedVector2Array, on: PackedInt32Array, or_else: PackedInt32Array) -> PackedInt32Array:
	if on.size() < 3 or on.size() == pts.size(): return or_else
	var some := PackedVector2Array(); for i in on: some.append(pts[i])
	var t := Geometry2D.triangulate_polygon(some)
	if t.size() != (some.size() - 2) * 3: return or_else
	for i in t.size(): t[i] = on[t[i]]
	return t

static func _flat(pts: PackedVector2Array, t: PackedInt32Array, base: int, front: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in range(0, t.size(), 3):
		var a := pts[t[k]]; var ccw := (pts[t[k + 1]] - a).cross(pts[t[k + 2]] - a) > 0.0      # seen from +z
		if ccw == front: out.append_array([base + t[k], base + t[k + 2], base + t[k + 1]])
		else: out.append_array([base + t[k], base + t[k + 1], base + t[k + 2]])
	return out

## A straight bar between two points, square section.
func bar(p0: Vector3, p1: Vector3, w: float, d := -1.0, bevel := 0.0) -> CityMesher:
	var ax := p1 - p0; var ln := ax.length()
	if ln < 0.001: return self
	var y := ax / ln; var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(y).normalized()
	push(Transform3D(Basis(x, y, z), (p0 + p1) * 0.5)); box(Vector3.ZERO, Vector3(w, ln, w if d < 0.0 else d), bevel); pop()
	return self

# ---- the result

func mesh() -> ArrayMesh:
	Loading.go_on()                  # the loading picture gets its turn; nothing in play
	var m := ArrayMesh.new(); var all := []
	var afar := []
	for key in [&"solid", &"foliage", &"screen", &"cloth", &"net", &"glass"]:
		var q: Buf = bufs.get(key)
		if q == null or q.i.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = q.v; a[Mesh.ARRAY_NORMAL] = q.n; a[Mesh.ARRAY_COLOR] = q.c; a[Mesh.ARRAY_TEX_UV] = q.uv; a[Mesh.ARRAY_TEX_UV2] = q.uv2; a[Mesh.ARRAY_INDEX] = q.i
		var lods := {}
		if q.done <= q.i.size():                                         # else somebody has put his own triangles in
			var now := b; b = q; _even(); b = now
			if q.far.size() < q.i.size() * 0.85 and not q.far.is_empty(): lods[FAR] = q.far
			if q.farther.size() < q.far.size() * 0.85 and q.farther.size() < q.i.size() * 0.85 and not q.farther.is_empty(): lods[FARTHER] = q.farther
		var from := {}; for off: float in lods: from[off / POINTS] = lods[off]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], from); all.append(a); afar.append(lods)
		var mt := CityMats.solid()
		match key:
			&"glass": mt = CityMats.glass()
			&"screen": mt = CityScreen.mat()
			&"foliage": mt = CityFoliage.mat()
			&"cloth": mt = CityNet.cloth()
			&"net": mt = CityNet.mesh()
		m.surface_set_material(m.get_surface_count() - 1, mt)
	m.set_meta(&"far", afar)
	m.set_meta(&"surfaces", all)     # WreckPiece cuts these: reading them back would wait for the graphics card
	return m

func piece(id: StringName, stuff: StringName, mass: float, hp: float, cut := Vector3i.ONE, seen := 0.0, loose := false) -> CityPiece:
	var p := CityPiece.new()
	p.id = id; p.mesh = mesh(); p.stuff = stuff; p.mass = mass; p.hp = hp; p.cut = cut; p.seen = seen; p.loose = loose
	p.box_xf = box_xf; p.box_size = box_size; p.panes = panes; p.lamps = lamps
	if _paint.a > 0.0: p.paint = Color(_paint.r / _paint.a, _paint.g / _paint.a, _paint.b / _paint.a)
	if not hand.is_empty(): p.shade = hand
	elif stuff == &"glass": p.shadow = &"none"
	elif odd: p.shadow = &"own"
	else: p.shade = _shade()
	return p

## The blocks without those that lie on a bigger one like paint.
func _shade() -> Array[Transform3D]:
	var all := shade.duplicate(); all.sort_custom(func(x: Transform3D, y: Transform3D) -> bool: return absf(x.basis.determinant()) > absf(y.basis.determinant()))
	var out: Array[Transform3D] = []
	for q: Transform3D in all:
		var lies := false
		for w in out:
			var a := w.affine_inverse() * q * AABB(Vector3.ONE * -0.5, Vector3.ONE); var g := Vector3(0.11 / w.basis.x.length(), 0.11 / w.basis.y.length(), 0.11 / w.basis.z.length()) + Vector3.ONE * 0.5
			if AABB(-g, g * 2.0).encloses(a): lies = true; break
		if not lies: out.append(q)
	return out
