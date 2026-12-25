extends Node
## Autoload `Wreck`: everything that breaks and everything that lies about. It owns the loose
## bodies, tells the graphics card where they are, counts what they hit, and tidies up.
## What to call: docs/calls/destruction.md.

signal cracked(at: Vector3, body: Node, hp01: float)
signal broke(at: Vector3, role: int, stuff: StringName, size: float, body: Node)
signal strained(building: Node, at: Vector3, ratio: float)
signal let_go(building: Node, at: Vector3, kg: float)
signal landed(at: Vector3, kg: float, speed: float)
signal building_down(building: Node)
signal changed(area: AABB)

const MOST := 520              ## Loose bodies in all.
const MOST_AWAKE := 240        ## Of those, moving at once.
const NEW_PER_TICK := 26       ## More than this many small pieces at once turn to dust.
const SLOTS := 2048            ## Rows for moving bodies (0 is "stands still", 1 holds the clock).
const CHUNK_ROWS := 176        ## 256 chunks a row.
const FADE := 0.65             ## Seconds a piece takes to shrink away.

var now := 0.0                 ## Seconds of play, stops in the pause menu.
var houses: Array[Breakable] = []
var live: Array[Debris] = []
var others: Array[RigidBody3D] = []      ## Taken in with `adopt`.
var quality := 1               ## 0 low, 1 medium, 2 high: how many pieces fly.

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
var _dying: Array[Array] = []  # [when, slot, rows to give back]
var _made := 0
var _seen_v := {}              # adopted body -> [speed, spin] of the last tick
var _awake := 0
var _work: Array[int] = []

func _enter_tree() -> void:
	_table.resize(256 * 3 * (SLOTS >> 8) * 4)
	_put(0, Transform3D.IDENTITY)
	_table_img = Image.create_from_data(256 * 3, SLOTS >> 8, false, Image.FORMAT_RGBAF, _table.to_byte_array())
	_table_tex = ImageTexture.create_from_image(_table_img)
	_chunks.resize(256 * CHUNK_ROWS * 4)
	_chunks_img = Image.create_from_data(256, CHUNK_ROWS, false, Image.FORMAT_RGBAF, _chunks.to_byte_array())
	_chunks_tex = ImageTexture.create_from_image(_chunks_img)
	RenderingServer.global_shader_parameter_set(&"wreck_bodies", _table_tex)
	RenderingServer.global_shader_parameter_set(&"wreck_chunks", _chunks_tex)

func _ready() -> void:
	process_physics_priority = 50
	process_priority = 900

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
	Fx.play(&"blast", at, clampf(radius / 5.0, 0.4, 4.0))
	for b: Breakable in houses.duplicate():
		b.strike(b._home().affine_inverse() * at, Vector3.UP, amount, radius, null, -1, true)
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
			if is_instance_valid(d) and d.house:
				d.sleeping = false
				d.linear_velocity += dir * near01 * minf(knock / maxf(d.mass, 40.0), 16.0)
			continue
		var r := Phys.receiver(n)
		if r:
			if not done.has(r):
				done.append(r)
				var h := Hit.make(Hit.BLAST, amount * near01, at.lerp(n.global_position, 0.5), dir, by, null, knock * near01)
				h.radius = radius
				Hit.deal(r, h)
		elif Phys.movable(n):
			Phys.push(n, dir * knock * near01, n.global_position)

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
	const FLOOD := "res://destruction/big/flood.gd"
	if ResourceLoader.exists(FLOOD):
		(load(FLOOD) as GDScript).call(&"start", at, dir)

## While you hold, tether or steer a loose thing it is never cleaned up.
func keep(body: RigidBody3D, on_ := true) -> void:
	if on_:
		_kept[body] = int(_kept.get(body, 0)) + 1
		body.can_sleep = false
		body.sleeping = false
	elif _kept.has(body):
		_kept[body] -= 1
		if _kept[body] <= 0:
			_kept.erase(body)
			if is_instance_valid(body):
				body.can_sleep = true

func is_kept(body: RigidBody3D) -> bool:
	return _kept.has(body) or body.has_meta(&"stay")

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
		b.tree_exiting.connect(_forget.bind(b), CONNECT_ONE_SHOT)

