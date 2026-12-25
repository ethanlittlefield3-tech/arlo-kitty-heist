class_name Pace
extends CanvasLayer
## The speed readout (F3): where the time of a picture goes, over the last four seconds.
## 60 pictures a second leave 16.7 ms for everything; card and processor work side by side.

const KEEP := 240

var _label := Label.new()
var _times := PackedFloat32Array()
var _at := 0
var _shown := 0.0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label.position = Vector2(12, 8)
	_label.add_theme_font_size_override(&"font_size", 18)
	_label.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.9))
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override(&"outline_size", 6)
	add_child(_label)
	visible = Game.args.has("stats")

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"stats"):
		visible = not visible
		_times.clear()
		_at = 0

static var _before := 0

## Shaders that had to be made while somebody played, each one a hitch. (Those made in the
## background afterwards, to draw faster, are none and are not in it.)
static func made_late() -> int:
	return _made() - _before

## What was made up to now was made behind the loading cover.
static func cover_off() -> void:
	_before = _made()

static func _made() -> int:
	var n := 0
	for k: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		n += RenderingServer.get_rendering_info(k)
	return n

func _process(dt: float) -> void:
	if not visible:
		return
	var real := dt / maxf(Engine.time_scale, 0.001)
	if _times.size() < KEEP:
		_times.append(real * 1000.0)
	else:
		_times[_at] = real * 1000.0
		_at = (_at + 1) % KEEP
	_shown -= real
	if _shown > 0.0:
		return
	_shown = 0.25
	var s := _times.duplicate()
	s.sort()
	var sum := 0.0
	for t in s:
		sum += t
	var vp := get_viewport().get_viewport_rid()
	var loose := get_tree().get_nodes_in_group(&"loose")
	var awake := 0
	for b in loose:
		if b is RigidBody3D and not b.sleeping and not b.freeze:
			awake += 1
	_label.text = "\n".join([
		"%.0f fps, worst %.1f ms" % [1000.0 * s.size() / maxf(sum, 0.001), s[int((s.size() - 1) * 0.99)]],
		"card %.1f ms, getting the picture ready %.1f ms" % [Quality.gpu_ms, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()],
		"physics %.1f ms, scripts %.1f ms (worst of the last second)" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0],
		"%d draw calls, %.2f M triangles, %d MB of pictures" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0],
		"%d loose things, %d moving" % [loose.size(), awake],
		"%s, drawn at %d percent, %d shaders made late" % [Quality.title(), roundi(Quality.scale * 100.0), made_late()]])
