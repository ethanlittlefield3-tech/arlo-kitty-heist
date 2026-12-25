class_name Fall
extends RefCounted
## Parts of a building that come down: from the moment that is decided until the last of them has
## left its place.
##
## A storey that gives way takes a thousand parts with it. To find out what of it hangs together,
## to make a body of that and to work out how it goes over takes longer than a picture may last.
## So it is done in the moment in which the building groans, some of it in each tick. Until then
## everything stays in its place, solid, and can be hit. `Breakable.away` says which parts these are:
## they carry nothing any more, and nobody decides about them a second time.

enum {SORT, MAKE, SMALL, DONE}

const TOGETHER := 60           ## A piece of so many parts is made ahead. Smaller ones just go.
const STEP := 16               ## Parts between two looks at the clock.
const LONGEST := 12            ## Ticks until a big one has gone, however slow the machine is.

var done := false
var push_v := Vector3.ZERO     ## The speed everything gets.
var push_w := Vector3.ZERO

var _h: Breakable
var _peel := false             # big slices go over, away from what still stands
var _way := Vector3.ZERO       # a storey gave way: the biggest piece goes over to this side (rest space)
var _foot_y := 0.0             # and this is what it lands on
var _hinge := PackedInt32Array()
var _no := 0                   # in Breakable.away: not gone round yet; one more: it was
var _todo: PackedInt32Array
var _t := 0
var _stage := SORT
var _whole := PackedInt32Array()
var _loose := PackedInt32Array()
var _cut := PackedInt32Array()
var _queue := PackedInt32Array()
var _i := 0
var _pieces: Array[NewBlock] = []
var _small: Array[PackedInt32Array] = []
var _now := false              # all in one go
var _least := 1                # steps in a tick, whatever the clock says
var _area := AABB()
var _any := false

static var _numbers := 1

func _init(h: Breakable, parts: PackedInt32Array, peel: bool) -> void:
	_h = h
	_peel = peel
	_todo = parts
	_numbers += 2
	_no = _numbers
	_least = ceili(parts.size() * 2.5 / STEP / LONGEST)
	for p in parts:
		h.away[p] = _no
		h.stands[p] = 0

## The biggest piece goes over to the side `way`, round the columns that still stand there.
func over(way: Vector3, foot_y: float, hinge: PackedInt32Array) -> void:
	_way = way
	_foot_y = foot_y
	_hinge = hinge

func count() -> int:
	return _todo.size()

## All of it now, in this tick.
func at_once() -> void:
	_now = true
	while not done:
		_step()

## Goes on with it, until the clock says `until` (Time.get_ticks_usec).
func work(until: int) -> void:
	var n := _least
	while not done:
		if _step():
			return
		n -= 1
		if n <= 0 and Time.get_ticks_usec() > until:
			return

## Everything of it stays where it is: the building goes in another way, or left the scene (`gone`).
func cancel(gone := false) -> void:
	for b in _pieces:
		b.cancel(gone)
	_pieces.clear()
	_small.clear()
	if not gone:
		for p in _h.count:
			if _h.away[p] == _no or _h.away[p] == _no + 1:
				_h.away[p] = 0
	done = true

## A bit of the work. True: that was enough for one tick.
func _step() -> bool:
	match _stage:
		SORT:
			_go_round(STEP * 2)
		MAKE:
			if _pieces.is_empty():
				_stage = SMALL
				return false
			var b := _pieces[0]
			if not b.made:
				b.go_on(STEP)
			elif not b.planned:
				_plan(b)
			elif not b.inside:
				b.enter()
				return true
			else:
				_pieces.pop_front()
				_big_one(b)
				return true
		SMALL:
			if _small.is_empty():
				_stage = DONE
				done = true
				if _any:
					Wreck.wake(_area.grow(1.5))
					Wreck.changed.emit(_area)
			else:
				_small_one(_small.pop_back())
	return false

