extends Node
## Autoload `Wreck`: everything that breaks and everything that lies about. It owns the loose
## bodies, tells the graphics card where they are, counts what they hit, and tidies up.
## What to call: docs/calls/destruction.md.

signal cracked(at: Vector3, body: Node, hp01: float)
signal broke(at: Vector3, role: int, stuff: StringName, size: float, body: Node)
signal strained(building: Node, at: Vector3, ratio: float)
signal giving_way(building: Node, at: Vector3, kg: float)   ## A storey can hold no more: what is above it goes in a moment, 4 to 16 ticks from now.
signal let_go(building: Node, at: Vector3, kg: float)
signal landed(at: Vector3, kg: float, speed: float)
signal building_down(building: Node)
signal changed(area: AABB)
signal blasted(at: Vector3, radius: float, amount: float, push: float, by: Node)   ## Just before a blast does its work.

const MOST := 520              ## Loose bodies in all.
const ROOM := 420              ## From here on new small pieces are dust and old ones are swept up.
## The same by quality (low, medium, high): loose pieces, how many of them move at once, how many
## small ones may come off in one tick. The others are dust.
const LIMITS := [[230, 90, 10], [330, 160, 18], [ROOM, 240, 26]]
const SLOTS := 2048            ## Rows for moving bodies (0 is "stands still", 1 holds the clock).
const CHUNK_ROWS := 176        ## 256 chunks a row.
const FADE := 0.65             ## Seconds a piece takes to shrink away.

var now := 0.0                 ## Seconds of play, stops in the pause menu.
var houses: Array[Breakable] = []
var live: Array[Debris] = []
var moving: Array[Debris] = []           ## Those of them that are awake.
var bedded: Array[Debris] = []           ## Heavy blocks that lie still: not simulated.
var others: Array[RigidBody3D] = []      ## Taken in with `adopt`.
var litter := Litter.new()               ## Those of them that are left of robots.
var making: Array[NewBlock] = []         ## Blocks in the making: their parts are still in their place.
var quality := 1:              ## 0 low, 1 medium, 2 high: how many pieces fly.
	set(q):
		quality = clampi(q, 0, 2)
		room = LIMITS[quality][0]
		most_awake = LIMITS[quality][1]
		new_per_tick = LIMITS[quality][2]
		litter.most = Litter.MOST[quality]
var room: int = LIMITS[1][0]
var most_awake: int = LIMITS[1][1]
var new_per_tick: int = LIMITS[1][2]

var _pool: Array[Debris] = []
var _kept := {}
var _by_slot := {}
var _free_slots := PackedInt32Array()
var _next_slot := 2
var _table := PackedFloat32Array()
var _table_img: Image
var _table_tex: ImageTexture
var _chunks := PackedFloat32Array()
var _chunks_img: Image
var _chunks_tex: ImageTexture
var _chunks_dirty := true
var _chunk_top := 0
var _chunk_free := {}          # size -> first rows
var _pieces := {}
var _cut_sets := {}            # WreckPiece -> CutSet
var _shade := ChunkShade.new()
var _dying: Array[Array] = []  # [when, slot, rows to give back]
var _made := 0
var _seen_v := {}              # adopted body -> [speed, spin] of the last tick
var _awake := 0
var _work: Array[int] = []

func _enter_tree() -> void:
	_table.resize(256 * 4 * (SLOTS >> 8) * 4)
	_put(0, Transform3D.IDENTITY)
	_table_img = Image.create_from_data(256 * 4, SLOTS >> 8, false, Image.FORMAT_RGBAF, _table.to_byte_array())
	_table_tex = ImageTexture.create_from_image(_table_img)
	_chunks.resize(256 * CHUNK_ROWS * 4)
	_chunks_img = Image.create_from_data(256, CHUNK_ROWS, false, Image.FORMAT_RGBAF, _chunks.to_byte_array())
	_chunks_tex = ImageTexture.create_from_image(_chunks_img)
	RenderingServer.global_shader_parameter_set(&"wreck_bodies", _table_tex)
	RenderingServer.global_shader_parameter_set(&"wreck_chunks", _chunks_tex)

func _ready() -> void:
	process_physics_priority = 50
	process_priority = 900
	_shade.make(256 * CHUNK_ROWS, self)

func _exit_tree() -> void:
	for t in _work:
		WorkerThreadPool.wait_for_task_completion(t)
	_work.clear()
	for d in _pool:
		if is_instance_valid(d):
			d.free()
	_pool.clear()
	for k: WreckPiece in _pieces.values():
		k.free_shapes()
	_pieces.clear()

# ================================================================ calls for everybody

## An explosion: breaks parts, throws loose things, hurts robots and the exo in reach.
func blast(at: Vector3, radius: float, amount: float, push := 0.0, by: Node = null) -> void:
	var home := Game.home()
	blasted.emit(at, radius, amount, push, by)
	Fx.play(&"blast", at, clampf(radius / 5.0, 0.4, 4.0))
	_busy += 1
	for b: Breakable in houses.duplicate():
		b.strike(b._home().affine_inverse() * at, Vector3.UP, amount, radius, null, -1, true)
	_done()
	var done: Array[Node] = []
	for n in Phys.around(home, at, radius, Layers.PLAYER | Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS, 96):
		var away := n.global_position - at
		var near01 := clampf(1.0 - away.length() / (radius * 1.25), 0.15, 1.0)
		var dir := (away.normalized() + Vector3.UP * 0.35).normalized() if away.length() > 0.05 else Vector3.UP
		var knock := push if push > 0.0 else amount * 14.0
		if n is Debris:
			var d := n as Debris
			if d.count() > 1 and d.house:
				d.house.strike(d.at_rest().affine_inverse() * at, Vector3.UP, amount, radius, d, -1, true)
			if is_instance_valid(d) and d.house and not d.freeze:
				d.sleeping = false
				d.linear_velocity += dir * near01 * minf(knock / maxf(d.mass, 40.0), 16.0)
			continue
		var r := Phys.receiver(n)
		# A plank or a torn-off wheel flies off, it is not gone from one picture to the next.
		var shove := minf(knock * near01, Phys.mass(n) * LIGHT_OFF)
		if r:
			if not done.has(r):
				done.append(r)
				var h := Hit.make(Hit.BLAST, amount * near01, at.lerp(n.global_position, 0.5), dir, by, null, shove)
				h.radius = radius
				Hit.deal(r, h)
		elif Phys.movable(n):
			Phys.push(n, dir * shove, n.global_position)

const LIGHT_OFF := 45.0        ## m/s, the most a blast gives anything

## One blow at a point, whatever is there. True when something broke.
func hit(at: Vector3, dir: Vector3, amount: float, radius := 0.0, kind := Hit.SLAM, by: Node = null) -> bool:
	var h := Hit.make(kind, amount, at, dir, by)
	h.radius = radius
	var done: Array[Node] = []
	for n in Phys.around(Game.home(), at, maxf(radius * 0.6, 0.35), Layers.WORLD | Layers.LOOSE, 16):
		var r := Phys.receiver(n)
		if r and not done.has(r):
			# The storeys of one building are one receiver each: tell the building once.
			var key: Node = (r as BreakBody).house if r is BreakBody else r
			if done.has(key):
				continue
			done.append(key)
			Hit.deal(r, h)
	return h.broke

## A big foot, a train, a falling crane: breaks everything of buildings inside a box. `amount` is
## what each part in it takes. `but` is left alone (the house on a robot's own back).
## Answers how many pieces came off.
func crush(box: AABB, xform: Transform3D, amount: float, vel: Vector3, but: Breakable = null) -> int:
	var n := 0
	var at := xform * box.get_center()
	var inv := xform.affine_inverse()
	var r := box.size.length() * 0.5
	for b: Breakable in houses.duplicate():
		if b == but:
			continue
		var m := b._home()
		n += b.crush_box(m.affine_inverse() * at, r, inv * m, box, amount, m.basis.inverse() * vel)
	for d: Debris in live.duplicate():
		if d.house and d.count() > 1 and d.global_position.distance_to(at) < r + d.reach:
			var m := d.at_rest()
			n += d.house.crush_box(m.affine_inverse() * at, r, inv * m, box, amount, m.basis.inverse() * vel, d)
	return n

## 0 to 1: how close the nearest support is to giving way (1 = sound).
func strength_at(at: Vector3) -> float:
	var s := weakest_support(at, 6.0)
	return 1.0 - clampf(s.get("ratio", 0.0), 0.0, 1.0)