## Phys.push changed its speed by this much: that is no crash. Without it any sharp push on a thing
## that touches something would count as a blow.
func pushed(b: RigidBody3D, dv: Vector3) -> void:
	if b is Debris:
		(b as Debris).last_v += dv
	elif _seen_v.has(b):
		_seen_v[b][0] += dv

func _forget(b: RigidBody3D) -> void:
	others.erase(b)
	_seen_v.erase(b)
	_kept.erase(b)

## Wakes whatever lies in an area: what it rests on may be gone.
func wake(area: AABB) -> void:
	for d in live:
		if d.sleeping and area.grow(d.reach).has_point(d.global_position):
			d.sleeping = false
	for b in others:
		if b.sleeping and area.grow(2.0).has_point(b.global_position):
			b.sleeping = false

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
	_pieces[id] = w
	WreckLook.layer(&"rubble")          # Read the list of layers here, not on the worker.
	w.read()
	_work.append(WorkerThreadPool.add_task(w.cut_up, false, "cut %s" % id))
	w.task = _work[-1]
	return w

var fresh := false             ## Something was built since the last `prepare`.

## Waits for the cutting and warms the graphics card up, so nothing stutters at the first hit.
## Runs by itself in the frame after a building went up: build behind the loading picture.
func prepare() -> void:
	fresh = false
	for k: WreckPiece in _pieces.values():
		_finish(k)
		if k.n > 1:
			_set_of(k)
	_grow_pool(160)

func _finish(k: WreckPiece) -> void:
	if k.ready:
		return
	if k.task >= 0:
		WorkerThreadPool.wait_for_task_completion(k.task)
		_work.erase(k.task)
		k.task = -1
	k.finish()

func _put(s: int, t: Transform3D) -> void:
	var o := ((s >> 8) * 768 + (s & 255) * 3) * 4
	var b := t.basis
	_table[o] = b.x.x; _table[o + 1] = b.y.x; _table[o + 2] = b.z.x; _table[o + 3] = t.origin.x
	_table[o + 4] = b.x.y; _table[o + 5] = b.y.y; _table[o + 6] = b.z.y; _table[o + 7] = t.origin.y
	_table[o + 8] = b.x.z; _table[o + 9] = b.y.z; _table[o + 10] = b.z.z; _table[o + 11] = t.origin.z

func take_slot() -> int:
	if not _free_slots.is_empty():
		var s := _free_slots[-1]
		_free_slots.remove_at(_free_slots.size() - 1)
		return s
	if _next_slot < SLOTS:
		_next_slot += 1
		return _next_slot - 1
	return -1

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

func _set_of(k: WreckPiece) -> CutSet:
	if _cut_sets.has(k):
		return _cut_sets[k]
	_finish(k)
	var s := CutSet.new()
	s.mm.transform_format = MultiMesh.TRANSFORM_3D
	s.mm.use_custom_data = true
	s.mm.use_colors = true
	s.mm.mesh = k.chunk_mesh
	s.mm.instance_count = 16
	s.mm.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	s.buf.resize(16 * 20)
	for i in 16:
		s.buf[i * 20 + 17] = 2.0
	s.mm.buffer = s.buf
	s.mm.visible_instance_count = 1
	s.node.multimesh = s.mm
	s.node.top_level = true
	s.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.node.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 400, 800))
	add_child(s.node)
	_cut_sets[k] = s
	return s

func add_cut(k: WreckPiece, t: Transform3D, c: Color, base: int) -> int:
	var s := _set_of(k)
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
	b[o + 16] = base; b[o + 17] = 1.0; b[o + 18] = 0.0; b[o + 19] = 0.0
	s.buf = b
	s.dirty = true
	return row

## A cut-up piece is gone for good: its row and its chunks are free again once it has shrunk away.
func give_back(k: WreckPiece, row: int, base: int) -> void:
	_leaving.append([now + FADE, k, row, base])

var _leaving: Array[Array] = []

func _drop_cut(k: WreckPiece, row: int, base: int) -> void:
	var s: CutSet = _cut_sets.get(k)
	if s:
		s.buf[row * 20 + 17] = 2.0
		s.spare.append(row)
		s.dirty = true
	if not _chunk_free.has(k.n):
		_chunk_free[k.n] = []
	(_chunk_free[k.n] as Array).append(base)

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

