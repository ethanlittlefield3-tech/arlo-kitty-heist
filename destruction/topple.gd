class_name Topple
extends RefCounted
## A building, or a slice of one, that goes over like a tree that is felled. Physics alone lets a
## building sit down on its own rubble; so while it falls the block follows this: it turns round
## the foot of its far side, that foot sinks once the last columns there burst, and whatever goes
## into the ground on the near side is crushed. A tall block breaks its back on the way down and
## becomes free blocks; a low one stops as a slope you can run up.
##
## The body is moved, not simulated, so it costs next to nothing, always goes the right way, and
## the exo can ride it.

const G := 12.0
const BREAK_AT := 0.52          ## Radians at which a tall block starts to come apart, top first.
const PIECE := 3                ## Storeys in each free block.
const MOST_SECS := 8.0

var d: Debris
var h: Breakable
var way := Vector3.FORWARD      ## Where it falls to: level, length 1.
var axis := Vector3.RIGHT
var ground := 0.0               ## Height of what it lands on.
var theta := 0.0
var omega := 0.05
var done := false

var _start := Transform3D.IDENTITY
var _foot := Vector3.ZERO       # what it turns round, at the start
var _gap := 0.0                 # how far the foot has to sink
var _sink := 0.0
var _sink_v := 0.0
var _hinge := PackedInt32Array()
var _hinge_until := 0.0
var _arm := 1.0
var _rise := 1.0
var _k2 := 100.0
var _wide := 10.0
var _tall := 10.0
var _stop := INF
var planned := false
var _m := Transform3D.IDENTITY  # from rest space to where it stands
var _parts := PackedInt32Array()
var _along := PackedFloat32Array()
var _up := PackedFloat32Array()
var _keys := PackedInt64Array() # which part meets the ground at what angle, in that order
var _next := 0
var _i := 0
var _pass := 0
var _hi := -INF
var _bottom := INF
var _top := -INF
var _s0 := INF
var _s1 := -INF
var _mid := Vector3.ZERO
var _kg := 0.0
var _storey := 4.6
var _booms := 0
var _t := 0.0
var _eat := PackedInt32Array()
var _piece: NewBlock            # the storeys that break off next
var _bounds := AABB()           # in rest space
var _side := Vector3.RIGHT
var _half_side := 5.0
var _way0 := Vector3.FORWARD    # `way` and the inner edge, in rest space
var _lo := 0.0

## Takes over the loose block `a_d`. `hinge`: the columns on the far side that still hold it.
static func start(a_d: Debris, a_way: Vector3, a_ground: float, hinge: PackedInt32Array) -> Topple:
	var t := of(a_d.house, a_d.parts, a_d.at_rest(), a_way)
	while not t.planned:
		t.go_on(1 << 20)
	t.begin(a_d, a_ground, hinge)
	return t

## What it has to know of the parts before they go over: that can be found out ahead, while they
## still stand (`go_on` until it is `planned`). `m`: from the building as built to where it stands.
static func of(a_h: Breakable, parts: PackedInt32Array, m: Transform3D, a_way: Vector3) -> Topple:
	var t := Topple.new()
	t.h = a_h
	t.way = a_way
	t.axis = Vector3.UP.cross(a_way).normalized()
	t._side = a_way.cross(Vector3.UP).normalized()
	t._way0 = (m.basis.inverse() * a_way).normalized()
	t._m = m
	t._parts = parts.duplicate()             # the block's own list gets shorter as it breaks
	t._lo = INF
	t._along.resize(parts.size())
	t._up.resize(parts.size())
	t._keys.resize(parts.size())
	return t