## A column worth hitting near a point: {at, body, above_kg, ratio} or empty.
func weakest_support(near: Vector3, radius: float) -> Dictionary:
	var best := {}
	var score := -1.0
	for b in houses:
		for s: Dictionary in b.supports(near, radius):
			var v: float = s.ratio + s.above_kg / 400000.0
			if v > score:
				score = v
				best = s
	return best

## A burst water tank: a wave that shoves everything and stuns robots.
func burst(at: Vector3, dir: Vector3) -> void:
	if _flood:
		_flood.call(&"start", at, dir)

const FLOOD := "res://destruction/big/flood.gd"
var _flood: GDScript

## While you hold, tether or steer a loose thing it is never cleaned up.
func keep(body: RigidBody3D, on_ := true) -> void:
	if on_:
		_kept[body] = int(_kept.get(body, 0)) + 1
		body.can_sleep = false
		body.sleeping = false
		if body is Debris:
			rouse(body as Debris)
	elif _kept.has(body):
		_kept[body] -= 1
		if _kept[body] <= 0:
			_kept.erase(body)
			if is_instance_valid(body):
				body.can_sleep = true

## Somebody holds, tethers or steers it right now, or it is never cleaned up (meta `stay`: a car).
func is_kept(body: RigidBody3D) -> bool:
	return _kept.has(body) or body.has_meta(&"stay")

## Somebody holds, tethers or steers it right now.
func is_held(body: RigidBody3D) -> bool:
	return _kept.has(body)

## Takes a body in as a loose thing: group, layers, surface and a place in the count. For parts
## that come off a robot, bombs that were cut loose, and so on. Meta `stay`: never cleaned up.
func adopt(b: RigidBody3D, surface: StringName) -> void:
	b.add_to_group(&"loose")
	b.set_meta(&"surface", surface)
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	if b.max_contacts_reported < 4:
		b.max_contacts_reported = 4
	b.contact_monitor = true
	if not others.has(b):
		others.append(b)
		b.tree_exiting.connect(forget_body.bind(b), CONNECT_ONE_SHOT)
		if surface == &"robot":
			litter.add(b, now)

## Phys.push changed its speed by this much: that is no crash. Without it any sharp push on a thing
## that touches something would count as a blow.
func pushed(b: RigidBody3D, dv: Vector3) -> void:
	if b is Debris:
		rouse(b as Debris)
		(b as Debris).last_v += dv
		(b as Debris).pushed = Engine.get_physics_frames()
	elif _seen_v.has(b):
		_seen_v[b][0] += dv
		_seen_v[b][3] = Engine.get_physics_frames()

## How fast it is, with what it was pushed in this very tick: the node shows that only after the step.
static func speed_now(b: RigidBody3D) -> Vector3:
	return PhysicsServer3D.body_get_state(b.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)

func forget_body(b: RigidBody3D) -> void:
	others.erase(b)
	_seen_v.erase(b)
	_kept.erase(b)
	litter.drop(b)

## Wakes whatever lies in an area: what it rests on may be gone.
func wake(area: AABB) -> void:
	for d in live:
		if not d.in_moving and not d.settled and area.grow(d.reach).has_point(d.global_position):
			rouse(d)
	for b in others:
		if b.sleeping and area.grow(2.0).has_point(b.global_position):
			b.sleeping = false

## Bodies whose shapes changed go back into the physics. Inside this script's own tick and in a
## blast that waits until the end, because a storey that is hit ten times then is rebuilt once;
## a blow from somebody else is done with at once, so nobody walks through a wall that is away.
var redraw: Array[Breakable] = []       ## Houses whose drawing changed since the last picture.
var _outside: Array[Node] = []
var _busy := 0

func reenter(b: Node) -> void:
	if _busy == 0:
		b.call(&"back")
	elif not _outside.has(b):
		_outside.append(b)

func _done() -> void:
	_busy -= 1
	if _busy > 0:
		return
	var l := _outside
	_outside = []
	for b in l:
		if is_instance_valid(b):
			b.call(&"back")

## Wakes one piece. The engine tells nobody when a script wakes a body, and a piece that is not in
## `moving` does not move in the picture.
func rouse(d: Debris) -> void:
	if d.house == null or d.freeze:
		return
	d.sleeping = false
	if not d.in_moving:
		d.in_moving = true
		d.last_v = d.linear_velocity
		d.last_w = d.angular_velocity
		d.looked = Engine.get_physics_frames()
		d.quiet = 0.0
		moving.append(d)

## The building or wall behind a collider, or null.
func house_of(collider: Object) -> Breakable:
	if collider is BreakBody:
		return (collider as BreakBody).house
	if collider is Debris:
		return (collider as Debris).house
	return null

# ================================================================ pieces and tables

## The kit's piece, ready to break. Cut on first use; `prepare` does them all ahead of time.
func piece(id: Variant, plan: Object = null) -> WreckPiece:
	var src: Object = null
	if id is Object:
		src = id
		id = src.get(&"id")
	if _pieces.has(id):
		return _pieces[id]
	if src == null and plan:
		var kit: Variant = plan.get(&"kit")
		if kit is Dictionary:
			src = (kit as Dictionary).get(id)
	if src == null and ResourceLoader.exists("res://city/kit/kit.gd"):
		var s := load("res://city/kit/kit.gd") as GDScript
		src = s.call(&"piece", id)
	if src == null:
		push_error("No piece '%s' in the kit" % id)
		return null
	var w := WreckPiece.from_kit(src)
	w.no = _pieces.size()
	_pieces[id] = w
	WreckLook.layer(&"rubble")          # Read the list of layers here, not on the worker.
	WreckShelf.open()
	w.read()
	_work.append(WorkerThreadPool.add_task(w.make, true, "cut %s" % id))
	w.task = _work[-1]
	return w

## Something was built, and not all of it is ready yet for being hit. That goes by itself, a little
## in each picture; `await settle()` behind the loading cover waits for the end of it. A hit that
## comes earlier waits for its own pieces only.
var fresh := false
const A_PICTURE := 6000        ## Microseconds of each picture that go into it.

## Waits for all of it at once, for a test or a scene without a loading picture.
func prepare() -> void:
	while not _get_ready(1 << 60, true):
		pass

## Goes on drawing until nothing is left to do at the first hit: the pieces are cut and handed to
## the graphics card, and it has drawn each kind once.
func settle() -> void:
	while fresh or _cut_sets.values().any(func(s: CutSet) -> bool: return s.new > 0):
		await get_tree().process_frame

## True when everything is done. What the workers still cut is waited for, or left for a later picture.
func _get_ready(us: int, wait := false) -> bool:
	var until := Time.get_ticks_usec() + us
	var left := false
	for k: WreckPiece in _pieces.values():
		if k.ready and (k.n == 1 or _cut_sets.has(k)):
			continue
		if not wait and k.task >= 0 and not WorkerThreadPool.is_task_completed(k.task):
			left = true
			continue
		_finish(k)
		if k.n > 1:
			_set_of(k)
		if Time.get_ticks_usec() > until:
			return false
	# Everything a collapse needs is made here: nothing in play.
	while _pool.size() < ROOM + 60:
		_grow_pool(mini(_pool.size() + 24, ROOM + 60))
		if Time.get_ticks_usec() > until:
			return false
	if _flood == null and ResourceLoader.exists(FLOOD):
		_flood = load(FLOOD)
	fresh = left
	return not left

func _finish(k: WreckPiece) -> void:
	if k.ready:
		return
	if k.task >= 0:
		WorkerThreadPool.wait_for_task_completion(k.task)
		_work.erase(k.task)
		k.task = -1
	k.finish()

func _put(s: int, t: Transform3D) -> void:
	var o := s * 16
	var b := t.basis
	_table[o] = b.x.x; _table[o + 1] = b.y.x; _table[o + 2] = b.z.x; _table[o + 3] = t.origin.x
	_table[o + 4] = b.x.y; _table[o + 5] = b.y.y; _table[o + 6] = b.z.y; _table[o + 7] = t.origin.y
	_table[o + 8] = b.x.z; _table[o + 9] = b.y.z; _table[o + 10] = b.z.z; _table[o + 11] = t.origin.z

## What everything in one body went through (moving.gdshaderinc): cracks run over its pieces, more
## over some than over others, and its lamps burn (0), flicker (0.5) or are out (1).
func look(s: int, broken: float, dark: float) -> void:
	_table[s * 16 + 12] = broken
	_table[s * 16 + 14] = dark