## Makes a loose body of whole parts and single chunks. `m` is where the thing they came from is
## now (rest space to world). Null when there is no room: then they are dust.
func loosen(h: Breakable, whole: PackedInt32Array, bits: PackedInt32Array, m: Transform3D, v: Vector3, w: Vector3, must := false) -> Debris:
	var small := whole.is_empty() and bits.size() < 4
	if small and not must:
		_made += 1
		if _made > NEW_PER_TICK or _awake > MOST_AWAKE or live.size() > MOST:
			_to_dust(h, bits, m)
			return null
	var s := take_slot()
	if s < 0:
		_to_dust(h, bits, m)
		for p in whole:
			h._vanish(p, true)
		return null
	if _pool.is_empty():
		_grow_pool(8)
	var d: Debris = _pool.pop_back()
	d.house = h
	d.slot = s
	d.parts = whole
	d.bits = bits
	d.el.clear()
	d.shape_no.clear()
	d.fading = false
	d.born = now
	d.quiet = 0.0
	d.struck = 0.0
	var mid: Vector3 = h._middle(whole, bits)
	var kg := 0.0
	var box := AABB(mid, Vector3.ZERO)
	var rid := d.get_rid()
	PhysicsServer3D.body_clear_shapes(rid)
	var to := Transform3D(Basis.IDENTITY, -mid)
	d.rest_inv = to
	var big := whole.size() > 220
	var mine := {}
	for p in whole:
		mine[p] = true
	for p in whole:
		var k := h.kind[p]
		kg += h.kg[p]
		box = box.merge(h.box[p])
		h.state[p] = Breakable.LOOSE
		h.slot[p] = s
		h._show(p, s, 0)
		if h.role[p] == Breakable.TRIM or (big and not h._structural(p)):
			continue
		var fit := h.fit_loose(p, mine)
		for i in k.box_rid.size():
			d.add(k.box_rid[i], to * h.rest[p] * k.box_xf[i] * fit, p * 64)
	for e in bits:
		var p := e >> 6
		var c := e & 63
		var k := h.kind[p]
		kg += h.kg[p] * k.share[c]
		box = box.merge(h._chunk_box(p, c))
		var bt: Breakable.Bits = h.bits[p]
		bt.where[c] = s
		bt.last_slot[c] = s
		set_chunk(bt.base + c, s, 0.0, minf(bt.hurt[c] / (k.hp * Breakable.CHUNK_HP), 1.0) * 0.5, 0.0)
		d.add(k.hull_rid[c], to * h.rest[p], e + 1)
	if d.el.is_empty():
		# Nothing solid in it (trim only).
		for p in whole:
			h._vanish(p, true)
		_free_slots.append(s)
		_pool.append(d)
		return null
	d.reach = box.size.length() * 0.5
	d.mass = clampf(kg, 5.0, 4.0e5)
	d.max_contacts_reported = 16 if d.count() > 6 else 4
	d.physics_material_override = null
	d.set_meta(&"surface", h.kind[whole[0] if not whole.is_empty() else bits[0] >> 6].surface)
	if d.has_meta(&"by"):
		d.remove_meta(&"by")
	d.collision_layer = Layers.LOOSE
	d.collision_mask = Layers.LOOSE_MASK
	d.freeze = false
	d.can_sleep = true
	d.gravity_scale = 1.0
	var t := m * Transform3D(Basis.IDENTITY, mid)
	d.transform = t
	Game.home().add_child(d)
	d.global_transform = t
	d.reset_physics_interpolation()
	d.linear_velocity = v
	d.angular_velocity = w
	d.last_v = v
	d.last_w = w
	d.sleeping = false
	_by_slot[s] = d
	live.append(d)
	_put(s, t * d.rest_inv)
	return d

## A building goes with its scene: so does all that came off it.
func forget(h: Breakable) -> void:
	houses.erase(h)
	for d: Debris in live.duplicate():
		if d.house == h:
			lost(d)
			d.queue_free()
	for p: int in h.bits:
		var b: Breakable.Bits = h.bits[p]
		_drop_cut(h.kind[p], b.row, b.base)
	h.bits.clear()
	for i in range(_leaving.size() - 1, -1, -1):
		if houses.is_empty():
			_drop_cut(_leaving[i][1], _leaving[i][2], _leaving[i][3])
			_leaving.remove_at(i)
	if h.home_slot > 0:
		_free_slots.append(h.home_slot)