## Goes through up to `n` more parts.
func go_on(n: int) -> void:
	var stop := mini(_i + n, _parts.size())
	if _pass == 0:
		for i in range(_i, stop):
			var p := _parts[i]
			var bx := h.box[p]
			var c := _m * h.middle[p]
			_mid += c * h.kg[p]
			_kg += h.kg[p]
			_bounds = bx if i == 0 else _bounds.merge(bx)
			var a := c.dot(way)
			_along[i] = a
			_up[i] = c.y
			var r := h.role[p]
			if r == Breakable.SLAB or r == Breakable.COLUMN or r == Breakable.CORE:
				_lo = minf(_lo, a)
				_hi = maxf(_hi, a)
				var b := c.dot(_side)
				_s0 = minf(_s0, b)
				_s1 = maxf(_s1, b)
				_bottom = minf(_bottom, c.y - bx.size.y * 0.5)
				_top = maxf(_top, c.y)
	else:
		for i in range(_i, stop):
			_along[i] -= _lo
			_up[i] -= _bottom
			_keys[i] = (int(atan2(_up[i], maxf(_along[i], 0.05)) * 1e5 + 4e5) << 20) | i
	_i = stop
	if _i < _parts.size():
		return
	_i = 0
	_pass += 1
	if _pass == 1 and _lo == INF:
		# Nothing in it that carries.
		_lo = 0.0; _hi = 3.0; _s0 = -2.0; _s1 = 2.0
		_bottom = (_m * _bounds).position.y
		_top = _bottom + 3.0
	if _pass == 2:
		_keys.sort()
		planned = true

func begin(a_d: Debris, a_ground: float, hinge: PackedInt32Array) -> void:
	d = a_d
	ground = a_ground
	_hinge = hinge
	_hinge_until = 2.2
	_storey = float(h.plan.get(&"storey_h")) if h.plan.get(&"storey_h") else 4.6
	_start = d.global_transform
	_mid /= maxf(_kg, 1.0)
	_half_side = (_s1 - _s0) * 0.5 + 2.0
	_foot = way * _lo + _side * (_s0 + _s1) * 0.5
	_foot.y = _bottom
	_gap = maxf(_bottom - ground, 0.0)
	_wide = maxf(_hi - _lo, 3.0)
	_tall = maxf(_top - _bottom, 3.0)
	_arm = maxf(_mid.dot(way) - _lo, 1.0)
	_rise = _mid.y - _bottom
	_k2 = (_wide * _wide + _tall * _tall) / 3.0
	if _tall < _wide * 1.15:
		_stop = clampf(atan2(_tall, _wide) * 0.62, 0.14, 0.4)
	_lo -= _m.origin.dot(way)
	d.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	d.freeze = true
	d.collision_mask = 0            # Its own rubble gets out from under it.
	d.topple = self

## Where a point of the block (as it was at the start) is now, and how fast it goes.
func now_at(p: Vector3) -> Vector3:
	return _foot + Vector3.DOWN * _sink + (p - _foot).rotated(axis, theta)

func speed_at(p: Vector3) -> Vector3:
	return (axis * omega).cross(p - _foot - Vector3.DOWN * _sink) + Vector3.DOWN * _sink_v