func take_slot() -> int:
	var s := -1
	if not _free_slots.is_empty():
		s = _free_slots[-1]
		_free_slots.remove_at(_free_slots.size() - 1)
	elif _next_slot < SLOTS:
		_next_slot += 1
		s = _next_slot - 1
	if s >= 0:
		look(s, 0.0, 0.0)
	return s

func set_slot(s: int, t: Transform3D) -> void:
	_put(s, t)

func body_in(s: int) -> Debris:
	return _by_slot.get(s)

func set_chunk(i: int, s: int, dead_at: float, crack: float, shaking: float) -> void:
	var o := i * 4
	_chunks[o] = s
	_chunks[o + 1] = dead_at
	_chunks[o + 2] = crack
	_chunks[o + 3] = shaking
	_chunks_dirty = true

func take_chunks(n: int) -> int:
	var l: Variant = _chunk_free.get(n)
	if l != null and not (l as Array).is_empty():
		return (l as Array).pop_back()
	if _chunk_top + n > 256 * CHUNK_ROWS:
		return -1
	_chunk_top += n
	return _chunk_top - n

## All cut-up pieces of one kind: one draw call.
class CutSet extends RefCounted:
	var mm := MultiMesh.new()
	var node := MultiMeshInstance3D.new()
	var buf := PackedFloat32Array()
	var used := 0
	var spare := PackedInt32Array()
	var dirty := false
	var new := 8                 # pictures in which it is drawn although it is empty
	var stands := AABB()         # where they were cut up
	var met := AABB()            # where the loose ones are, as far as this round has come
	var met_any := false
	var roams := false           # on a house that walks: nobody knows where it is

	func meet(area: AABB) -> void:
		met = met.merge(area) if met_any else area
		met_any = true

	## At once, without waiting for the end of the round.
	func take_in(area: AABB) -> void:
		meet(area)
		if not node.custom_aabb.encloses(area):
			node.custom_aabb = node.custom_aabb.merge(area)

	## Tells the engine where they are, so that it draws none that the camera does not see.
	func fit() -> void:
		var area := stands.merge(met) if met_any else stands
		met_any = false
		area = ChunkShade.EVERYWHERE if roams else area.grow(LEEWAY)
		if area != node.custom_aabb:
			node.custom_aabb = area

func _set_of(k: WreckPiece) -> CutSet:
	if _cut_sets.has(k):
		return _cut_sets[k]
	_finish(k)
	var s := CutSet.new()
	s.mm.transform_format = MultiMesh.TRANSFORM_3D
	s.mm.use_custom_data = true
	s.mm.use_colors = true
	s.mm.mesh = k.chunk_mesh
	s.mm.instance_count = 48
	s.mm.custom_aabb = ChunkShade.EVERYWHERE
	s.mm.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	s.buf.resize(48 * 20)
	for i in 48:
		s.buf[i * 20 + 17] = 2.0
	s.mm.buffer = s.buf
	s.mm.visible_instance_count = 1
	s.node.multimesh = s.mm
	s.node.top_level = true
	s.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.node.custom_aabb = ChunkShade.EVERYWHERE
	s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF       # ChunkShade does that
	add_child(s.node)
	_cut_sets[k] = s
	return s

func add_cut(k: WreckPiece, t: Transform3D, c: Color, base: int, roams := false) -> int:
	_shade.put(k, t, base)
	return _new_row(k, t, c, roams, base, 1.0, 0.0)

func _new_row(k: WreckPiece, t: Transform3D, c: Color, roams: bool, first: int, mode: float, body: float) -> int:
	var s := _set_of(k)
	s.stands = t * k.bounds if s.used == s.spare.size() else s.stands.merge(t * k.bounds)
	s.roams = s.roams or roams
	s.take_in(s.stands)
	var row := s.used
	if not s.spare.is_empty():
		row = s.spare[-1]
		s.spare.remove_at(s.spare.size() - 1)
	else:
		s.used += 1
		if s.used > s.mm.instance_count:
			var n := s.mm.instance_count * 2
			var had := s.mm.instance_count
			s.buf.resize(n * 20)
			for i in range(had, n):
				s.buf[i * 20 + 17] = 2.0
			s.mm.instance_count = n
	var o := row * 20
	var b := s.buf
	b[o] = t.basis.x.x; b[o + 1] = t.basis.y.x; b[o + 2] = t.basis.z.x; b[o + 3] = t.origin.x
	b[o + 4] = t.basis.x.y; b[o + 5] = t.basis.y.y; b[o + 6] = t.basis.z.y; b[o + 7] = t.origin.y
	b[o + 8] = t.basis.x.z; b[o + 9] = t.basis.y.z; b[o + 10] = t.basis.z.z; b[o + 11] = t.origin.z
	b[o + 12] = c.r; b[o + 13] = c.g; b[o + 14] = c.b; b[o + 15] = c.a
	b[o + 16] = first; b[o + 17] = mode; b[o + 18] = body; b[o + 19] = 0.0
	s.buf = b
	s.dirty = true
	return row

func _free_row(k: WreckPiece, row: int) -> void:
	var s: CutSet = _cut_sets.get(k)
	if s:
		s.buf[row * 20 + 17] = 2.0
		s.spare.append(row)
		s.dirty = true

## A cut-up piece is gone for good: its row and its chunks are free again once it has shrunk away.
func give_back(k: WreckPiece, row: int, base: int) -> void:
	_leaving.append([now + FADE, k, row, base])

var _leaving: Array[Array] = []

func _drop_cut(k: WreckPiece, row: int, base: int) -> void:
	_free_row(k, row)
	if not _chunk_free.has(k.n):
		_chunk_free[k.n] = []
	(_chunk_free[k.n] as Array).append(base)

# ================================================================ torn pieces

## A part that comes down, or stays, while what it hung together with goes the other way is torn off
## there. It is still one part, and one shape in the physics; but it is drawn as its cut-up mesh, with
## some chunks missing at that side: rough edges with steel in them. All parts of a kind that miss
## the same chunks share one pattern of rows in the table of chunks, so a torn part costs a row of a
## drawing, and nothing else. Its cut-up mesh has far more triangles than the whole one, hence the limit.
const TORN := [130000, 330000, 600000]       ## Triangles of torn parts, by quality.

var torn_tris := 0
var _torn: Array[Array] = []                 # [house, part], the oldest first
var _patterns := {}                          # WreckPiece -> {missing chunks: [first row, missing chunks]}

## The rows that say which chunks of a kind are missing (`gone`: a bit for each) and what they say in
## the end: what would hang in the air goes too. Empty when too little would be left, or no room is.
func pattern(k: WreckPiece, gone: int) -> Array:
	if not _patterns.has(k):
		_patterns[k] = {}
	var known: Dictionary = _patterns[k]
	if known.has(gone):
		return known[gone]
	var got := []
	var all := k.in_one_piece(gone)
	if all >= 0:
		if known.has(all):
			got = known[all]
		else:
			var base := take_chunks(k.n)
			if base < 0:
				return []
			for c in k.n:
				set_chunk(base + c, 0, -1.0 if (all >> c) & 1 else 0.0, 0.0, 0.0)
			got = [base, all]
			known[all] = got
	known[gone] = got
	return got

## Draws a part as torn. Answers its row, -1 when there are too many of them already.
func add_torn(h: Breakable, p: int, first: int, body: int) -> int:
	var k := h.kind[p]
	_set_of(k)
	if torn_tris + k.tris > TORN[quality]:
		_mend(k.tris)
		if torn_tris + k.tris > TORN[quality]:
			return -1
	torn_tris += k.tris
	_torn.append([h, p])
	return _new_row(k, h.rest[p], h.tint[p], h.home_slot > 0, first, 1.25, body)

func show_torn(k: WreckPiece, row: int, first: int, body: int, shaking: float) -> void:
	var s: CutSet = _cut_sets[k]
	var o := row * 20
	s.buf[o + 16] = first
	s.buf[o + 18] = body
	s.buf[o + 19] = shaking
	s.dirty = true

func drop_torn(k: WreckPiece, row: int) -> void:
	torn_tris -= k.tris
	_free_row(k, row)

const TEARS := 300              ## Microseconds of a tick that go into it.
var _tears: Array[Array] = []   # [house, parts that go together, a 1 for each of them, how far it has come]

## These go together. Where they hung together with anything else, both sides are torn off. That is
## only for the eye, so it is done a little at a time.
func tear(h: Breakable, whole: PackedInt32Array, bits: PackedInt32Array) -> void:
	var goes := PackedByteArray()
	goes.resize(h.count)
	for p in whole:
		goes[p] = 1
	for e in bits:
		goes[e >> 6] = 1
	_tears.append([h, whole.duplicate(), goes, 0])

