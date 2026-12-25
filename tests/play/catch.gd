class_name PlayCatch
extends Logger
## Catches every error and warning the engine or a script reports, each once with a count and
## the script line it came from. Errors come from any thread.

var found := {}          # text -> {text, where, kind, count, first}
var clock := 0.0         ## Seconds of play, set by the run.
var _lock := Mutex.new()

func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
	var text := rationale if rationale != "" else code
	var where := "%s:%d %s" % [file, line, function]
	var chain := PackedStringArray()
	for t in traces:
		for i in mini(t.get_frame_count(), 5):
			chain.append("%s:%d %s" % [t.get_frame_file(i), t.get_frame_line(i), t.get_frame_function(i)])
		if t.get_frame_count() > 0:
			break
	if not chain.is_empty():
		where = " < ".join(chain)
	# Numbers in the text (ids, places) would make every error look new.
	var key := text.substr(0, 90) + "|" + (chain[0] if not chain.is_empty() else where)
	_lock.lock()
	if found.has(key):
		found[key].count += 1
	else:
		found[key] = {"text": text.substr(0, 400), "where": where, "kind": ["error", "warning", "script", "shader"][clampi(type, 0, 3)], "count": 1, "first": snappedf(clock, 0.1)}
	_lock.unlock()

func list() -> Array:
	_lock.lock()
	var out := found.values().duplicate(true)
	_lock.unlock()
	return out
