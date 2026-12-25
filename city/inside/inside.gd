class_name CityInside extends Node3D
## What stands, hangs and lies in the rooms of the block. A few thousand things that cost next to
## nothing until somebody is near them:
##   from afar   every thing is one to four plain boxes, all of them one draw call
##   near        its real mesh, one draw call for all of a kind
##   close by    also what lies on desks, and plain boxes for the shadows
##   in reach    a real body as well: asleep, one of Wreck's loose things once it is touched
##   shaken      what hangs swings, and lamps flicker (InsideSway)
## `put` adds a thing while the city is built. What each kind is: InsideKit. What it does when it
## breaks: InsideActs. The rooms: InsideTower, InsideExchange, InsideHalden, InsideGarage, InsideLot9.

const CELL := 12.0                    ## The rooms are looked at in squares of this size, storey by storey.
const CLOSE_BY := 20.0                ## Small things and shadows this far, m
const SAME := 34.0                    ## Real meshes this far on the storey you are on,
const FLATS := 20.0                   ## less far where walls stand between the rooms,
const ACROSS := 22.0                  ## from outside the building,
const OTHER := 9.0                    ## and to storeys above and below: enough to fall into.
const FAR := 62.0                     ## Beyond this a room is empty: too small to be seen through a window.
const MOST_BOXES := 3600              ## More plain boxes than this: FAR shrinks.
const MOST_TRIS := 70000              ## More than this near: SAME shrinks.
const BODY_IN := 12.5
const BODY_OUT := 18.0
const NEW_A_TICK := 8                 ## Bodies put into the world in one tick.
const MOST_AWAKE := 110
const BITS := 130                     ## Small pieces at once (they go after a while)
const PIECES := 110                   ## and big ones (they stay until their place is needed).

enum { REST, BODY, GONE }
enum { NOTHING, BOXES, REAL, CLOSE }  ## how a room is drawn

static var me: CityInside

class Cell:
	var box: AABB
	var items := PackedInt32Array()
	var hangs := PackedInt32Array()   # those of them that swing or shine
	var house := 0
	var number := 0
	var look := NOTHING
	var from := -1                    # how far its swap has come, -1: nothing to do

class House:
	var id: StringName
	var node: Breakable
	var box: AABB
	var same := SAME

var still := false
var houses: Array[House] = []
var cells: Array[Cell] = []
var counts := {}                      ## kind -> how many were put

# ---- the things, by number
var kind: Array[InsideKind] = []
var at: Array[Transform3D] = []
var tint := PackedColorArray()
var state := PackedByteArray()
var row := PackedInt32Array()         ## among its kind's rows, -1: not drawn near
var cell := PackedInt32Array()
var carrier := PackedInt32Array()     ## the thing it stands on, or -1
var far_row := PackedInt32Array()     ## its first box among those seen from afar, -1: none
var shade_row := PackedInt32Array()   ## its first box among the shadows, -1: none
var hung := PackedByteArray()         ## 1: a wall or the ceiling still holds it
var hurt := PackedFloat32Array()      ## what it has taken
var until := PackedFloat32Array()     ## a small piece: when it goes
var home := PackedInt32Array()        ## the building it was put in
var body: Array[InsideThing] = []

var tops := {}                        ## thing -> what stands on it
var resting: Array[InsideThing] = []
var awake: Array[InsideThing] = []
var now := 0.0
var spent := 0                        ## microseconds of script so far, for the tests
var sway := InsideSway.new(self)

var _rows := {}                       # kind id -> InsideRows
var _spare := {}                      # kind id -> bodies not in use
var _by_cell := {}
var _close: Array[Cell] = []
var _work: Array[Cell] = []
var _shade: InsideBlocks
var _boxes: InsideBlocks
var _same := SAME
var _far := FAR
var _tris := 0
var _next_cell := 0
var _ci := 0
var _ii := 0
var _ri := 0
var _eye := Vector3.ZERO
var _aim := Vector3.FORWARD
var _feet := Vector3.INF
var _was_feet := Vector3.ZERO
var _was_aim := Vector3.ZERO
var _hot: Array[Array] = []           # [where, how far, until when]: a fight is there
var _new := 0
var _bits_from := 0
var _next_bit := 0
var _next_piece := 0
var _shaken: Array[AABB] = []
var _doubt := {}                      # things whose support may be gone
var _going: Array[Array] = []         # [thing, seconds left]: pieces that shrink away
var _drying: Array[Array] = []        # [body, when it may be used again]
var _bedtime := 0.0
var _felt := 0.0                      # how hard the picture shook a moment ago
var _exo: Node3D                      # whose landings are listened to

func _enter_tree() -> void: me = self
func _exit_tree() -> void:
	if me == self: me = null
	for k in _spare: for t: InsideThing in _spare[k]: if is_instance_valid(t): t.free()
	for q in _drying: if is_instance_valid(q[0]): q[0].free()
	_spare.clear(); _drying.clear()

