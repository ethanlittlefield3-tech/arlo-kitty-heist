extends Node
## Autoload `Quality`: how rich the picture is, in one place. Three levels, and an automatic choice.
##
## The city's light is made for the best picture. A lower level only takes something away from what
## stands in the Environment and on the sun, so whoever makes the light never thinks about levels.
## The menu keeps the wish (`Settings` quality: 0 low, 1 medium, 2 high, 3 automatic).
## On automatic the card's own time decides: `settle()` measures behind the loading cover, and
## during play the 3D picture gets a little coarser while the card has too much to do.
##
## For the other parts of the game:
##   Quality.level                 what is in use now: LOW, MEDIUM or HIGH
##   Quality.fx, Quality.debris    0.5, 0.75 or 1: multiply amounts of particles and loose pieces
##   Quality.show_to(node, 60.0)   not drawn further away than 60 m (nearer on a lower level)
##   Quality.changed(level)
## Command line: --quality=low|medium|high|auto, --scale=0.77 (both hold still, for measuring),
## --measure (tests/speed/profile.py: which functions cost the time).

signal changed(level: int)

enum {LOW, MEDIUM, HIGH, AUTO}

const NAMES: Array[String] = ["Low", "Medium", "High", "Automatic"]

## `off`: what this level takes out of the Environment.
const LEVELS: Array[Dictionary] = [
	{
		"off": [&"ssao_enabled", &"ssil_enabled", &"ssr_enabled", &"sdfgi_enabled", &"volumetric_fog_enabled"],
		"scale": 0.77, "aa": Viewport.SCREEN_SPACE_AA_FXAA, "lod": 2.0, "far": 0.6, "fx": 0.5, "debris": 0.5,
		"shadow": 2048, "soft": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "reach": 0.5, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"ssao": RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, "ssil": RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, "fog": 48,
	},
	{
		"off": [&"ssil_enabled", &"ssr_enabled", &"sdfgi_enabled"],
		"scale": 1.0, "aa": Viewport.SCREEN_SPACE_AA_SMAA, "lod": 1.0, "far": 0.8, "fx": 0.75, "debris": 0.75,
		"shadow": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "reach": 0.8, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"ssao": RenderingServer.ENV_SSAO_QUALITY_LOW, "ssil": RenderingServer.ENV_SSIL_QUALITY_LOW, "fog": 64,
	},
	{
		"off": [],
		"scale": 1.0, "aa": Viewport.SCREEN_SPACE_AA_SMAA, "lod": 1.0, "far": 1.0, "fx": 1.0, "debris": 1.0,
		"shadow": 8192, "soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "reach": 1.0, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"ssao": RenderingServer.ENV_SSAO_QUALITY_MEDIUM, "ssil": RenderingServer.ENV_SSIL_QUALITY_MEDIUM, "fog": 96,
	},
]

## The goal is 60 pictures a second: 16.7 ms for everything. Milliseconds of card time:
const PLENTY := 11.0            ## A level is right when its worst view stays under this.
const TOO_MUCH := 14.5          ## Over this for a third of a second: draw coarser.
const STEPS: Array[float] = [1.0, 0.88, 0.77, 0.67, 0.59]

var level := HIGH
var fx := 1.0
var debris := 1.0
var far := 1.0
var scale := 1.0                ## What the 3D picture is drawn at now, 0.5 to 1.
var gpu_ms := 0.0               ## Card time of a picture, a little smoothed.
var hold := false               ## True: nothing changes by itself (measuring runs).
var clock := Callable()         ## Tests: answers the card's milliseconds instead of the card.

