class_name Bests
## The best result of every challenge, kept on this machine (user://). Each entry is checked when
## it is read: a broken file is a list with nothing in it, never an error.

static var file := "user://challenges.cfg"      ## a test uses another one

static var _cfg: ConfigFile
static var _from := ""

## NAN when there is none yet.
static func best(id: StringName) -> float:
	var v: Variant = _open().get_value(id, "score", NAN)
	return v if v is float and is_finite(v) else NAN

## Keeps a result when it beats the best one. `extra`: what else belongs to that run (the seconds
## at every ring, the way it flew), numbers in PackedFloat32Array.
static func keep(row: Dictionary, score: float, extra := {}) -> bool:
	var was := best(row.id)
	if not is_nan(was) and not ChallengeList.better(row, score, was):
		return false
	var c := _open()
	c.set_value(row.id, "score", score)
	for k: String in extra:
		c.set_value(row.id, k, extra[k])
	c.save(file)
	return true

static func numbers_of(id: StringName, key: String) -> PackedFloat32Array:
	var v: Variant = _open().get_value(id, key, PackedFloat32Array())
	if not v is PackedFloat32Array:
		return PackedFloat32Array()
	for x: float in v:
		if not is_finite(x):
			return PackedFloat32Array()
	return v

static func _open() -> ConfigFile:
	if _cfg == null or _from != file:
		_cfg = ConfigFile.new()
		_from = file
		if FileAccess.file_exists(file) and _cfg.load(file) != OK:
			_cfg = ConfigFile.new()
	return _cfg