func _ready() -> void:
	name = &"Inside"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = 5                       # after Wreck and the exo
	var city := get_parent() as City
	still = city.still if city else false
	if Game.args.get("rooms", "1") == "0": return      # --rooms=0: empty rooms, to see what they cost
	var t0 := Time.get_ticks_msec()
	InsideKit.kinds()
	for make in [InsideTower, InsideExchange, InsideHalden, InsideGarage, InsideLot9]: make.fill(self)
	_finish()
	if not still:
		Wreck.changed.connect(_on_changed)
		Wreck.broke.connect(_on_broke)
		Wreck.building_down.connect(_on_down)
		Wreck.blasted.connect(_on_blast)
		Wreck.landed.connect(_on_landed)
	print("Rooms filled in %d ms: %d things of %d kinds in %d cells" % [Time.get_ticks_msec() - t0, _bits_from, counts.size(), cells.size()])

# ================================================================ filling the rooms

## A building whose rooms are filled from here on. Answers its number.
func house(plan_id: StringName) -> int:
	var h := House.new(); h.id = plan_id
	var city := get_parent() as City
	h.node = city.buildings.get(plan_id) as Breakable if city else null
	if plan_id == &"halden": h.same = FLATS
	houses.append(h)
	return houses.size() - 1

## Puts a thing somewhere in the world. `on`: the thing it stands on.
func put(id: StringName, xf: Transform3D, h: int, color := Color.WHITE, on := -1) -> int:
	var k := InsideKit.kind(id); var i := kind.size()
	_grow(k, xf, color)
	counts[k] = int(counts.get(k, 0)) + 1
	carrier[i] = on
	if on >= 0:
		if not tops.has(on): tops[on] = PackedInt32Array()
		var list: PackedInt32Array = tops[on]; list.append(i); tops[on] = list
	hung[i] = 1 if k.hold == InsideKind.WALL or k.hold == InsideKind.CEILING else 0
	home[i] = h
	if not k.lamp.is_empty():
		var s: Vector3 = k.lamp[1]; var b := xf.basis; var c: Color = k.lamp[2]; var most := maxf(color.r, maxf(color.g, color.b))
		var hue := color / most if most < 1.0 else color                 # a dark shade has no dark lamp in it
		LightVolume.add_lamp(xf * (k.lamp[0] as Vector3), (b.x * s.x).abs() + (b.y * s.y).abs() + (b.z * s.z).abs(), Color(c.r * hue.r, c.g * hue.g, c.b * hue.b))
	_into_cell(i, h)
	return i

func _grow(k: InsideKind, xf: Transform3D, color: Color) -> void:
	color.a = 1.0
	kind.append(k); at.append(xf); tint.append(color); state.append(REST); row.append(-1); cell.append(-1); carrier.append(-1)
	far_row.append(-1); shade_row.append(-1); hung.append(0); hurt.append(0.0); until.append(0.0); body.append(null); home.append(-1)

func _into_cell(i: int, h: int) -> void:
	var p := at[i].origin; var k := kind[i]
	var y := p.y + (0.3 if k.hold != InsideKind.CEILING else -0.9)
	var key := Vector4i(h, floori(y / 4.6), floori(p.x / CELL), floori(p.z / CELL))
	if h >= 0 and houses[h].id == &"halden" and y > 6.4: key.y = 100 + floori((y - 6.4) / 4.6)       # its floors lie elsewhere
	var c: Cell = _by_cell.get(key)
	var r := k.radius + 0.3; var b := AABB(p - Vector3(r, 0.2, r), Vector3(r * 2, 0.4 + k.top, r * 2)) if k.hold != InsideKind.CEILING else AABB(p - Vector3(r, 1.0, r), Vector3(r * 2, 1.0, r * 2))
	if c == null:
		c = Cell.new(); c.house = h; c.box = b; c.number = cells.size(); _by_cell[key] = c; cells.append(c)
	else: c.box = c.box.merge(b)
	c.items.append(i); cell[i] = c.number
	if k.hold == InsideKind.CEILING or not k.lamp.is_empty(): c.hangs.append(i)
	if c.from >= 0: c.from = 0

