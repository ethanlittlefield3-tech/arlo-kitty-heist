class_name NewBlock
extends RefCounted
## A loose body in the making. Half a building has a thousand parts: to make one body of them in
## the tick in which it goes would stop the picture. So it is made ahead, a few parts in each tick,
## while they are all still in their place: its shapes are put together in a body that is nowhere
## yet, and the drawings of its parts change over to its row of the table, which says until then
## what theirs says. When everything is in it, what is left to do takes a millisecond (`let_go`).
##
## Meanwhile anything can happen to the parts. Whatever is not in its place any more by then has
## found its own way, and is taken out of the body again.

var h: Breakable
var from: Debris                      ## The loose block it is still a part of; null = the building.
var d: Debris                         ## Out of the pool. It belongs to nobody before `let_go`.
var whole: PackedInt32Array           ## The parts that go,
var loose: PackedInt32Array           ## and the chunks (part * 64 + chunk).
var cut: PackedInt32Array             ## The parts these chunks are from.
var box := AABB()                     ## Where it all is, as built.
var kg := 0.0
var middle := Vector3.ZERO
var made := false                     ## All shapes are in.
var planned := false                  ## It is known whether and how it goes over:
var topple: Topple                    ## null = it just drops;
var lands_on := 0.0                   ## the height of what it goes over on (rest space),
var hinge := PackedInt32Array()       ## and the columns that hold it a little longer.
var inside := false                   ## The physics knows it, but nothing touches it yet.

## For a block that breaks off a loose one: Wreck works on it, and calls this with it when it is
## ready to go, but not before the tick `at`.
var then := Callable()
var at := 0

var _to := Transform3D.IDENTITY
var _i := 0                           # how far it has come: first the parts, then the chunks
var _solid_all := true
var _since := 0.0

## Null when the table of moving bodies is full.
static func of(a_h: Breakable, a_whole: PackedInt32Array, a_loose: PackedInt32Array, a_cut: PackedInt32Array, a_from: Debris = null) -> NewBlock:
	var body := Wreck.new_body()
	if body == null:
		return null
	var b := NewBlock.new()
	b.h = a_h
	b.from = a_from
	b.d = body
	b.whole = a_whole
	b.loose = a_loose
	b.cut = a_cut
	b._solid_all = a_whole.size() <= Wreck.BLOCK
	b._since = Wreck.now
	b.middle = a_h._middle(a_whole, a_loose)
	b.box = AABB(b.middle, Vector3.ZERO)
	b._to = Transform3D(Basis.IDENTITY, -b.middle)
	Wreck.tear(a_h, a_whole, a_loose)
	Wreck.set_slot(body.slot, b.seen_at())
	Wreck.making.append(b)
	return b

## Puts up to `n` more parts or chunks in.
func go_on(n: int) -> void:
	var s := d.slot
	var stop := mini(_i + n, whole.size())
	while _i < stop:
		var p := whole[_i]
		_i += 1
		if not _here(p):
			continue
		kg += h.kg[p]
		box = box.merge(h.box[p])
		h._show(p, s, 0)
		if h.role[p] != Breakable.TRIM and (_solid_all or h._structural(p)):
			Wreck.add_part(d, h, p, _to)
	if _i < whole.size():
		return
	h._roam(whole)
	stop = mini(_i + n, whole.size() + loose.size())
	while _i < stop:
		var e := loose[_i - whole.size()]
		_i += 1
		var p := e >> 6
		if h.state[p] != Breakable.CUT or (h.bits[p] as Breakable.Bits).where[e & 63] != _their_slot():
			continue
		kg += h.kg[p] * h.kind[p].share[e & 63]
		box = box.merge(h._chunk_box(p, e & 63))
		Wreck.add_chunk(d, h, e, _to)
	made = _i >= whole.size() + loose.size()

## One tick of the work (see `then`): four or five of them, whatever its size.
func work() -> void:
	if not made:
		go_on(maxi((whole.size() + loose.size()) / 3 + 1, 30))
	elif not inside:
		enter()
	elif Engine.get_physics_frames() >= at:
		then.call(self)

func _here(p: int) -> bool:
	if from:
		return h.state[p] == Breakable.LOOSE and h.slot[p] == from.slot
	return h.state[p] == Breakable.WHOLE

func _their_slot() -> int:
	return from.slot if from else h.home_slot

## Into the physics, which puts its shapes together now. Nothing touches it, and it stands still.
func enter() -> void:
	inside = true
	d.collision_layer = 0
	d.collision_mask = 0
	d.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	d.freeze = true
	var t := _place() * Transform3D(Basis.IDENTITY, middle)
	d.transform = t
	Game.home().add_child(d)
	d.global_transform = t
	d.reset_physics_interpolation()

## From the building as built to where its parts are now,
func _place() -> Transform3D:
	return from.at_rest() if from else h._home()

## and to where the picture shows them. A house that is about to go trembles.
func seen_at() -> Transform3D:
	if from:
		return from.get_global_transform_interpolated() * from.rest_inv if from.is_inside_tree() else Transform3D.IDENTITY
	if h.frame:
		return h.frame.get_global_transform_interpolated() * h.frame_inv if is_instance_valid(h.frame) else Transform3D.IDENTITY
	var t := Wreck.now + Wreck.dt_since_tick()
	var much := minf((t - _since) * 6.0, 1.0) * 0.012
	return Transform3D(Basis.IDENTITY, Vector3(sin(t * 97.0), 0.4 * sin(t * 71.0), sin(t * 83.0)) * much)

## Now everything that still is in its place leaves it, in one body with this speed. `held`: it stays
## frozen, because somebody moves it by hand (Topple). Null when nothing is left.
func let_go(v: Vector3, w: Vector3, held := false) -> Debris:
	Wreck.making.erase(self)
	var m := _place()
	var out := h._change_over(self)           # what is in the body but was not there any more
	if d.count() == 0 or d.el.is_empty():
		for p in d.parts:
			h._vanish(p, false)
		Wreck.put_back(d)
		d = null
		return null
	if not out.is_empty():
		d.open()
		for e in out:
			d.drop(e)
		d.close()
	Wreck.launch(d, h, m, middle, kg, box, v, w, held)
	return d

## It does not come to that: everything goes at once now, or (`gone`) the building left the scene.
func cancel(gone := false) -> void:
	Wreck.making.erase(self)
	if d == null:
		return
	var s := _their_slot()
	for p in whole if not gone else PackedInt32Array():
		if _here(p):
			h._show(p, s, 0)
	for e in loose if not gone else PackedInt32Array():
		var b: Breakable.Bits = h.bits.get(e >> 6)
		if b and b.where[e & 63] == s:
			Wreck.set_chunk(b.base + (e & 63), s, 0.0, minf(b.hurt[e & 63] / (h.kind[e >> 6].hp * Breakable.CHUNK_HP), 1.0) * 0.5, 0.0)
	Wreck.put_back(d, gone)
	d = null
