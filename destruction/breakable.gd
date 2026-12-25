class_name Breakable
extends Node3D
## A building (or a wall, a crane, a car) made live from a plan of the city's: it draws itself,
## stands, cracks, breaks in chunks, and falls when what carries it goes.
##
##   var b := Breakable.build(plan, parent)
##
## Words used here. A *part* is one entry of the plan (a column, a wall, one bay of floor). A
## *chunk* is a bit of a part once that part has been cut up. Everything is kept in "rest" space:
## where it was in the world when it was built. Whatever moves later moves by one transform per
## loose body, which the pieces' shader reads from a table (moving.gdshaderinc).
##
## What stands: a part stands while `need` of the parts it is `on` stand. On top of that each
## storey is weighed as one stiff block on its columns: the load of everything above is shared out
## by where the columns are, so losing one side overloads the next row, that gives way in turn,
## and the building goes over to that side.

enum {COLUMN, BEAM, SLAB, WALL, GLASS, CORE, STAIR, TRIM, PROP}
enum {WHOLE, CUT, LOOSE, GONE}

const SAFE := 1.9              ## A column takes this many times what it carries at the start.
const CHUNK_HP := 0.55         ## One chunk takes this much of the part's points.
const FALL_WAIT := 0.28        ## Seconds between losing its hold and coming down.
const TOUCH := 0.07            ## Parts this close hang together.
const GRID := 4.0
const GO_OVER := 3.0           ## The longest the far columns of a storey that gives way hold on (s).

## A part that has been cut up.
class Bits extends RefCounted:
	var p := 0
	var base := 0                               # its first row in the table of chunks
	var row := 0                                # its place among the cut pieces of its kind
	var where := PackedInt32Array()             # per chunk: the slot it moves with; -1 gone
	var hurt := PackedFloat32Array()
	var shape := PackedInt32Array()             # its shape on the storey's body, -1 = none
	var held := 0                               # chunks still in the building
	var alive := 0                              # chunks not gone for good
	var last_slot := PackedInt32Array()         # what each last moved with, for shrinking away
	var solid := true                           # the storey still uses the part's own boxes
	var links: Array[PackedInt32Array] = []     # per chunk: the parts it touches
	var holds: Array[PackedInt32Array] = []     # per chunk: the glass, trim and props on it
	var box: Array[AABB] = []                   # per chunk, as built
	var beside := {}                            # part -> the chunks of this one it touches

var plan: Object
var home_slot := 0                  ## 0 = stands on the ground; else moves with `frame`.
var frame: Node3D
var frame_inv := Transform3D.IDENTITY
var count := 0
var stands_kg := 0.0                ## What still stands.
var full_kg := 0.0
var span := AABB()                  ## The whole of it, as built.
var ground_y := 0.0                 ## The street under it.
var _spent := 0.0
var down := false
var came_down := -INF               ## When the last heavy block of it let go (Wreck.now).

var kind: Array[WreckPiece] = []
var rest: Array[Transform3D] = []
var role := PackedByteArray()
var level := PackedInt32Array()
var on: Array[PackedInt32Array] = []
var need := PackedInt32Array()
var ups: Array[PackedInt32Array] = []       # parts that rest on this one
var touch: Array[PackedInt32Array] = []     # structural parts it lies against
var hung: Array[PackedInt32Array] = []      # glass, trim and props that go with it
var tag: Array[StringName] = []
var state := PackedByteArray()
var stands := PackedByteArray()
var slot := PackedInt32Array()
var wear := PackedFloat32Array()
var sound := PackedFloat32Array()           # 1 = full strength, for what carries
var kg := PackedFloat32Array()
var box: Array[AABB] = []
var middle := PackedVector3Array()
var shape0 := PackedInt32Array()
var tint: Array[Color] = []
var bits := {}                              # part -> Bits
var torn := {}                              ## Whole parts that are drawn as torn: [missing chunks (a bit each), its row there].
var storeys: Array[BreakBody] = []
var storey_of := {}                         # level -> BreakBody

var _mm: Array[MultiMesh] = []
var _mi: Array[MultiMeshInstance3D] = []
var _shade: CityShade                       # what the sun sees of it: plain blocks
var _mm_buf: Array[PackedFloat32Array] = [] # what each of them was last given, 20 numbers a part
var _mm_new := PackedByteArray()            # 1 = changed since then
var _mm_of := PackedInt32Array()
var _at := PackedInt32Array()
var _redraw := false
var _grid := {}
var _marks := {}
var _nodes := {}                            # part -> nodes that go with it
var _levels := PackedInt32Array()
var _bear := {}                             # level -> parts that carry it
var _floor_cap := {}                        # level -> most one bay of that floor can carry (kg)
var _cap := {}                              # part -> most it can carry (kg)
var _load := {}                             # part -> what it carries now (kg)
var _strain := {}                           # part -> seconds of too much weight
var _fuse := {}                             # part -> when it bursts
var _press := {}                            # part -> [when, times too much] from a loose block that lies on it
var _going := {}                            # storeys that gave way: what still stands there is weak
var _over := {}                             # storey -> what lies against something below its floor
var _under := {}                            # storey -> and what that is (both as in Debris.lost)
var _doubt := {}                            # part -> when to ask whether it still stands
var away := PackedInt32Array()              ## Not 0: it comes down in a moment (the number is its Fall's).
var _falls: Array[Fall] = []
var _told := {}                             # parts of which nothing is left, once those they carried know it
var _weigh_at := -1.0
var _line := false
var _full: Array[AABB] = []                 # per drawing: where its parts stand
var _met: Array[AABB] = []                  # per drawing: where its loose parts are (Wreck's census)
var _met_any := PackedByteArray()
var _wide := PackedByteArray()              # per drawing: 1 = some of its parts are loose
var _haste := 1.0

# ================================================================ building

static func build(a_plan: Object, parent: Node, a_frame: Node3D = null) -> Breakable:
	var b := Breakable.new()
	b.name = String(a_plan.get(&"id")) if a_plan.get(&"id") else "Breakable"
	b.plan = a_plan
	b.frame = a_frame
	b.top_level = true
	parent.add_child(b)
	b._make()
	return b

func _make() -> void:
	var place: Transform3D = plan.get(&"xf")
	if frame:
		frame_inv = frame.global_transform.affine_inverse()
		home_slot = Wreck.take_slot()
	var list: Array = plan.get(&"parts")
	count = list.size()
	role.resize(count); level.resize(count); need.resize(count); state.resize(count)
	stands.resize(count); stands.fill(1)
	slot.resize(count); slot.fill(home_slot)
	away.resize(count)
	wear.resize(count); sound.resize(count); sound.fill(1.0)
	kg.resize(count); shape0.resize(count); shape0.fill(-1)
	_mm_of.resize(count); _at.resize(count)
	var per_kind := {}
	for i in count:
		var part: Object = list[i]
		var k: WreckPiece = Wreck.piece(part.get(&"piece"), plan)
		kind.append(k)
		var xf: Transform3D = place * (part.get(&"xf") as Transform3D)
		rest.append(xf)
		role[i] = part.get(&"role")
		level[i] = part.get(&"level")
		on.append(PackedInt32Array(part.get(&"on")))
		need[i] = part.get(&"need")
		var tg: Variant = part.get(&"tag")
		tag.append(StringName(tg) if tg != null else &"")
		var tn: Variant = part.get(&"tint")
		tint.append(tn if tn != null else Color.WHITE)
		kg[i] = k.mass
		full_kg += k.mass
		box.append(xf * k.bounds)
		middle.append(box[i].get_center())
		ups.append(PackedInt32Array())
		touch.append(PackedInt32Array())
		hung.append(PackedInt32Array())
		if not per_kind.has(k):
			per_kind[k] = []
		(per_kind[k] as Array).append(i)
	stands_kg = full_kg
	_draw_all(per_kind)
	_solid_all()
	_find_touch()
	for i in count:
		_join(i)
	_find_seams()
	_find_bearing()
	Wreck.houses.append(self)
	Wreck.fresh = true
	var nd: Variant = plan.get(&"nodes")
	if nd:
		for e: Dictionary in nd:
			_hang_node(e)
	if frame:
		Wreck.set_slot(home_slot, frame.global_transform * frame_inv)

func _exit_tree() -> void:
	Wreck.forget(self)

## One draw call per kind of piece.
func _draw_all(per_kind: Dictionary) -> void:
	for k: WreckPiece in per_kind:
		var once := PackedInt32Array(per_kind[k])
		if k.mesh == null:
			for i in once:
				_mm_of[i] = -1
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = k.mesh
		mm.instance_count = once.size()
		var buf := PackedFloat32Array()
		buf.resize(once.size() * 20)
		var o := 0
		var full := AABB()
		for j in once.size():
			var i := once[j]
			var t := rest[i]
			buf[o] = t.basis.x.x; buf[o + 1] = t.basis.y.x; buf[o + 2] = t.basis.z.x; buf[o + 3] = t.origin.x
			buf[o + 4] = t.basis.x.y; buf[o + 5] = t.basis.y.y; buf[o + 6] = t.basis.z.y; buf[o + 7] = t.origin.y
			buf[o + 8] = t.basis.x.z; buf[o + 9] = t.basis.y.z; buf[o + 10] = t.basis.z.z; buf[o + 11] = t.origin.z
			var c := tint[i]
			buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a
			buf[o + 16] = home_slot; buf[o + 17] = 0.0; buf[o + 18] = 0.0; buf[o + 19] = 0.0
			o += 20
			_mm_of[i] = _mm.size()
			_at[i] = j
			full = box[i] if j == 0 else full.merge(box[i])
		mm.custom_aabb = full.grow(0.5)
		mm.buffer = buf
		mm.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.top_level = true
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.custom_aabb = ChunkShade.EVERYWHERE if frame else full.grow(0.5)
		if k.seen > 0.0:
			mi.visibility_range_end = k.seen + full.size.length() * 0.5
		if k.stuff == &"glass" or not k.casts:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mm.append(mm)
		_mm_buf.append(buf)
		_mm_new.append(0)
		_mi.append(mi)
		_full.append(full)
	var blocks: Array = []
	var panes := []
	var area := AABB()
	for i in count:
		blocks.append(kind[i].shade)
		panes.append(kind[i].panes)
		area = box[i] if i == 0 else area.merge(box[i])
	_shade = CityShade.of(rest, blocks, home_slot, ChunkShade.EVERYWHERE if frame else area.grow(0.5), panes)
	add_child(_shade)
	_mi.append(_shade)
	_full.append(area)
	_met.resize(_mi.size())
	_met_any.resize(_mi.size())
	_wide.resize(_mi.size())

func _solid_all() -> void:
	for i in count:
		if role[i] == TRIM or kind[i].box_rid.is_empty():
			continue
		var l := level[i]
		if not storey_of.has(l):
			var b: StaticBody3D = AnimatableBody3D.new() if frame else StaticBody3D.new()
			b.set_script(BreakBody)
			var bb := b as BreakBody
			bb.house = self
			bb.level = l
			bb.name = "storey_%d" % l
			bb.collision_layer = Layers.WORLD
			bb.collision_mask = 0
			bb.set_meta(&"surface", _surface_of_plan())
			bb.add_to_group(&"breakable")
			if frame:
				(b as AnimatableBody3D).sync_to_physics = false
			storey_of[l] = bb
			storeys.append(bb)
		var body: BreakBody = storey_of[l]
		var k := kind[i]
		for s in k.box_rid.size():
			var n := body.add(k.box_rid[s], rest[i] * k.box_xf[s], i * 64)
			if s == 0:
				shape0[i] = n
	for bb in storeys:
		add_child(bb)