func _finish() -> void:
	# places for pieces
	_bits_from = kind.size()
	var board := InsideKit.kind(&"bit_board")
	for i in BITS + PIECES: _grow(board, InsideBlocks.HIDDEN, Color.WHITE); state[_bits_from + i] = GONE
	# the near rows
	var pieces := {}
	for k: InsideKind in counts:
		for b in k.bits: pieces[InsideKit.kind(b[0])] = true
	for id in [&"bit_tin", &"bit_ball", &"bit_paper", &"bit_shard"]: pieces[InsideKit.kind(id)] = true
	var more := {}
	for k: InsideKind in pieces: for b in k.bits: more[InsideKit.kind(b[0])] = true
	pieces.merge(more)
	var all := counts.duplicate()
	for k in pieces: all[k] = int(all.get(k, 0)) + (70 if k.is_bit else 24)
	for k: InsideKind in all:
		var r := InsideRows.new(k.mesh, all[k], self, String(k.id).to_pascal_case())
		r.node.set_instance_shader_parameter(&"own_space", 1.0)
		k.room = all[k]; _rows[k.id] = r
	var first := PackedByteArray(); first.resize(houses.size())
	for c in cells:
		if c.house < 0: continue
		houses[c.house].box = houses[c.house].box.merge(c.box) if first[c.house] else c.box; first[c.house] = 1
	var block := AABB(Vector3(-130, -4, -130), Vector3(260, 90, 260))
	_boxes = InsideBlocks.new(_box(true), 6000, block, true, self, "Afar"); _boxes.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade = InsideBlocks.new(_box(false), 1400, block, false, self, "Shade"); _shade.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if still: return
	# some bodies ahead of time
	for k: InsideKind in counts:
		if not k.ghost: for n in mini(counts[k], 4): _pool(k).append(_body_of(k))
	for k: InsideKind in pieces: for n in (14 if k.is_bit else 3): _pool(k).append(_body_of(k))

## The plain box: `painted`, as things are seen from afar (nobody sees its underside), or bare, for shadows.
static func _box(painted: bool) -> ArrayMesh:
	var m := InsideMaker.new(); m.mat(&"plaster").box(Vector3.ZERO, Vector3.ONE, 0.0)
	if painted:
		var seen := PackedInt32Array()                 # nobody sees its underside
		for i in range(0, m.b.i.size(), 3): if m.b.n[m.b.i[i]].y > -0.5: seen.append_array(m.b.i.slice(i, i + 3))
		m.b.i = seen
		return m.mesh()
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = m.b.v; a[Mesh.ARRAY_NORMAL] = m.b.n; a[Mesh.ARRAY_INDEX] = m.b.i
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(0, StandardMaterial3D.new())
	return out

## One of everything this draws, to warm the card up with.
static func warm_list() -> Array:
	var all := Node3D.new()
	for id in [&"desk", &"booth"]:                     # without and with glass
		var r := InsideRows.new(InsideKit.kind(id).mesh, 1, all, "Warm"); r.add(0, Transform3D.IDENTITY, Color.WHITE); r.node.set_instance_shader_parameter(&"own_space", 1.0)
	for painted in [true, false]:
		var b := InsideBlocks.new(_box(painted), 1, AABB(Vector3.ONE * -2, Vector3.ONE * 4), painted, all, "Warm"); b.lay(b.take(1), [Transform3D.IDENTITY] as Array[Transform3D], Transform3D.IDENTITY)
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if painted else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return [all]

# ================================================================ what is drawn how

func _box_in(i: int) -> void:
	var k := kind[i]
	if far_row[i] >= 0 or k.stand.is_empty(): return
	far_row[i] = _boxes.take(k.stand.size())
	if far_row[i] >= 0: _boxes.lay(far_row[i], k.stand, at[i]); _boxes.paint(far_row[i], k.stand_tint, tint[i])

func _box_out(i: int) -> void:
	if far_row[i] >= 0: _boxes.give(far_row[i], kind[i].stand.size()); far_row[i] = -1

func _shade_in(i: int) -> void:
	var k := kind[i]
	if shade_row[i] >= 0 or not k.casts: return
	shade_row[i] = _shade.take(k.stand.size())
	if shade_row[i] >= 0: _shade.lay(shade_row[i], k.stand, at[i])

func _shade_out(i: int) -> void:
	if shade_row[i] >= 0: _shade.give(shade_row[i], kind[i].stand.size()); shade_row[i] = -1

## Draws a thing as its room is drawn. What has a body keeps its real mesh until that is gone.
func _show(i: int, look: int) -> void:
	if state[i] == GONE: return
	if look == CLOSE or state[i] == BODY or (look == REAL and not kind[i].stand.is_empty()):
		if row[i] < 0:
			row[i] = (_rows[kind[i].id] as InsideRows).add(i, at[i], tint[i])
			if row[i] < 0: return
			_tris += _tris_of(kind[i]); _box_out(i)
		if look == REAL and state[i] != BODY: _shade_out(i)
		else: _shade_in(i)
		return
	if row[i] >= 0: _drop_row(i); _shade_out(i)
	if look == NOTHING: _box_out(i)
	else: _box_in(i)

func _drop_row(i: int) -> void:
	if row[i] < 0: return
	var rows: InsideRows = _rows[kind[i].id]; var moved := rows.drop(row[i])
	if moved >= 0: row[moved] = row[i]; rows.lay(row[i], at[moved], tint[moved])
	row[i] = -1; _tris -= _tris_of(kind[i])