func tick(dt: float) -> void:
	if done:
		return
	if d.house == null:
		done = true
		return
	if d.parts.is_empty():
		_free()                          # Only chunks are left of it: they fall by themselves.
		return
	_t += dt
	# The turn: the weight pulls at its lever.
	var lever := _arm * cos(theta) + _rise * sin(theta)
	var pull := G * lever / _k2
	if _stop < INF:
		pull *= 1.0 - pow(minf(theta / _stop, 1.2), 2.0)
		if theta > _stop * 0.8:
			omega *= 1.0 - 3.5 * dt
	omega = minf(omega + pull * 1.1 * dt, 1.4)
	theta += omega * dt
	# The far foot.
	if not _hinge.is_empty() and (theta > 0.13 or _t > _hinge_until):
		for p in _hinge:
			if h.state[p] <= Breakable.CUT:
				h._fuse[p] = Wreck.now + randf() * 0.3
		_hinge = PackedInt32Array()
	if _hinge.is_empty() and _sink < _gap:
		_sink_v += G * 0.7 * dt
		_sink += _sink_v * dt
		if _sink >= _gap:
			_sink = _gap
			_boom(_foot + Vector3.DOWN * _gap, maxf(_sink_v, 3.0))
			_sink_v = 0.0
	var r := Basis(axis, theta)
	var foot := _foot + Vector3.DOWN * _sink
	d.global_transform = Transform3D(r, foot) * Transform3D(Basis.IDENTITY, -_foot) * _start
	# The near side goes into the ground.
	var c := cos(theta)
	var s := sin(theta)
	var floor_y := ground - foot.y + 0.35
	while _next < _keys.size() and _eat.size() < 60:
		var i := _keys[_next] & 0xFFFFF
		if _up[i] * c - _along[i] * s > floor_y:
			break
		var p := _parts[i]
		_next += 1
		if h.state[p] == Breakable.LOOSE and h.slot[p] == d.slot:
			_eat.append(p)
	var deep := _wide * s - (foot.y - ground)
	if deep > _storey * (_booms + 0.15) and _booms < 12:
		_booms += 1
		_boom(_line(0.0), omega * _wide + _sink_v)
		omega *= 0.88
	# Two blocks that fall at once take turns with what costs most.
	var beat := Engine.get_physics_frames() + d.slot
	if not _eat.is_empty() and beat % 3 == 0:
		_crush()
		if d.house == null:
			done = true
			return
	_what_is_in_the_way()
	if _piece or (_stop == INF and theta > BREAK_AT):
		_break_up()
	elif _stop < INF and (theta >= _stop * 0.97 or (theta > _stop * 0.8 and omega < 0.02)):
		if not _last:
			_last = true
			_last_parts = d.parts.duplicate()
			_last_bits = d.bits.duplicate()
		if _clear_ahead(_last_parts, _last_bits):
			_settle()
	elif _t > MOST_SECS:
		# Wedged between things that hold: the physics takes over.
		_clear_ground(d.parts, d.bits)
		if d.house:
			_free()

## The line where the block goes into the ground: `u` -1 to 1 along it.
func _line(u: float) -> Vector3:
	var s := maxf(sin(theta), 0.05)
	var out := minf((_foot.y - _sink - ground) / s, _wide)
	return Vector3(0, ground, 0) + way * (_foot.dot(way) + maxf(out, _wide * cos(theta) * 0.6)) + _side * (_foot.dot(_side) + u * _half_side)

func _boom(at: Vector3, speed: float) -> void:
	d.batter(0.1)
	Wreck.landed.emit(at, d.kg, speed)
	Fx.thud(at, d.mass, speed, d.get_meta(&"surface", &"concrete"))
	Fx.play(&"collapse", at, clampf(d.kg / 250000.0, 1.0, 8.0), Vector3.UP)
	for u: float in [-0.8, -0.3, 0.3, 0.8]:
		Fx.play(&"crush_ring", _line(u), clampf(_tall / 12.0, 1.0, 5.0), way)
	# Windows and small things shake loose all over.
	var left := 7 + Wreck.quality * 3
	for i in 60 if d.parts.size() > 0 else 0:
		var p := d.parts[randi() % d.parts.size()]
		if h.role[p] == Breakable.GLASS and h.state[p] == Breakable.LOOSE:
			h.shatter(p)
			left -= 1
			if left <= 0 or d.parts.is_empty():
				break

## Before a piece is let go: nothing of it may stick in the ground, or the physics would throw it out.
func _clear_ground(parts: PackedInt32Array, bits: PackedInt32Array) -> void:
	var m := d.at_rest()
	var row := Vector3(m.basis.x.y, m.basis.y.y, m.basis.z.y)
	var up := row.abs() * 0.5
	var least := ground - 0.45 - m.origin.y
	for p in parts:
		if row.dot(h.middle[p]) - up.dot(h.box[p].size) < least:
			_eat.append(p)
	var under := PackedInt32Array()
	for e in bits:
		var bx := h._chunk_box(e >> 6, e & 63)
		if row.dot(bx.get_center()) - up.dot(bx.size) < least and h.state[e >> 6] == Breakable.CUT and (h.bits[e >> 6] as Breakable.Bits).where[e & 63] == d.slot:
			under.append(e)
	if not under.is_empty():
		h._take_out(d, PackedInt32Array(), under)
		for e in under:
			h.chunk_gone(e, Wreck.now)
	_crush()

