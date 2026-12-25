class_name Hang
extends RefCounted
## Does a loose block still hang together after it lost something? Asked a few pieces at a time,
## over as many ticks as it takes, while the block goes on falling and breaking.
##
## A big block loses something many times a second, and hardly ever does a piece come off with it.
## So a search starts at everything that lay against the lost pieces. Searches that meet go on as
## one, and the one that has found the most waits for the others: each of them either runs into it,
## or runs out of pieces and has found a group that hangs on to nothing. So hardly more is looked
## at than what lay against the lost pieces. Only a block nobody has looked at yet is gone through
## as a whole.
##
## Meanwhile pieces leave the block or are cut up, but nothing is ever added to it. So a group that
## has run out of neighbours stays apart whatever happens. And what hung on to a piece that left
## during the search is found by the next one, which starts round that piece (`Debris.lost`). It has
## to start in what this one ended with as well (`mark`).

const NONE: Array[Array] = []

var done := false
var looked := 0                              ## How many pieces it has looked at.
var lost: PackedInt32Array                   ## What had left the block before it began (see Debris.lost),
var knew := false                            ## and whether the block was known to hang together until then.

var _h: Breakable
var _d: Debris
var _s := 0
var _left := PackedInt32Array()              # the lost ones that it goes round,
var _rounds := 0                             # and how many of them it has
var _found := {}                             # element -> the search that found it
var _queue := PackedInt32Array()
var _lead := PackedInt32Array()              # searches that met: who speaks for whom
var _first := PackedInt32Array()             # what each has found and not looked at yet, a chain
var _last := PackedInt32Array()              # through `_after`, by place in the queue
var _after := PackedInt32Array()
var _size := PackedInt32Array()
var _turns := PackedInt32Array()
var _turn := 0
var _big := 0                                # the one that waits
var _going := 0
var _ended := PackedInt32Array()

## From here on the block notes for the next search what it loses.
func _init(h: Breakable, d: Debris) -> void:
	_h = h
	_d = d
	_s = d.slot
	knew = d.sure
	lost = d.lost.duplicate()
	d.sure = true
	d.lost = PackedInt32Array()
	if knew and lost.size() <= d.count():
		_left = lost
	else:                                        # or it lost more than it has left: go through that
		for p in d.parts:
			_find(p * 64)
		for e in d.bits:
			_find(e + 1)
	if _left.is_empty():
		_line_up()

## Goes on, at most `looks` pieces further. Answers how many it took.
func go(looks: int) -> int:
	var was := looked
	var most := looked + looks
	while _rounds < _left.size():
		if looked >= most:
			return looked - was
		_go_round(_left[_rounds])
		_rounds += 1
		looked += 1
		if _rounds == _left.size():
			_line_up()
	while _going > 1:
		if looked >= most:
			return looked - was
		_look()
	done = true
	return looked - was

func _find(e: int) -> void:
	if not _found.has(e):
		_found[e] = _queue.size()
		_queue.append(e)

## Every piece that lay against a lost one starts a search.
func _go_round(e: int) -> void:
	if e < 0:                                    # still here, but it lost what it lay against
		var q := (-e >> 6) - 1
		if _h.state[q] == Breakable.CUT:
			_chunks_of(q)
		elif _is_here(q * 64):
			_find(q * 64)
		return
	for x in _h._beside(e, _s):
		_find(x)
	# Only cut up: its chunks are still there. But something may have leaned on the opening
	# between them.
	if (e & 63) == 0 and _h.state[e >> 6] == Breakable.CUT:
		_chunks_of(e >> 6)

func _chunks_of(p: int) -> void:
	for x in _here_of(p):
		_find(x)

