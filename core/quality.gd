extends Node
## Autoload `Quality`: how rich the picture is, in one place. Three levels, and an automatic choice.
##
## The city's light is made for the best picture. A lower level only takes something away from what
## stands in the Environment and on the sun, so whoever makes the light never thinks about levels.
## The menu keeps the wish (`Settings` quality: 0 low, 1 medium, 2 high, 3 automatic).
## On automatic the card's own time decides: `settle()` measures behind the loading cover, and
## during play the 3D picture gets coarser when the card has too much to do.
##
## A laptop on a weak charger holds its processor back (400 MHz, for seconds at a time) as soon as
## card and processor together ask for too much: the game then runs six to eight times slower,
## which looks like freezing. So `cpu` watches how fast the processor is. When it was held back
## twice, automatic goes a level down, which takes the load off, and starts there next time.
## After a play without it the full picture is tried again: the good charger may be back.
## All of that is kept in user://quality.cfg; choosing Automatic in the menu forgets it.
##
## For the other parts of the game:
##   Quality.level                 what is in use now: LOW, MEDIUM or HIGH
##   Quality.fx, Quality.debris    0.5, 0.75 or 1: multiply amounts of particles and loose pieces
##   Quality.show_to(node, 60.0)   not drawn further away than 60 m (nearer on a lower level)
##   Quality.changed(level)
## Command line: --quality=low|medium|high|auto, --scale=0.77 (both hold still, for measuring),
## --fps=45 (never more pictures a second), --measure (tests/speed/profile.py).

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
const TOO_MUCH := 14.5          ## Over this for a second and a half: draw coarser.
const STEPS: Array[float] = [1.0, 0.88, 0.77, 0.67, 0.59]

## The processor at less than this part of its best is held back. (A slow core of its own kind
## still does about half.)
const HELD := 0.35
const CALM := 120.0             ## Seconds of play without it that count as a good play.
const MOST_WAIT := 4            ## Good plays before the full picture is tried again, at most.
const COSTS := 1                ## One more whenever the picture costs much more or less than before.

var level := HIGH
var fx := 1.0
var debris := 1.0
var far := 1.0
var scale := 1.0                ## What the 3D picture is drawn at now, 0.5 to 1.
var gpu_ms := 0.0               ## Card time of a picture, a little smoothed.
var cpu := 1.0                  ## How fast the processor runs, as a part of its best in this play.
var held := 0                   ## How often it was held back since the last loading.
var hold := false               ## True: nothing changes by itself (measuring runs).
var clock := Callable()         ## Tests: answers the card's milliseconds instead of the card.
var sum := Callable()           ## Tests: answers the microseconds of the little sum.

static var file := "user://quality.cfg"      ## A test uses another one.

var _step := 0                  # how many STEPS below the most
var _over := 0.0                # seconds the card had too much to do
var _env: Environment
var _env_was := {}
var _sun: DirectionalLight3D
var _sun_was := {}
var _look := 0.0
var _auto_level := -1           # what automatic uses, kept when the scene is loaded again
var _ask_again := false         # chosen anew in the menu: the next loading measures
var _braked := false            # on this level because the processor was held back
var _trying := false            # the full picture again, after good plays on a lower level
var _calm := 0                  # good plays in a row on the lower level
var _wait := 1                  # as many of them before the next try
var _played := 0.0              # seconds of play since the last loading
var _sum_best := INF            # the little sum at its fastest
var _feel_in := 0.0
var _slow := 0                  # how many looks in a row it was held back, and was free
var _free := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hold = _still()
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	Settings.connect(&"changed", _on_setting)
	if not Game.headless and int(_setting(&"window", 0)) == 1:
		_window()
	_pace()
	add_child(Freezes.new())
	if not Game.headless:
		recall()
	level = _wanted()
	apply()
	if Game.args.has("measure") and EngineDebugger.is_active():     # tests/speed/profile.py listens
		EngineDebugger.profiler_enable(&"servers", true, [96, true])

## Nothing changes by itself: when a run asks for one picture, and when the processor draws it
## (test machines, whose pictures are to show the game at its best).
func _still() -> bool:
	return Game.args.has("scale") or Game.args.has("quality") and wish() != AUTO or _drawn_by_processor()

func _drawn_by_processor() -> bool:
	return not Game.headless and not Game.args.has("settle") and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU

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
			if key == &"quality" and wish() == AUTO:
				forget()                     # chosen again: the next loading measures again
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
	Engine.max_fps = int(Game.args.get("fps", _setting(&"fps_cap", 0)))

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
	if is_instance_valid(Game.exo) and not get_tree().paused:
		_played += real
	_feel(real)
	if not hold and wish() == AUTO:
		_adapt(real)

func _card() -> float:
	if clock.is_valid():
		return clock.call()
	return RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())

## Coarser when the card has had too much to do for a while, one step at a time. Never finer in
## the middle of play: every change makes all of the picture's buffers anew, which is a hitch of
## its own. The next loading starts from the full picture again.
func _adapt(dt: float) -> void:
	if cpu < 0.5 or gpu_ms <= TOO_MUCH:            # held back, the card is slow as well
		_over = maxf(0.0, _over - dt)
		return
	_over += dt
	if _over > 1.5 and _step < STEPS.size() - 1:
		_step += 1
		_over = 0.0
		gpu_ms = 0.0
		_scale()
		Freezes.say("the card has too much to do: the picture is now drawn at %d percent" % roundi(scale * 100.0))

