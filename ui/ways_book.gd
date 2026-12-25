class_name WaysBook
## Every way this player ever beat a robot in, kept from game to game (flow/ways.gd has the list of all there are).
##
##   WaysBook.begin()        a new game: nothing in it is new yet (Hud.begin says so)
##   WaysBook.add(id)        done; true when nobody had done it before
##   WaysBook.has(id)   WaysBook.count()   WaysBook.fresh (the ways that were new in this game)

const FILE := "user://ways.txt"         ## one way on each line

static var file := FILE                 ## A test brings its own, or nothing is written.
static var fresh := {}
static var _done := {}
static var _read := ""                  # the file that `_done` was read from

static func begin() -> void:
	fresh.clear()

static func add(id: StringName) -> bool:
	_open()
	if not Ways.WAYS.has(id) or _done.has(id):
		return false
	_done[id] = true
	fresh[id] = true
	var f := FileAccess.open(file, FileAccess.WRITE) if _may_write() else null
	if f:
		f.store_string("\n".join(PackedStringArray(_done.keys())))
	return true

static func has(id: StringName) -> bool:
	_open()
	return _done.has(id)

static func count() -> int:
	_open()
	return _done.size()

## What is not a way (any more) is left out.
static func _open() -> void:
	if _read == file:
		return
	_read = file
	_done = {}
	if _may_write() and FileAccess.file_exists(file):
		for line in FileAccess.get_file_as_string(file).split("\n", false):
			if Ways.WAYS.has(StringName(line)):
				_done[StringName(line)] = true

static func _may_write() -> bool:
	return not (Game.headless and file == FILE)