## The parts that went under: some fly out as pieces, the rest is dust.
func _crush() -> void:
	var show := 2 + Wreck.quality
	d.open()
	for p in _eat:
		if h.state[p] != Breakable.LOOSE or h.slot[p] != d.slot:
			continue
		if show > 0 and h._structural(p) and h.kind[p].n > 1:
			show -= 1
			_throw_out(p)
		else:
			h._vanish(p, false)
	_eat.clear()
	d.close()
	if d.count() == 0:
		Wreck.retire(d)
		return
	if randf() < 0.6:
		Fx.play(&"crush_ring", _line(randf_range(-0.9, 0.9)), clampf(_tall / 16.0, 0.8, 3.0), way)

func _throw_out(p: int) -> void:
	var bt := h._cut(p)
	if bt == null:
		h._vanish(p, false)
		return
	var m := d.at_rest()
	var k := h.kind[p]
	for c in k.n:
		var e := p * 64 + c
		d.drop(e + 1)
		var i := d.bits.find(e)
		if i >= 0:
			d.bits.remove_at(i)
	for c in k.n:
		var e := p * 64 + c
		if bt.where[c] != d.slot:
			continue
		if randf() > 0.35:
			h.chunk_gone(e, Wreck.now)
			continue
		var v := way * randf_range(2.0, 8.0) + _side * randf_range(-3.5, 3.5) + Vector3.UP * randf_range(1.0, 5.0)
		var w := Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
		var lift := Transform3D(Basis.IDENTITY, Vector3.UP * maxf(ground + 0.6 - (m * (h.rest[p] * k.mid[c])).y, 0.0) + way * 1.0) * m
		var o := Wreck.loosen(h, PackedInt32Array(), PackedInt32Array([e]), lift, v, w)
		if o:
			Wreck.shy(o, 0.8)

## Other buildings, cars, robots, the exo: a quarter of all parts, and an eighth of the loose things,
## in each tick.
func _what_is_in_the_way() -> void:
	if not _asked:
		_who_is_near()
	var m := d.at_rest()
	var inv := m.affine_inverse()
	var world_box := (m * _bounds).grow(1.0)
	var room := _bounds.grow(0.5)
	_turn += 1
	# Buildings: whatever stands inside the block bursts, and that slows it.
	for x: Array in _near:
		if not is_instance_valid(x[0]):
			continue
		var o: Breakable = x[0]
		var theirs: PackedInt32Array = x[1]
		var list := PackedInt32Array()
		for i in range(_turn & 3, theirs.size(), 4):
			var p := theirs[i]
			if o.state[p] > Breakable.CUT or not world_box.has_point(o.middle[p]) or o._fuse.has(p):
				continue
			var q := inv * o.middle[p]
			if room.has_point(q) and _solid_near(q):
				list.append(p)
				if list.size() >= 3:
					break
		if not list.is_empty():
			o.burst_all(list)
			omega *= 1.0 - 0.006 * list.size()
	# Loose things on the ground under it.
	var flat: Array[Debris] = []
	for i in range(_turn & 7, Wreck.live.size(), 8):
		var b := Wreck.live[i]
		if b.kg > 20000.0 or b.topple or b.house == null or b == d or Wreck.now - b.born < 1.0:
			continue
		var at := b.global_position
		if at.y < ground + 2.5 and world_box.has_point(at) and not Wreck.is_kept(b) and _solid_near(inv * at):
			flat.append(b)
			if flat.size() > 1:
				break
	for b in flat:
		Wreck.retire(b)
	if _turn & 3 != 0:
		return
	for b: RigidBody3D in Wreck.others.duplicate():
		if is_instance_valid(b) and b.is_inside_tree() and world_box.has_point(b.global_position):
			_hurt(b, inv)
	for r: Node in Wreck.get_tree().get_nodes_in_group(&"robots") + Wreck.get_tree().get_nodes_in_group(&"player"):
		if r is Node3D and world_box.has_point((r as Node3D).global_position):
			_hurt(r as Node3D, inv)

