extends Node
## Stand-in for the Settings autoload: the default values, never changing.

signal changed(name: StringName, value: Variant)

const DEFAULTS := {
	fov = 95.0, mouse_speed = 1.0, pad_speed = 1.0, invert_y = false, shake = 1.0, plate_hold = true,
	quality = 1, scale_3d = 1.0, vsync = true, window = 0, fps_cap = 0,
	volume_all = 0.8, volume_world = 1.0, volume_music = 0.7, volume_ui = 0.8,
	hud_sway = 1.0, hud_size = 1.0, flashes = 1.0, subtitles = true,
}

func get_value(name: StringName) -> Variant:
	return DEFAULTS.get(name)

func set_value(name: StringName, value: Variant) -> void:
	changed.emit(name, value)