func _look_wanted(c: Cell, in_house: int) -> int:
	var b := c.box; var e := b.end
	var dx := maxf(maxf(b.position.x - _eye.x, _eye.x - e.x), 0.0); var dz := maxf(maxf(b.position.z - _eye.z, _eye.z - e.z), 0.0)
	var dy := maxf(maxf(b.position.y - 0.5 - _eye.y, _eye.y - e.y - 2.6), 0.0)
	var most := minf(_same, houses[c.house].same if in_house == c.house and c.house >= 0 else ACROSS) if dy == 0.0 else OTHER
	if c.look >= REAL: most *= 1.12
	var flat := dx * dx + dz * dz; var d := flat + dy * dy * 2.0
	if d < most * most: return CLOSE if d < pow(CLOSE_BY * (1.12 if c.look == CLOSE else 1.0), 2.0) else REAL
	most = _far * (1.08 if c.look == BOXES else 1.0)
	return BOXES if flat + dy * dy * 4.0 < most * most else NOTHING

func _house_at(p: Vector3) -> int:
	for h in houses.size():
		if houses[h].box.has_point(p): return h
	return -1

func _look_at_cells() -> void:
	var here := _house_at(_eye)
	var most := cells.size() if still or _next_cell < 0 else mini(cells.size(), 30)
	if _next_cell < 0: _next_cell = 0
	for n in most:
		var c := cells[_next_cell]; _next_cell = (_next_cell + 1) % cells.size()
		if _next_cell == 0:
			if _tris > MOST_TRIS: _same = maxf(16.0, _same - 3.0)
			elif _tris < MOST_TRIS * 0.8: _same = minf(SAME, _same + 0.5)
			if _boxes.used > MOST_BOXES: _far = maxf(30.0, _far - 3.0)
			elif _boxes.used < MOST_BOXES * 0.8: _far = minf(FAR * Quality.far, _far + 0.5)
		var look := _look_wanted(c, here)
		if look == c.look: continue
		if look >= REAL and c.look < REAL: _close.append(c)
		elif look < REAL and c.look >= REAL: _close.erase(c)
		c.look = look
		if c.from < 0: _work.append(c)
		c.from = 0

func _swap() -> void:
	var left := 1 << 30 if still else 40
	while left > 0 and not _work.is_empty():
		var c := _work[0]
		while c.from < c.items.size() and left > 0:
			var i := c.items[c.from]; c.from += 1; left -= 1
			_show(i, c.look)
		if c.from >= c.items.size(): c.from = -1; _work.pop_front()

static var _tri_count := {}
static func _tris_of(k: InsideKind) -> int:
	if not _tri_count.has(k):
		var n := 0
		for s in k.mesh.get_surface_count(): n += k.mesh.surface_get_array_index_len(s) / 3
		_tri_count[k] = n
	return _tri_count[k]

func _process(dt: float) -> void:
	if cells.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d()
	if cam: _eye = cam.global_position; _aim = -cam.global_basis.z
	_look_at_cells(); _swap()
	for t in awake:
		var i := t.item; var x := t.get_global_transform_interpolated()
		if row[i] >= 0: (_rows[t.kind.id] as InsideRows).mm.set_instance_transform(row[i], x)
		if shade_row[i] >= 0: _shade.lay(shade_row[i], t.kind.stand, x)
	_shrink(dt)
	if Fx._trauma > _felt + 0.12: _shudder(Fx._trauma - _felt)
	_felt = Fx._trauma
	sway.draw(dt)
	spent += Time.get_ticks_usec() - t0

# ================================================================ bodies

func _physics_process(dt: float) -> void:
	if still or cells.is_empty(): return
	var t0 := Time.get_ticks_usec()
	now += dt; _new = 0
	var exo := Game.exo
	if is_instance_valid(exo):
		var v: Vector3 = exo.velocity if exo is CharacterBody3D else Vector3.ZERO
		_feet = exo.global_position + v * 0.3
		if exo != _exo: _exo = exo; if exo.has_signal(&"landed"): exo.connect(&"landed", _on_exo_landed)
		if Engine.get_physics_frames() % 6 == 0: _rush(exo.global_position, v)
	for n in range(_hot.size() - 1, -1, -1): if now > _hot[n][2]: _hot.remove_at(n)
	while not _drying.is_empty() and now > _drying[0][1]: _pool((_drying[0][0] as InsideThing).kind).append(_drying[0][0]); _drying.pop_front()
	_robots_too()
	_check_doubt()
	_look_round()
	_watch(dt)
	sway.follow()
	spent += Time.get_ticks_usec() - t0

## Robots inside a building push things about too.
func _robots_too() -> void:
	if Engine.get_physics_frames() % 12 != 0: return
	for r in Game.robots():
		var n := r as Node3D
		if n and n.global_position.distance_squared_to(_feet) < 3600.0 and _house_at(n.global_position + Vector3.UP) >= 0: hot(n.global_position, 5.0, 0.25)

## Something is going on there: things near it get real for a moment.
func hot(where: Vector3, reach: float, secs: float) -> void:
	for q in _hot:
		if (q[0] as Vector3).distance_squared_to(where) < 4.0: q[0] = where; q[1] = maxf(q[1], reach); q[2] = maxf(q[2], now + secs); return
	if _hot.size() < 10: _hot.append([where, reach, now + secs])

