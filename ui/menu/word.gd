class_name MenuWord
extends Control
## The name of the game, cut from plate. The spike goes in at the B, the crack runs through, and
## from then on the pieces hang loose: they shy away from the mouse, and fall when play begins.
## The pieces themselves are in word_pieces.gd.

const K := 0.212                 ## pixels for one unit of a letter: capitals are 148 high
const RUN := 0.17                ## seconds the crack needs to the last letter

## One piece of plate.
class Bit:
	var home := Vector2.ZERO     # where it belongs in the whole word
	var loose := Vector2.ZERO    # how far off that it hangs once the crack went by
	var tilt := 0.0
	var side := 1.0
	var falls := false
	var off := Vector2.ZERO
	var v := Vector2.ZERO
	var rot := 0.0
	var rv := 0.0
	var goes := -1.0             # the moment the crack (or the fall) reaches it
	var free := false            # nothing holds it any more
	var big := 1.0
	var face := []               # points, colours, triangles
	var dark := []

static var _cut: Array[Bit] = []

var at := Vector2(118.0, 300.0)  ## where the words begin on the base line
var broken := false
var _bits: Array[Bit] = []
var _t := 0.0
var _hit := -9.0
var _drop := -1.0
var _sparks: Array[Array] = []   # [at, speed, life]
var _ink := Ink.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	if _cut.is_empty():
		_cut = _make()
	for b in _cut:
		var n := Bit.new()
		for what: StringName in [&"home", &"loose", &"tilt", &"side", &"falls", &"face", &"dark"]:
			n.set(what, b.get(what))
		_bits.append(n)

## The word is cracked already: it was hit the last time the title was seen.
func already() -> void:
	broken = true
	for b in _bits:
		b.off = b.loose
		b.rot = b.tilt
		b.big = 0.0 if b.falls else 1.0
		b.goes = -1.0

## Where the point of the spike comes to rest.
static func spike() -> Vector2:
	return WordPieces.SPIKE * K

func strike() -> void:
	broken = true
	_hit = _t
	for b in _bits:
		b.goes = _t if b.falls else _t + RUN * clampf(b.home.x / (WordPieces.WIDE * K), 0.0, 1.0)
	for i in 16:
		var a := randf_range(PI * 0.62, PI * 1.38)
		_sparks.append([spike() - Vector2(20.0, 0), Vector2.from_angle(a) * randf_range(260.0, 900.0), randf_range(0.18, 0.42)])

## A light knock, as when a line is picked: everything loose jumps a little.
func knock(power := 1.0) -> void:
	for b in _bits:
		if broken and not b.falls and not b.free:
			var near := 1.0 / (1.0 + absf(b.home.x) / 260.0)
			b.v += Vector2(90.0 + 160.0 * near, b.side * 60.0) * power
			b.rv += b.side * 0.35 * near * power

## Everything comes down, and then it is gone.
func fall() -> void:
	_drop = _t
	for b in _bits:
		b.goes = _t + 0.10 * b.home.x / (WordPieces.WIDE * K) + (0.0 if b.side > 0.0 else 0.07)

func _process(dt: float) -> void:
	dt = minf(dt / maxf(Engine.time_scale, 0.001), 0.05)
	_t += dt
	var mouse := get_local_mouse_position() - at
	var shy := broken and _drop < 0.0 and not Controls.pad
	for b in _bits:
		if b.goes >= 0.0 and _t >= b.goes:
			b.goes = -1.0
			if _drop >= 0.0:
				b.free = true
				b.v += Vector2(randf_range(-40.0, 130.0), randf_range(-190.0, -30.0) * (1.0 if b.side < 0.0 else 0.4))
				b.rv += randf_range(-1.6, 1.6)
			elif b.falls:
				b.free = true
				b.v = Vector2(randf_range(-330.0, -60.0), randf_range(-330.0, 60.0))
				b.rv = randf_range(-9.0, 9.0)
			else:
				var near := 1.0 / (1.0 + b.home.x / 240.0)
				b.v = Vector2(120.0 + 190.0 * near, b.side * (170.0 + 210.0 * near))
				b.rv = b.side * randf_range(0.2, 0.6)
		if b.free:
			b.v.y += 1900.0 * dt
			b.off += b.v * dt
			b.rot += b.rv * dt
			if b.falls and _drop < 0.0:
				b.big = maxf(b.big - dt * 1.7, 0.0)
		elif broken and b.goes < 0.0:
			var want := b.loose
			if shy:
				var away := b.home - mouse
				var d := away.length()
				if d < 210.0:
					want += away / maxf(d, 1.0) * pow(1.0 - d / 210.0, 2.0) * 22.0
			b.v += ((want - b.off) * 460.0 - b.v * 24.0) * dt
			b.off += b.v * dt
			b.rv += ((b.tilt - b.rot) * 420.0 - b.rv * 20.0) * dt
			b.rot += b.rv * dt
	for s: Array in _sparks:
		s[1] = (s[1] as Vector2) * exp(-3.0 * dt) + Vector2(0, 900.0 * dt)
		s[0] += s[1] * dt
		s[2] -= dt
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] > 0.0)
	if _drop >= 0.0 and _t > _drop + 0.85:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var a := 1.0 - clampf((_t - _drop - 0.5) / 0.35, 0.0, 1.0) if _drop >= 0.0 else 1.0
	self_modulate.a = a
	var item := get_canvas_item()
	for b in _bits:
		if b.big > 0.0:
			draw_set_transform(at + b.home + b.off, b.rot, Vector2.ONE * b.big)
			RenderingServer.canvas_item_add_triangle_array(item, b.dark[2], b.dark[0], b.dark[1])
	_light()
	for b in _bits:
		if b.big > 0.0:
			draw_set_transform(at + b.home + b.off, b.rot, Vector2.ONE * b.big)
			RenderingServer.canvas_item_add_triangle_array(item, b.face[2], b.face[0], b.face[1])
	draw_set_transform(at, 0.0, Vector2.ONE)
	_ink.clear()
	for s: Array in _sparks:
		var v: Vector2 = s[1]
		var hot := clampf(s[2] / 0.25, 0.0, 1.0)
		_ink.stroke(s[0], s[0] + v * 0.022, 2.0 + 2.0 * hot, Color(Look.HOT.lerp(Color(1.0, 0.93, 0.76), hot), hot))
	_ink.put(self)