func _surface_of_plan() -> StringName:
	return kind[0].surface if count > 0 else &"concrete"

func _structural(i: int) -> bool:
	return role[i] != GLASS and role[i] != TRIM and role[i] != PROP

func _find_touch() -> void:
	for i in count:
		var b := box[i]
		var a0 := Vector3i((b.position / GRID).floor())
		var a1 := Vector3i((b.end / GRID).floor())
		for x in range(a0.x, a1.x + 1):
			for y in range(a0.y, a1.y + 1):
				for z in range(a0.z, a1.z + 1):
					var key := Vector3i(x, y, z)
					if not _grid.has(key):
						_grid[key] = PackedInt32Array()
					var l: PackedInt32Array = _grid[key]
					l.append(i)
					_grid[key] = l
	for key: Vector3i in _grid:
		var l: PackedInt32Array = _grid[key]
		for x in l.size():
			var a := l[x]
			if not _structural(a):
				continue
			var ba := box[a].grow(TOUCH)
			for y in range(x + 1, l.size()):
				var c := l[y]
				if _structural(c) and not touch[a].has(c) and ba.intersects(box[c]):
					touch[a].append(c)
					touch[c].append(a)

## Who rests on whom, both ways. A column may also hang on to the floors round its foot: when the
## one below it goes, the frame carries it for a while.
func _join(i: int) -> void:
	if (role[i] == COLUMN or role[i] == CORE) and not on[i].is_empty():
		var foot := box[i].position.y
		for t in touch[i]:
			if role[t] == SLAB and absf(box[t].end.y - foot) < 0.6 and not on[i].has(t):
				on[i].append(t)
	for c in on[i]:
		if c >= 0 and c < count:
			ups[c].append(i)
			if not _structural(i):
				hung[c].append(i)
	need[i] = clampi(need[i], 0 if on[i].is_empty() else 1, maxi(on[i].size(), 0))

func _hang_node(e: Dictionary) -> void:
	var p: int = e.get("part", -1)
	var make: Variant = e.get("node")
	if p < 0 or p >= count or make == null:
		return
	var n: Node3D = (make as Callable).call() if make is Callable else make
	n.transform = (plan.get(&"xf") as Transform3D) * (e.get("xf", Transform3D.IDENTITY) as Transform3D)
	add_child(n)
	if not _nodes.has(p):
		_nodes[p] = []
	(_nodes[p] as Array).append(n)

# ================================================================ asking

## Is it still a part of this body? One that came off is there all the same, but it moves with another.
func still_there(e: int, body: Node) -> bool:
	var p := e >> 6
	var c := (e & 63) - 1
	if c < 0:
		if state[p] == CUT:
			return (bits[p] as Bits).solid and body is BreakBody
		return (state[p] == WHOLE or state[p] == LOOSE) and slot[p] == _slot_of(body)
	return state[p] == CUT and (bits[p] as Bits).where[c] == _slot_of(body)

func info(e: int) -> Dictionary:
	var p := e >> 6
	var hp01 := clampf(1.0 - wear[p] / kind[p].hp, 0.0, 1.0)
	if state[p] == CUT:
		var b: Bits = bits[p]
		var worst := 0.0
		for h in b.hurt:
			worst = maxf(worst, h)
		hp01 = clampf(1.0 - worst / (kind[p].hp * CHUNK_HP), 0.0, 1.0)
	return {"part": p, "role": role[p], "stuff": kind[p].stuff, "hp01": hp01, "carries": _load.get(p, 0.0),
		"at": box[p].get_center(), "tag": tag[p], "level": level[p]}

func _home() -> Transform3D:
	return frame.global_transform * frame_inv if frame else Transform3D.IDENTITY

func _where_is(body: Node) -> Transform3D:
	return (body as Debris).at_rest() if body is Debris else _home()

func _slot_of(body: Node) -> int:
	return (body as Debris).slot if body is Debris else home_slot