## What hangs together falls together: goes from part to part.
func _go_round(n: int) -> void:
	if _i >= _queue.size():
		if not _queue.is_empty():
			_sort_in()
		while _t < _todo.size() and _h.away[_todo[_t]] != _no:
			_t += 1
		if _t == _todo.size():
			_stage = MAKE
			_pieces.sort_custom(func(x: NewBlock, y: NewBlock) -> bool: return x.whole.size() > y.whole.size())
			_small.sort_custom(func(x: PackedInt32Array, y: PackedInt32Array) -> bool: return x.size() < y.size())
			return
		_h.away[_todo[_t]] = _no + 1
		_queue = PackedInt32Array([_todo[_t]])
		_i = 0
	_i = _h._gather(_queue, _i, n, _no)

## One group is complete.
func _sort_in() -> void:
	if not _now and _queue.size() >= TOGETHER:
		_read(_queue)
		var b := NewBlock.of(_h, _whole, _loose, _cut) if not _whole.is_empty() else null
		if b:
			_pieces.append(b)
			return
	_small.append(_queue)

## What is still there of some parts: whole ones, cut ones, and the chunks of these.
func _read(parts: PackedInt32Array) -> void:
	_whole = PackedInt32Array()
	_loose = PackedInt32Array()
	_cut = PackedInt32Array()
	for p in parts:
		if _h.state[p] == Breakable.WHOLE:
			_whole.append(p)
		elif _h.state[p] == Breakable.CUT:
			_cut.append(p)
			var b: Breakable.Bits = _h.bits[p]
			for c in b.where.size():
				if b.where[c] == _h.home_slot:
					_loose.append(p * 64 + c)

## Does it go over, and how? That too is worked out ahead.
func _plan(b: NewBlock) -> void:
	if b.topple == null:
		var way := Vector3.ZERO
		if _way != Vector3.ZERO and b.whole.size() > 12:
			way = _way
			b.lands_on = _foot_y
			b.hinge = _hinge
			_way = Vector3.ZERO                    # only the biggest one goes over with its storey
		elif _peel:
			way = _h._peel_way(b.whole)
			b.lands_on = _h.ground_y
		if way == Vector3.ZERO:
			b.planned = true
			return
		b.topple = Topple.of(_h, b.whole, _h._home(), (_h._home().basis * way).normalized())
	b.topple.go_on(STEP * 3)
	b.planned = b.topple.planned

func _big_one(b: NewBlock) -> void:
	var m := _h._home()
	var area := m * b.box
	if b.topple:
		Wreck.unsettle(area.grow(1.0), area.position.y - 6.0)
	var d := b.let_go(push_v, push_w, b.topple != null)
	if d:
		_h._known(d, b.cut)
		if b.topple:
			b.topple.begin(d, (m * Vector3(b.middle.x, b.lands_on, b.middle.z)).y, b.hinge)
	Wreck.wake(area.grow(1.5))
	Wreck.changed.emit(area)

func _small_one(parts: PackedInt32Array) -> void:
	for p in parts:
		_h.away[p] = 0
	_read(parts)
	if _whole.is_empty() and _loose.is_empty():
		return
	var m := _h._home()
	for p in parts:
		_area = m * _h.box[p] if not _any else _area.merge(m * _h.box[p])
		_any = true
	var way := Vector3.ZERO
	var lands_on := _h.ground_y
	var hinge := PackedInt32Array()
	if _way != Vector3.ZERO and _whole.size() > 12:
		way = _way
		lands_on = _foot_y
		hinge = _hinge
		_way = Vector3.ZERO
	elif _peel and _h.frame == null:
		way = _h._peel_way(_whole)
	var d := _h._let_go(_whole, _loose, push_v, push_w)
	if d == null:
		return
	_h._known(d, _cut)
	if way != Vector3.ZERO and d.house:
		var mid := -d.rest_inv.origin
		Topple.start(d, (m.basis * way).normalized(), (m * Vector3(mid.x, lands_on, mid.z)).y, hinge)