func _tear_on() -> void:
	if not may() and Engine.get_physics_frames() & 3 != 0:
		return
	var stop := Time.get_ticks_usec() + TEARS
	while not _tears.is_empty():
		var e: Array = _tears[0]
		if is_instance_valid(e[0]):
			var h: Breakable = e[0]
			var parts: PackedInt32Array = e[1]
			var goes: PackedByteArray = e[2]
			for i in range(e[3], parts.size()):
				h.tear_off(parts[i], goes)
				if Time.get_ticks_usec() > stop:
					e[3] = i + 1
					return
		_tears.pop_front()

## Makes room for a new one: the oldest that nobody sees, or that lie far away, are drawn whole again.
func _mend(room_for: int) -> void:
	var cam := get_viewport().get_camera_3d()
	for i in mini(_torn.size(), 6):
		if torn_tris + room_for <= TORN[quality]:
			return
		var e: Array = _torn.pop_front()
		if not is_instance_valid(e[0]) or not (e[0] as Breakable).torn.has(e[1]):
			continue
		var h: Breakable = e[0]
		var at: Vector3 = h._where_is_slot(h.slot[e[1]]) * h.middle[e[1]]
		if cam and cam.global_position.distance_to(at) < 90.0 and cam.is_position_in_frustum(at):
			_torn.append(e)
		else:
			h.mend(e[1])

# ================================================================ loose bodies

func _grow_pool(n: int) -> void:
	while _pool.size() < n:
		var d := Debris.new()
		d.collision_layer = 0
		d.collision_mask = 0
		d.freeze = true
		d.contact_monitor = true
		d.max_contacts_reported = 4
		d.continuous_cd = false
		d.linear_damp = 0.02
		d.angular_damp = 0.12
		d.add_to_group(&"loose")
		_pool.append(d)

## A loose body from the pool with a row in the table, and nothing in it yet. Null when there is no
## row left. It belongs to nobody until `launch`.
func new_body() -> Debris:
	var s := take_slot()
	if s < 0:
		return null
	if _pool.is_empty():
		_grow_pool(8)
	var d: Debris = _pool.pop_back()
	d.slot = s
	d.el.clear()
	d.shape_no.clear()
	d.fading = false
	d.quiet = 0.0
	d.place = Vector3.INF
	d.placed = 0.0
	d.struck = 0.0
	d.waits = false
	d.torn = 0.0
	d.sure = false
	d.lost = PackedInt32Array()
	d.hang = null
	d.topple = null
	d.settled = false
	d.broken = 0.0
	look(s, 0.0, 0.5)                       # Its lamps flicker while it is made ready.
	PhysicsServer3D.body_clear_shapes(d.get_rid())
	return d

## It was not needed after all. `gone`: because its scene goes, which nothing can be taken out of any
## more. Then it goes too.
func put_back(d: Debris, gone := false) -> void:
	_free_slots.append(d.slot)
	d.house = null
	if d.get_parent():
		if gone:
			d.queue_free()
			return
		d.get_parent().remove_child(d)
	d.freeze = true
	_pool.append(d)

## The solid side of one whole part. `to`: from the building as built to the body.
func add_part(d: Debris, h: Breakable, p: int, to: Transform3D) -> void:
	var k := h.kind[p]
	var t := to * h.rest[p]
	var fit := h.fit_loose(p)
	for i in k.box_rid.size():
		d.add(k.box_rid[i], t * k.box_xf[i] * fit, p * 64)

## And of one chunk (part * 64 + chunk), with its place in the picture.
func add_chunk(d: Debris, h: Breakable, e: int, to: Transform3D) -> void:
	var p := e >> 6
	var c := e & 63
	var k := h.kind[p]
	var bt: Breakable.Bits = h.bits[p]
	set_chunk(bt.base + c, d.slot, 0.0, minf(bt.hurt[c] / (k.hp * Breakable.CHUNK_HP), 1.0) * 0.5, 0.0)
	d.add(k.hull_rid[c], to * h.rest[p], e + 1)

## Nothing in the city lies below street level (0): a loose thing with its middle down here is in the
## ground, where nobody sees it and the physics throws it about.
const UNDER := -0.9

## In a block of more parts than this only what carries is solid.
const BLOCK := 220

## Makes a loose body of whole parts and single chunks. `m` is where the thing they came from is
## now (rest space to world). Null when there is no room: then they are dust.
func loosen(h: Breakable, whole: PackedInt32Array, bits: PackedInt32Array, m: Transform3D, v: Vector3, w: Vector3, must := false) -> Debris:
	var mid: Vector3 = h._middle(whole, bits)
	var small := whole.is_empty() and bits.size() < 4
	if not small and whole.size() < 3:
		small = h.weight_of(whole, bits) < 1800.0
	var under := (m * mid).y < UNDER        # A falling block left it behind in the ground.
	if (small or under) and not must:
		_made += 1
		if under or _made > new_per_tick or _awake + _made > most_awake or live.size() > room:
			_to_dust(h, bits, m)
			for p in whole:
				h._vanish(p, _made < 40)
			return null
	var d := new_body()
	if d == null:
		_to_dust(h, bits, m)
		for p in whole:
			h._vanish(p, true)
		return null
	var s := d.slot
	d.parts = whole
	d.bits = bits
	var kg := 0.0
	var box := AABB(mid, Vector3.ZERO)
	var to := Transform3D(Basis.IDENTITY, -mid)
	var big := whole.size() > BLOCK
	for p in whole:
		h.state[p] = Breakable.LOOSE
		h.slot[p] = s
	for p in whole:
		kg += h.kg[p]
		box = box.merge(h.box[p])
		h._show(p, s, 0)
		if h.role[p] != Breakable.TRIM and (not big or h._structural(p)):
			add_part(d, h, p, to)
	for e in bits:
		var p := e >> 6
		kg += h.kg[p] * h.kind[p].share[e & 63]
		box = box.merge(h._chunk_box(p, e & 63))
		var bt: Breakable.Bits = h.bits[p]
		bt.where[e & 63] = s
		bt.last_slot[e & 63] = s
		add_chunk(d, h, e, to)
	if d.el.is_empty():
		# Nothing solid in it (trim only).
		for p in whole:
			h._vanish(p, true)
		put_back(d)
		return null
	if not whole.is_empty():
		tear(h, whole, bits)
	launch(d, h, m, mid, kg, box, v, w)
	return d

## A body that has all its shapes becomes a loose thing: from now on it moves, hits and is hit.
## `mid` and `box` in rest space, `m` from there to the world. `held`: somebody else moves it.
func launch(d: Debris, h: Breakable, m: Transform3D, mid: Vector3, kg: float, box: AABB, v: Vector3, w: Vector3, held := false) -> void:
	d.house = h
	d.born = now
	d.rest_inv = Transform3D(Basis.IDENTITY, -mid)
	d.reach = box.size.length() * 0.5
	d.far = (box.end - mid).max(mid - box.position).length()
	d.kg = kg
	d.mass = clampf(kg, 5.0, 4.0e5)
	d.max_contacts_reported = 96 if kg > HEAVY else (16 if d.count() > 6 else 4)
	d.physics_material_override = null
	d.set_meta(&"surface", h.kind[d.parts[0] if not d.parts.is_empty() else d.bits[0] >> 6].surface)
	if d.has_meta(&"by"):
		d.remove_meta(&"by")
	d.collision_layer = Layers.LOOSE
	# A big block is not held up by whoever is under it.
	d.collision_mask = Layers.LOOSE_MASK if kg < HEAVY else Layers.WORLD | Layers.LOOSE
	if not held:
		d.freeze = false
	d.can_sleep = true
	d.gravity_scale = 1.0
	var t := m * Transform3D(Basis.IDENTITY, mid)
	if not d.is_inside_tree():
		d.transform = t
		Game.home().add_child(d)
	d.global_transform = t
	d.reset_physics_interpolation()
	if not held:
		d.linear_velocity = v
		d.angular_velocity = w
	d.last_v = v
	d.last_w = w
	d.looked = Engine.get_physics_frames()
	d.sleeping = false
	d.batter(0.18)
	_by_slot[d.slot] = d
	live.append(d)
	moving.append(d)
	_to_meet.append(d)
	d.in_moving = true
	_put(d.slot, t * d.rest_inv)
	if v.length_squared() > FLYING * FLYING:
		h.meet(d, reach_of(d), true)

