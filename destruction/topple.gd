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
var _along := PackedFloat32Array()
var _up := PackedFloat32Array()
var _order := PackedInt32Array()
var _next := 0
var _storey := 4.6
var _booms := 0
var _t := 0.0
var _eat := PackedInt32Array()
var _breaking := -1
var _bounds := AABB()           # in rest space
var _side := Vector3.RIGHT
var _half_side := 5.0
var _way0 := Vector3.FORWARD    # `way` and the inner edge, in rest space
var _lo := 0.0

## Takes over the loose block `a_d`. `hinge`: the columns on the far side that still hold it.
static func start(a_d: Debris, a_way: Vector3, a_ground: float, hinge: PackedInt32Array) -> Topple:
	var t := Topple.new()
	t._begin(a_d, a_way, a_ground, hinge)
	return t

func _begin(a_d: Debris, a_way: Vector3, a_ground: float, hinge: PackedInt32Array) -> void:
	d = a_d
	h = d.house
	way = a_way
	axis = Vector3.UP.cross(way).normalized()
	ground = a_ground
	_hinge = hinge
	_hinge_until = 2.2
	_storey = float(h.plan.get(&"storey_h")) if h.plan.get(&"storey_h") else 4.6
	var m := d.at_rest()
	_start = d.global_transform
	var lo := INF
	var hi := -INF
	var bottom := INF
	var top := -INF
	var mid := Vector3.ZERO
	var kg := 0.0
	_side = way.cross(Vector3.UP).normalized()
	var s0 := INF
	var s1 := -INF
	var first := true
	for p in d.parts:
		var c := m * h.middle[p]
		mid += c * h.kg[p]
		kg += h.kg[p]
		_bounds = h.box[p] if first else _bounds.merge(h.box[p])
		first = false
		if h.role[p] == Breakable.SLAB or h.role[p] == Breakable.COLUMN or h.role[p] == Breakable.CORE:
			var a := c.dot(way)
			lo = minf(lo, a)
			hi = maxf(hi, a)
			s0 = minf(s0, c.dot(_side))
			s1 = maxf(s1, c.dot(_side))
			bottom = minf(bottom, c.y - h.box[p].size.y * 0.5)
			top = maxf(top, c.y)
	_way0 = (m.basis.inverse() * way).normalized()
	_lo = lo - m.origin.dot(way)
	mid /= maxf(kg, 1.0)
	_half_side = (s1 - s0) * 0.5 + 2.0
	_foot = way * lo + _side * (s0 + s1) * 0.5
	_foot.y = bottom
	_gap = maxf(bottom - ground, 0.0)
	_wide = maxf(hi - lo, 3.0)
	_tall = maxf(top - bottom, 3.0)
	_arm = maxf(mid.dot(way) - lo, 1.0)
	_rise = mid.y - bottom
	_k2 = (_wide * _wide + _tall * _tall) / 3.0
	if _tall < _wide * 1.15:
		_stop = clampf(atan2(_tall, _wide) * 0.62, 0.14, 0.4)
	# Which part meets the ground at what angle.
	var n := d.parts.size()
	var when := PackedFloat32Array()
	when.resize(n)
	_along.resize(n)
	_up.resize(n)
	var idx: Array[int] = []
	for i in n:
		var c := m * h.middle[d.parts[i]]
		_along[i] = c.dot(way) - lo
		_up[i] = c.y - bottom
		when[i] = atan2(_up[i], maxf(_along[i], 0.05))
		idx.append(i)
	idx.sort_custom(func(x: int, z: int) -> bool: return when[x] < when[z])
	var parts := d.parts
	_order.resize(n)
	var along2 := PackedFloat32Array(); along2.resize(n)
	var up2 := PackedFloat32Array(); up2.resize(n)
	for i in n:
		_order[i] = parts[idx[i]]
		along2[i] = _along[idx[i]]
		up2[i] = _up[idx[i]]
	_along = along2
	_up = up2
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
	while _next < _order.size() and _eat.size() < 60:
		if _up[_next] * c - _along[_next] * s > floor_y:
			break
		var p := _order[_next]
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
	if beat % 4 == 0:
		_what_is_in_the_way()
	if _breaking >= 0 or (_stop == INF and theta > BREAK_AT):
		_break_up()
	elif _stop < INF and (theta >= _stop * 0.97 or (theta > _stop * 0.8 and omega < 0.02)):
		_settle()
	elif _t > MOST_SECS:
		# Wedged between things that hold: the physics takes over.
		_clear_ground()
		if d.house:
			_free()

