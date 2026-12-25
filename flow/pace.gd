class_name Pace
extends CanvasLayer
## The speed readout (F3) and the frame log that a laptop run writes.

var _label := Label.new()
var _times := PackedFloat32Array()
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
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"stats"):
		visible = not visible
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)

func _process(dt: float) -> void:
	if not visible:
		return
	var real := dt / maxf(Engine.time_scale, 0.001)
	_times.append(real * 1000.0)
	if _times.size() > 240:
		_times = _times.slice(_times.size() - 240)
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
	_label.text = "%.0f fps   worst %.1f ms   gpu %.1f   physics %.1f   script %.1f   draws %d   tris %.2f M   loose %d, moving %d" % [
		1000.0 * s.size() / maxf(sum, 0.001), s[int(s.size() * 0.99)],
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
		loose.size(), awake]