# ---------------------------------------------------------------- is the processor held back?

## Four times a second the same little sum, against the best it ever did in this play.
func _feel(dt: float) -> void:
	_feel_in -= dt
	if _feel_in > 0.0:
		return
	_feel_in = 0.25
	var us := _little_sum()
	_sum_best = minf(_sum_best, us)
	cpu = _sum_best / us
	if cpu < HELD:
		_free = 0
		_slow += 1
		if _slow == 3:                             # for half a second: no hiccup
			_held_back()
	else:
		_free += 1
		if _free >= 8:                             # free for two seconds: the next one counts anew
			_slow = 0

func _little_sum() -> float:
	if sum.is_valid():
		return sum.call()
	var least := INF
	for k in 3:                                    # something else may have cut in on one of them
		var from := Time.get_ticks_usec()
		var x := 0
		for i in 700:
			x += i ^ x
		least = minf(least, Time.get_ticks_usec() - from)
	return maxf(least, 1.0)

func _held_back() -> void:
	held += 1
	Freezes.say("the processor is held back, at %d%% of its speed (time %d since the loading): the laptop gets too little power" % [roundi(cpu * 100.0), held])
	if hold or wish() != AUTO:
		return
	_calm = 0
	# Once may be chance. On a try, or when it was so before, once is enough.
	if level > LOW and (held >= 2 or _trying or _braked):
		if _trying:
			_wait = mini(_wait * 2, MOST_WAIT)
		_trying = false
		_braked = true
		_auto_level = level - 1
		level = _auto_level
		_step = 0
		apply()
		Freezes.say("the picture is now %s, to take the load off" % title())
	remember()

## A stretch of play is over (a loading, or the end of the game).
func _play_over() -> void:
	if wish() == AUTO and not hold and held == 0 and _played > CALM:
		if _trying:                                # the full picture held: the good charger is back
			_trying = false
			_wait = 1
			remember()
		elif _braked:
			_calm += 1
			remember()
	_played = 0.0
	held = 0

func _exit_tree() -> void:
	_play_over()

# ---------------------------------------------------------------- what it learned

func remember() -> void:
	if _auto_level < 0:
		return
	var c := ConfigFile.new()
	c.set_value("auto", "for", _for())
	c.set_value("auto", "level", _auto_level)
	c.set_value("auto", "braked", _braked)
	c.set_value("auto", "trying", _trying)
	c.set_value("auto", "calm", _calm)
	c.set_value("auto", "wait", _wait)
	c.save(file)

func recall() -> void:
	_learned_nothing()
	var c := ConfigFile.new()
	if not FileAccess.file_exists(file) or c.load(file) != OK or c.get_value("auto", "for", "") != _for():
		return
	_auto_level = clampi(int(c.get_value("auto", "level", HIGH)), LOW, HIGH)
	_braked = c.get_value("auto", "braked", false) == true
	_trying = c.get_value("auto", "trying", false) == true
	_calm = maxi(int(c.get_value("auto", "calm", 0)), 0)
	_wait = clampi(int(c.get_value("auto", "wait", 1)), 1, MOST_WAIT)

## The picture stays as it is until the next loading, which measures again.
func forget() -> void:
	_learned_nothing()
	_auto_level = level
	_ask_again = true
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)

func _learned_nothing() -> void:
	_auto_level = -1
	_ask_again = false
	_braked = false
	_trying = false
	_calm = 0
	_wait = 1

## It only holds for this card, this screen, and as long as the picture costs the same.
func _for() -> String:
	return "%s, %s, %d, %d" % [RenderingServer.get_video_adapter_name(), DisplayServer.screen_get_size() if not Game.headless else Vector2i.ZERO, LEVELS.hash(), COSTS]

# ---------------------------------------------------------------- behind the loading cover

## With the city standing: draws it from a few places and picks the best level that leaves the
## card room. A second for each level, at the screen's own pace: flat out, the card alone would
## ask for so much power that a weak charger lets the play begin held back. Nothing to do when
## the player chose, or when it is known from an earlier play.
func settle() -> void:
	_look_again()
	_play_over()
	if _step > 0:
		_step = 0
		_scale()
	if Game.headless or wish() != AUTO:
		return
	if not _must_measure() or _drawn_by_processor():
		return
	var had := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 80.0
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	Engine.max_fps = 60 if Engine.max_fps == 0 else mini(Engine.max_fps, 60)
	hold = true
	for l: int in [HIGH, MEDIUM, LOW]:
		level = l
		apply()
		var ms := await _worst_view(cam)
		Freezes.say("%s takes %.1f ms of the card" % [NAMES[l], ms])
		if ms < PLENTY:
			break
	_auto_level = level
	_ask_again = false
	remember()
	hold = _still()
	_pace()
	cam.queue_free()
	if is_instance_valid(had):
		had.make_current()

## Not when it is known from an earlier play, unless good plays on a lower level say that the
## laptop may be on its good charger again.
func _must_measure() -> bool:
	if _braked and _calm >= _wait:
		_trying = true
		_braked = false
		_calm = 0
		return true
	return _auto_level < 0 or _ask_again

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