## The line where the block goes into the ground: `u` -1 to 1 along it.
func _line(u: float) -> Vector3:
	var s := maxf(sin(theta), 0.05)
	var out := minf((_foot.y - _sink - ground) / s, _wide)
	return Vector3(0, ground, 0) + way * (_foot.dot(way) + maxf(out, _wide * cos(theta) * 0.6)) + _side * (_foot.dot(_side) + u * _half_side)

func _boom(at: Vector3, speed: float) -> void:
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
func _clear_ground() -> void:
	var m := d.at_rest()
	var up := Vector3(absf(m.basis.x.y), absf(m.basis.y.y), absf(m.basis.z.y))
	var have := {}
	for p in _eat:
		have[p] = true
	for p in d.parts:
		if have.has(p):
			continue
		var bx := h.box[p]
		if (m * bx.get_center()).y - up.dot(bx.size) * 0.5 < ground - 0.45:
			_eat.append(p)
	var under := PackedInt32Array()
	for e in d.bits:
		var bx := h._chunk_box(e >> 6, e & 63)
		if (m * bx.get_center()).y - up.dot(bx.size) * 0.5 < ground - 0.45:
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

## Other buildings, cars, robots, the exo.
func _what_is_in_the_way() -> void:
	var m := d.at_rest()
	var inv := m.affine_inverse()
	var world_box := (m * _bounds).grow(1.0)
	var room := _bounds.grow(0.5)
	# Buildings: whatever stands inside the block bursts, and that slows it.
	for o: Breakable in Wreck.houses.duplicate():
		if o.frame != null or not world_box.intersects(o.span):
			continue
		var list := PackedInt32Array()
		for p in o.count:
			if o.state[p] > Breakable.CUT or not world_box.has_point(o.middle[p]):
				continue
			if o == h and (o.box[p].end.y <= ground + 0.1 or o.middle[p].dot(_way0) < _lo + 1.2):
				continue                     # What it stood on, and what it leans away from.
			if o._fuse.has(p):
				continue
			var q := inv * o.middle[p]
			if room.has_point(q) and _solid_near(q):
				list.append(p)
				if list.size() >= 9:
					break
		if not list.is_empty():
			o.burst_all(list)
			omega *= 1.0 - 0.006 * list.size()
	# Loose things on the ground under it.
	var flat := 0
	for b: Debris in Wreck.live.duplicate():
		if b == d or b.house == null or b.topple or b.kg > 20000.0 or Wreck.now - b.born < 1.0 or Wreck.is_kept(b):
			continue
		if world_box.has_point(b.global_position) and b.global_position.y < ground + 2.5 and _solid_near(inv * b.global_position):
			Wreck.retire(b)
			flat += 1
			if flat > 5:
				break
	for b: RigidBody3D in Wreck.others.duplicate():
		if is_instance_valid(b) and b.is_inside_tree() and world_box.has_point(b.global_position):
			_hurt(b, inv)
	for r: Node in Game.home().get_tree().get_nodes_in_group(&"robots") + Game.home().get_tree().get_nodes_in_group(&"player"):
		if r is Node3D and world_box.has_point((r as Node3D).global_position):
			_hurt(r as Node3D, inv)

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

## A tall block lets go of its top storeys first, three at a time, each with the speed it has.
func _break_up() -> void:
	if _breaking < 0:
		_breaking = Engine.get_physics_frames()
	if (Engine.get_physics_frames() - _breaking) % 5 != 0:
		return
	_clear_ground()
	if d.house == null:
		done = true
		return
	var lo := 9999
	var hi := -9999
	for p in d.parts:
		lo = mini(lo, h.level[p])
		hi = maxi(hi, h.level[p])
	if hi - lo < PIECE + 1:
		_free()
		return
	var from := hi - PIECE + 1
	var whole := PackedInt32Array()
	var loose := PackedInt32Array()
	for p in d.parts:
		if h.level[p] >= from:
			whole.append(p)
	for e in d.bits:
		if h.level[e >> 6] >= from:
			loose.append(e)
	var m := d.at_rest()
	var c := m * h._middle(whole, loose)
	var lost := d.lost.duplicate()
	var sure := d.sure
	h._take_out(d, whole, loose)
	var o := Wreck.loosen(h, whole, loose, m, speed_at(c) * 0.96, axis * omega * randf_range(0.85, 1.25) + _side * randf_range(-0.08, 0.08))
	h._halved(d, o, from, lost, sure)
	if o:
		o.set_meta(&"by", Wreck._who(d)) if Wreck._who(d) else null
	Fx.play(&"building_groan", c, 4.0)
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
	_clear_ground()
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