func _on_broke(where: Vector3, _role: int, _stuff: StringName, size: float, who: Node) -> void:
	if who is InsideThing or _house_at(where) < 0: return
	hot(where, 4.5 + minf(size, 3.0), 1.2)
	if size > 0.7: jolt(where, 5.0 + minf(size, 4.0) * 1.5, 0.5 + minf(size, 4.0) * 0.5)

# ================================================================ what hangs swings

## Everything that hangs near a place swings away from it, `power` m/s fast right beside it.
func jolt(where: Vector3, reach: float, power: float) -> void:
	for c in _close:
		if c.hangs.is_empty() or not c.box.grow(reach).has_point(where): continue
		for i in c.hangs:
			if row[i] < 0: continue
			var d := at[i].origin - where; var near := 1.0 - d.length() / reach
			if near <= 0.0: continue
			d.y = 0.0
			sway.push(i, (d.normalized() if d.length_squared() > 0.01 else Vector3.RIGHT) * (power * near))
			if power * near > 1.8: sway.flicker(i, randf_range(0.3, 0.6) + power * near * 0.15)

## Something shook the picture: a robot's step, a blow. It shakes the lamps as well.
func _shudder(much: float) -> void:
	for c in _close:
		if c.hangs.is_empty() or not c.box.grow(16.0).has_point(_eye): continue
		for i in c.hangs:
			if row[i] < 0: continue
			sway.push(i, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (much * 3.0))
			if much > 0.3 and randf() < much: sway.flicker(i, randf_range(0.2, 1.0))

## The exo rushes by: what hangs over it swings after it.
func _rush(feet: Vector3, v: Vector3) -> void:
	if v.length_squared() < 36.0: return
	for c in _close:
		if c.hangs.is_empty() or not c.box.grow(4.0).has_point(feet + Vector3.UP * 2.0): continue
		for i in c.hangs:
			var d := at[i].origin - feet
			if row[i] >= 0 and d.y > -0.5 and d.y < 5.6 and d.x * d.x + d.z * d.z < 9.0: sway.push(i, Vector3(v.x, 0, v.z) * 0.04)

func _on_exo_landed(speed: float) -> void:
	if speed > 7.0: jolt(_exo.global_position, 10.0, minf(speed * 0.1, 2.6))

func _on_landed(where: Vector3, kg: float, speed: float) -> void:
	if kg > 250.0 and speed > 3.0 and _house_at(where) >= 0: jolt(where, clampf(kg / 250.0, 5.0, 16.0), clampf(kg * speed / 5000.0, 0.5, 3.5))

func _wants(p: Vector3, k: InsideKind, more := 0.0) -> bool:
	var d := p - _feet; d.y *= 1.6 if k.hold == InsideKind.CEILING else 2.2
	var reach := BODY_IN + more
	if d.length_squared() < reach * reach: return true
	var to := p + Vector3(0, k.half.y if k.hold != InsideKind.CEILING else -k.half.y, 0) - _eye; var along := to.dot(_aim)
	if along > 0.0 and along < 46.0 and (to - _aim * along).length_squared() < pow(k.radius + 0.8 + more * 0.3, 2.0): return true
	for q in _hot:
		var r: float = q[1] + more
		if p.distance_squared_to(q[0]) < r * r: return true
	return false

func _cell_wanted(c: Cell) -> bool:
	var b := c.box; var e := b.end
	var d := Vector3(maxf(maxf(b.position.x - _feet.x, _feet.x - e.x), 0.0), maxf(maxf(b.position.y - _feet.y, _feet.y - e.y), 0.0), maxf(maxf(b.position.z - _feet.z, _feet.z - e.z), 0.0))
	if d.length_squared() < BODY_IN * BODY_IN or b.grow(0.8).intersects_ray(_eye, _aim) != null: return true
	for q in _hot: if b.grow(q[1]).has_point(q[0]): return true
	return false

func _look_round() -> void:
	var still_here := _feet.distance_squared_to(_was_feet) < 0.01 and _aim.dot(_was_aim) > 0.9999 and _hot.is_empty()
	_was_feet = _feet; _was_aim = _aim
	var left := 24 if still_here else 72; var rooms := mini(_close.size(), 40)
	while left > 0 and rooms > 0 and not _close.is_empty():
		if _ci >= _close.size(): _ci = 0; _ii = 0
		var c := _close[_ci]
		if _ii >= c.items.size() or (_ii == 0 and not _cell_wanted(c)): _ci += 1; _ii = 0; rooms -= 1; continue
		var i := c.items[_ii]; _ii += 1; left -= 1
		if state[i] != REST or kind[i].ghost: continue
		if _new < NEW_A_TICK and _wants(at[i].origin, kind[i]): give_body(i)
	# and give back what nobody needs any more
	for n in mini(12, resting.size()):
		_ri = (_ri + 1) % resting.size()
		var t := resting[_ri]
		if not t.gone and not _wants(t.global_position, t.kind, BODY_OUT - BODY_IN) and not Wreck.is_kept(t): _take_body(t); if resting.is_empty(): break