var _step := 0                  # how many STEPS below the most
var _over := 0.0                # seconds the card had too much to do
var _under := 0.0               # seconds it had room for the next finer step
var _env: Environment
var _env_was := {}
var _sun: DirectionalLight3D
var _sun_was := {}
var _look := 0.0
var _auto_level := -1           # what settle() found, kept when the scene is loaded again

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hold = Game.args.has("scale") or Game.args.has("quality") and wish() != AUTO
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	Settings.connect(&"changed", _on_setting)
	if not Game.headless and int(_setting(&"window", 0)) == 1:
		_window()
	_pace()
	level = _wanted()
	apply()
	add_child(Freezes.new())
	if Game.args.has("measure") and EngineDebugger.is_active():     # tests/speed/profile.py listens
		EngineDebugger.profiler_enable(&"servers", true, [96, true])

# ---------------------------------------------------------------- what was asked for

## What the player asked for: LOW, MEDIUM, HIGH or AUTO.
func wish() -> int:
	if Game.args.has("quality"):
		var w := str(Game.args.quality).to_lower()
		var i := ["low", "medium", "high", "auto"].find(w)
		return i if i >= 0 else clampi(int(w), LOW, AUTO)
	return clampi(int(_setting(&"quality", AUTO)), LOW, AUTO)

## For the menu: "High", or "Automatic (High)".
func title() -> String:
	return NAMES[wish()] if wish() != AUTO else "%s (%s)" % [NAMES[AUTO], NAMES[level]]

func _wanted() -> int:
	if wish() != AUTO:
		return wish()
	return _auto_level if _auto_level >= 0 else HIGH

func _setting(key: StringName, otherwise: Variant) -> Variant:
	var v: Variant = Settings.call(&"get_value", key)
	return v if v != null else otherwise

func _on_setting(key: StringName, _value: Variant) -> void:
	match key:
		&"quality", &"scale_3d":
			_step = 0
			level = _wanted()
			apply()
		&"window":
			_window()
		&"vsync", &"fps_cap":
			_pace()

func _window() -> void:
	if not Game.headless:
		get_window().mode = Window.MODE_WINDOWED if int(_setting(&"window", 0)) == 1 else Window.MODE_FULLSCREEN

func _pace() -> void:
	if Game.headless:
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(_setting(&"vsync", true)) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(_setting(&"fps_cap", 0))

# ---------------------------------------------------------------- putting a level in place