## A loose body left the scene by itself (the arena was thrown away).
func lost(d: Debris) -> void:
	d.fading = true
	live.erase(d)
	_kept.erase(d)
	_by_slot.erase(d.slot)
	_free_slots.append(d.slot)
	d.house = null
	d.gone.emit()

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
	d.mass = clampf(kg, 5.0, 4.0e5)
	d.sleeping = false

## Ends a loose body: its pieces shrink away and it goes back in the pool.
func retire(d: Debris) -> void:
	if d.fading or d.house == null:
		return
	d.fading = true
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
	d.house = null
	d.parts = PackedInt32Array()
	d.bits = PackedInt32Array()
	d.collision_layer = 0
	d.collision_mask = 0
	d.freeze = true
	if d.get_parent():
		d.get_parent().remove_child(d)
	_pool.append(d)

# ================================================================ every tick

func _physics_process(dt: float) -> void:
	now += dt
	_made = 0
	for b: Breakable in houses.duplicate():
		b.tick(dt)
	_blows(dt)
	_tidy()

const HARD := 2.6              ## A change of speed (m/s) in one tick that counts as a blow.

func _blows(dt: float) -> void:
	var g := Vector3(0, -12.0 * dt, 0)
	_awake = 0
	for d: Debris in live.duplicate():
		if d.sleeping or d.house == null:
			continue
		_awake += 1
		var v := d.linear_velocity
		var dv := v - d.last_v - g
		if dv.length_squared() > HARD * HARD or (d.mass > 3000.0 and (d.angular_velocity - d.last_w).length() * d.reach > 5.0):
			_blow(d, d.last_v, d.last_w, v)
			d.quiet = 0.0
		else:
			d.quiet += dt
			if d.mass > 2500.0 and v.length_squared() < 9.0 and (Engine.get_physics_frames() + d.slot) % 5 == 0:
				_lean(d)
		if d.house:
			d.last_v = d.linear_velocity
			d.last_w = d.angular_velocity
	for b: RigidBody3D in others.duplicate():
		if not is_instance_valid(b):
			others.erase(b)
			continue
		if b.sleeping or b.freeze:
			_seen_v.erase(b)
			continue
		_awake += 1
		var was: Array = _seen_v.get(b, [b.linear_velocity, b.angular_velocity])
		var v := b.linear_velocity
		if (v - (was[0] as Vector3) - g).length_squared() > HARD * HARD:
			_blow(b, was[0], was[1], v)
		if is_instance_valid(b):
			_seen_v[b] = [b.linear_velocity, b.angular_velocity]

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
	var heavy := minf(b.mass, 9000.0)
	var points := Hit.crush_points(heavy, speed)
	Fx.thud(at, b.mass, speed, b.get_meta(&"surface", &"concrete"))
	var broke_it := false
	var t: float = d.struck if d else float(b.get_meta(&"struck", 0.0))
	if points > 4.0 and now >= t and is_instance_valid(other):
		var h := Hit.make(Hit.CRUSH, points, at, vc, _who(b), b)
		h.speed = speed
		h.shape = st.get_contact_collider_shape(best)
		if b.mass > 1200.0:
			h.radius = clampf(minf(b.mass / 4000.0, 2.2), 0.8, 2.2)
		if not (other is Debris and (other as Debris).mass < b.mass * 0.25):
			Hit.deal(other, h)
		broke_it = h.broke
		if d: d.struck = now + 0.12
		else: b.set_meta(&"struck", now + 0.12)
	if b.has_method(&"crashed"):
		b.call(&"crashed", points, at, vc.normalized(), other)
	if b.mass > 1500.0 and speed > 4.0:
		landed.emit(at, b.mass, speed)
	if d and d.house:
		var ate := d.house.crash(d, st, at, nrm, vc, speed)
		if not is_instance_valid(d) or d.house == null:
			return
		if ate:
			d.linear_velocity = v0 * ate_keep(d) + Vector3(v1.x, 0, v1.z) * 0.1
			d.angular_velocity = w0 * 0.96
			return
	if broke_it and is_instance_valid(b):
		b.linear_velocity = v0 * 0.7
		b.angular_velocity = w0.lerp(b.angular_velocity, 0.4)