func _pool(k: InsideKind) -> Array:
	if not _spare.has(k.id): _spare[k.id] = []
	return _spare[k.id]

func _body_of(k: InsideKind) -> InsideThing:
	var t := InsideThing.new(); t.kind = k; t.inside = self; t.mass = k.mass; t.can_sleep = true
	t.angular_damp = 0.35; t.linear_damp = 0.05
	for q in k.shapes: var o := t.create_shape_owner(t); t.shape_owner_set_transform(o, q[1]); t.shape_owner_add_shape(o, q[0])
	var pm := PhysicsMaterial.new(); pm.friction = k.grip; pm.bounce = k.bounce; t.physics_material_override = pm
	t.set_meta(&"surface", k.stuff); t.set_meta(&"g_radius", k.radius); t.set_meta(&"g_half", k.half); t.set_meta(&"girth", k.girth)
	t.collision_layer = Layers.SCRAPS if k.is_bit else Layers.LOOSE
	t.collision_mask = Layers.WORLD if k.is_bit else Layers.LOOSE_MASK
	t.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	if not k.is_bit: t.add_to_group(&"loose")
	return t

## Makes a thing real: it, what it stands on and what stands on it.
func give_body(i: int, stir_it := false) -> InsideThing:
	if state[i] != REST: return body[i]
	var root := i
	while carrier[root] >= 0 and state[carrier[root]] == REST: root = carrier[root]
	_give(root, stir_it)
	return body[i]

func _give(i: int, stir_it: bool) -> void:
	if state[i] == REST and not kind[i].ghost:
		var k := kind[i]; var pool := _pool(k); var t: InsideThing = pool.pop_back() if not pool.is_empty() else _body_of(k)
		t.item = i; t.hp = k.hp - hurt[i]; t.gone = false; t.slow_for = 0.0
		t.collision_layer = Layers.SCRAPS if k.is_bit else Layers.LOOSE; t.collision_mask = Layers.WORLD if k.is_bit else Layers.LOOSE_MASK
		t.linear_velocity = Vector3.ZERO; t.angular_velocity = Vector3.ZERO
		t.freeze = hung[i] == 1
		t.transform = at[i]
		add_child(t); t.reset_physics_interpolation()
		t.force_update_transform(); t.sleeping = not stir_it       # in this order: its new place wakes it, also a tick later
		body[i] = t; state[i] = BODY; _new += 1
		if row[i] < 0: _show(i, REAL)
		if stir_it and not t.freeze: stir(t)
		else: resting.append(t)
	if tops.has(i): for n in tops[i]: _give(n, stir_it)

func _take_body(t: InsideThing) -> void:
	var i := t.item
	if not t.freeze: at[i] = t.transform               # what hangs may be in the middle of a swing
	hurt[i] = t.kind.hp - t.hp; hung[i] = 1 if t.freeze else 0
	_part_from(t); _shelve(t); state[i] = REST
	if i < _bits_from: _show(i, cells[cell[i]].look)

func _part_from(t: InsideThing) -> void:
	resting.erase(t); awake.erase(t)
	if t.item >= 0: body[t.item] = null
	t.item = -1

## Back to the pool. What broke waits there for a moment before it is another thing: a hook or a palm
## that held it has to notice that it is gone.
func _shelve(who: Variant, broke := false) -> void:
	if not is_instance_valid(who): return
	var t := who as InsideThing
	if t.get_parent(): t.get_parent().remove_child(t)
	for m in [&"by", &"struck"]: if t.has_meta(m): t.remove_meta(m)
	t.hush(); t.can_sleep = true
	if broke: _drying.append([t, now + 0.5])
	else: _pool(t.kind).append(t)

## It moves: from now on it is one of the loose things that crash, get hurt and are looked after.
func stir(t: InsideThing) -> void:
	if t.gone or awake.has(t): return
	resting.erase(t); awake.append(t); t.slow_for = 0.0
	if not t.kind.is_bit: Wreck.adopt(t, t.kind.stuff)

func _lie_down(t: InsideThing) -> void:
	awake.erase(t); resting.append(t)
	var i := t.item; at[i] = t.transform
	if row[i] >= 0: (_rows[t.kind.id] as InsideRows).mm.set_instance_transform(row[i], at[i])
	if shade_row[i] >= 0: _shade.lay(shade_row[i], t.kind.stand, at[i])
	if carrier[i] >= 0:                                # it no longer stands where it stood
		var list: PackedInt32Array = tops[carrier[i]]; var n := list.find(i)
		if n >= 0: list.remove_at(n); tops[carrier[i]] = list
		carrier[i] = -1
	if i < _bits_from and not cells[cell[i]].box.grow(1.0).has_point(at[i].origin):
		var c := cells[cell[i]]; c.items.remove_at(c.items.find(i))
		if c.from >= 0: c.from = 0
		_into_cell(i, _house_at(at[i].origin))
		if cells[cell[i]].items.size() == 1: cells[cell[i]].look = CLOSE; _close.append(cells[cell[i]])