## A building goes with its scene: so does all that came off it.
func forget(h: Breakable) -> void:
	houses.erase(h)
	h.stop_falls(true)
	for d: Debris in live.duplicate():
		if d.house == h:
			lost(d)
			d.queue_free()
	for p: int in h.bits:
		var b: Breakable.Bits = h.bits[p]
		_drop_cut(h.kind[p], b.row, b.base)
	h.bits.clear()
	_tears = _tears.filter(func(e: Array) -> bool: return is_instance_valid(e[0]) and e[0] != h)
	for p: int in h.torn:
		drop_torn(h.kind[p], h.torn[p][1])
	h.torn.clear()
	for i in range(_leaving.size() - 1, -1, -1):
		if houses.is_empty():
			_drop_cut(_leaving[i][1], _leaving[i][2], _leaving[i][3])
			_leaving.remove_at(i)
	if h.home_slot > 0:
		_free_slots.append(h.home_slot)

## A loose body left the scene by itself (the arena was thrown away).
func lost(d: Debris) -> void:
	_nothing_from(d, true)
	d.fading = true
	live.erase(d)
	moving.erase(d)
	bedded.erase(d)
	d.in_moving = false
	_kept.erase(d)
	_by_slot.erase(d.slot)
	_free_slots.append(d.slot)
	d.house = null
	d.gone.emit()

## What was about to break off it does not any more.
func _nothing_from(d: Debris, gone: bool) -> void:
	for i in range(making.size() - 1, -1, -1):
		if making[i].from == d:
			making[i].cancel(gone)

func _to_dust(h: Breakable, bits: PackedInt32Array, _m: Transform3D) -> void:
	for e in bits:
		h.chunk_gone(e, now)

## New mass after a body lost some of its elements.
func reweigh(d: Debris) -> void:
	if d.house == null:
		return
	var kg := 0.0
	for p in d.parts:
		kg += d.house.kg[p]
	kg += d.house._kg_of(d.bits)
	d.kg = kg
	d.mass = clampf(kg, 5.0, 4.0e5)
	if d.settled:
		if d.rests_at == INF:
			loosen_bed(d)
	else:
		rouse(d)

## Blocks that came to lie on something (higher than `above`) that is going now: they fall again.
func unsettle(area: AABB, above: float) -> void:
	for d: Debris in live.duplicate():
		if d.settled and d.house and d.rests_at > above and area.intersects(d.where()):
			loosen_bed(d)

## A piece that starts inside a falling block: it does not bump into loose things for a moment.
func shy(d: Debris, secs: float) -> void:
	d.collision_mask = Layers.WORLD
	_shy.append([now + secs, d, d.slot])

var _shy: Array[Array] = []

## Ends a loose body: its pieces shrink away and it goes back in the pool.
func retire(d: Debris) -> void:
	if d.fading or d.house == null:
		return
	_nothing_from(d, false)
	d.fading = true
	d.topple = null
	d.gone.emit()
	_kept.erase(d)
	var h := d.house
	for p in d.parts:
		h._show(p, d.slot, 2)
		h._set_gone(p)
	for e in d.bits:
		h.chunk_gone(e, now)
	# The shrinking pieces still need their place for a moment.
	_dying.append([now + FADE, d.slot])
	_by_slot.erase(d.slot)
	live.erase(d)
	moving.erase(d)
	if d.settled:
		bedded.erase(d)
		d.settled = false
		d.on_what.clear()
	d.in_moving = false
	d.house = null
	d.parts = PackedInt32Array()
	d.bits = PackedInt32Array()
	d.collision_layer = 0
	d.collision_mask = 0
	d.freeze = true
	d._space = RID()
	d._deep = 0
	if d.get_parent():
		d.get_parent().remove_child(d)
	_pool.append(d)

# ================================================================ every tick

func _physics_process(dt: float) -> void:
	now += dt
	_t0 = Time.get_ticks_usec()
	_made = 0
	_presses = 0
	_busy += 1
	var from := Time.get_ticks_usec()
	for b: Breakable in houses.duplicate():
		b.tick(dt)
	took("houses", from)
	if not making.is_empty():
		from = Time.get_ticks_usec()
		for b: NewBlock in making.duplicate():
			if b.then.is_valid() and b.d:
				b.work()
		took("blocks in the making", from)
	from = Time.get_ticks_usec()
	_blows(dt)
	_tell()
	took("blows", from)
	from = Time.get_ticks_usec()
	_tidy()
	took("tidy", from)
	if not _tears.is_empty():
		from = Time.get_ticks_usec()
		_tear_on()
		took("torn edges", from)
	from = Time.get_ticks_usec()
	_done()
	took("back into the physics", from)

const SPARE := 2500             ## Microseconds of a tick that what can wait may use up.
const PRESSES := 3              ## Parts in a tick that give way a little under heavy blocks.
const THUDS := 8                ## Landings in a tick that are seen and heard: the hardest ones.

var _t0 := 0
var _presses := 0
var _heard: Array[Array] = []

## Is there still time in this tick for something that nobody misses if it comes later, or never?
func may() -> bool:
	return Time.get_ticks_usec() - _t0 < SPARE

## The moment when this share of that time is used up (Time.get_ticks_usec).
func until(share: float) -> int:
	return _t0 + int(SPARE * share)

## The hardest landings of this tick: thirty of them at once are one noise and one cloud.
func _tell() -> void:
	if _heard.size() > THUDS:
		_heard.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in mini(_heard.size(), THUDS):
		var h := _heard[i]
		Fx.thud(h[1], h[2], h[3], h[4])
	_heard.clear()

var counting := false           ## For the measuring scenes: `costs` keeps what took how long.
var costs: Array[Array] = []    ## [tick, what, milliseconds]

## Something that may take long, for the list of freezes. `from`: Time.get_ticks_usec() before it.
func took(what: String, from: int) -> void:
	Freezes.took(what, from)
	if counting:
		costs.append([Engine.get_physics_frames(), what, (Time.get_ticks_usec() - from) / 1000.0])

const HARD := 2.6              ## A change of speed (m/s) in one tick that counts as a blow.
const RUBBLE := 2500.0         ## Up to this many kg a loose piece is one of many.
const HEAVY := 25000.0         ## From this many kg on a loose block goes through what is too weak for it.
const TOUGH := 6500.0          ## Joules it costs to crush one point of a part's strength.

const SLOW := 4.0              ## Up to this speed (m/s) a piece is looked at in every second tick.

func _blows(dt: float) -> void:
	var fall := Vector3(0, -12.0 * dt, 0)          # what gravity adds in a tick
	_awake = 0
	# Somebody else's script may have woken one without a word: an eighth of all is looked at each tick.
	for i in range(Engine.get_physics_frames() % 8, live.size(), 8):
		if not live[i].in_moving and not live[i].sleeping:
			rouse(live[i])
	var tick := Engine.get_physics_frames()
	var odd := tick & 1 == 1
	var crowd := moving.size() > most_awake * 0.7
	var still := 0.2 if crowd else 0.03            # (m/s)^2 below which a small piece counts as at rest
	var wait := 0.35 if crowd else 0.6
	for d: Debris in moving.duplicate():
		if d.house == null:
			continue
		var big := d.kg > HEAVY
		if odd and not big and d.last_v.length_squared() < SLOW * SLOW:
			_awake += 1
			continue
		if d.topple:
			_awake += 1
			d.topple.tick(dt)
			continue
		if d.sleeping:
			moving.erase(d)
			d.in_moving = false
			_put(d.slot, d.global_transform * d.rest_inv)
			continue
		_awake += 1
		var v := d.linear_velocity if d.pushed != tick else speed_now(d)
		var n := clampi(tick - d.looked, 1, 2)
		var dv := v - d.last_v - fall * n
		d.looked = tick
		if big:
			var much := dv.length_squared()
			var hard := much > 1.0
			if d.waits:
				pass                                   # Its last blow has not had its turn yet.
			elif hard or (tick + d.slot) % 4 == 0:
				_hits.append([d.kg * (much if hard else 0.01), d, d.last_v, d.last_w, tick - n, d.slot])
				d.waits = true
			d.last_v = v
			d.last_w = d.angular_velocity
			d.quiet = 0.0 if hard else d.quiet + dt
			if d.quiet > 0.6 and v.length_squared() < 0.2:
				_calm(d)
			continue
		var w := d.angular_velocity
		if dv.length_squared() > HARD * HARD or (d.mass > 3000.0 and (w - d.last_w).length() * d.reach > 5.0):
			if v.length_squared() > maxf(d.last_v.length_squared(), FLYING * FLYING):
				d.house.meet(d, reach_of(d), true)       # Thrown, or blown away.
			if not d.waits:
				_hits.append([INF if _who(d) else d.kg * dv.length_squared(), d, d.last_v, d.last_w, tick - n, d.slot])
				d.waits = true
			d.quiet = 0.0
			d.last_v = v
			d.last_w = w
			continue
		d.quiet += dt * n
		d.last_v = v
		d.last_w = w
		if d.quiet > wait and v.length_squared() < still:
			_calm(d)
		elif d.quiet > 2.0 and now > d.placed:
			# Jammed between two others a piece trembles on for good, and all that touches it with it.
			if d.global_position.distance_squared_to(d.place) < 0.1:
				d.sleeping = true
			d.place = d.global_position
			d.placed = now + 1.5
	_deal_with(tick, dt)
	for b: RigidBody3D in others.duplicate():
		if not is_instance_valid(b):
			others.erase(b)
			continue
		if b.sleeping or b.freeze:
			_seen_v.erase(b)
			continue
		_awake += 1
		var was: Array = _seen_v.get(b, [b.linear_velocity, b.angular_velocity, 0.0, -1])
		var just: bool = was[3] == tick
		var v := speed_now(b) if just else b.linear_velocity
		var quiet: float = was[2] + dt
		if (v - (was[0] as Vector3) - fall).length_squared() > HARD * HARD:
			quiet = 0.0
			_blow(b, was[0], was[1], v)
		if is_instance_valid(b):
			_seen_v[b] = [speed_now(b) if just else b.linear_velocity, b.angular_velocity, quiet, -1]
			# What lies in rubble goes to sleep in the same tick as the rubble (see _calm).
			if quiet > 1.0 and not odd and _lies(b):
				b.sleeping = true