## Who threw it, if somebody did.
func _who(b: Node) -> Node:
	if not b.has_meta(&"by"):
		return null
	var by: Variant = b.get_meta(&"by")
	return by if is_instance_valid(by) else null

## A heavy thing that lies on something too weak for it goes through. The weight is shared out over
## what it lies on; whatever has more than it can take gets worn down.
func _lean(d: Debris) -> void:
	var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
	if st == null:
		return
	var n := st.get_contact_count()
	var under := {}          # what carries it -> [body, element, point]
	for i in n:
		if st.get_contact_local_normal(i).y < 0.4:
			continue
		var c := st.get_contact_collider_object(i)
		if c is BreakBody or c is Debris:
			var el: PackedInt32Array = c.get(&"el")
			var sh := st.get_contact_collider_shape(i)
			if sh >= 0 and sh < el.size():
				under[[c, el[sh]]] = st.get_contact_local_position(i)
				continue
		under[c] = null
	if under.is_empty():
		return
	var each := d.mass / under.size()
	for k: Variant in under:
		if not k is Array:
			continue
		var body: Node = k[0]
		if not is_instance_valid(body):
			continue
		var h: Breakable = body.get(&"house")
		if h == null or (body is Debris and (body as Debris).mass < d.mass * 0.2):
			continue
		var p: int = (k[1] as int) >> 6
		var over := each / h.bears(p)
		if over <= 1.0:
			continue
		var at: Vector3 = under[k]
		h.strike(h._where_is(body).affine_inverse() * at, Vector3.DOWN, h.kind[p].hp * clampf(0.12 * over, 0.1, 0.8), 1.3, body, p)
		d.quiet = 0.0
		d.sleeping = false
		if d.house == null:
			return

## A falling block that eats itself keeps most of its speed.
func ate_keep(d: Debris) -> float:
	return 0.86 if d.count() > 40 else 0.72

func _tidy() -> void:
	# Give back what has finished shrinking.
	while not _dying.is_empty() and _dying[0][0] <= now:
		var e: Array = _dying.pop_front()
		_free_slots.append(e[1])
	while not _leaving.is_empty() and _leaving[0][0] <= now:
		var e: Array = _leaving.pop_front()
		_drop_cut(e[1], e[2], e[3])
	# Fell out of the world.
	var i := 0
	while i < live.size():
		if live[i].is_inside_tree() and live[i].global_position.y < -30.0:
			retire(live[i])
		else:
			i += 1
	var spare := live.size() - (MOST - 60)
	var tired := _awake > MOST_AWAKE
	if spare <= 0 and not tired and Engine.get_physics_frames() % 20 != 0:
		return
	# The oldest small pieces go first; big ones stay as cover and as ammunition.
	var look := 0
	for d: Debris in live.duplicate():
		if d.house == null or is_kept(d):
			continue
		var age: float = now - d.born
		var small: bool = d.mass < 420.0
		if (spare > 0 and small and age > 2.0) or (d.sleeping and small and age > 40.0) or (tired and small and age > 3.5 and d.linear_velocity.length() < 1.5):
			retire(d)
			spare -= 1
			look += 1
			if look >= 6:
				break

func _process(_dt: float) -> void:
	if fresh:
		prepare()
	for d in live:
		if not d.sleeping:
			_put(d.slot, d.get_global_transform_interpolated() * d.rest_inv)
	for h in houses:
		if h.frame and is_instance_valid(h.frame):
			_put(h.home_slot, h.frame.get_global_transform_interpolated() * h.frame_inv)
	_table[12] = now + dt_since_tick()
	_table_img.set_data(768, SLOTS >> 8, false, Image.FORMAT_RGBAF, _table.to_byte_array())
	_table_tex.update(_table_img)
	if _chunks_dirty:
		_chunks_dirty = false
		_chunks_img.set_data(256, CHUNK_ROWS, false, Image.FORMAT_RGBAF, _chunks.to_byte_array())
		_chunks_tex.update(_chunks_img)
	for s: CutSet in _cut_sets.values():
		if s.dirty:
			s.dirty = false
			s.mm.buffer = s.buf
			s.mm.visible_instance_count = maxi(s.used, 1)

func dt_since_tick() -> float:
	return Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
