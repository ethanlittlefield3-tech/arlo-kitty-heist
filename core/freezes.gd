class_name Freezes
extends Node
## Writes down every picture that took too long, with what was in it. It runs in every play, so
## whoever plays has nothing to do for it: `user://logs/freezes.txt` (on Windows in
## %APPDATA%\Godot\app_userdata\BREACH\logs), one part for each play, the last eight plays.
##
##   Freezes.took("dent", from)   a big thing that may have been it. `from` is
##                                Time.get_ticks_usec() before it began; under 1 ms it is not kept.
##
## How a picture is cut up:
##   scripts   every _physics_process of the picture's ticks; `wreck` is Wreck's share of it
##   physics   Jolt, and what waited for it
##   process   every _process
##   drawing   making the picture and waiting for the card; `card` is the card's own time
## `processor at 25%`: the same little sum took four times as long as at its best in this play.
## Windows slows a laptop down when nobody touches its keys or mouse, and a gamepad is no touch.
## Command line: --freezes=30 writes from 30 ms on (and also runs without a window).

const FILE := "user://logs/freezes.txt"
const KEEP := 8                 ## Plays in the file.
const MOST := 300               ## Freezes in one play.
const KINDS := ["canvas", "mesh", "surface", "draw", "background"]

static var _big := PackedStringArray()
static var _late := PackedStringArray()     # what will show in the next picture
static var _on := false

var over := 60.0                ## A picture longer than this (ms) is a freeze.

var _file: FileAccess
var _from := 0                  # end of the last picture's _process
var _t0 := 0                    # begin of this tick, or of this _process
var _t1 := 0                    # end of this tick
var _w0 := 0
var _began := 0
var _scripts := 0
var _wreck := 0
var _physics := 0
var _ticks := 0
var _longest := 0
var _process_us := 0
var _was := PackedInt64Array()
var _n := 0
var _written := 0
var _some := PackedFloat32Array()   # the pictures of these ten seconds, in ms
var _next := 0.0
var _sum_at := 0.0
var _sum_best := INF
var _sum_now := 0.0
var _keys_at := 0.0             # last key or mouse, last gamepad (seconds of this play)
var _pad_at := -1.0

## Stands at one place in the order of a tick and of a picture, and says when it is its turn.
class Mark extends Node:
	var tick := Callable()
	var draw := Callable()
	static func at(order: int, on_tick: Callable, on_draw: Callable) -> Mark:
		var m := Mark.new()
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.process_physics_priority = order
		m.process_priority = order
		m.tick = on_tick
		m.draw = on_draw
		return m
	func _ready() -> void:
		set_physics_process(tick.is_valid())
		set_process(draw.is_valid())
	func _physics_process(_dt: float) -> void:
		tick.call()
	func _process(_dt: float) -> void:
		draw.call()

## Something that takes its time only when the next picture is drawn, however short it is itself.
static func note(what: String) -> void:
	if _on and _late.size() < 24:
		_late.append(what)

static func took(what: String, from: int) -> void:
	if _on and _big.size() < 24:
		var us := Time.get_ticks_usec() - from
		if us > 1000:
			_big.append("%s %.0f" % [what, us / 1000.0])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.args.has("freezes"):
		over = maxf(float(Game.args.freezes), 5.0)
	elif Game.headless:
		return
	_on = true
	_open()
	add_child(Mark.at(-(1 << 24), _tick_begins, _process_begins))
	add_child(Mark.at(Wreck.process_physics_priority - 1, _wreck_begins, Callable()))
	add_child(Mark.at(Wreck.process_physics_priority + 1, _wreck_ends, Callable()))
	add_child(Mark.at(1 << 24, _tick_ends, _process_ends))
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	_was = _counts()
	_began = Time.get_ticks_msec()
	_next = 10.0

func _tick_begins() -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_t0 = now

func _wreck_begins() -> void:
	_w0 = Time.get_ticks_usec()

func _wreck_ends() -> void:
	_wreck += Time.get_ticks_usec() - _w0

func _tick_ends() -> void:
	_t1 = Time.get_ticks_usec()
	_scripts += _t1 - _t0
	_longest = maxi(_longest, _t1 - _t0)
	_ticks += 1

## Between two ticks, and between the last one and _process, Jolt has its turn.
func _close(now: int) -> void:
	if _t1 > 0:
		_physics += now - _t1
	_t1 = 0

func _process_begins() -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_t0 = now

func _process_ends() -> void:
	var now := Time.get_ticks_usec()
	_process_us = now - _t0
	var is_new := _counts()
	if _from > 0:
		var ms := (now - _from) / 1000.0
		_some.append(ms)
		if ms > over and _written < MOST:
			_write(ms, is_new)
	_from = now
	_n += 1
	_was = is_new
	_big = _late.duplicate()
	_late.clear()
	_scripts = 0
	_wreck = 0
	_physics = 0
	_ticks = 0
	_longest = 0
	var secs := _secs()
	if secs >= _sum_at:
		_sum_at = secs + 0.5
		_do_a_sum()
	if secs >= _next:
		_sum_up(secs)
		_next = secs + 10.0

