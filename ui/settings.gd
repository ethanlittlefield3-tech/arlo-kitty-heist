extends Node
## Autoload `Settings`: what the player chose, kept on this machine (user://settings.cfg).
## It only keeps values and says when one changed: whoever a setting belongs to applies it
## (the camera reads `fov`, core/quality.gd the picture, audio/ the volumes, controls/ the rest).
##
##   Settings.get_value(&"fov")          Settings.set_value(&"fov", 100.0)
##   Settings.changed.connect(func(name, value): ...)
##
## A broken file, an unknown name or a value of the wrong kind falls back to the default.

signal changed(name: StringName, value: Variant)

const DEFAULTS := {
	fov = 95.0, mouse_speed = 1.0, pad_speed = 1.0, invert_y = false, shake = 1.0, plate_hold = true,
	aim_help = 1.0, rumble = 1.0,
	quality = 3, scale_3d = 1.0, vsync = true, window = 0, fps_cap = 0,
	volume_all = 0.8, volume_world = 1.0, volume_music = 0.7, volume_ui = 0.8,
	hud_sway = 1.0, hud_size = 1.0, flashes = 1.0, helmet = true, subtitles = true,
}

## The least and the most of every number.
const RANGE := {
	fov = [70.0, 120.0], mouse_speed = [0.1, 4.0], pad_speed = [0.2, 3.0], shake = [0.0, 1.0],
	aim_help = [0.0, 1.0], rumble = [0.0, 1.0], quality = [0, 3], scale_3d = [0.5, 1.0], window = [0, 1], fps_cap = [0, 360],
	volume_all = [0.0, 1.0], volume_world = [0.0, 1.0], volume_music = [0.0, 1.0], volume_ui = [0.0, 1.0],
	hud_sway = [0.0, 1.0], hud_size = [0.7, 1.4], flashes = [0.0, 1.0],
}

const WRITE_AFTER := 0.6        ## Seconds after the last change: a slider that is dragged writes once.

static var file := "user://settings.cfg"      ## a test uses another one

var _now := {}
var _write_in := -1.0

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	read()

func get_value(name: StringName) -> Variant:
	return _now.get(name, DEFAULTS.get(name))

func set_value(name: StringName, value: Variant) -> void:
	if not DEFAULTS.has(name):
		push_warning("No setting '%s'" % name)
		return
	var v: Variant = clean(name, value)
	if v == get_value(name):
		return
	_now[name] = v
	_write_in = WRITE_AFTER
	changed.emit(name, v)

## Back to how the game came.
func reset(names: Array = DEFAULTS.keys()) -> void:
	for n: StringName in names:
		set_value(n, DEFAULTS[n])

## `value` as this setting can have it: the right kind, inside its range.
static func clean(name: StringName, value: Variant) -> Variant:
	var d: Variant = DEFAULTS[name]
	if d is bool:
		return bool(value) if value is bool or value is int or value is float else d
	if not (value is int or value is float) or not is_finite(float(value)):
		return d
	var r: Array = RANGE.get(name, [-INF, INF])
	var x := clampf(float(value), float(r[0]), float(r[1]))
	return roundi(x) if d is int else x

func read() -> void:
	_now = {}
	var c := ConfigFile.new()
	if not FileAccess.file_exists(file) or c.load(file) != OK:
		return
	for n: StringName in DEFAULTS:
		if c.has_section_key("settings", n):
			_now[n] = clean(n, c.get_value("settings", n))

func write() -> void:
	_write_in = -1.0
	var c := ConfigFile.new()
	for n: StringName in _now:
		if _now[n] != DEFAULTS[n]:
			c.set_value("settings", n, _now[n])
	c.save(file)

func _process(dt: float) -> void:
	if _write_in > 0.0:
		_write_in -= dt / maxf(Engine.time_scale, 0.001)
		if _write_in <= 0.0:
			write()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE) and _write_in > 0.0:
		write()