const BLOWS := 1800            ## Microseconds of a tick for blows. What is left then waits for the next.

## Blows that wait for their turn: [how hard, piece, its speed and spin before, the tick of these,
## its row].
var _hits: Array[Array] = []

## The hardest first. When time is up the rest waits a tick: ten blocks that land at once would stop
## the picture, and nobody sees which of them bursts a sixtieth of a second later. Small rubble
## does not wait, it is only heard then (see _blow).
func _deal_with(tick: int, dt: float) -> void:
	if _hits.is_empty():
		return
	var l := _hits
	_hits = []
	if l.size() > 1:
		l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var to := Time.get_ticks_usec() + BLOWS
	var first := true
	for x in l:
		if not is_instance_valid(x[1]):
			continue
		var d: Debris = x[1]
		if not d.waits or d.house == null or d.slot != x[5]:
			continue                               # It is gone; the body may be another piece by now.
		if not first and Time.get_ticks_usec() > to and d.kg > RUBBLE:
			x[0] *= 2.0
			_hits.append(x)
			continue
		first = false
		d.waits = false
		if d.freeze or d.topple or not d.is_inside_tree():
			continue
		if d.kg > HEAVY:
			_plough(d, x[2], x[3], d.linear_velocity, dt * (tick - int(x[4])))
		else:
			_blow(d, x[2], x[3], d.linear_velocity)
		if d.house:
			d.last_v = d.linear_velocity
			d.last_w = d.angular_velocity

## Rubble that only trembles comes to rest: one piece that never quite stops keeps its whole heap
## awake. Heavy blocks are bedded: they stand like the ground until what carries them goes.
## (Whoever calls it has seen that it hardly moves.)
func _calm(d: Debris) -> void:
	if d.angular_velocity.length_squared() > (0.02 if d.kg > HEAVY else 0.6) or not d.can_sleep:
		return
	# No taking turns here: only when all that is quiet sleeps in the same tick does none of it wake
	# its neighbours again.
	var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
	if st == null or st.get_contact_count() == 0:
		return
	if d.kg > HEAVY:
		if d.quiet > 1.0 - 0.5 * d.house.fallen_for():
			_bed(d, st)
		return
	# A car that lies in the heap has to sleep in the same tick too: awake, it wakes what it touches,
	# and so the whole heap, for good.
	for i in st.get_contact_count():
		var c := st.get_contact_collider_object(i) as RigidBody3D
		if c and not c is Debris and not c.sleeping and not c.freeze and _lies(c):
			c.sleeping = true
	d.sleeping = true

## Somebody else's thing that hardly moves and touches something.
func _lies(b: RigidBody3D) -> bool:
	return b.can_sleep and b.linear_velocity.length_squared() < 0.01 and b.angular_velocity.length_squared() < 0.06 and b.get_contact_count() > 0

func _bed(d: Debris, st: PhysicsDirectBodyState3D) -> void:
	d.on_what.clear()
	var seen := {}
	for i in st.get_contact_count():
		var c := st.get_contact_collider_object(i) as Node3D
		if c == null or not c.is_inside_tree() or st.get_contact_local_normal(i).y < 0.2:
			continue
		var part := -1
		if c is BreakBody:
			var cs := st.get_contact_collider_shape(i)
			if cs >= 0 and cs < (c as BreakBody).el.size():
				part = (c as BreakBody).el[cs]
		elif not c is Debris:
			continue
		var key := [c, part]
		if seen.has(key):
			continue
		seen[key] = true
		d.on_what.append([c, part, (c as Debris).slot if c is Debris else 0, c.global_position])
	d.linear_velocity = Vector3.ZERO
	d.angular_velocity = Vector3.ZERO
	d.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	d.freeze = true
	d.settled = true
	d.rests_at = INF
	bedded.append(d)
	_rest(d)

func _rest(d: Debris) -> void:
	moving.erase(d)
	d.in_moving = false
	if d.is_inside_tree():
		_put(d.slot, d.global_transform * d.rest_inv)

## Is what the bedded blocks lie on still there?
func _look_under() -> void:
	for d: Debris in bedded.duplicate():
		if not is_instance_valid(d) or d.house == null or not d.settled:
			bedded.erase(d)
			continue
		for s: Array in d.on_what:
			var c: Variant = s[0]
			var gone := not is_instance_valid(c) or not (c as Node3D).is_inside_tree()
			if not gone and c is Debris:
				gone = (c as Debris).house == null or (c as Debris).slot != s[2] or (c as Debris).global_position.distance_squared_to(s[3]) > 0.06
			elif not gone and s[1] >= 0:
				var o := (c as BreakBody).house
				gone = o == null or o.state[s[1] >> 6] > Breakable.CUT
			if gone:
				loosen_bed(d)
				break

## A block that lay still is a loose body again.
func loosen_bed(d: Debris) -> void:
	if not d.settled or d.house == null:
		return
	bedded.erase(d)
	d.settled = false
	d.on_what.clear()
	d.freeze = false
	d.collision_mask = Layers.LOOSE_MASK if d.kg < HEAVY else Layers.WORLD | Layers.LOOSE
	d.sleeping = false
	d.quiet = 0.0
	d.last_v = Vector3.ZERO
	d.last_w = Vector3.ZERO
	d.looked = Engine.get_physics_frames()
	if not d.in_moving:
		moving.append(d)
		d.in_moving = true