var _asked := false             # everybody was asked who stands near
var _ask := 0                   # which building, and which of its parts, is next
var _ask_part := 0
var _area := AABB()
var _turn := 0
var _near: Array[Array] = []    # [building, those of its parts that the block can come to]

## Everything standing that lies where the block goes through on its way over: worked out once, some
## parts in each tick. It needs a second until it is over them.
func _who_is_near() -> void:
	if _ask == 0 and _ask_part == 0:
		var far := sqrt(_wide * _wide + _tall * _tall) + 2.0
		var side := _side * _half_side
		_area = AABB(_foot, Vector3.ZERO)
		for at: Vector3 in [_foot + side - way, _foot - side - way, _foot + side + way * far, _foot - side + way * far]:
			_area = _area.expand(at + Vector3.DOWN * (_gap + 1.0)).expand(at + Vector3.UP * far)
	var left := 250
	while left > 0:
		if _ask >= Wreck.houses.size():
			_asked = true
			return
		var o := Wreck.houses[_ask]
		var stop := mini(_ask_part + left, o.count)
		if o.frame != null or not _area.intersects(o.span):
			stop = _ask_part
		elif _near.is_empty() or _near.back()[0] != o:
			_near.append([o, PackedInt32Array()])
		var list: PackedInt32Array = _near.back()[1] if stop > _ask_part else PackedInt32Array()
		for p in range(_ask_part, stop):
			if o.state[p] > Breakable.CUT or not _area.has_point(o.middle[p]):
				continue
			if o == h and (o.box[p].end.y <= ground + 0.1 or o.middle[p].dot(_way0) < _lo + 1.2):
				continue                     # What it stood on, and what it leans away from.
			list.append(p)
		if stop > _ask_part:
			_near.back()[1] = list
			left -= stop - _ask_part
			_ask_part = stop
		if stop == o.count or left > 0:
			_ask += 1
			_ask_part = 0

func _solid_near(q: Vector3) -> bool:
	return h.carries_near(q, 1.6, d.slot)

var _hurt_at := {}

func _hurt(b: Node3D, inv: Transform3D) -> void:
	var at := b.global_position + Vector3.UP * 1.0
	var v := speed_at(at)
	if v.length() < 3.0 or Wreck.now < float(_hurt_at.get(b, 0.0)):
		return
	if v.normalized().dot(Vector3.DOWN) < 0.15 or not _solid_near(inv * at):
		return
	_hurt_at[b] = Wreck.now + 0.5
	var hit := Hit.make(Hit.CRUSH, Hit.crush_points(9000.0, v.length()), at, v, Wreck._who(d), d, 0.0, 1.0)
	hit.speed = v.length()
	hit.radius = 3.0
	Hit.deal(b, hit)

## A tall block lets go of its top storeys first, three at a time, each with the speed it has. Each
## of them is made ready while the block goes on falling, and freed of what is deep in the ground.
func _break_up() -> void:
	if _piece and _piece.d:
		_clear_ahead(_piece.whole, _piece.loose)
		return
	if _last:
		if not _clear_ahead(_last_parts, _last_bits):
			return
		_clear_ground(d.parts, d.bits)
		if d.house == null:
			done = true
		else:
			_free()
		return
	_looked_at = 0
	var lo := 9999
	var hi := -9999
	for p in d.parts:
		var l := h.level[p]
		if l < lo: lo = l
		if l > hi: hi = l
	if hi - lo >= PIECE + 1:
		_from = hi - PIECE + 1
		var whole := PackedInt32Array()
		var loose := PackedInt32Array()
		for p in d.parts:
			if h.level[p] >= _from:
				whole.append(p)
		for e in d.bits:
			if h.level[e >> 6] >= _from:
				loose.append(e)
		_piece = NewBlock.of(h, whole, loose, PackedInt32Array(), d)
		if _piece:
			_piece.then = _breaks_off
			_piece.at = Engine.get_physics_frames() + 5
			return
	_last = true
	_last_parts = d.parts.duplicate()
	_last_bits = d.bits.duplicate()