func _watch(dt: float) -> void:
	var woke: Array[InsideThing] = []
	for t in resting: if not t.sleeping and not t.freeze: woke.append(t)
	for t in woke: stir(t)
	var crowd := awake.size() > MOST_AWAKE or Wreck.moving.size() > 150
	_bedtime -= dt                                     # all of a heap in one tick, or each wakes the next
	var bed := _bedtime <= 0.0
	if bed: _bedtime = 0.35 if crowd else 1.0; _bed_rubble(crowd)
	for t: InsideThing in awake.duplicate():
		if t.gone: continue
		if t.sleeping: _lie_down(t); continue
		if t.burn > 0.0: InsideActs.jet(t, dt)
		if t.global_position.y < -25.0: remove(t.item); continue
		var slow := t.linear_velocity.length() + t.angular_velocity.length() * t.kind.radius < (0.8 if crowd else 0.4)      # its fastest corner
		t.slow_for = t.slow_for + dt if slow and t.can_sleep else 0.0
		if bed and t.slow_for > (0.25 if crowd else 0.8): t.sleeping = true; _lie_down(t)
	for i in range(_bits_from, kind.size()):
		if state[i] != GONE and until[i] > 0.0 and now > until[i]: until[i] = 0.0; _going.append([i, 0.3])

## Pieces of wall and cars lie in the same heaps. Wreck puts them to sleep in a rhythm of its own, and
## whichever is awake just now wakes all the others again, for good: so what lies still goes in this
## very tick too. (What counts as still is Wreck's own rule.)
func _bed_rubble(crowd: bool) -> void:
	for d: Debris in Wreck.moving.duplicate():
		if d.quiet > (0.35 if crowd else 0.6) and d.house and not d.topple and not d.sleeping and d.kg <= Wreck.HEAVY and d.linear_velocity.length_squared() < (0.2 if crowd else 0.03): Wreck._calm(d)
	for b: Variant in Wreck.others:
		if is_instance_valid(b) and not b is InsideThing and not b.sleeping and not b.freeze and Wreck._seen_v.has(b) and Wreck._seen_v[b][2] > 0.6 and Wreck._lies(b): b.sleeping = true

# ================================================================ what holds it

## A wall or floor is no longer what it was: whatever it held has to be looked at. Many small holes
## close to each other are one.
func _on_changed(area: AABB) -> void:
	for n in _shaken.size():
		if _shaken[n].grow(1.5).intersects(area) and _shaken[n].merge(area).get_longest_axis_size() < 16.0: _shaken[n] = _shaken[n].merge(area); return
	_shaken.append(area)

func _on_blast(where: Vector3, radius: float, _amount: float, _push: float, _by: Node) -> void:
	if _house_at(where) < 0: return
	hot(where, minf(radius + 1.0, 9.0), 1.0)
	jolt(where, radius * 2.0 + 3.0, 4.5)
	for c in _close:                                   # it comes now: everything near it at once
		if c.box.grow(radius).has_point(where):
			for i in c.items:
				if state[i] == REST and not kind[i].ghost and at[i].origin.distance_squared_to(where) < radius * radius and _new < 40: give_body(i)

func _on_down(b: Node) -> void:
	for q in houses:
		if q.node != b: continue
		_shaken.append(q.box); jolt(q.box.get_center(), q.box.size.length(), 5.0)

func _check_doubt() -> void:
	for n in mini(3, _shaken.size()):
		var a: AABB = _shaken.pop_back().grow(0.6)
		for c in cells:
			if not a.intersects(c.box): continue
			for i in c.items:
				if state[i] == GONE or carrier[i] >= 0: continue
				if a.has_point(at[i].origin) or (hung[i] == 0 and a.has_point(at[i].origin + Vector3.DOWN * 0.3)): _doubt[i] = true
	var left := 28
	for i: int in _doubt.keys():
		left -= 1
		if left < 0: break
		_doubt.erase(i)
		if state[i] == GONE or _held(i): continue
		var t := body[i]
		if t:
			if t.freeze: t.let_go()
			else: t.sleeping = false
			continue
		hung[i] = 0
		var far := 2500.0 if Wreck.moving.size() < 150 else 500.0
		if at[i].origin.distance_squared_to(_eye) < far and awake.size() < MOST_AWAKE and not kind[i].ghost: give_body(i, true)
		else: remove(i)

func _held(i: int) -> bool:
	var x := at[i]; var k := kind[i]; var a := x.origin; var b := a
	if hung[i] == 1:
		if k.hold == InsideKind.WALL: a += x.basis.z * 0.2; b -= x.basis.z * 0.35
		else: a += Vector3.DOWN * 0.15; b += Vector3.UP * 0.5
	else: a += Vector3.UP * 0.2; b += Vector3.DOWN * 0.35
	return not Phys.ray(self, a, b, Layers.WORLD).is_empty()