func _secs() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0

func _do_a_sum() -> void:
	var from := Time.get_ticks_usec()
	var x := 0
	for i in 2000:
		x += i ^ x
	_sum_now = Time.get_ticks_usec() - from
	_sum_best = minf(_sum_best, maxf(_sum_now, 1.0))

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.3):
		_pad_at = _secs()
	elif e is InputEventKey or e is InputEventMouse:
		_keys_at = _secs()

## How fast the processor is now, and what the player holds.
func _machine() -> String:
	var out := "processor at %d%%, last key or mouse %.0f s ago" % [roundi(100.0 * _sum_best / maxf(_sum_now, 1.0)), _secs() - _keys_at]
	if _pad_at >= 0.0:
		out += ", last gamepad %.0f s ago" % (_secs() - _pad_at)
	return out

## What only ever grows, or jumps when something is made.
func _counts() -> PackedInt64Array:
	return PackedInt64Array([
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		Wreck.live.size(),
	])

func _write(ms: float, is_new: PackedInt64Array) -> void:
	_written += 1
	var made := PackedStringArray()
	for i in KINDS.size():
		if is_new[i] != _was[i]:
			made.append("%d shaders (%s)" % [is_new[i] - _was[i], KINDS[i]])
	for x: Array in [[5, "nodes", 1], [6, "resources", 1], [9, "loose pieces", 1], [7, "MB on the card", 1 << 20], [8, "MB of memory", 1 << 20]]:
		var d: int = (is_new[x[0]] - _was[x[0]]) / int(x[2])
		if d != 0:
			made.append("%+d %s" % [d, x[1]])
	var vp := get_tree().root.get_viewport_rid()
	var draw := ms - (_scripts + _physics + _process_us) / 1000.0
	var where := ""
	if is_instance_valid(Game.exo) and Game.exo.is_inside_tree():
		var at := Game.exo.global_position.round()
		where = ", exo at (%d, %d, %d)" % [at.x, at.y, at.z]
	else:
		where = ", loading"
	_say("%7.2f s  %4.0f ms: scripts %.0f (wreck %.0f, %d ticks, longest %.0f), physics %.0f, process %.0f, drawing %.0f (card %.1f, getting ready %.1f)" % [
		_secs(), ms, _scripts / 1000.0, _wreck / 1000.0, _ticks, _longest / 1000.0, _physics / 1000.0, _process_us / 1000.0, draw,
		RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()])
	_do_a_sum()
	_say("           " + _machine())
	if not made.is_empty():
		_say("           new: " + ", ".join(made))
	if not _big.is_empty():
		_say("           big (ms): " + ", ".join(_big))
	_say("           in play: %d loose, %d moving, %d robots, %d draws, %.2f M triangles, stage %s%s%s" % [
		Wreck.live.size(), Wreck._awake, Game.robots().size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Game.stage, where, "" if get_window().has_focus() else ", window not in front"])
	if _written == MOST:
		_say("           (that is enough of them: no more in this play)")

func _sum_up(secs: float) -> void:
	if _some.is_empty():
		return
	var s := _some.duplicate()
	s.sort()
	var over33 := 0
	for t in s:
		if t > 33.4:
			over33 += 1
	_say("%7.2f s  -- the last %d pictures: usual %.1f ms, 1 in 100 %.1f, worst %.0f; %d of them over 33 ms; card %.1f ms, %s" % [secs, s.size(), s[s.size() / 2], s[int((s.size() - 1) * 0.99)], s[-1], over33,
		RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid()), _machine()])
	_some.clear()

func _say(line: String) -> void:
	if _file:
		_file.store_line(line)
		_file.flush()

## The file keeps the last plays: the newest at the end.
func _open() -> void:
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	var plays := _read(FILE).split("=== ", false)
	_file = FileAccess.open(FILE, FileAccess.WRITE)
	if _file == null:
		return
	for p in plays.slice(maxi(0, plays.size() - KEEP + 1)):
		_file.store_string("=== " + p)
	_say("=== %s, version %s, %s, %s, screen %s, quality %s, words: %s" % [Time.get_datetime_string_from_system(false, true), _version(),
		OS.get_name(), RenderingServer.get_video_adapter_name(), get_window().size, Quality.title(), " ".join(OS.get_cmdline_user_args())])

func _version() -> String:
	var head := _read("res://.git/HEAD").strip_edges()
	if head.begins_with("ref: "):
		var ref := head.trim_prefix("ref: ")
		head = _read("res://.git/" + ref).strip_edges()
		for line in _read("res://.git/packed-refs").split("\n"):
			if head == "" and line.ends_with(ref):
				head = line
	return head.left(7) if head != "" else "?"

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func _exit_tree() -> void:
	if _on:
		_sum_up(_secs())
	_on = false
