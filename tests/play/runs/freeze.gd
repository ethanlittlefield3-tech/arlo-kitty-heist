extends PlayRun
## Looks for freezes in normal play: every picture is drawn, and every picture that takes much
## longer than the ones round it is written down with what was new in it: shaders compiled while
## drawing, video memory taken, nodes added, a change of the picture's level.
## --plans=wander,car, --over=2.5 (times the usual), --every=8 (draws one tick in eight, so that a
## machine without a card gets anywhere). Compare the shares and the counts, not the milliseconds.

const MONITORS := {
	"canvas": Performance.PIPELINE_COMPILATIONS_CANVAS, "mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"surface": Performance.PIPELINE_COMPILATIONS_SURFACE, "draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"special": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION}

var _last := 0
var _was := {}
var _video := 0.0
var _added := {}
var _changes: Array[String] = []
var _usual := 0.0
var _frames := 0
var _long: Array[Dictionary] = []
var _sum := {}
var _shapes: Array = []
var _looks := {}
var _every := 1
var _tick := 0

func _enter_tree() -> void:
	process_priority = -(1 << 21)
	get_tree().node_added.connect(_on_added)

func _on_added(n: Node) -> void:
	var s := n.get_script() as Script
	var k := s.resource_path.get_file() if s and s.resource_path != "" else n.get_class()
	_added[k] = int(_added.get(k, 0)) + 1
	if n is GeometryInstance3D:
		_shapes.append(n)

## The materials a new thing is drawn with that nothing before it was drawn with.
func _new_looks() -> Array[String]:
	var out: Array[String] = []
	for n: Variant in _shapes:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var mats: Array = [n.material_override, n.material_overlay]
		var mesh: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null
		if mesh:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i) if n is MultiMeshInstance3D else n.get_active_material(i))
		for m: Material in mats:
			if m == null:
				continue
			var what: String = m.shader.resource_path if m is ShaderMaterial and m.shader and m.shader.resource_path != "" else m.resource_path if m.resource_path != "" else "%s %s" % [m.get_class(), path_of(n)]
			if m is ShaderMaterial and m.shader and m.shader.resource_path == "":
				what = "a shader made in code, " + path_of(n)
			if n is MultiMeshInstance3D:
				what += " (many)"
			if not _looks.has(what):
				_looks[what] = true
				out.append(what)
	_shapes.clear()
	return out

func play() -> void:
	_every = maxi(1, int(Game.args.get("every", "1")))
	RenderingServer.render_loop_enabled = true
	Quality.changed.connect(func(l: int) -> void: _changes.append("level %d" % l))
	for k: String in MONITORS:
		numbers["compiled_%s_at_start" % k] = int(Performance.get_monitor(MONITORS[k]))
	_new_looks()                         # what stood there from the start
	bot.on = true
	_last = 0
	var t0 := Time.get_ticks_msec()
	while time < seconds and Time.get_ticks_msec() - t0 < float(Game.args.get("real", "75")) * 1000.0:
		await get_tree().process_frame
	_long.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms > b.ms)
	numbers.usual_ms = snappedf(_usual, 0.1)
	numbers.frames = _frames
	numbers.compiled_in_play = _sum
	numbers.long = _long.slice(0, 40)
	var by_draw: int = _sum.get("draw", 0)
	result(by_draw == 0, "No shader is compiled while the game is being drawn", _sum)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var drawn := RenderingServer.render_loop_enabled       # of the frame that just ended
	if _last > 0 and not _done and time > 1.0 and drawn:
		_frames += 1
		var ms := (now - _last) / 1000.0
		var made := {}
		for k: String in MONITORS:
			var n := int(Performance.get_monitor(MONITORS[k]))
			if n > int(_was.get(k, n)):
				made[k] = n - int(_was[k])
				_sum[k] = int(_sum.get(k, 0)) + made[k]
			_was[k] = n
		var looks := _new_looks()
		var video := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		if _usual > 0.0 and ms > _usual * float(Game.args.get("over", "2.5")) or made.has("draw") or made.has("surface") or not _changes.is_empty():
			var e := {"at": snappedf(time, 0.01), "ms": snappedf(ms, 1.0), "compiled": made, "video_mb": snappedf(video - _video, 0.1),
				"scripts": snappedf(clock.scripts[-1] if clock.scripts.size() else 0.0, 1.0), "physics": snappedf(clock.physics[-1] if clock.physics.size() else 0.0, 1.0),
				"plan": bot.plan, "added": _added.duplicate(), "new_looks": looks, "changes": _changes.duplicate(), "scale": Quality.scale}
			_long.append(e)
			print("LONG ", JSON.stringify(e))
		else:
			_usual = lerpf(_usual, ms, 0.05) if _usual > 0.0 else ms
		_video = video
	if drawn:
		_added.clear()
		_changes.clear()
	_tick += 1
	if _every > 1 and bot.on:
		RenderingServer.render_loop_enabled = _tick % _every == 0
	_last = Time.get_ticks_usec()