## Parts near a point in rest space, whatever they hang on.
func near(at: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a0 := Vector3i(((at - Vector3.ONE * r) / GRID).floor())
	var a1 := Vector3i(((at + Vector3.ONE * r) / GRID).floor())
	var r2 := r * r
	for x in range(a0.x, a1.x + 1):
		for y in range(a0.y, a1.y + 1):
			for z in range(a0.z, a1.z + 1):
				var l: Variant = _grid.get(Vector3i(x, y, z))
				if l == null:
					continue
				for i: int in l as PackedInt32Array:
					if state[i] != GONE and not out.has(i):
						var b := box[i]
						if at.distance_squared_to(at.clamp(b.position, b.end)) <= r2:
							out.append(i)
	return out

## Does something that carries, in the loose body `s`, come within `r` of a point in rest space?
func carries_near(at: Vector3, r: float, s: int) -> bool:
	var a0 := Vector3i(((at - Vector3.ONE * r) / GRID).floor())
	var a1 := Vector3i(((at + Vector3.ONE * r) / GRID).floor())
	var r2 := r * r
	for x in range(a0.x, a1.x + 1):
		for y in range(a0.y, a1.y + 1):
			for z in range(a0.z, a1.z + 1):
				var l: Variant = _grid.get(Vector3i(x, y, z))
				if l == null:
					continue
				for i: int in l as PackedInt32Array:
					if slot[i] == s and state[i] == LOOSE and _structural(i):
						var b := box[i]
						if at.distance_squared_to(at.clamp(b.position, b.end)) <= r2:
							return true
	return false

# ================================================================ blows

## How far a blow reaches when it does not say.
static func reach_of(amount: float) -> float:
	return 0.5 + 0.72 * sqrt(maxf(amount, 0.0) / 100.0)

## Answers how much of the blow it took to break what broke: the rest is still in whatever hit it.
func take_hit(h: Hit, body: Node) -> float:
	var m := _where_is(body)
	var inv := m.affine_inverse()
	var r := h.radius if h.radius > 0.05 else reach_of(h.amount)
	var at := inv * h.at
	var dir := inv.basis * (h.dir if h.dir != Vector3.ZERO else Vector3.DOWN)
	var hot := -1
	if h.shape >= 0:
		var el: PackedInt32Array = body.get(&"el")
		if h.shape < el.size():
			hot = el[h.shape] >> 6
	_spent = 0.0
	var broke := strike(at, dir, h.amount, r, body, hot, h.radius > 0.05)
	h.broke = h.broke or broke > 0
	if body is Debris and h.push > 0.0 and is_instance_valid(body) and (body as Debris).house == self:
		(body as Debris).back()
		Phys.push(body, h.dir * h.push, h.at)
	return minf(_spent, h.amount)

## A blow at a point in rest space on whatever hangs on `body`. Answers how much came off.
## A round blow (`burst`) throws outward from the point; the others throw along `dir`.
func strike(at: Vector3, dir: Vector3, amount: float, r: float, body: Node, hot := -1, burst := false, only := false) -> int:
	if amount <= 0.0:
		return 0
	var s := _slot_of(body)
	var hits := 0
	var lost := PackedInt32Array()
	var push := clampf(2.0 + amount / 22.0, 2.0, 15.0)
	var found := PackedInt32Array([hot]) if only else near(at, r)
	if hot >= 0 and not found.has(hot):
		found.append(hot)
	var loose: Debris = body as Debris
	var freed: Array[PackedInt32Array] = []
	for p in found:
		if state[p] == GONE:
			continue
		if state[p] != CUT and slot[p] != s:
			continue
		if loose == null and state[p] == LOOSE:
			continue
		var k := kind[p]
		if k.n == 1:
			var b := box[p]
			var d := at.distance_to(at.clamp(b.position, b.end))
			if d >= r:
				continue
			var a := amount * (1.0 - pow(d / r, 1.5))
			if _hurt_single(p, a, at, dir, push, loose, burst):
				hits += 1
				_spent += k.hp
				if _structural(p) and loose == null:
					lost.append(p)
			continue
		var list := _hurt_chunks(p, at, amount, r, s)
		if not list.is_empty():
			hits += list.size()
			for e in list:
				_spent += k.hp * k.share[e & 63]
			freed.append(list)
			if loose == null:
				lost.append(p)
	for list in freed:
		_free(list, at, dir, push, body, burst, amount)
	if loose and hits > 0:
		_come_apart(loose)
	elif not lost.is_empty():
		_after(lost)
	return hits

## Wears down the chunks of one part. Answers the ones that break (as part * 64 + chunk).
func _hurt_chunks(p: int, at: Vector3, amount: float, r: float, s: int) -> PackedInt32Array:
	var k := kind[p]
	var hp := k.hp * CHUNK_HP
	var q := rest[p].affine_inverse() * at
	var out := PackedInt32Array()
	var bt: Bits = bits.get(p)
	var worst := 0.0
	var little := 0.0
	# In a falling block nobody sees a crack: only what breaks a good part of a piece is worth
	# cutting it up. Otherwise the block ends as thousands of chunks that all have to be moved.
	var least := 0.12
	if state[p] == LOOSE:
		var d := Wreck.body_in(s)
		if d and d.kg > Wreck.HEAVY:
			least = 0.6
	for c in k.n:
		if bt and bt.where[c] != s:
			continue
		var h := k.half[c]
		var v := (q - k.mid[c]).abs() - h
		var far := Vector3(maxf(v.x, 0.0), maxf(v.y, 0.0), maxf(v.z, 0.0)).length()
		if far >= r:
			continue
		var a := amount * (1.0 - pow(far / r, 1.5))
		if bt == null:
			# Little blows add up on the whole part until it is worth cutting.
			if a + wear[p] < hp * least:
				little = maxf(little, a)
				continue
			bt = _cut(p)
			if bt == null:
				return out
			a += wear[p]
			wear[p] = 0.0
			if bt.where[c] != s:
				continue                      # It was torn off without this one.
		bt.hurt[c] += a
		var x := bt.hurt[c] / hp
		worst = maxf(worst, x)
		if x >= 1.0:
			out.append(p * 64 + c)
		else:
			Wreck.set_chunk(bt.base + c, s, 0.0, x, 0.0)
	if bt == null:
		wear[p] += little
	if worst > 0.12 and out.is_empty():
		var w := _where_is_slot(s) * at
		Fx.play(&"crack", w, clampf(worst, 0.2, 1.0))
		Wreck.cracked.emit(w, self, 1.0 - worst)
	return out

func _where_is_slot(s: int) -> Transform3D:
	if s == home_slot:
		return _home()
	var d := Wreck.body_in(s)
	return d.at_rest() if d else Transform3D.IDENTITY

## Something in one piece: glass, steel, trim, furniture.
func _hurt_single(p: int, a: float, at: Vector3, dir: Vector3, push: float, loose: Debris, burst: bool) -> bool:
	wear[p] += a
	var hp := kind[p].hp
	if role[p] == PROP:
		hp = minf(hp, 12.0)
	if wear[p] < hp:
		return false
	match role[p]:
		GLASS:
			shatter(p)
		TRIM:
			_vanish(p, true)
		_:
			var away := (box[p].get_center() - at).normalized() if burst else dir
			var v := (away + Vector3.UP * 0.25).normalized() * push * clampf(300.0 / kg[p], 0.15, 1.0)
			if loose:
				if loose.count() > 1:
					_split_off(loose, PackedInt32Array([p]), PackedInt32Array(), v)
				else:
					return false
			else:
				_let_go(PackedInt32Array([p]), PackedInt32Array(), v, Vector3.ZERO)
	return true

## Glass goes to splinters at once.
func shatter(p: int) -> void:
	if state[p] == GONE:
		return
	var m := _where_is_slot(slot[p])
	var at := m * box[p].get_center()
	Fx.play(&"glass_break", at, clampf(box[p].size.length() / 5.0, 0.3, 2.0), (m.basis * _thin(p)))
	Wreck.broke.emit(at, GLASS, &"glass", box[p].size.length(), self)
	_vanish(p, false)

func _thin(p: int) -> Vector3:
	var s := kind[p].bounds.size
	return (rest[p].basis[s.min_axis_index()] as Vector3).normalized()

## Takes a part away for good.
func _vanish(p: int, puff: bool) -> void:
	if state[p] == GONE:
		return
	if puff:
		var m := _where_is_slot(slot[p])
		Fx.play(&"trim_break", m * box[p].get_center(), clampf(box[p].size.length() / 5.0, 0.1, 1.0))
	if state[p] == LOOSE:
		var d := Wreck.body_in(slot[p])
		if d and d.house == self:
			var i := d.parts.find(p)
			if i >= 0:
				d.parts.remove_at(i)
			d.open()
			d.drop(p * 64)
			d.close()
	else:
		_unsolid(p)
	_set_gone(p)

func _set_gone(p: int) -> void:
	if state[p] == WHOLE:
		stands_kg -= kg[p]
	state[p] = GONE
	stands[p] = 0
	_show(p, 0, 2)
	_drop_nodes(p)
	for t in hung[p]:
		if state[t] == WHOLE and (role[t] == GLASS or role[t] == TRIM):
			if role[t] == GLASS:
				shatter(t)
			else:
				_vanish(t, false)

func _drop_nodes(p: int) -> void:
	if _nodes.has(p):
		for n: Node in _nodes[p]:
			if is_instance_valid(n):
				n.queue_free()
		_nodes.erase(p)

## Takes a standing part's shapes out of its storey. It is still seen.
func _unsolid(p: int) -> void:
	var body: BreakBody = storey_of.get(level[p])
	if body == null:
		return
	body.open()
	if shape0[p] >= 0:
		for s in kind[p].box_rid.size():
			body.off(shape0[p] + s)
		shape0[p] = -1
	var b: Bits = bits.get(p)
	if b:
		b.solid = false
		for c in b.shape.size():
			if b.shape[c] >= 0:
				body.off(b.shape[c])
				b.shape[c] = -1
	body.close()

## Tells the drawing what a whole part does: which body it moves with, and whether it is drawn.
## Only noted here, and handed over once a picture. Never by `MultiMesh.set_instance_*`: after
## `buffer` was set, the first of those reads everything back from the graphics card and waits
## until the card has finished every picture on its way. A house has 20 to 40 of them, so the
## first big hole used to stop the game for half a second.
func _show(p: int, s: int, mode: int, crack := 0.0, shaking := 0.0) -> void:
	var m := _mm_of[p]
	var drawn := mode
	var sun := float(mode)
	if torn.has(p):
		var t: Array = torn[p]
		if mode == 0:
			Wreck.show_torn(kind[p], t[1], Wreck.pattern(kind[p], t[0])[0], s, shaking)
			drawn = 2
			sun = 0.25
		else:
			Wreck.drop_torn(kind[p], t[1])
			torn.erase(p)
	if m >= 0:
		var o := _at[p] * 20 + 16
		var buf := _mm_buf[m]
		buf[o] = s
		buf[o + 1] = drawn
		buf[o + 2] = crack
		buf[o + 3] = shaking
		_mm_buf[m] = buf
		_mm_new[m] = 1
	_shade.show_part(p, s, sun, crack, shaking)
	if not _redraw:
		_redraw = true
		Wreck.redraw.append(self)

# ---------------------------------------------------------------- torn off

static var _bites := {}                     # [both kinds, where the other one lies] -> chunks (a bit each)
static var _luck := PackedInt64Array()

## The chunks of `p` that lie where it hangs together with `q`.
func _bite(p: int, q: int) -> int:
	var k := kind[p]
	var inv := rest[p].affine_inverse()
	var at := (inv * middle[q] * 8.0).round()
	var key := Vector4i(k.no * 65536 + kind[q].no, int(at.x), int(at.y), int(at.z))
	if _bites.has(key):
		return _bites[key]
	var other := (inv * box[q]).grow(0.25)
	var got := 0
	var b := k.bounds
	for c in k.n:
		var lo := k.mid[c] - k.half[c]
		var hi := k.mid[c] + k.half[c]
		if not other.intersects(AABB(lo, hi - lo)):
			continue
		if role[p] == SLAB and role[q] != COLUMN:
			# Its corners lie on the columns, which are still there.
			var sides := 0
			for a in 3:
				if b.size[a] > 1.6 and (lo[a] < b.position[a] + 0.15 or hi[a] > b.end[a] - 0.15):
					sides += 1
			if sides > 1:
				continue
		got |= 1 << c
	_bites[key] = got
	return got

## `p` hung together with `q`, and only one of the two goes: it is torn off there.
func _tear(p: int, q: int) -> void:
	var k := kind[p]
	if k.n < 4 or _mm_of[p] < 0:
		return
	var gone := _bite(p, q)
	if role[p] != COLUMN:
		if _luck.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for i in 16:
				var l := 0
				for c in WreckPiece.MAX_CHUNKS:
					if rng.randf() < 0.55:
						l |= 1 << c
				_luck.append(l)
		gone &= _luck[(p * 5 + q) & 15]
	var had := 0
	var t: Array = torn.get(p, [])
	if not t.is_empty():
		had = t[0]
	if gone & ~had == 0:
		return
	var pat := Wreck.pattern(k, gone | had)
	if pat.is_empty() or pat[1] == had:
		return
	var s := int(_mm_buf[_mm_of[p]][_at[p] * 20 + 16])        # What it is drawn with now.
	if t.is_empty():
		var row := Wreck.add_torn(self, p, pat[0], s)
		if row < 0:
			return
		torn[p] = [pat[1], row]
	else:
		t[0] = pat[1]
	_show(p, s, 0)
	_strip(p, int(pat[1]) & ~had)

## Glass and trim on chunks that are not there any more.
func _strip(p: int, gone: int) -> void:
	var k := kind[p]
	for t in hung[p]:
		if state[t] == GONE or (role[t] != GLASS and role[t] != TRIM):
			continue
		var tb := box[t].grow(0.05)
		for c in k.n:
			if (gone >> c) & 1 and tb.intersects(_chunk_box(p, c)):
				if role[t] == GLASS:
					shatter(t)
				else:
					_vanish(t, false)
				break

## `p` goes with everything that `goes` says 1 for. Where it hung together with anything else, both
## are torn off.
func tear_off(p: int, goes: PackedByteArray) -> void:
	if state[p] != WHOLE and state[p] != LOOSE:
		return
	for q in touch[p]:
		if goes[q] == 1:
			continue
		_tear(p, q)
		if away[q] == 0 and (state[q] == LOOSE or (state[q] == WHOLE and _bare(q))):
			_tear(q, p)

## A standing part may lose something at its side: it does not carry anything with that.
func _bare(q: int) -> bool:
	if role[q] == SLAB or role[q] == STAIR or role[q] == BEAM:
		return true
	for u in ups[q]:
		if stands[u] and state[u] <= CUT and away[u] == 0:
			return false
	return true

## Drawn whole again: there are too many torn ones, and nobody sees this one.
func mend(p: int) -> void:
	var t: Array = torn[p]
	Wreck.drop_torn(kind[p], t[1])
	torn.erase(p)
	_show(p, int(_mm_buf[_mm_of[p]][_at[p] * 20 + 16]), 0)

## Once a picture, from Wreck: what changed goes to the card.
func hand_over() -> void:
	_redraw = false
	for m in _mm_new.size():
		if _mm_new[m] == 1:
			_mm_new[m] = 0
			_mm[m].buffer = _mm_buf[m]
	_shade.hand_over()

## Parts that come loose now: their drawings reach further from here on.
func _roam(whole: PackedInt32Array) -> void:
	if frame or whole.is_empty():
		return
	for p in whole:
		if _mm_of[p] >= 0:
			_widen(_mm_of[p])
	_widen(_mi.size() - 1)

func _widen(m: int) -> void:
	if _wide[m] == 0:
		_wide[m] = 1
		_mi[m].custom_aabb = _full[m].grow(Wreck.LEEWAY)

## Wreck's census came by a loose body: everything in it is somewhere in `area`.
func meet(d: Debris, area: AABB, at_once := false) -> void:
	var was: WreckPiece = null
	for e in d.bits:
		var k := kind[e >> 6]
		if k != was:
			was = k
			var s: Wreck.CutSet = Wreck._cut_sets[k]
			if at_once: s.take_in(area)
			else: s.meet(area)
	if d.parts.is_empty() or frame:
		return
	var last := -1
	for p in d.parts:
		var m := _mm_of[p]
		if m != last and m >= 0:
			last = m
			_meet(m, area, at_once)
	_meet(_mi.size() - 1, area, at_once)
	if not torn.is_empty():
		for p in d.parts:
			if torn.has(p):
				var s: Wreck.CutSet = Wreck._cut_sets[kind[p]]
				if at_once: s.take_in(area)
				else: s.meet(area)

func _meet(m: int, area: AABB, at_once: bool) -> void:
	_met[m] = _met[m].merge(area) if _met_any[m] else area
	_met_any[m] = 1
	if at_once and not _mi[m].custom_aabb.encloses(area):
		_mi[m].custom_aabb = _mi[m].custom_aabb.merge(area)

## The end of a round: how far the parts of each drawing lie, for the camera and the sun.
func fit() -> void:
	if frame:
		return
	for m in _mi.size():
		if _wide[m] == 0:
			continue
		var area := (_full[m].merge(_met[m]) if _met_any[m] else _full[m]).grow(Wreck.LEEWAY)
		_met_any[m] = 0
		if area != _mi[m].custom_aabb:
			_mi[m].custom_aabb = area

# ================================================================ cutting up

## Swaps a whole part for its chunks, all still in place. Null when the tables are full.
func _cut(p: int) -> Bits:
	var k := kind[p]
	if k.n < 2:
		return null
	var base := Wreck.take_chunks(k.n)
	if base < 0:
		return null
	var gone: int = torn[p][0] if torn.has(p) else 0       # Chunks it was torn off without.
	var b := Bits.new()
	b.p = p
	b.base = base
	b.row = Wreck.add_cut(k, rest[p], tint[p], base, home_slot > 0)
	var s := slot[p]
	b.where.resize(k.n); b.where.fill(s)
	b.hurt.resize(k.n)
	b.shape.resize(k.n); b.shape.fill(-1)
	b.last_slot.resize(k.n); b.last_slot.fill(s)
	b.alive = k.n
	for c in k.n:
		if (gone >> c) & 1:
			Wreck.set_chunk(base + c, s, -1.0, 0.0, 0.0)
			b.where[c] = -1
			b.alive -= 1
			if state[p] == WHOLE:
				stands_kg -= kg[p] * k.share[c]
		else:
			Wreck.set_chunk(base + c, s, 0.0, 0.0, 0.0)
	bits[p] = b
	_show(p, 0, 2)
	if state[p] == LOOSE:
		var d := Wreck.body_in(s)
		if d:
			var i := d.parts.find(p)
			if i >= 0:
				d.parts.remove_at(i)
			d.open()
			d.drop(p * 64)
			for c in k.n:
				if (gone >> c) & 1 == 0:
					d.bits.append(p * 64 + c)
					d.add(k.hull_rid[c], d.rest_inv * rest[p], p * 64 + c + 1)
			d.close()
			(Wreck._cut_sets[k] as Wreck.CutSet).take_in(Wreck.reach_of(d))
		b.solid = false
	else:
		b.held = b.alive
	state[p] = CUT
	return b

## What each chunk of a cut part lies against. Nothing in it changes while the game runs, so it is
## worked out once.
func _links(b: Bits) -> void:
	if not b.links.is_empty():
		return
	var p := b.p
	var k := kind[p]
	for c in k.n:
		b.links.append(PackedInt32Array())
		b.holds.append(PackedInt32Array())
		b.box.append(_chunk_box(p, c))
	for q in touch[p]:
		_link(b, q, b.links)
	for q in hung[p]:
		_link(b, q, b.holds)

func _link(b: Bits, q: int, to: Array[PackedInt32Array]) -> void:
	var g := box[q].grow(TOUCH + 0.03)
	var mine := PackedInt32Array()
	for c in b.box.size():
		if g.intersects(b.box[c]):
			to[c].append(q)
			mine.append(c)
	b.beside[q] = mine

func _chunk_box(p: int, c: int) -> AABB:
	var k := kind[p]
	return rest[p] * AABB(k.mid[c] - k.half[c], k.half[c] * 2.0)

## From the part's own boxes to one hull per chunk that is still in place.
func _unsolid_to_chunks(b: Bits) -> void:
	if not b.solid:
		return
	b.solid = false
	var p := b.p
	var k := kind[p]
	if shape0[p] >= 0:
		var body: BreakBody = storey_of[level[p]]
		body.open()
		for s in k.box_rid.size():
			body.off(shape0[p] + s)
		shape0[p] = -1
		for c in k.n:
			if b.where[c] == home_slot:
				b.shape[c] = body.add(k.hull_rid[c], rest[p], p * 64 + c + 1)
		body.close()

## Breaks the listed chunks (part * 64 + chunk, all of one part) out of what holds them.
func _free(list: PackedInt32Array, at: Vector3, dir: Vector3, push: float, body: Node, burst: bool, amount: float) -> void:
	var p := list[0] >> 6
	var k := kind[p]
	var b: Bits = bits[p]
	var m := _where_is(body)
	var standing := not (body is Debris)
	if standing:
		_unsolid_to_chunks(b)
		var st: BreakBody = storey_of.get(level[p])
		if st:
			st.open()
			for e in list:
				var c := e & 63
				if b.shape[c] >= 0:
					st.off(b.shape[c])
					b.shape[c] = -1
				b.where[c] = -1
				b.held -= 1
			st.close()
		stands_kg -= _kg_of(list)
		_shed(p, list, b)
	else:
		var d := body as Debris
		d.open()
		for e in list:
			d.drop(e + 1)
			var i := d.bits.find(e)
			if i >= 0:
				d.bits.remove_at(i)
			b.where[e & 63] = -1
		d.close()
	var mid := Vector3.ZERO
	for e in list:
		mid += rest[p] * k.mid[e & 63]
	mid /= list.size()
	var cue: StringName = [&"column_break", &"wall_break", &"floor_break", &"wall_break", &"glass_break", &"column_break", &"floor_break", &"trim_break", &"wall_break"][role[p]]
	Fx.play(cue, m * mid, clampf(0.35 + list.size() * 0.13, 0.4, 2.0), m.basis * dir)
	Wreck.broke.emit(m * mid, role[p], k.stuff, k.half[list[0] & 63].length() * 2.0, self)
	# Some come off in twos and threes, so the pieces are not all of a size.
	var left := {}
	for e in list:
		left[e & 63] = true
	var base_v := Vector3.ZERO
	var spin := Vector3.ZERO
	if body is Debris:
		base_v = (body as Debris).linear_velocity
		spin = (body as Debris).angular_velocity
	while not left.is_empty():
		var c: int = left.keys()[0]
		left.erase(c)
		var group := PackedInt32Array([p * 64 + c])
		if randf() < 0.4:
			for o in k.near[c]:
				if left.has(o) and group.size() < 3:
					left.erase(o)
					group.append(p * 64 + o)
		var from := rest[p] * k.mid[c]
		var away := (from - at)
		var out := away.normalized() if away.length() > 0.1 else dir
		var way := (out + Vector3.UP * 0.2) if burst else (dir * 1.0 + out * 0.45 + Vector3.UP * 0.12)
		var near01 := clampf(1.0 - away.length() / (reach_of(amount) * 2.0), 0.25, 1.0)
		var v := m.basis * (way.normalized() * push * near01 * randf_range(0.75, 1.2)) + base_v
		var w := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * push * 0.35 + spin
		Wreck.loosen(self, PackedInt32Array(), group, m, v, w)

func _kg_of(list: PackedInt32Array) -> float:
	var s := 0.0
	for e in list:
		s += kg[e >> 6] * kind[e >> 6].share[e & 63]
	return s

## Trim and glass on the chunks that broke off go too.
func _shed(p: int, list: PackedInt32Array, b: Bits) -> void:
	for t in hung[p]:
		if state[t] != WHOLE:
			continue
		var tb := box[t].grow(0.12)
		for e in list:
			if tb.intersects(_chunk_box(p, e & 63)):
				match role[t]:
					GLASS: shatter(t)
					TRIM: _vanish(t, true)
					_: _doubt[t] = Wreck.now + FALL_WAIT
				break

# ================================================================ what still stands

## After standing parts lost something: do they still stand, and what about those they carry?
func _after(lost: PackedInt32Array) -> void:
	var area := AABB()
	var first := true
	for p in lost:
		area = box[p] if first else area.merge(box[p])
		first = false
		if state[p] == CUT:
			_loose_groups(p)
		_judge(p)
		if not stands[p]:
			_ask_ups(p)
	_weigh_at = Wreck.now + 0.05
	area = _home() * area
	Wreck.wake(area.grow(1.5))
	Wreck.changed.emit(area)

## Works out how sound a part is and whether it still counts as standing for the rest.
func _judge(p: int) -> void:
	var was := stands[p]
	var good := state[p] == WHOLE or state[p] == CUT
	if state[p] == CUT:
		var b: Bits = bits[p]
		sound[p] = _soundness(p, b)
		var least := 0.3
		match role[p]:
			SLAB, BEAM, STAIR: least = 0.5
			WALL: least = 0.35
		good = b.held > 0 and sound[p] >= least
	if good:
		good = _carried(p)
	if was and not good:
		stands[p] = 0
		_ask_ups(p)

func _ask_ups(p: int) -> void:
	var t := Wreck.now + FALL_WAIT / _haste
	for u in ups[p]:
		if (state[u] == WHOLE or state[u] == CUT) and not _doubt.has(u):
			_doubt[u] = t * 1.0 + randf() * 0.12
	for u in touch[p]:
		if state[u] == CUT and not _doubt.has(u):
			_doubt[u] = t

## How many of its carriers stand.
func _carried(p: int) -> bool:
	if on[p].is_empty():
		return true
	var n := 0
	for c in on[p]:
		if stands[c]:
			n += 1
			if n >= need[p]:
				return true
	return false

## 0 to 1: for what stands upright, the weakest level of it; for the rest, how much is left.
func _soundness(p: int, b: Bits) -> float:
	var k := kind[p]
	if role[p] == COLUMN or role[p] == CORE or role[p] == WALL:
		var lo := k.bounds.position.y
		var h := k.bounds.size.y
		var worst := 1.0
		for i in 5:
			var y := lo + h * (0.1 + 0.2 * i)
			var have := 0.0
			var all := 0.0
			for c in k.n:
				if absf(k.mid[c].y - y) <= k.half[c].y:
					var a := k.half[c].x * k.half[c].z
					all += a
					if b.where[c] == home_slot:
						have += a * (1.0 - 0.45 * clampf(b.hurt[c] / (k.hp * CHUNK_HP), 0.0, 1.0))
			if all > 0.0:
				worst = minf(worst, have / all)
		return worst
	var s := 0.0
	for c in k.n:
		if b.where[c] == home_slot:
			s += k.share[c]
	return s

## Chunks of a standing part that no longer hang on to anything come down.
func _loose_groups(p: int) -> void:
	var b: Bits = bits[p]
	if b.held <= 0:
		_finish_part(p)
		return
	if away[p] != 0:
		return                                # It goes with its block in a moment, all of it.
	_links(b)
	var k := kind[p]
	var seen := {}
	for c0 in k.n:
		if b.where[c0] != home_slot or seen.has(c0):
			continue
		var group := PackedInt32Array([c0])
		seen[c0] = true
		var i := 0
		var share := 0.0
		var held := false
		var weak := false
		while i < group.size():
			var c := group[i]
			i += 1
			share += k.share[c]
			for o in k.near[c]:
				if b.where[o] == home_slot and not seen.has(o):
					seen[o] = true
					group.append(o)
			if on[p].is_empty() and _chunk_box(p, c).position.y <= box[p].position.y + 0.1:
				held = true
			if not held:
				for q in b.links[c]:
					if not stands[q] or state[q] == LOOSE or state[q] == GONE:
						continue
					if role[p] == COLUMN or role[p] == CORE:
						if box[q].get_center().y < _chunk_box(p, c).get_center().y:
							held = true
						else:
							weak = true
					elif on[p].has(q) or role[p] == WALL or role[p] == STAIR:
						held = true
					else:
						weak = true
		if held or (weak and share <= 0.36):
			continue
		var list := PackedInt32Array()
		for c in group:
			list.append(p * 64 + c)
		_let_go(PackedInt32Array(), list, Vector3.ZERO, Vector3.ZERO)
	if b.held <= 0:
		_finish_part(p)

func _finish_part(p: int) -> void:
	stands[p] = 0
	_drop_nodes(p)
	for t in hung[p]:
		if state[t] == WHOLE and not _doubt.has(t):
			_doubt[t] = Wreck.now + randf() * 0.1

## Everything that was asked about and is due. Whatever is not carried any more comes down, with
## all that rests on it.
func _ask() -> void:
	var due := PackedInt32Array()
	for p: int in _doubt:
		if _doubt[p] <= Wreck.now:
			due.append(p)
	if due.is_empty():
		return
	var fall := {}
	var queue := PackedInt32Array()
	for p in due:
		_doubt.erase(p)
		if state[p] > CUT or away[p] != 0:
			continue
		if state[p] == CUT:
			_loose_groups(p)
			if state[p] == CUT and (bits[p] as Bits).held <= 0:
				if not _told.has(p):         # Once: two of them side by side would ask each other for ever.
					_told[p] = true
					_ask_ups(p)
				continue
		if not _carried(p):
			fall[p] = true
			queue.append(p)
	var i := 0
	while i < queue.size():
		var p := queue[i]
		i += 1
		stands[p] = 0
		for u in ups[p]:
			if not fall.has(u) and state[u] <= CUT and away[u] == 0 and not _carried(u):
				fall[u] = true
				queue.append(u)
		for u in touch[p]:
			if state[u] == CUT and away[u] == 0 and not fall.has(u) and not _doubt.has(u):
				_doubt[u] = Wreck.now + 0.05
	if queue.is_empty():
		return
	_comes_down(Fall.new(self, queue, true))
	_weigh_at = Wreck.now + 0.05

## A few parts go at once. Many are made ready to go, and that takes some ticks.
func _comes_down(f: Fall, at_once := false) -> void:
	if at_once or f.count() < Fall.TOGETHER:
		f.at_once()
	else:
		_falls.append(f)

## For Fall: goes round the next `n` parts of a group that comes down and adds to it what hangs
## together with them. `no`: what `away` says of those that nobody has gone round to. Answers how
## far it got.
func _gather(queue: PackedInt32Array, i: int, n: int, no: int) -> int:
	var stop := i + n
	while i < stop and i < queue.size():
		var p := queue[i]
		i += 1
		for q in touch[p]:
			if away[q] == no:
				away[q] = no + 1
				queue.append(q)
		for q in on[p]:
			if away[q] == no:
				away[q] = no + 1
				queue.append(q)
		for q in hung[p]:
			if away[q] == no or (away[q] == 0 and state[q] == WHOLE):
				away[q] = no + 1
				stands[q] = 0
				queue.append(q)
	return i

## For NewBlock.let_go: whatever of the block is still in its place goes over to its body. Answers
## what is not there any more, as elements (see Debris.el).
func _change_over(b: NewBlock) -> PackedInt32Array:
	var out := PackedInt32Array()
	var d := b.d
	var s := d.slot
	var whole := PackedInt32Array()
	var loose := PackedInt32Array()
	if b.from:
		var old := b.from.slot
		for p in b.whole:
			if state[p] == LOOSE and slot[p] == old:
				whole.append(p)
			else:
				out.append(p * 64)
		for e in b.loose:
			if state[e >> 6] == CUT and (bits[e >> 6] as Bits).where[e & 63] == old:
				loose.append(e)
			else:
				out.append(e + 1)
		_take_out(b.from, whole, loose)
		for p in whole:
			slot[p] = s
		for e in loose:
			var bt: Bits = bits[e >> 6]
			bt.where[e & 63] = s
			bt.last_slot[e & 63] = s
		d.parts = whole
		d.bits = loose
		for e in out:
			b.kg -= kg[e >> 6] * (1.0 if (e & 63) == 0 else kind[e >> 6].share[(e & 63) - 1])
		return out
	var weight := 0.0
	var opened := {}
	var body: BreakBody = null
	for p in b.whole:
		away[p] = 0
		if state[p] != WHOLE:
			out.append(p * 64)
			b.kg -= kg[p]
			if state[p] == CUT:
				_doubt[p] = Wreck.now         # What is left of it has nothing to hold on to.
			continue
		whole.append(p)
		state[p] = LOOSE
		slot[p] = s
		weight += kg[p]
		if shape0[p] >= 0:
			if body == null or body.level != level[p]:
				body = storey_of[level[p]]
				if not opened.has(body):
					opened[body] = true
					body.open()
			for i in kind[p].box_rid.size():
				body.off(shape0[p] + i)
			shape0[p] = -1
	for p in b.cut:
		away[p] = 0
	for e in b.loose:
		var p := e >> 6
		var c := e & 63
		var bt: Bits = bits.get(p)
		if state[p] != CUT or bt == null or bt.where[c] != home_slot:
			out.append(e + 1)
			b.kg -= kg[p] * kind[p].share[c]
			continue
		loose.append(e)
		weight += kg[p] * kind[p].share[c]
		body = storey_of.get(level[p])
		if body and (bt.solid or bt.shape[c] >= 0) and not opened.has(body):
			opened[body] = true
			body.open()
		if bt.solid:
			bt.solid = false
			if shape0[p] >= 0:
				for i in kind[p].box_rid.size():
					body.off(shape0[p] + i)
				shape0[p] = -1
		if bt.shape[c] >= 0:
			body.off(bt.shape[c])
			bt.shape[c] = -1
		bt.where[c] = s
		bt.last_slot[c] = s
		bt.held -= 1
	for o: BreakBody in opened:
		o.close()
	d.parts = whole
	d.bits = loose
	_gone_from_here(weight, _home() * b.middle)
	return out

## So much weight has left the building.
func _gone_from_here(weight: float, at: Vector3) -> void:
	stands_kg -= weight
	if weight > Wreck.HEAVY:
		came_down = Wreck.now
	if weight > 1500.0:
		Wreck.let_go.emit(self, at, weight)
	if not down and stands_kg < full_kg * 0.35:
		down = true
		Wreck.building_down.emit(self)

## 0 while it comes down, 1 from five seconds after the last heavy block of it let go.
func fallen_for() -> float:
	return clampf((Wreck.now - came_down - 3.0) * 0.5, 0.0, 1.0)

## Nothing of what was about to come down does so by itself any more.
func stop_falls(gone := false) -> void:
	for f in _falls:
		f.cancel(gone)
	_falls.clear()

## The side a big slice of a building goes over to when it comes down: away from what still stands
## next to it. Zero for a piece of floor, which just drops.
func _peel_way(whole: PackedInt32Array) -> Vector3:
	if whole.size() < 10:
		return Vector3.ZERO
	var weight := 0.0
	var at := AABB()
	var slabs := 0
	var mid := Vector3.ZERO
	var floors := {}
	for p in whole:
		weight += kg[p]
		mid += middle[p] * kg[p]
		if role[p] == SLAB:
			at = box[p] if slabs == 0 else at.merge(box[p])
			slabs += 1
			floors[level[p]] = true
	if weight < Wreck.HEAVY or floors.size() < 2:
		return Vector3.ZERO
	mid /= weight
	var by := Vector3.ZERO
	var n := 0
	for p in whole:
		for q in touch[p]:
			if stands[q] and state[q] <= CUT and box[q].end.y > at.position.y + 1.0:   # What goes along does not stand any more.
				by += middle[q]
				n += 1
	var way := mid - by / n if n > 0 else mid - span.get_center()
	way.y = 0.0
	if way.length() < 0.2:
		way = Vector3.RIGHT if at.size.x < at.size.z else Vector3.BACK
	# Straight off the nearest side: a slice does not go over its own corner.
	if absf(way.x) * 0.6 > absf(way.z):
		way.z = 0.0
	elif absf(way.z) * 0.6 > absf(way.x):
		way.x = 0.0
	return way.normalized()

## Standing parts and chunks become one loose body.
func _let_go(whole: PackedInt32Array, loose: PackedInt32Array, v: Vector3, w: Vector3) -> Debris:
	_roam(whole)
	var by_level := {}
	var weight := 0.0
	for p in whole:
		if shape0[p] >= 0:
			var body: BreakBody = storey_of[level[p]]
			if not by_level.has(body):
				by_level[body] = true
				body.open()
			for s in kind[p].box_rid.size():
				body.off(shape0[p] + s)
			shape0[p] = -1
		stands[p] = 0
		weight += kg[p]
	for e in loose:
		var p := e >> 6
		var b: Bits = bits[p]
		_unsolid_to_chunks(b)
		var c := e & 63
		var body: BreakBody = storey_of.get(level[p])
		if b.shape[c] >= 0 and body:
			if not by_level.has(body):
				by_level[body] = true
				body.open()
			body.off(b.shape[c])
			b.shape[c] = -1
		b.where[c] = -1
		b.held -= 1
		if b.held <= 0:
			stands[p] = 0
	for body: BreakBody in by_level:
		body.close()
	weight += _kg_of(loose)
	var m := _home()
	var at := m * _middle(whole, loose)
	var d := Wreck.loosen(self, whole, loose, m, v, w)
	_gone_from_here(weight, at)
	return d

## What a part can take on top of it (kg) before it gives way.
func bears(p: int) -> float:
	if _cap.has(p):
		return maxf(_cap[p] * clampf(sound[p], 0.05, 1.0) * (0.4 if _going.has(level[p]) else 1.0), 4000.0)
	return kind[p].hp * 55.0

func weight_of(whole: PackedInt32Array, loose: PackedInt32Array) -> float:
	var w := _kg_of(loose)
	for p in whole:
		w += kg[p]
	return w

## More weight than a part can take (`over` times as much). What carries the building cracks from
## end to end and bursts; the rest is worn down where it is touched.
func press(p: int, at_world: Vector3, over: float, body: Node) -> void:
	if _fuse.has(p):
		return
	if _cap.has(p) and body is BreakBody:
		_press[p] = [Wreck.now, over]
		if not _strain.has(p):
			_strain[p] = 0.0
		return
	# Only what is touched: its neighbours lie under the block too, and have their own turn.
	var a := kind[p].hp * clampf(0.07 * over * over, 0.08, 0.7)
	strike(_where_is(body).affine_inverse() * at_world, Vector3.DOWN, a, 1.2, body, p, false, true)

## How a stiff block of `W` kg with its middle over (X, Z) lies on supports at these points: kg on
## each. load = stiffness * (a + b x + c z), with a, b, c from the balance of forces and moments.
static func share_out(at: PackedVector3Array, stiff: PackedFloat32Array, W: float, X: float, Z: float) -> PackedFloat32Array:
	var n := at.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var k0 := 0.0; var kx := 0.0; var kz := 0.0
	var even := stiff.is_empty()
	for i in n:
		var k := 1.0 if even else stiff[i]
		k0 += k; kx += k * at[i].x; kz += k * at[i].z
	if k0 <= 0.0:
		return out
	var cx := kx / k0
	var cz := kz / k0
	var xx := 0.0; var zz := 0.0; var xz := 0.0
	for i in n:
		var k := 1.0 if even else stiff[i]
		var x := at[i].x - cx
		var z := at[i].z - cz
		xx += k * x * x
		zz += k * z * z
		xz += k * x * z
	# A row of columns still has some width.
	xx += k0 * 0.3
	zz += k0 * 0.3
	var a := W / k0
	var ex := W * (X - cx)
	var ez := W * (Z - cz)
	var det := xx * zz - xz * xz
	var bx := (ex * zz - ez * xz) / det
	var bz := (ez * xx - ex * xz) / det
	for i in n:
		var k := 1.0 if even else stiff[i]
		out[i] = maxf(k * (a + bx * (at[i].x - cx) + bz * (at[i].z - cz)), 0.0)
	return out

## A floor's edge lies on the columns round it and is held down by those above. When only one of
## the two goes, the edge tears off there: the loose floor's box is a little smaller on that side.
## Answers what to put behind the box's own place.
func fit_loose(p: int) -> Transform3D:
	var k := kind[p]
	if k.box_rid.size() != 1 or not _structural(p):
		return Transform3D.IDENTITY
	var stays := false
	var mine := away[p]                      # in a block that is made ahead everything is still in its place
	for q in touch[p]:
		if state[q] <= CUT and (mine == 0 or away[q] != mine):
			stays = true
			break
	if not stays:
		return Transform3D.IDENTITY
	var t := rest[p] * k.box_xf[0]
	var inv := t.affine_inverse()
	var half := k.box_size[0] * 0.5
	var lo := -half
	var hi := half
	for q in touch[p]:
		if state[q] > CUT or (mine != 0 and away[q] == mine):
			continue
		var g := (inv * box[q]).grow(0.03)
		# The way out that costs least, never more than a metre.
		var best := 1.0
		var axis := -1
		var high := false
		for a in 3:
			var up := hi[a] - g.position[a]
			var dn := g.end[a] - lo[a]
			if up <= 0.0 or dn <= 0.0:
				axis = -1
				best = 0.0
				break
			if hi[a] - lo[a] < 1.6 and a != k.box_size[0].max_axis_index():
				continue
			if up < best:
				best = up; axis = a; high = true
			if dn < best:
				best = dn; axis = a; high = false
		if axis >= 0:
			if high: hi[axis] -= best
			else: lo[axis] += best
	if lo == -half and hi == half:
		return Transform3D.IDENTITY
	var size := (hi - lo) * 0.5
	return Transform3D(Basis.from_scale(size / half), (hi + lo) * 0.5)

func _middle(whole: PackedInt32Array, loose: PackedInt32Array) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0001
	for p in whole:
		s += box[p].get_center() * kg[p]
		m += kg[p]
	for e in loose:
		var w := kg[e >> 6] * kind[e >> 6].share[e & 63]
		s += rest[e >> 6] * kind[e >> 6].mid[e & 63] * w
		m += w
	return s / m

# ================================================================ weight

func _find_bearing() -> void:
	var levels := {}
	for i in count:
		levels[level[i]] = true
		var bears := role[i] == COLUMN or role[i] == CORE
		if role[i] == WALL:
			for u in ups[i]:
				if role[u] == SLAB or role[u] == BEAM or role[u] == COLUMN:
					bears = true
					break
		if bears:
			if not _bear.has(level[i]):
				_bear[level[i]] = PackedInt32Array()
			var l: PackedInt32Array = _bear[level[i]]
			l.append(i)
			_bear[level[i]] = l
	_levels = PackedInt32Array(levels.keys())
	_levels.sort()
	# A viaduct is no block: every pier has only its own spans.
	var floor_area := {}
	var all := AABB()
	for i in count:
		all = box[i] if i == 0 else all.merge(box[i])
		if role[i] == SLAB:
			floor_area[level[i]] = float(floor_area.get(level[i], 0.0)) + box[i].size.x * box[i].size.z
	span = all
	ground_y = all.position.y
	if not _levels.is_empty() and _bear.has(_levels[0]):
		ground_y = INF
		for p: int in _bear[_levels[0]]:
			ground_y = minf(ground_y, box[p].position.y)
	if not floor_area.is_empty() and (floor_area.values().max() as float) < all.size.x * all.size.z * 0.35:
		_line = true
	_weigh(true)
	var bays := {}
	for i in count:
		if role[i] == SLAB:
			bays[level[i]] = int(bays.get(level[i], 0)) + 1
	for L: int in bays:
		var sum := 0.0
		for p: int in _bear.get(L, PackedInt32Array()):
			sum += float(_cap.get(p, 0.0))
		_floor_cap[L] = sum * 1.3 / bays[L]

## Shares the load of everything above each storey out over what carries it. `first` sets the
## limits from the building as it was built.
func _weigh(first := false) -> void:
	var n := _levels.size()
	if n == 0 or _line:
		return
	# Mass and middle of what stands above each storey.
	var mass := PackedFloat32Array(); mass.resize(n + 1)
	var mx := PackedFloat32Array(); mx.resize(n + 1)
	var mz := PackedFloat32Array(); mz.resize(n + 1)
	var idx := {}
	for i in n:
		idx[_levels[i]] = i
	for p in count:
		if state[p] > CUT or away[p] != 0:
			continue
		var w := kg[p]
		if state[p] == CUT:
			w *= float((bits[p] as Bits).held) / kind[p].n
		var i: int = idx[level[p]]
		var c := middle[p]
		mass[i] += w
		mx[i] += w * c.x
		mz[i] += w * c.z
	for i in range(n - 1, -1, -1):
		mass[i] += mass[i + 1]
		mx[i] += mx[i + 1]
		mz[i] += mz[i + 1]
	for i in n:
		var L := _levels[i]
		var W := mass[i + 1]
		if not _bear.has(L) or W < 200.0:
			continue
		var list := PackedInt32Array()
		var at := PackedVector3Array()
		var stiff := PackedFloat32Array()
		for p: int in _bear[L]:
			if stands[p] and state[p] <= CUT:
				list.append(p)
				at.append(middle[p])
				stiff.append(_stiff(p))
		if list.is_empty():
			if not first:
				_drop_storey(L)
				return
			continue
		var load := share_out(at, stiff, W, mx[i + 1] / W, mz[i + 1] / W)
		if first:
			var even := 0.0
			for k in stiff:
				even += k
			for j in list.size():
				_load[list[j]] = load[j]
				_cap[list[j]] = maxf(load[j], stiff[j] * W / even * 0.5) * SAFE
			continue
		var over := 0.0
		var total := 0.0
		for j in list.size():
			var p := list[j]
			var N := load[j]
			_load[p] = N
			var cap: float = _cap.get(p, INF) * clampf(sound[p], 0.05, 1.0)
			total += cap
			var u := N / cap
			if u > 1.0:
				over += cap
				if not _strain.has(p):
					_strain[p] = 0.0
					var w := _home() * middle[p]
					Wreck.strained.emit(self, w, u)
					Fx.play(&"building_groan", w, clampf(W / 40000.0, 0.5, 6.0))
			elif _strain.has(p) and not _press.has(p):
				_strain.erase(p)
		if over > total * 0.55 or W > total:
			_drop_storey(L)
			return

func _stiff(p: int) -> float:
	return clampf(kind[p].hp / 300.0, 0.25, 4.0) * clampf(sound[p], 0.05, 1.0)

## The columns under too much weight crack, then give way one after the other, faster each time.
func _strained(dt: float) -> void:
	for p: int in _strain.keys():
		if state[p] > CUT or not stands[p]:
			_strain.erase(p)
			continue
		var cap: float = _cap.get(p, INF) * clampf(sound[p], 0.05, 1.0)
		var u: float = _load.get(p, 0.0) / cap
		if _press.has(p):
			if Wreck.now - _press[p][0] < 0.3:
				u = maxf(u, _press[p][1])
			else:
				_press.erase(p)
				if u <= 1.0:
					_strain.erase(p)
					continue
		_strain[p] += dt * clampf(0.45 + (u - 1.0) * 1.8, 0.4, 5.0) * _haste
		var t: float = _strain[p]
		var b: Bits = bits.get(p)
		if b == null and kind[p].n > 1:
			b = _cut(p)
		if b:
			for c in b.where.size():
				if b.where[c] == home_slot:
					Wreck.set_chunk(b.base + c, home_slot, 0.0, maxf(b.hurt[c] / (kind[p].hp * CHUNK_HP), t), 0.25 + t * 0.5)
		if randf() < dt * 3.0:
			Fx.play(&"crack", _home() * box[p].get_center(), 0.6)
		if t >= 1.0:
			_strain.erase(p)
			_press.erase(p)
			_haste = minf(_haste * 1.35, 4.0)
			crumble(p)

## A support crushed by the weight on it: some chunks fly, the rest is dust.
func crumble(p: int) -> void:
	if state[p] > CUT:
		return
	if kind[p].n < 2:
		_let_go(PackedInt32Array([p]), PackedInt32Array(), Vector3.ZERO, Vector3.ZERO)
		_judge(p)
		_ask_ups(p)
		return
	var b: Bits = bits.get(p)
	if b == null:
		b = _cut(p)
	if b == null:
		return
	var list := PackedInt32Array()
	for c in b.where.size():
		if b.where[c] == home_slot:
			list.append(p * 64 + c)
	if list.is_empty():
		return
	_free(list, box[p].get_center(), Vector3.UP * 0.2, 5.0, storey_of[level[p]], true, 120.0)
	_after(PackedInt32Array([p]))

## A storey can not hold any more: everything above it goes, in one body. It goes over to the side
## where the supports are missing: what still stands on that side bursts at once, the columns on
## the far side hold on a little longer and it turns round them, like a tree that is felled.
func _drop_storey(L: int) -> void:
	if _going.has(L):
		return
	_going[L] = true
	var fall := PackedInt32Array()
	var weight := 0.0
	var mid := Vector3.ZERO
	var at := AABB()
	var first := true
	for p in count:
		if state[p] <= CUT and level[p] > L and away[p] == 0:
			fall.append(p)
			weight += kg[p]
			mid += middle[p] * kg[p]
			at = box[p] if first else at.merge(box[p])
			first = false
	var left := PackedInt32Array()
	var foot := Vector3.ZERO
	for p: int in _bear.get(L, PackedInt32Array()):
		_strain.erase(p)
		_press.erase(p)
		if stands[p] and state[p] <= CUT:
			left.append(p)
			foot += middle[p]
	if fall.is_empty():
		return
	mid /= weight
	var way := Vector3.ZERO
	if not left.is_empty():
		way = mid - foot / left.size()
		way.y = 0.0
	if way.length() < 0.25:
		way = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	way = way.normalized()
	var lo := INF
	var hi := -INF
	for p in left:
		var k := middle[p].dot(way)
		lo = minf(lo, k)
		hi = maxf(hi, k)
	var hinge := PackedInt32Array()
	for p in left:
		var far := 1.0 - (middle[p].dot(way) - lo) / maxf(hi - lo, 0.1)     # 0 at the side it goes to
		if far > 0.7 and hi - lo > 4.0:
			hinge.append(p)
			_fuse[p] = Wreck.now + GO_OVER + randf() * 0.4      # topple.gd sets it off earlier
		else:
			_fuse[p] = Wreck.now + 0.03 + far * 0.55 + randf() * 0.1
	var m := _home()
	Fx.play(&"building_groan", m * at.get_center(), 10.0)
	Wreck.giving_way.emit(self, m * mid, weight)
	var foot_y := ground_y
	for p: int in _bear.get(L, PackedInt32Array()):
		foot_y = maxf(foot_y, box[p].position.y)
		break
	var f := Fall.new(self, fall, false)
	f.over(way, foot_y, hinge)
	_comes_down(f)

## The columns of a storey that is going, each at its moment.
func _burn() -> void:
	var n := 0
	for p: int in _fuse.keys():
		if state[p] > CUT:
			_fuse.erase(p)
			continue
		var left: float = _fuse[p] - Wreck.now
		if left <= 0.0:
			if n > 0 and not Wreck.may():
				continue
			n += 1
			_fuse.erase(p)
			crumble(p)
		elif left < 0.5 and kind[p].n > 1:
			var b: Bits = bits.get(p)
			if b == null:
				b = _cut(p)
			if b:
				for c in b.where.size():
					if b.where[c] == home_slot:
						Wreck.set_chunk(b.base + c, home_slot, 0.0, 1.0 - left, 0.8 - left)

# ================================================================ loose bodies

## After something came off a loose body: whatever no longer hangs together goes its own way. A
## small one is gone through at once. A big one is looked at when what is going to break off has
## done so, a little at a time (Wreck asks for it).
func _come_apart(d: Debris) -> void:
	if d.house != self:
		return
	if d.count() == 0:
		Wreck.retire(d)
	elif d.count() <= SMALL and Wreck.may():
		d.lost = d.take_lost()
		look_on(d, 1 << 30)
	elif d.torn == 0.0:
		d.torn = Wreck.now + (0.01 if d.count() <= SMALL else 0.12 if d.count() < 200 else 0.25)

const SMALL := 30

## Goes on with the search for what no longer hangs on to a loose block, at most `looks` pieces
## further, and lets that go when it is through. Answers how many pieces it took.
func look_on(d: Debris, looks: int) -> int:
	var from := Time.get_ticks_usec()
	if d.hang == null:
		d.torn = 0.0
		d.hang = Hang.new(self, d)
	var n := d.hang.go(looks)
	var off := Hang.NONE
	var through := d.hang.done
	if through:
		off = d.hang.came_off()
		if not d.lost.is_empty():
			d.lost.append_array(d.hang.mark())
		d.hang = null
	Freezes.took("hangs together?", from)
	if through:
		let_off(d, off)
	return n

## Lets go of the groups [parts, chunks] that hang on to nothing any more.
func let_off(d: Debris, off: Array[Array]) -> void:
	if not off.is_empty():
		var since := d.lost                  # went while the search was on: the next one starts there
		var again: Array[Debris] = []
		var m := d.at_rest()
		var v := d.linear_velocity
		var w := d.angular_velocity
		var com := d.global_position
		d.lost = PackedInt32Array()
		d.open()
		for g in off:
			var whole: PackedInt32Array = g[0]
			var loose: PackedInt32Array = g[1]
			_take_out(d, whole, loose)
			var c := m * _middle(whole, loose)
			var o := Wreck.loosen(self, whole, loose, m, v + w.cross(c - com), w)
			if o:
				o.sure = true
				if not since.is_empty():
					o.lost = since.duplicate()
					again.append(o)
		d.close()
		d.lost = since
		for o in again:
			_come_apart(o)
	Wreck.reweigh(d)

func _take_out(d: Debris, whole: PackedInt32Array, loose: PackedInt32Array) -> void:
	d.open()
	for p in whole:
		d.drop(p * 64)
		var i := d.parts.find(p)
		if i >= 0:
			d.parts.remove_at(i)
	for e in loose:
		d.drop(e + 1)
		var i := d.bits.find(e)
		if i >= 0:
			d.bits.remove_at(i)
	d.close()

func _split_off(d: Debris, whole: PackedInt32Array, loose: PackedInt32Array, extra: Vector3) -> void:
	var m := d.at_rest()
	var c := m * _middle(whole, loose)
	var v := d.linear_velocity + d.angular_velocity.cross(c - d.global_position)
	_take_out(d, whole, loose)
	Wreck.loosen(self, whole, loose, m, v + m.basis * extra, d.angular_velocity)

static var _nobody := PackedInt32Array()

## A block that was put together from parts that touch: only where chunks are missing from it can it
## be in two, so the first look at it need not go through all of it either.
func _known(d: Debris, cut_ones: PackedInt32Array) -> void:
	d.sure = true
	for p in cut_ones:
		d.lost.append(p * 64)
		var b: Bits = bits.get(p)
		if b == null:
			continue
		for c in b.where.size():
			if b.where[c] != d.slot:
				d.lost.append(p * 64 + c + 1)

## A loose block was cut in two between two storeys, `o` is what lay above. Both halves hung
## together with the other one, so each has to be looked at only where the other lay against it.
## `lost` and `sure`: what was known of the block before the cut.
func _halved(d: Debris, o: Debris, storey: int, lost: PackedInt32Array, sure: bool) -> void:
	d.sure = sure
	d.lost = lost + (_under.get(storey, _nobody) as PackedInt32Array)
	if o:
		o.sure = sure
		o.lost = lost + (_over.get(storey, _nobody) as PackedInt32Array)

## For each storey: what lies against each other across its floor, from above and from below.
## Below zero, because these were not lost themselves: something they lay against was.
func _find_seams() -> void:
	var over := {}
	var under := {}
	for p in count:
		for q in touch[p] + hung[p]:
			var up := q if level[q] > level[p] else p
			var low := p if up == q else q
			for l in range(level[low] + 1, level[up] + 1):
				if not over.has(l):
					over[l] = {}
					under[l] = {}
				over[l][-64 * (up + 1)] = true
				under[l][-64 * (low + 1)] = true
	for l: int in over:
		_over[l] = PackedInt32Array(over[l].keys())
		_under[l] = PackedInt32Array(under[l].keys())

## Sorts what the searches found into groups; what they did not get to belongs to the last one.
## The pieces of body `s` that lie against a piece. The piece itself may have left it already.
func _beside(e: int, s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var p := e >> 6
	var b: Bits = bits.get(p) if (e & 63) != 0 else null
	if b == null:
		for q in touch[p]:
			if state[q] == LOOSE:
				if slot[q] == s:
					out.append(q * 64)
			elif state[q] == CUT:
				_chunks_at(q, p, s, out)
		for q in hung[p]:
			if state[q] == LOOSE and slot[q] == s:
				out.append(q * 64)
		if not _structural(p):
			for q in on[p]:
				if state[q] == LOOSE:
					if slot[q] == s:
						out.append(q * 64)
				elif state[q] == CUT:
					_chunks_at(q, p, s, out)
		return out
	_links(b)
	var c := (e & 63) - 1
	for o in kind[p].near[c]:
		if b.where[o] == s:
			out.append(p * 64 + o + 1)
	for q in b.links[c]:
		if state[q] == LOOSE:
			if slot[q] == s:
				out.append(q * 64)
		elif state[q] == CUT:
			var its: Bits = bits[q]
			_links(its)
			var mine := b.box[c].grow(TOUCH)
			for o: int in its.beside.get(p, _nobody):
				if its.where[o] == s and mine.intersects(its.box[o]):
					out.append(q * 64 + o + 1)
	for q in b.holds[c]:
		if state[q] == LOOSE and slot[q] == s:
			out.append(q * 64)
	return out

func _chunks_at(q: int, p: int, s: int, out: PackedInt32Array) -> void:
	var b: Bits = bits[q]
	_links(b)
	for o: int in b.beside.get(p, _nobody):
		if b.where[o] == s:
			out.append(q * 64 + o + 1)

# ================================================================ the Resonator, the grapple

## Shakes the part at a point until it gives way.
func shake_at(at_world: Vector3, power: float, dt: float, body: Node) -> void:
	var m := _where_is(body)
	var at := m.affine_inverse() * at_world
	var s := _slot_of(body)
	var best := -1
	var best_d := 1.2
	for p in near(at, 1.2):
		if role[p] == TRIM or (state[p] != CUT and slot[p] != s):
			continue
		var b := box[p]
		var d := at.distance_to(at.clamp(b.position, b.end)) + (0.3 if role[p] == GLASS or role[p] == PROP else 0.0)
		if d < best_d:
			best_d = d
			best = p
	if best < 0:
		return
	var p := best
	var k := kind[p]
	if k.n < 2:
		wear[p] += k.hp * dt * power / 1.2
		_show(p, slot[p], 0, clampf(wear[p] / k.hp, 0.0, 1.0), power)
		if wear[p] >= k.hp:
			strike(at, Vector3.DOWN, k.hp, 0.6, body, p)
		return
	var bt: Bits = bits.get(p)
	if bt == null:
		bt = _cut(p)
	if bt == null:
		return
	var time := clampf(1.1 + k.hp / 210.0, 1.2, 5.0)
	var hp := k.hp * CHUNK_HP
	var out := PackedInt32Array()
	var worst := 0.0
	for c in k.n:
		if bt.where[c] != s:
			continue
		bt.hurt[c] += hp * dt * power / time * (0.85 + 0.3 * fmod(c * 0.618, 1.0))
		var x := bt.hurt[c] / hp
		worst = maxf(worst, x)
		Wreck.set_chunk(bt.base + c, s, 0.0, x, power * (0.4 + 0.6 * x))
	if randf() < dt * 5.0 * power:
		Fx.play(&"dust_fall", m * box[p].get_center(), 0.4 + worst)
	if worst >= 1.0:
		for c in k.n:
			if bt.where[c] == s:
				out.append(p * 64 + c)
		if out.is_empty():
			return
		_free(out, box[p].get_center(), Vector3.DOWN, 3.5, body, true, 100.0)
		if body is Debris:
			_come_apart(body)
		else:
			_after(PackedInt32Array([p]))

## Does the part hang loose at this point already: cracked there, or only standing on the floor?
## The hook asks: it takes such a piece along, while a sound wall carries whoever hangs on it.
func loose_at(at_world: Vector3, body: Node) -> bool:
	var at := _where_is(body).affine_inverse() * at_world
	var s := _slot_of(body)
	var p := -1
	var best := 1.0
	for i in near(at, 1.0):
		if role[i] == TRIM or (state[i] != CUT and slot[i] != s):
			continue
		var d := at.distance_to(at.clamp(box[i].position, box[i].end))
		if d < best:
			best = d
			p = i
	if p < 0:
		return false
	var k := kind[p]
	if k.n < 2:
		return role[p] == PROP or (role[p] != GLASS and wear[p] >= k.hp * 0.5)
	var bt: Bits = bits.get(p)
	if bt == null:
		return false
	var q := rest[p].affine_inverse() * at
	var c := -1
	best = INF
	for i in k.n:
		if bt.where[i] == s and q.distance_squared_to(k.mid[i]) < best:
			best = q.distance_squared_to(k.mid[i])
			c = i
	return c >= 0 and bt.hurt[c] >= k.hp * CHUNK_HP * 0.35

## Pulls a chunk out towards a point. Sound concrete does not let go; cracked parts, walls, glass
## and furniture do.
func rip_at(at_world: Vector3, toward: Vector3, body: Node) -> RigidBody3D:
	var m := _where_is(body)
	var at := m.affine_inverse() * at_world
	var s := _slot_of(body)
	var best := -1
	var best_d := 1.5
	for p in near(at, 1.5):
		if role[p] == TRIM or role[p] == GLASS or (state[p] != CUT and slot[p] != s):
			continue
		var b := box[p]
		var d := at.distance_to(at.clamp(b.position, b.end))
		if d < best_d:
			best_d = d
			best = p
	if best < 0:
		return null
	var p := best
	var k := kind[p]
	var pull := (toward - at_world).normalized() * 6.0
	if k.n < 2:
		if role[p] != PROP and wear[p] < k.hp * 0.5:
			return null
		if body is Debris:
			return body as RigidBody3D
		var d := _let_go(PackedInt32Array([p]), PackedInt32Array(), pull, Vector3.ZERO)
		_judge(p)
		_ask_ups(p)
		return d
	var bt: Bits = bits.get(p)
	var easy := role[p] == WALL or role[p] == STAIR
	if bt == null:
		if not easy:
			return null
		bt = _cut(p)
		if bt == null:
			return null
	var q := rest[p].affine_inverse() * at
	var c := -1
	var cd := INF
	for i in k.n:
		if bt.where[i] == s:
			var d := q.distance_squared_to(k.mid[i])
			if d < cd:
				cd = d
				c = i
	if c < 0 or (not easy and bt.hurt[c] < k.hp * CHUNK_HP * 0.35):
		return null
	var list := PackedInt32Array([p * 64 + c])
	for o in k.near[c]:
		if bt.where[o] == s and list.size() < 3 and bt.hurt[o] > k.hp * CHUNK_HP * 0.25:
			list.append(p * 64 + o)
	Fx.play(&"wall_break", at_world, 0.8, pull.normalized())
	var got: Debris
	if body is Debris:
		var d := body as Debris
		_take_out(d, PackedInt32Array(), list)
		got = Wreck.loosen(self, PackedInt32Array(), list, m, d.linear_velocity + pull, d.angular_velocity, true)
		_come_apart(d)
	else:
		_shed(p, list, bt)
		got = _let_go(PackedInt32Array(), list, pull, Vector3.ZERO)
		_after(PackedInt32Array([p]))
	return got

# ================================================================ every tick

func tick(dt: float) -> void:
	if frame:
		if is_instance_valid(frame):
			var m := frame.global_transform * frame_inv
			for b in storeys:
				b.global_transform = m
		else:
			_lose_frame()
	if not _doubt.is_empty():
		_ask()
	if _weigh_at >= 0.0 and Wreck.now >= _weigh_at:
		_weigh_at = -1.0
		_weigh()
	if not _falls.is_empty():
		_falls[0].work(Wreck.until(0.8))
		if not _falls.is_empty() and _falls[0].done:
			_falls.pop_front()
	if not _fuse.is_empty():
		_burn()
	if not _strain.is_empty():
		_strained(dt)
	elif _haste > 1.0:
		_haste = maxf(1.0, _haste - dt * 0.4)

func _lose_frame() -> void:
	frame = null
	_all_at_once(Vector3.ZERO, Vector3.ZERO)

## Lets everything go at once, with a speed: the house on a robot's back when its last support is
## out, a crane whose foot is gone.
func let_all_go(velocity := Vector3.ZERO, spin := Vector3.ZERO) -> void:
	_all_at_once(velocity, spin)

func _all_at_once(v: Vector3, w: Vector3) -> void:
	stop_falls()
	var fall := PackedInt32Array()
	for p in count:
		if state[p] <= CUT:
			fall.append(p)
	if fall.is_empty():
		return
	var f := Fall.new(self, fall, false)
	f.push_v = v
	f.push_w = w
	_comes_down(f, true)

# ================================================================ big blows

## A chunk crumbled or was cleaned up: it shrinks away where it is.
func chunk_gone(e: int, when: float) -> void:
	var p := e >> 6
	var c := e & 63
	var b: Bits = bits.get(p)
	if b == null:
		return
	var s := b.where[c]
	Wreck.set_chunk(b.base + c, s if s > 0 else b.last_slot[c], maxf(when, 0.001), 0.3, 0.0)
	b.where[c] = -1
	b.alive -= 1
	if b.alive <= 0:
		Wreck.give_back(kind[p], b.row, b.base)
		bits.erase(p)
		_set_gone(p)

## Breaks what lies inside a box (feet, trains, a falling crane). `to_box` goes from rest space to
## the box's own space.
func crush_box(at: Vector3, r: float, to_box: Transform3D, bx: AABB, amount: float, vel: Vector3, d: Debris = null) -> int:
	var s := d.slot if d else home_slot
	var lost := PackedInt32Array()
	var n := 0
	var body: Node = d
	var dir := vel.normalized() if vel.length() > 0.3 else Vector3.DOWN
	var push := clampf(vel.length() * 0.8, 1.5, 14.0)
	for p in near(at, r):
		if state[p] != CUT and slot[p] != s:
			continue
		if not (to_box * box[p]).intersects(bx):
			continue
		var k := kind[p]
		if k.n == 1:
			if _hurt_single(p, amount, at, dir, push, d, false):
				n += 1
				if _structural(p) and d == null:
					lost.append(p)
			continue
		var bt: Bits = bits.get(p)
		var hp := k.hp * CHUNK_HP
		var list := PackedInt32Array()
		for c in k.n:
			if bt and bt.where[c] != s:
				continue
			if not (to_box * _chunk_box(p, c)).intersects(bx):
				continue
			if bt == null:
				bt = _cut(p)
				if bt == null:
					break
				if bt.where[c] != s:
					continue
			bt.hurt[c] += amount
			if bt.hurt[c] >= hp:
				list.append(p * 64 + c)
			else:
				Wreck.set_chunk(bt.base + c, s, 0.0, bt.hurt[c] / hp, 0.0)
		if not list.is_empty():
			n += list.size()
			_free(list, at, dir, push, body, false, amount)
			if d == null:
				lost.append(p)
	if d and n > 0:
		_come_apart(d)
	elif not lost.is_empty():
		_after(lost)
	return n

## The supports near a point in the world: {at, body, above_kg, ratio, part}.
func supports(near_: Vector3, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m := _home()
	var at := m.affine_inverse() * near_
	for L: int in _bear:
		for p: int in _bear[L]:
			if stands[p] and state[p] <= CUT and at.distance_to(box[p].get_center()) <= radius + box[p].size.y * 0.5:
				var cap: float = _cap.get(p, INF) * clampf(sound[p], 0.05, 1.0)
				out.append({"at": m * box[p].get_center(), "body": storey_of[level[p]], "above_kg": _load.get(p, 0.0), "ratio": _load.get(p, 0.0) / cap, "part": p})
	return out

const BRITTLE := 5.0           ## A whole wall or floor that lands harder than this (m/s) breaks up.

## A light loose body (up to a few parts) was stopped at `at_world`: walls and floors in it break up.
func crash(d: Debris, at_world: Vector3, speed: float) -> void:
	if d.parts.is_empty():
		return
	var at := d.at_rest().affine_inverse() * at_world
	var broke := false
	var few := d.parts.size() < 7
	for p in d.parts.duplicate():
		if state[p] != LOOSE or not (few or box[p].grow(0.6).has_point(at)):
			continue
		if role[p] == GLASS:
			if speed > 3.0:
				shatter(p)
				broke = true
		elif kind[p].n > 1 and speed > BRITTLE * randf_range(0.9, 1.3):
			_shatter_whole(d, p, at, speed)
			broke = true
		if d.house == null:
			return
	if broke:
		if d.count() == 0:
			Wreck.retire(d)
		else:
			_come_apart(d)

## What a part of a loose block takes at the block's bottom (kg) before it is crushed. A floor that
## lies flat takes as much as the columns that stood on it.
func holds(e: int, _d: Debris) -> float:
	var p := e >> 6
	if (e & 63) != 0:
		return bears(p) * 0.6
	if role[p] == SLAB or role[p] == BEAM:
		return maxf(float(_floor_cap.get(level[p], 0.0)), 15000.0)
	return bears(p)

## Standing parts burst. From now on they are in nobody's way; they fly to pieces as fast as there is
## time for it, the last ones a few ticks later.
func burst_all(list: PackedInt32Array) -> void:
	var opened := {}
	for p in list:
		var b: BreakBody = storey_of.get(level[p])
		if b and not opened.has(b):
			opened[b] = true
			b.open()
	var n := 0
	for p in list:
		if n < 2 or Wreck.may():
			crumble(p)
		elif state[p] <= CUT:
			_unsolid(p)
			_fuse[p] = Wreck.now + 0.016 * (n - 1)
		n += 1
	for b: BreakBody in opened:
		b.close()

## Parts of a loose block are crushed where it touches the ground or another building: some fly out
## as pieces, the rest is dust.
func eat(d: Debris, list: PackedInt32Array, at_world: Vector3, nrm: Vector3, speed: float) -> void:
	var m := d.at_rest()
	var inv := m.affine_inverse()
	var at := inv * at_world
	var down_n := (inv.basis * -nrm).normalized()
	var show := 3 + Wreck.quality * 2
	var puffs := 3
	var many := d.count() > 40
	d.open()
	var chunks := PackedInt32Array()
	for e in list:
		var p := e >> 6
		if (e & 63) != 0:
			if state[p] == CUT and (bits[p] as Bits).where[(e & 63) - 1] == d.slot:
				chunks.append(e - 1)
			continue
		if state[p] != LOOSE or slot[p] != d.slot:
			continue
		if _structural(p) and kind[p].n > 1 and show > 0:
			show -= 1
			var bt := _cut(p)
			if bt:
				var all := PackedInt32Array()
				for c in kind[p].n:
					if bt.where[c] == d.slot:
						all.append(p * 64 + c)
				_spill(d, all, at, down_n, speed, 0.45)
				continue
		if role[p] == GLASS:
			shatter(p)
		else:
			_vanish(p, puffs > 0)
			puffs -= 1
	if not chunks.is_empty():
		_spill(d, chunks, at, down_n, speed, 0.5)
	d.close()
	Fx.play(&"crush_ring" if many else &"floor_break", at_world, clampf(list.size() / 5.0, 0.6, 6.0), nrm)
	if many and speed > 4.5 and Wreck.now > d.boomed + 0.6:
		d.boomed = Wreck.now
		Fx.play(&"collapse", at_world, clampf(d.kg / 60000.0, 1.0, 10.0), Vector3.UP)
	if d.count() == 0:
		Wreck.retire(d)
		return
	# A tall block that hits the ground leaning breaks its back.
	if many and speed > 4.0 and m.basis.y.y < 0.9 and Wreck.now > d.snapped + 0.5:
		d.snapped = Wreck.now
		_snap(d)
	Wreck.reweigh(d)
	_come_apart(d)

## A whole part in a loose body goes to pieces: groups of one to four chunks.
func _shatter_whole(d: Debris, p: int, at: Vector3, speed: float) -> void:
	var bt := _cut(p)
	if bt == null:
		return
	var list := PackedInt32Array()
	for c in kind[p].n:
		if bt.where[c] == d.slot:
			list.append(p * 64 + c)
	_spill(d, list, at, Vector3.DOWN, speed, 1.0)
	var m := d.at_rest()
	Fx.play(&"floor_break" if role[p] == SLAB else &"wall_break", m * box[p].get_center(), clampf(speed / 6.0, 0.6, 2.5))

## Chunks leave a loose body as it lands: `keep` of them as pieces, the rest as dust.
func _spill(d: Debris, list: PackedInt32Array, at: Vector3, down_n: Vector3, speed: float, share: float) -> void:
	var m := d.at_rest()
	var v0 := d.last_v
	var w0 := d.last_w
	var com := d.global_position
	d.open()
	for e in list:
		d.drop(e + 1)
		var i := d.bits.find(e)
		if i >= 0:
			d.bits.remove_at(i)
	d.close()
	var left := {}
	for e in list:
		left[e] = true
	while not left.is_empty():
		var e: int = left.keys()[0]
		left.erase(e)
		if randf() > share:
			chunk_gone(e, Wreck.now)
			continue
		var p := e >> 6
		var group := PackedInt32Array([e])
		var want := 1 + (randi() % 4)
		for o in kind[p].near[e & 63]:
			var oe := p * 64 + o
			if group.size() < want and left.has(oe):
				left.erase(oe)
				group.append(oe)
		var c := rest[p] * kind[p].mid[e & 63]
		var out := c - at
		out -= down_n * out.dot(down_n)
		var side := m.basis * (out.normalized() * minf(speed * 0.35, 5.0) * randf_range(0.3, 1.0) - down_n * randf_range(0.0, 1.5))
		var v := (v0 + w0.cross(m * c - com)) * 0.45 + side
		Wreck.loosen(self, PackedInt32Array(), group, m, v, w0 + Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)))

## Breaks a loose block in two between storeys, near the middle of what is left. The upper half is
## made ready first, so that takes a few ticks.
func _snap(d: Debris) -> void:
	var lo := 9999
	var hi := -9999
	for p in d.parts:
		var l := level[p]
		if l < lo: lo = l
		if l > hi: hi = l
	if hi - lo < 2:
		return
	var cut_at := clampi((lo + hi) / 2 + randi_range(-1, 1), lo + 1, hi)
	var whole := PackedInt32Array()
	var loose := PackedInt32Array()
	for p in d.parts:
		if level[p] >= cut_at:
			whole.append(p)
	for e in d.bits:
		if level[e >> 6] >= cut_at:
			loose.append(e)
	if whole.is_empty() or whole.size() == d.parts.size():
		return
	var b := NewBlock.of(self, whole, loose, PackedInt32Array(), d)
	if b:
		b.then = _snapped.bind(cut_at)

func _snapped(b: NewBlock, cut_at: int) -> void:
	var d := b.from
	var c := d.at_rest() * b.middle
	var lost := d.take_lost()
	var sure := d.sure
	var o := b.let_go(d.linear_velocity + d.angular_velocity.cross(c - d.global_position), d.angular_velocity)
	for p in b.whole:                    # Cut up since, so it stayed: with nothing to hang on to, maybe.
		if state[p] == CUT:
			lost.append(p * 64)
	_halved(d, o, cut_at, lost, sure)
	Fx.play(&"building_groan", c, 4.0)
	if o:
		o.struck = Wreck.now + 0.1
		_come_apart(o)
	if d.count() == 0:
		Wreck.retire(d)
	else:
		Wreck.reweigh(d)
		_come_apart(d)