## A loose body was stopped by something: hurt that, hurt itself.
func _blow(b: RigidBody3D, v0: Vector3, w0: Vector3, v1: Vector3) -> void:
	var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
	if st == null:
		return
	var n := st.get_contact_count()
	if n == 0:
		return
	var best := -1
	var most := -1.0
	for i in n:
		var j := st.get_contact_impulse(i).length_squared()
		if j > most:
			most = j
			best = i
	var at := st.get_contact_local_position(best)
	var nrm := st.get_contact_local_normal(best)
	var other := st.get_contact_collider_object(best) as Node
	if other and not other.is_inside_tree():
		other = null                       # It broke up earlier in this very tick.
	var arm := at - b.global_position
	var vc := v0 + w0.cross(arm)
	var ov := Phys.velocity_at(other, at)
	var speed := absf((vc - ov).dot(nrm))
	speed = maxf(speed, (v1 - v0).length())
	if speed < HARD:
		return
	var d := b as Debris
	if d:
		d.batter(minf(speed * 0.03, 0.3))
	var heavy := minf(b.mass, 9000.0)
	# Whoever runs into a piece that lies there is not hit by it: only the speed it brought counts.
	var hard := speed
	if other is CharacterBody3D:
		hard = maxf(vc.dot(((other as Node3D).global_position + Vector3.UP - at).normalized()), 0.0)
	var points := Hit.crush_points(heavy, hard)
	_heard.append([b.mass * speed * speed, at, b.mass, speed, b.get_meta(&"surface", &"concrete")])
	var broke_it := false
	var took := 0.0
	var t: float = d.struck if d else float(b.get_meta(&"struck", 0.0))
	# Rubble that nobody threw does not crack the big block it lands on: that would cut the block up
	# into thousands of pieces, and nobody could tell in the dust. Walls it only hurts when there is
	# time, and hard enough.
	var idle := false
	if d and d.kg < RUBBLE and _who(b) == null:
		if other is Debris:
			idle = (other as Debris).kg > HEAVY or not may()
		elif other is BreakBody:
			idle = points < 12.0 or not may()
	if points > 4.0 and not idle and now >= t and is_instance_valid(other):
		var h := Hit.make(Hit.CRUSH, points, at, vc, _who(b), b)
		h.speed = hard
		h.shape = st.get_contact_collider_shape(best)
		h.radius = _girth(b) + 0.4                 # The hole has to let it through.
		if not (other is Debris and (other as Debris).mass < b.mass * 0.25):
			took = Hit.deal(other, h)
		broke_it = h.broke
		var again := now + (0.03 if broke_it else 0.12)
		if d: d.struck = again
		else: b.set_meta(&"struck", again)
	if b.has_method(&"crashed"):
		b.call(&"crashed", points, at, vc.normalized(), other)
	if b.mass > 1500.0 and speed > 4.0:
		landed.emit(at, b.mass, speed)
	if d and d.house and (d.kg > RUBBLE or may()):
		d.house.crash(d, at, speed)
		if not is_instance_valid(d) or d.house == null:
			return
	if broke_it and is_instance_valid(b) and not b.freeze:
		# What it cost to break that is gone, the rest is still speed.
		var had := maxf(0.5 * b.mass * speed * speed / 3000.0, 0.1)
		b.linear_velocity = v0 * clampf(sqrt(clampf(1.0 - took / had, 0.0, 1.0)), 0.35, 0.95)
		b.angular_velocity = w0.lerp(b.angular_velocity, 0.4)

## Half as wide as it is, the way it goes through a wall.
func _girth(b: RigidBody3D) -> float:
	if b is Debris:
		return clampf((b as Debris).reach * 0.55, 0.3, 2.2)
	if not b.has_meta(&"girth"):
		var g := 0.4
		for c in b.get_children():
			var shape := (c as CollisionShape3D).shape if c is CollisionShape3D else null
			var e := Vector3.ONE * 0.4
			if shape is SphereShape3D:
				e = Vector3.ONE * (shape as SphereShape3D).radius
			elif shape is BoxShape3D:
				e = (shape as BoxShape3D).size * 0.5
			elif shape is CapsuleShape3D:
				e = Vector3((shape as CapsuleShape3D).radius, (shape as CapsuleShape3D).height * 0.5, (shape as CapsuleShape3D).radius)
			elif shape is CylinderShape3D:
				e = Vector3((shape as CylinderShape3D).radius, (shape as CylinderShape3D).height * 0.5, (shape as CylinderShape3D).radius)
			elif shape is ConvexPolygonShape3D:
				var bx := AABB()
				for q in (shape as ConvexPolygonShape3D).points:
					bx = bx.expand(q)
				e = bx.size * 0.5
			var l := [e.x, e.y, e.z]
			l.sort()
			g = maxf(g, l[1])
		b.set_meta(&"girth", clampf(g, 0.3, 2.2))
	return b.get_meta(&"girth")

## Who threw it, if somebody did.
func _who(b: Node) -> Node:
	if not b.has_meta(&"by"):
		return null
	var by: Variant = b.get_meta(&"by")
	return by if is_instance_valid(by) else null

## A heavy block against whatever it touches. What it presses with (its weight, and much more when
## it is stopped) is shared out over the points it touches the way a stiff block does it. What can
## not take that gives way: rubble goes to dust, walls and columns of any building burst, and so do
## the block's own parts at the bottom. Breaking them costs the block speed: so many joules each.
func _plough(d: Debris, v0: Vector3, w0: Vector3, v1: Vector3, dt: float) -> void:
	var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
	if st == null:
		return
	var h := d.house
	var com := d.global_position + st.center_of_mass
	var stop := v1 - v0 + Vector3(0, 12.0 * dt, 0)
	# What stops it gives way over a hand's breadth or two, so a slow bump is hardly more than its
	# weight and a fall from ten metres is twenty times that.
	var force := d.kg * (1.0 + stop.length_squared() / 7.2)
	# Lying still it does not grind itself and the heap under it to dust. And a fall has an end: some
	# seconds after the last storey came down only a real drop still breaks something, or blocks sink
	# through their own rubble for a quarter of a minute and keep all of it moving.
	var old := h.fallen_for()
	var slow := lerpf(1.6, 20.0, old)
	var patient := 1.0 if stop.length_squared() > slow or v0.length_squared() > slow else 4.0 + 60.0 * old
	var at := PackedVector3Array()
	var mine := PackedInt32Array()
	var who: Array[Node] = []
	var theirs := PackedInt32Array()
	var seen := {}
	var way := Vector3.ZERO
	for i in st.get_contact_count():
		var c := st.get_contact_collider_object(i) as Node
		if c == null or not c.is_inside_tree():
			continue
		var ls := st.get_contact_local_shape(i)
		var me := d.el[ls] if ls >= 0 and ls < d.el.size() else -1
		var them := -1
		if c is BreakBody or c is Debris:
			var el: PackedInt32Array = c.get(&"el")
			var cs := st.get_contact_collider_shape(i)
			if cs >= 0 and cs < el.size():
				them = el[cs]
		var key := (c.get_instance_id() % 1000003) * 16777216 + (them + 1) * 65536 + me + 1
		if seen.has(key):
			continue
		seen[key] = true
		way += st.get_contact_local_normal(i)
		at.append(st.get_contact_local_position(i))
		mine.append(me)
		who.append(c)
		theirs.append(them)
	var n := at.size()
	if n == 0:
		return
	var load: PackedFloat32Array
	if absf(way.normalized().y) > 0.5:
		load = Breakable.share_out(at, PackedFloat32Array(), force, com.x, com.z)
	else:
		load.resize(n)
		load.fill(force / n)
	var speed := 0.0
	var worst := com
	var held := 0.0
	var freed := 0.0
	var cost := 0.0
	var eaten := PackedInt32Array()
	var broken := {}                     # house -> parts of standing buildings that burst
	var wish: Array[Array] = []          # [times too much, house, part, where, body]: what bends under it
	var flat := 0
	for i in n:
		var N := load[i]
		var c := who[i]
		if not is_instance_valid(c) or not c.is_inside_tree():
			continue
		var vc := (v0 + w0.cross(at[i] - com) - Phys.velocity_at(c, at[i])).dot(-way.normalized())
		if vc > speed:
			speed = vc
			worst = at[i]
		if theirs[i] < 0 and not c is StaticBody3D and Phys.receiver(c):
			# Somebody is under it.
			if vc > 1.0 and now >= d.struck:
				d.struck = now + 0.12
				var hit_ := Hit.make(Hit.CRUSH, Hit.crush_points(9000.0, maxf(vc, 3.0)), at[i], v0, _who(d), d)
				hit_.speed = vc
				Hit.deal(c, hit_)
			continue
		var them := INF
		var gave := false
		if theirs[i] >= 0:
			var o: Breakable = c.get(&"house")
			var q := theirs[i] >> 6
			if c is Debris and (c as Debris).kg < d.kg * 0.04:
				them = 7000.0 + (c as Debris).kg * 5.0
				if N > them * patient and flat < 8 and not is_kept(c as Debris):
					flat += 1
					retire(c as Debris)
					cost += 40000.0
					gave = true
			elif o:
				if o._fuse.has(q):
					held += N          # It goes at its own moment.
					continue
				them = o.bears(q)
				if N > them * 3.0 and c is BreakBody:
					if not broken.has(o):
						broken[o] = PackedInt32Array()
					if not (broken[o] as PackedInt32Array).has(q):
						var l: PackedInt32Array = broken[o]
						l.append(q)
						broken[o] = l
						cost += o.kind[q].hp * TOUGH
					gave = true
				elif N > them:
					if c is BreakBody and o._cap.has(q):
						o.press(q, at[i], N / them, c)
					else:
						wish.append([N / them, o, q, at[i], c])
		if mine[i] >= 0:
			var own := h.holds(mine[i], d)
			if N > own * 1.4 * patient and own < them * 2.0 and not eaten.has(mine[i]) and eaten.size() < 18:
				eaten.append(mine[i])
				cost += h.kind[mine[i] >> 6].hp * TOUGH * (1.0 if (mine[i] & 63) == 0 else 0.2)
				gave = true
		if gave:
			freed += N
		else:
			held += N
	if wish.size() > 1:
		wish.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for w in wish:
		if _presses >= PRESSES or (_presses > 0 and not may()):
			break
		_presses += 1
		if is_instance_valid(w[4]) and (w[4] as Node).is_inside_tree() and is_instance_valid(w[1]):
			(w[1] as Breakable).press(w[2], w[3], w[0], w[4])
		if d.house == null:
			return
	if speed > 2.0:
		d.batter(minf(speed * 0.02, 0.2))
		_heard.append([d.mass * speed * speed, worst, d.mass, speed, d.get_meta(&"surface", &"concrete")])
	if d.kg > 60000.0 and speed > 4.0:
		landed.emit(worst, d.kg, speed)
	for o: Breakable in broken:
		o.burst_all(broken[o])
	if not eaten.is_empty() and d.house:
		d.house.eat(d, eaten, worst, way.normalized(), maxf(speed, 1.0))
	if freed > 0.0 and is_instance_valid(d) and d.house:
		var e := 0.5 * d.kg * maxf(v0.length_squared(), 0.01)
		var keep_ := sqrt(clampf(1.0 - cost / e, 0.0, 1.0))
		var share := freed / (freed + held)
		d.linear_velocity = v1.lerp(v0 * keep_ + Vector3(0, -12.0 * dt, 0), share)
		d.angular_velocity = d.angular_velocity.lerp(w0 * lerpf(1.0, keep_, 0.5), share)
		d.quiet = 0.0
		d.sleeping = false