## The tear is hot for a moment, behind the plates.
func _light() -> void:
	var since := _t - _hit
	if since < 0.0 or since > 0.75:
		return
	draw_set_transform(at, 0.0, Vector2.ONE)
	var pts := PackedVector2Array()
	var reach := clampf(since / RUN, 0.0, 1.0) * WordPieces.WIDE * K
	for i in range(0, WordPieces.CRACK.size(), 2):
		var p := Vector2(WordPieces.CRACK[i], WordPieces.CRACK[i + 1]) * K
		if p.x < 0.0:
			continue
		if p.x > reach:
			break
		pts.append(p)
	if pts.size() < 2:
		return
	var h := pow(1.0 - since / 0.75, 1.5)
	_ink.clear()
	_ink.path(pts, 15.0 * h, Color(Look.HOT, 0.85 * h))
	_ink.path(pts, 6.0 * h, Color(1.0, 0.93, 0.76, h))
	_ink.put(self)

# ---------------------------------------------------------------- the plates, made once

static func _make() -> Array[Bit]:
	var out: Array[Bit] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for d: Dictionary in WordPieces.PIECES:
		var b := Bit.new()
		b.home = (d.at as Vector2) * K
		b.side = float(d.side)
		b.falls = d.falls
		var small := clampf(1.0 - float(d.area) / 90000.0, 0.0, 1.0)
		b.loose = Vector2(3.0 + 5.0 * d.at.x / WordPieces.WIDE + rng.randf_range(-1.5, 1.5) * small, b.side * (3.0 + rng.randf() * 2.2))
		b.tilt = b.side * rng.randf_range(0.002, 0.012) * (0.6 + small)
		var p := PackedVector2Array()
		var c := PackedColorArray()
		var i := PackedInt32Array()
		for k in range(0, d.corners.size(), 2):
			var u := Vector2(d.corners[k], d.corners[k + 1])
			p.append((u - d.at) * K)
			c.append(_paint(u.y))
		for t: int in d.triangles:
			i.append(t)
		# The side of the plate, seen from above right: the same shape lower down, dark.
		var sp := PackedVector2Array()
		var sc := PackedColorArray()
		var si := PackedInt32Array()
		var under := Color(0.30, 0.235, 0.185)
		for ring: Array in d.edges:
			var r := PackedVector2Array()
			for k in range(0, ring.size(), 2):
				r.append((Vector2(ring[k], ring[k + 1]) - d.at) * K)
			_strip(r, 0.0, 3.0, 10.0, Color(Look.SOOT, 0.46), sp, sc, si, Vector2(1.5, 3.0))
			_strip(r, -0.6, -0.5, 0.5, Color.WHITE, p, c, i, Vector2.ZERO, d.at.y)
		var n := sp.size()
		for k in range(0, d.corners.size(), 2):
			sp.append((Vector2(d.corners[k], d.corners[k + 1]) - d.at) * K + Vector2(2.5, 4.5))
			sc.append(under)
		for t: int in d.triangles:
			si.append(n + t)
		b.face = [p, c, i]
		b.dark = [sp, sc, si]
		out.append(b)
	return out

## Evening light from above: the plates are a little warmer and darker toward their feet.
static func _paint(y: float) -> Color:
	return Color(0.985, 0.962, 0.920).lerp(Color(0.905, 0.862, 0.790), clampf(1.0 + y / 700.0, 0.0, 1.0))

## A band along an edge: full from `a` to `b` pixels outside it, gone at `c`.
static func _strip(r: PackedVector2Array, a: float, b: float, c: float, col: Color, p: PackedVector2Array, cs: PackedColorArray, idx: PackedInt32Array, moved: Vector2, y0 := INF) -> void:
	var n := r.size()
	var at_i := p.size()
	for k in n:
		var e := (r[k] - r[(k + n - 1) % n]).normalized()
		var f := (r[(k + 1) % n] - r[k]).normalized()
		var m := Vector2(-e.y, e.x) + Vector2(-f.y, f.x)
		var o := m * minf(2.0 / maxf(m.length_squared(), 0.02), 1.6)
		var full := col if y0 == INF else _paint(r[k].y / K + y0)
		p.append_array([r[k] + o * a + moved, r[k] + o * b + moved, r[k] + o * c + moved])
		cs.append_array([full, full, Color(full, 0.0)])
	for k in n:
		var u := at_i + k * 3
		var v := at_i + ((k + 1) % n) * 3
		for s in 2:
			idx.append_array([u + s, u + s + 1, v + s + 1, u + s, v + s + 1, v + s])