# ================================================================ breaking

## Takes a thing out of the world for good.
func remove(i: int) -> void:
	if state[i] == GONE: return
	var t := body[i]
	state[i] = GONE; until[i] = 0.0; sway.forget(i)
	_drop_row(i); _box_out(i); _shade_out(i)
	if t:
		t.gone = true; t.collision_layer = 0; t.collision_mask = 0
		_part_from(t); _shelve.call_deferred(t, true)  # not now: Wreck may be in the middle of its own list
	if tops.has(i):
		for n in tops[i]:
			carrier[n] = -1
			if body[n]: body[n].sleeping = false
			elif state[n] == REST: _doubt[n] = true
		tops.erase(i)

## Somebody else freed its body: the thing is gone, and this body never comes back to the pool.
func swallowed(t: InsideThing) -> void:
	var i := t.item
	t.gone = true; t.hush(); _part_from(t); remove(i)

func crumble(t: InsideThing, dir: Vector3, power: float, by: Node) -> void:
	if t.gone: return
	var i := t.item; var k := t.kind; var x := t.global_transform; var v := t.linear_velocity; var c := tint[i]
	remove(i)
	var mid := x * Vector3(0, k.top * 0.5 if k.hold != InsideKind.CEILING else k.top - k.half.y, 0)
	match k.stuff:
		&"wood": Fx.play(&"debris_break", mid, clampf(k.mass / 90.0, 0.35, 1.2) * power, dir)
		&"glass": Fx.play(&"glass_break", mid, clampf(k.mass / 60.0, 0.4, 1.2), dir)
		&"metal": Fx.play(&"metal_snap", mid, clampf(k.mass / 150.0, 0.4, 1.3) * power, dir); Fx.hit(mid, -dir if dir != Vector3.ZERO else Vector3.UP, 0.7 * power, &"metal")
		_: Fx.play(&"wall_break", mid, clampf(k.mass / 300.0, 0.3, 0.9), dir)
	Wreck.broke.emit(mid, CityPart.PROP, k.stuff, clampf(k.half.length(), 0.3, 2.5), t)
	for n in k.bits.size():
		var q: Array = k.bits[n]
		bit(q[0], x * (q[1] as Transform3D), v * 0.6 + dir * randf_range(1.0, 3.5) * power + (x.basis * (q[1] as Transform3D).origin).normalized() * randf_range(0.5, 2.0) + Vector3.UP * randf_range(0.2, 1.8), c)
	if k.act != &"": InsideActs.go(self, k, mid, dir, v, by)

## A piece that comes off. Answers its number, or -1 when there are too many already.
func bit(id: StringName, x: Transform3D, v: Vector3, color := Color.WHITE) -> int:
	var k := InsideKit.kind(id)
	if awake.size() > MOST_AWAKE + 30 or (k.is_bit and (_new > 30 or (awake.size() > MOST_AWAKE * 0.7 and randf() < 0.5))): return -1
	var i := -1
	if k.is_bit:
		for n in BITS:
			_next_bit = (_next_bit + 1) % BITS
			if state[_bits_from + _next_bit] == GONE: i = _bits_from + _next_bit; break
	else:
		var oldest := -1
		for n in PIECES:
			_next_piece = (_next_piece + 1) % PIECES
			var j := _bits_from + BITS + _next_piece
			if state[j] == GONE: i = j; break
			if oldest < 0 and body[j] and body[j].sleeping and at[j].origin.distance_squared_to(_eye) > 400.0: oldest = j
		if i < 0 and oldest >= 0: remove(oldest); i = oldest
	if i < 0: return -1
	kind[i] = k; at[i] = x.orthonormalized(); tint[i] = Color(color.r, color.g, color.b, 1.0) if k.is_bit else Color.WHITE; state[i] = REST; hurt[i] = 0.0; hung[i] = 0; carrier[i] = -1; shade_row[i] = -1
	until[i] = now + randf_range(6.0, 11.0) if k.is_bit else 0.0
	row[i] = (_rows[k.id] as InsideRows).add(i, at[i], tint[i])
	if row[i] < 0: state[i] = GONE; return -1
	_tris += _tris_of(k)
	_give(i, true)
	var t := body[i]; t.linear_velocity = v; t.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)) * (1.0 if k.is_bit else 0.4)
	if not k.is_bit: _shade_in(i)
	return i

func _shrink(dt: float) -> void:
	for n in range(_going.size() - 1, -1, -1):
		var i: int = _going[n][0]; _going[n][1] -= dt
		var s: float = _going[n][1] / 0.3
		if state[i] == GONE: _going.remove_at(n); continue
		if s <= 0.05: _going.remove_at(n); remove(i); continue
		if row[i] >= 0: var x := body[i].transform if body[i] else at[i]; (_rows[kind[i].id] as InsideRows).mm.set_instance_transform(row[i], x.scaled_local(Vector3.ONE * s))