var _last := false              # nothing breaks off any more: what is left becomes a free block
var _last_parts := PackedInt32Array()
var _last_bits := PackedInt32Array()
var _looked_at := 0

## Some of `_clear_ground` ahead of time: 200 pieces are looked at, 24 crushed. True when it is through.
func _clear_ahead(parts: PackedInt32Array, bits: PackedInt32Array) -> bool:
	var all := parts.size() + bits.size()
	if _looked_at >= all:
		return true
	var m := d.at_rest()
	var row := Vector3(m.basis.x.y, m.basis.y.y, m.basis.z.y)
	var up := row.abs() * 0.5
	var least := ground - 0.45 - m.origin.y
	var stop := mini(_looked_at + 200, all)
	var under := PackedInt32Array()
	var found := 0
	while _looked_at < stop and found < 24:
		var i := _looked_at
		_looked_at += 1
		if i < parts.size():
			var p := parts[i]
			if row.dot(h.middle[p]) - up.dot(h.box[p].size) < least and h.state[p] == Breakable.LOOSE and h.slot[p] == d.slot:
				_eat.append(p)
				found += 1
		else:
			var e := bits[i - parts.size()]
			var bx := h._chunk_box(e >> 6, e & 63)
			if row.dot(bx.get_center()) - up.dot(bx.size) < least and h.state[e >> 6] == Breakable.CUT and (h.bits[e >> 6] as Breakable.Bits).where[e & 63] == d.slot:
				under.append(e)
				found += 1
	if not under.is_empty():
		h._take_out(d, PackedInt32Array(), under)
		for e in under:
			h.chunk_gone(e, Wreck.now)
	return _looked_at >= all

var _from := 0

func _breaks_off(b: NewBlock) -> void:
	_piece = null
	_clear_ground(b.whole, b.loose)
	if d.house == null:
		done = true
		return
	var c := d.at_rest() * b.middle
	var lost := d.take_lost()
	var sure := d.sure
	var o := b.let_go(speed_at(c) * 0.96, axis * omega * randf_range(0.85, 1.25) + _side * randf_range(-0.08, 0.08))
	h._halved(d, o, _from, lost, sure)
	if o:
		o.batter(maxf(d.broken - o.broken, 0.0))
		if Wreck._who(d):
			o.set_meta(&"by", Wreck._who(d))
	Fx.play(&"building_groan", c, 4.0)
	if d.count() == 0:
		Wreck.retire(d)
		done = true
	else:
		Wreck.reweigh(d)

## What is left becomes a free block.
func _free() -> void:
	done = true
	d.topple = null
	d.freeze = false
	d.collision_mask = Layers.LOOSE_MASK if d.kg < Wreck.HEAVY else Layers.WORLD | Layers.LOOSE
	d.linear_velocity = speed_at(d.global_position)
	d.angular_velocity = axis * omega
	d.last_v = d.linear_velocity
	d.last_w = d.angular_velocity
	d.sleeping = false

## A low block stays as it lies: a slope of floors. It is not simulated any more, so it never twitches.
func _settle() -> void:
	done = true
	_clear_ground(d.parts, d.bits)
	if d.house == null:
		return
	if d.parts.is_empty():
		_free()
		return
	d.topple = null
	_boom(_line(0.0), 5.0)
	d.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	d.collision_mask = Layers.LOOSE_MASK
	d.settled = true
	d.rests_at = ground
	Wreck.moving.erase(d)
	d.in_moving = false
	Wreck._put(d.slot, d.global_transform * d.rest_inv)
	Wreck.wake((d.at_rest() * _bounds).grow(2.0))