## The chunks of a part that has been cut up, as far as they are still in the block.
func _here_of(p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b: Breakable.Bits = _h.bits.get(p)
	if b:
		for c in b.where.size():
			if b.where[c] == _s:
				out.append(p * 64 + c + 1)
	return out

func _is_here(e: int) -> bool:
	var p := e >> 6
	if (e & 63) == 0:
		return _h.state[p] == Breakable.LOOSE and _h.slot[p] == _s
	return _h.state[p] == Breakable.CUT and (_h.bits[p] as Breakable.Bits).where[(e & 63) - 1] == _s

func _line_up() -> void:
	var n := _queue.size()
	_going = n
	_lead = PackedInt32Array(range(n))
	_first = PackedInt32Array(range(n))
	_last = PackedInt32Array(range(n))
	_turns = PackedInt32Array(range(n))
	_after.resize(n)
	_after.fill(-1)
	_size.resize(n)
	_size.fill(1)

## The next search in line looks at one of its pieces.
func _look() -> void:
	var g := _turns[_turn]
	var me := g
	_turn += 1
	if _lead[g] != g:
		return
	if g == _big:
		_turns.append(g)
		return
	var i := _first[g]
	if i < 0:
		_ended.append(g)
		_going -= 1
		return
	_first[g] = _after[i]
	looked += 1
	var e := _queue[i]
	var round_it: PackedInt32Array
	if _is_here(e):
		round_it = _h._beside(e, _s)
	elif (e & 63) == 0 and _h.state[e >> 6] == Breakable.CUT:
		round_it = _h._beside(e, _s)             # cut up since it was found: its chunks go on from it
		round_it.append_array(_here_of(e >> 6))
	# (What has left the block since holds nothing any more.)
	for x in round_it:
		var o: int = _found.get(x, -1)
		if o < 0:
			_found[x] = g
			var k := _queue.size()
			_queue.append(x)
			_after.append(-1)
			if _first[g] < 0:
				_first[g] = k
			else:
				_after[_last[g]] = k
			_last[g] = k
			_size[g] += 1
			continue
		while _lead[o] != o:
			_lead[o] = _lead[_lead[o]]
			o = _lead[o]
		if o != g:
			g = _meet(g, o)
	if _size[g] > _size[_big]:
		_big = g
	if _lead[me] == me:                          # else the one it went into has its own turn
		_turns.append(me)

## They met: the smaller one goes on in the bigger one. Answers which that is.
func _meet(g: int, o: int) -> int:
	var small := g if _size[g] < _size[o] else o
	var into := o if small == g else g
	_lead[small] = into
	_size[into] += _size[small]
	if _first[small] >= 0:
		if _first[into] < 0:
			_first[into] = _first[small]
		else:
			_after[_last[into]] = _first[small]
		_last[into] = _last[small]
	_going -= 1
	if small == _big:
		_big = into
	return into

## A piece of the last search, which was not gone round to the end: that and all that no search came
## to are left together, because they did hang together. But if pieces left the block meanwhile, what
## nobody came to may have hung on to those alone. The next search goes round them, and would never
## come across this group. (As in Debris.lost: below 0, it is still here.)
func mark() -> PackedInt32Array:
	for e in _queue:
		var g: int = _found[e]
		while _lead[g] != g:
			g = _lead[g]
		if g == _big and _is_here(e):
			return PackedInt32Array([-64 * ((e >> 6) + 1)])
	return PackedInt32Array()

## The pieces that no longer hang on to the rest of the block, as [parts, chunks] each. The
## heaviest group stays, so it is not in the answer.
func came_off() -> Array[Array]:
	if _ended.is_empty():
		return NONE
	var no := {}
	var wholes: Array[PackedInt32Array] = []
	var chunks: Array[PackedInt32Array] = []
	for g in _ended:
		no[g] = wholes.size()
		wholes.append(PackedInt32Array())
		chunks.append(PackedInt32Array())
	var is_off := {}
	for e in _queue:
		var g: int = _found[e]
		while _lead[g] != g:
			g = _lead[g]
		var i: int = no.get(g, -1)
		if i < 0:
			continue
		if _is_here(e):
			is_off[e] = true
			if (e & 63) == 0:
				wholes[i].append(e >> 6)
			else:
				chunks[i].append(e - 1)
		elif (e & 63) == 0 and _h.state[e >> 6] == Breakable.CUT:
			for x in _here_of(e >> 6):           # cut up since: its chunks go where it would have gone
				if not _found.has(x) and not is_off.has(x):
					is_off[x] = true
					chunks[i].append(x - 1)
	var out: Array[Array] = []
	for i in wholes.size():
		if not (wholes[i].is_empty() and chunks[i].is_empty()):
			out.append([wholes[i], chunks[i]])
	var rest_kg := _h.weight_of(_d.parts, _d.bits)
	var top := 0.0
	var best := -1
	for i in out.size():
		var w := _h.weight_of(out[i][0], out[i][1])
		rest_kg -= w
		if w > top:
			top = w
			best = i
	if top <= rest_kg or best < 0:
		return out
	# The heaviest one ended first: it stays, and the rest goes.
	var whole := PackedInt32Array()
	var loose := PackedInt32Array()
	for p in _d.parts:
		if not is_off.has(p * 64):
			whole.append(p)
	for e in _d.bits:
		if not is_off.has(e + 1):
			loose.append(e)
	if whole.is_empty() and loose.is_empty():
		out.remove_at(best)
	else:
		out[best] = [whole, loose]
	return out