## Pieces a tick that are looked at to see whether loose blocks still hang together (15 us each).
const LOOKS := 40

func _tidy() -> void:
	# Give back what has finished shrinking.
	while not _dying.is_empty() and _dying[0][0] <= now:
		var e: Array = _dying.pop_front()
		_free_slots.append(e[1])
	while not _shy.is_empty() and _shy[0][0] <= now:
		var e: Array = _shy.pop_front()
		if is_instance_valid(e[1]) and (e[1] as Debris).house and (e[1] as Debris).slot == e[2]:
			(e[1] as Debris).collision_mask = Layers.LOOSE_MASK
	while not _leaving.is_empty() and _leaving[0][0] <= now:
		var e: Array = _leaving.pop_front()
		_drop_cut(e[1], e[2], e[3])
	if Engine.get_physics_frames() % 6 == 0:
		_look_under()
	# Fell out of the world, or got stuck in the ground: a sixteenth of them is asked each tick.
	for i in range(moving.size() - 1 - Engine.get_physics_frames() % 16, -1, -16):
		var d := moving[i]
		if d.is_inside_tree() and d.global_position.y < UNDER and d.topple == null and _is_under(d):
			retire(d)
	# Blocks that lost something: do they still hang together? A few pieces a tick, for all of them.
	var looks := LOOKS
	for d in moving:
		if d.hang == null and (d.torn == 0.0 or now < d.torn):
			continue
		var had := live.size()
		looks -= d.house.look_on(d, looks)
		if looks <= 0 or live.size() != had:            # what came off is enough for one tick
			break
	_sweep()
	litter.look(now)

## Is all of it in the ground?
func _is_under(d: Debris) -> bool:
	if d.global_position.y + d.far < 0.0:
		return true
	var h := d.house
	var m := d.at_rest()
	var row := Vector3(m.basis.x.y, m.basis.y.y, m.basis.z.y)
	var up := row.abs() * 0.5
	for p in d.parts:
		if m.origin.y + row.dot(h.middle[p]) + up.dot(h.box[p].size) > 0.1:
			return false
	for e in d.bits:
		var bx := h._chunk_box(e >> 6, e & 63)
		if m.origin.y + row.dot(bx.get_center()) + up.dot(bx.size) > 0.1:
			return false
	return true

var _broom := 0

## Too many pieces: old small ones go, but never one that carries another, or the heap would start
## to move again. Big ones stay as cover and as ammunition.
func _sweep() -> void:
	var tired := _awake > most_awake
	var full := live.size() > MOST - 20
	if not full and ((live.size() <= room and not tired) or Engine.get_physics_frames() % 5 != 0):
		return
	var gone := 0
	for look in mini(live.size(), 40):
		_broom += 1
		if _broom >= live.size():
			_broom = 0
		var d := live[_broom]
		if d.house == null or d.settled or d.topple or d.mass > (2500.0 if full else 900.0) or now - d.born < 2.5 or is_kept(d):
			continue
		if tired and live.size() <= room and (d.sleeping or d.linear_velocity.length_squared() > 2.0):
			continue
		if not full and _carries(d):
			continue
		retire(d)
		gone += 1
		if gone >= (6 if full else 2):
			break

func _carries(d: Debris) -> bool:
	var r := Phys.ray(d, d.global_position, d.global_position + Vector3.UP * (d.reach + 0.4), Layers.LOOSE, [d.get_rid()])
	return not r.is_empty()

func _process(_dt: float) -> void:
	if fresh:
		_get_ready(A_PICTURE)
	# What hardly moves (less than 3 mm in a picture) is told to the card in every fourth picture.
	var beat := Engine.get_process_frames()
	for d in moving:
		if d.freeze or d.last_v.length_squared() + d.last_w.length_squared() > 0.03 or (beat + d.slot) & 3 == 0:
			_put(d.slot, d.get_global_transform_interpolated() * d.rest_inv)
	for h in houses:
		if h.frame and is_instance_valid(h.frame):
			_put(h.home_slot, h.frame.get_global_transform_interpolated() * h.frame_inv)
	for b in making:
		_put(b.d.slot, b.seen_at())
	_table[16] = now + dt_since_tick()
	_table_img.set_data(1024, SLOTS >> 8, false, Image.FORMAT_RGBAF, _table.to_byte_array())
	_table_tex.update(_table_img)
	if _chunks_dirty:
		_chunks_dirty = false
		_chunks_img.set_data(256, CHUNK_ROWS, false, Image.FORMAT_RGBAF, _chunks.to_byte_array())
		_chunks_tex.update(_chunks_img)
	for h in redraw:
		if is_instance_valid(h):
			h.hand_over()
	redraw.clear()
	_shade.hand_over()
	_census()
	# An empty set is drawn in its first pictures, behind the loading cover: whatever the card
	# has to build for it is built there. After that it costs nothing until something is cut.
	for s: CutSet in _cut_sets.values():
		if s.dirty:
			s.dirty = false
			if s.used == s.spare.size():
				s.used = 0
				s.spare.clear()
			s.mm.buffer = s.buf
			s.mm.visible_instance_count = maxi(s.used, 1)
			s.node.visible = s.used > 0 or s.new > 0
		elif s.new > 0:
			s.new -= 1
			s.node.visible = s.used > 0 or s.new > 0

const ROUND := 16              ## Pictures it takes to look at every loose body once.
const LEEWAY := 9.0            ## Metres round everything: a piece flies on until it is looked at again.
const FLYING := 12.0           ## Faster than this (m/s) a round takes too long: its drawing is told at once.

var _to_meet: Array = []
var _each := 1

## Goes through the loose bodies again and again, a few in each picture, and tells every drawing how
## far its pieces lie. What the camera and the sun do not see is not drawn then: a house that is
## shot to pieces behind your back costs nothing.
func _census() -> void:
	if _to_meet.is_empty():
		for s: CutSet in _cut_sets.values():
			if s.used > 0:
				s.fit()
		for h in houses:
			h.fit()
		_to_meet = live.duplicate()
		_each = maxi(ceili(_to_meet.size() / float(ROUND - 1)), 8)
		return
	for i in mini(_each, _to_meet.size()):
		var x: Variant = _to_meet.pop_back()
		if not is_instance_valid(x):
			continue                         # Its house went with the scene since the round began.
		var d: Debris = x
		if d.house == null:
			continue
		d.house.meet(d, reach_of(d))

## Everywhere a loose body can be until the next round has looked at it.
func reach_of(d: Debris) -> AABB:
	var at := d.global_position
	var r := d.far + 0.5 + d.linear_velocity.length() * 0.6
	if d.topple:
		# It turns round its foot, and its top is fast.
		r += d.topple.now_at(d.topple._foot).distance_to(at)
		at = d.topple._foot
	return AABB(at - Vector3.ONE * r, Vector3.ONE * r * 2.0)

func dt_since_tick() -> float:
	return Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