func apply() -> void:
	var l := LEVELS[level]
	var v := get_tree().root
	v.screen_space_aa = l.aa
	v.mesh_lod_threshold = l.lod
	v.positional_shadow_atlas_size = 2048 if level == LOW else 4096
	RenderingServer.directional_shadow_atlas_set_size(l.shadow, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(l.soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(l.soft)
	RenderingServer.environment_set_ssao_quality(l.ssao, true, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(l.ssil, true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_glow_set_use_bicubic_upscale(level == HIGH)
	RenderingServer.environment_set_volumetric_fog_volume_size(l.fog, l.fog)
	fx = l.fx
	debris = l.debris
	far = l.far
	_scale()
	_dress_env()
	_dress_sun()
	for n in get_tree().get_nodes_in_group(&"far"):
		_reach(n as GeometryInstance3D)
	if &"quality" in Wreck:
		Wreck.set(&"quality", level)
	changed.emit(level)

func _scale() -> void:
	var most := minf(LEVELS[level].scale, clampf(float(_setting(&"scale_3d", 1.0)), 0.5, 1.0))
	if Game.args.has("scale"):
		most = clampf(float(Game.args.scale), 0.25, 1.0)
	scale = maxf(most * STEPS[_step], 0.5) if _step > 0 else most
	var v := get_tree().root
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = scale

## Takes from the Environment what this level cannot afford, and gives back what an earlier level took.
func _dress_env() -> void:
	if _env == null:
		return
	for k: StringName in _env_was:
		_env.set(k, _env_was[k] and not (LEVELS[level].off as Array).has(k))

func _dress_sun() -> void:
	if not is_instance_valid(_sun):
		return
	var l := LEVELS[level]
	_sun.directional_shadow_mode = mini(_sun_was.splits, l.splits) as DirectionalLight3D.ShadowMode
	_sun.directional_shadow_max_distance = _sun_was.reach * l.reach

## A new scene brings a new Environment and a new sun: remember how they were made, then dress them.
func _look_again() -> void:
	var e := get_tree().root.find_world_3d().environment
	if e != _env:
		_env = e
		_env_was = {}
		if e:
			for k in LEVELS[LOW].off:
				_env_was[k] = e.get(k)
		_dress_env()
	var s := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	if s and s != _sun:
		_sun = s
		_sun_was = {"splits": s.directional_shadow_mode, "reach": s.directional_shadow_max_distance}
		_dress_sun()

## `node` is not drawn further away than `metres` (nearer on a lower level). 0 = always drawn.
func show_to(node: GeometryInstance3D, metres: float) -> void:
	node.set_meta(&"far", metres)
	node.add_to_group(&"far")
	_reach(node)

func _reach(node: GeometryInstance3D) -> void:
	if node:
		node.visibility_range_end = float(node.get_meta(&"far", 0.0)) * far

# ---------------------------------------------------------------- the automatic part

func _process(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_look_again()
	var real := dt / maxf(Engine.time_scale, 0.001)
	var now := _card()
	gpu_ms = lerpf(gpu_ms, now, clampf(real * 8.0, 0.0, 1.0)) if gpu_ms > 0.0 else now
	if not hold and wish() == AUTO:
		_adapt(real)

func _card() -> float:
	if clock.is_valid():
		return clock.call()
	return RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())

## Coarser quickly, finer slowly, and finer only when the next step would still leave room: so it
## never goes back and forth.
func _adapt(dt: float) -> void:
	if gpu_ms > TOO_MUCH and _step < STEPS.size() - 1:
		_over += dt
		_under = 0.0
		if _over > 0.33:
			_go(_step + 1)
		return
	_over = maxf(0.0, _over - dt)
	if _step == 0:
		return
	var up := STEPS[_step - 1] / STEPS[_step]
	_under = _under + dt if gpu_ms * up * up < PLENTY else 0.0
	if _under > 4.0:
		_go(_step - 1)

func _go(step: int) -> void:
	_step = step
	_over = 0.0
	_under = 0.0
	gpu_ms = 0.0
	_scale()
	Freezes.note("picture now drawn at %d percent" % roundi(scale * 100.0))

## Behind the loading cover, with the city standing: draws it from a few places and picks the best
## level that leaves the card room. Half a second or so; nothing to do when the player chose.
func settle() -> void:
	_look_again()
	if Game.headless or wish() != AUTO or _auto_level >= 0:
		return
	# Pictures drawn by the processor (test machines) are to show the game at its best.
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU and not Game.args.has("settle"):
		return
	var had := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 80.0
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cap := Engine.max_fps
	Engine.max_fps = 0
	hold = true
	for l: int in [HIGH, MEDIUM, LOW]:
		level = l
		apply()
		var ms := await _worst_view(cam)
		print("Quality: %s takes %.1f ms on %s" % [NAMES[l], ms, RenderingServer.get_video_adapter_name()])
		if ms < PLENTY:
			break
	_auto_level = level
	hold = Game.args.has("scale")
	Engine.max_fps = cap
	_pace()
	cam.queue_free()
	if is_instance_valid(had):
		had.make_current()

func _worst_view(cam: Camera3D) -> float:
	var worst := 0.0
	var first := true
	for v: Array in [[Vector3(72, 27, -72), Vector3(-60, 6, 30)], [Vector3(2, 2.5, 50), Vector3(0, 14, -30)], [Vector3(-44, 30, 60), Vector3(20, 4, -20)]]:
		cam.global_position = v[0]
		cam.look_at(v[1])
		for i in (24 if first else 4):       # the card wakes up, shaders get their final form
			await get_tree().process_frame
		first = false
		var some: Array[float] = []
		for i in 7:
			await get_tree().process_frame
			some.append(_card())
		some.sort()
		worst = maxf(worst, some[3])
	return worst
