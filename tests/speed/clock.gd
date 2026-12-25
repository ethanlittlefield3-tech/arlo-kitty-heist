class_name SpeedClock
extends Node
## Where the time of every single picture goes. Keeps a row for each, so a report can say what
## the slow ones had in them, not only how many there were.
##   scripts   every _physics_process together (all ticks of that picture)
##   physics   Jolt's step and the calls that waited for it
##   process   every _process together
##   rest      drawing: getting the picture ready, and waiting for the card
## It also asks four times a second how fast the processor runs: the same little sum, against
## the best it ever did in this run. A laptop that throttles itself shows here.

enum {FRAME, SCRIPTS, PHYSICS, PROCESS, CARD, TICKS, COLS}

var rows := PackedFloat32Array()
var scripts := PackedFloat32Array()      ## Per tick.
var physics := PackedFloat32Array()      ## Per tick.
var late_shaders := 0
var awake_most := 0
var loose_most := 0
var draws_most := 0
var tris_most := 0

var _from := 0           # end of the last picture's scripts
var _tick0 := 0
var _tick1 := 0
var _proc0 := 0
var _s := 0.0
var _p := 0.0
var _n := 0
var _shaders0 := 0
var _vp: RID
var _best := INF                         # the little sum at its fastest, in the whole run
var _sums := PackedFloat32Array()

class Last extends Node:
	var clock: SpeedClock
	func _init() -> void:
		process_physics_priority = 1 << 24
		process_priority = 1 << 24
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _physics_process(_dt: float) -> void:
		clock._ticked()
	func _process(_dt: float) -> void:
		clock._drawn()

func _init() -> void:
	process_physics_priority = -(1 << 24)
	process_priority = -(1 << 24)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var l := Last.new()
	l.clock = self
	add_child(l)
	_vp = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	clear()

func clear() -> void:
	rows.clear()
	scripts.clear()
	physics.clear()
	awake_most = 0
	loose_most = 0
	draws_most = 0
	tris_most = 0
	_shaders0 = Pace.made_late()
	_from = 0
	_sums.clear()
	for i in 5:
		_sum()
	_sums.clear()

func _sum() -> void:
	var from := Time.get_ticks_usec()
	var x := 0
	for i in 2000:
		x += i ^ x
	var took := maxf(Time.get_ticks_usec() - from, 1.0)
	_best = minf(_best, took)
	_sums.append(took)

## How fast the processor ran, in % of its best: usually, and at its slowest.
func speed() -> int:
	return roundi(100.0 * _best / spread(_sums)[0]) if not _sums.is_empty() else 100

func speed_least() -> int:
	return roundi(100.0 * _best / spread(_sums)[2]) if not _sums.is_empty() else 100

func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_tick0 = now

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_proc0 = now

func _close(now: int) -> void:
	if _tick1 > 0:
		var ms := (now - _tick1) / 1000.0
		physics.append(ms)
		_p += ms
	_tick1 = 0

func _ticked() -> void:
	_tick1 = Time.get_ticks_usec()
	var ms := (_tick1 - _tick0) / 1000.0
	scripts.append(ms)
	_s += ms
	_n += 1

func _drawn() -> void:
	var now := Time.get_ticks_usec()
	if _from > 0:
		rows.append_array([(now - _from) / 1000.0, _s, _p, (now - _proc0) / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(_vp), _n])
	_from = now
	_s = 0.0
	_p = 0.0
	_n = 0
	late_shaders = Pace.made_late() - _shaders0
	draws_most = maxi(draws_most, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	tris_most = maxi(tris_most, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))

## Called now and then, not every picture: walking through the group costs time itself.
func count() -> void:
	_sum()
	var loose := get_tree().get_nodes_in_group(&"loose")
	var awake := 0
	for b in loose:
		if b is RigidBody3D and not b.sleeping and not b.freeze:
			awake += 1
	awake_most = maxi(awake_most, awake)
	loose_most = maxi(loose_most, loose.size())

func pictures() -> int:
	return rows.size() / COLS

func column(c: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(pictures())
	for i in out.size():
		out[i] = rows[i * COLS + c]
	return out

## The usual value, the one in a hundred, the worst.
static func spread(of: PackedFloat32Array) -> Array[float]:
	if of.is_empty():
		return [0.0, 0.0, 0.0]
	var s := of.duplicate()
	s.sort()
	return [snappedf(s[s.size() / 2], 0.01), snappedf(s[int((s.size() - 1) * 0.99)], 0.01), snappedf(s[-1], 0.01)]

static func mean(of: PackedFloat32Array) -> float:
	var sum := 0.0
	for x in of:
		sum += x
	return sum / maxi(of.size(), 1)

## The slowest pictures and what was in them, worst first.
func slow(most := 3, over := 20.0) -> Array[String]:
	var order := range(pictures())
	order.sort_custom(func(a: int, b: int) -> bool: return rows[a * COLS] > rows[b * COLS])
	var out: Array[String] = []
	for i: int in order.slice(0, most):
		var o := i * COLS
		if rows[o] < over:
			break
		out.append("%.0f ms (picture %d of %d): scripts %.1f, physics %.1f, process %.1f, drawing %.1f, card %.1f, %d ticks" % [rows[o], i, pictures(),
			rows[o + SCRIPTS], rows[o + PHYSICS], rows[o + PROCESS], maxf(0.0, rows[o] - rows[o + SCRIPTS] - rows[o + PHYSICS] - rows[o + PROCESS]), rows[o + CARD], int(rows[o + TICKS])])
	return out
