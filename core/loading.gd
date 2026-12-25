class_name Loading
## While the block is built the scripts are busy for a second or two at a time, and until they are
## done the engine draws nothing. This draws a picture in between, so that the saw in the title's
## wall goes on, and has other threads read from the disk what will be needed.
##
##   Loading.go_on()             in any loop that takes long: a look at the clock when nothing is due
##   Loading.ask([paths])        from now on other threads read these
##   await Loading.have(path)    pictures go on until it is read; hands it over, null if there is none
##
## Every node that comes into the tree counts as `go_on`: only long sums without nodes, such as
## meshes, have to call it. Between `end` and the next `begin` nothing happens, so in play this
## costs nothing. `godot --path . res://tests/speed/start.tscn` lists where the picture stands still.

const EACH := 16000                     ## Microseconds from one picture to the next.
const SHARE := 4                        ## A picture may take one part in so many of the time, or they come more rarely.
const ALIVE := 2000000                  ## After this long the system hears that the game still answers.

static var _move := Callable()          # moves the picture on by so many seconds
static var _last := 0                   # when the last picture was begun, 0 = nothing is loading
static var _wait := EACH                # when the next one is due after that
static var _heard := 0                  # when the system last heard from us
static var _drawing := false
static var _held := {}                  # path -> what was read: what is held is not read again

## `move` gets the seconds since the last picture and moves what is seen.
static func begin(move: Callable) -> void:
	_move = move
	_last = Time.get_ticks_usec()
	_wait = EACH
	_heard = _last
	var tree := Engine.get_main_loop() as SceneTree
	if not tree.node_added.is_connected(_node):
		tree.node_added.connect(_node)
		RenderingServer.frame_post_draw.connect(_drawn)

static func end() -> void:
	_last = 0
	_move = Callable()
	var tree := Engine.get_main_loop() as SceneTree
	if tree.node_added.is_connected(_node):
		tree.node_added.disconnect(_node)
		RenderingServer.frame_post_draw.disconnect(_drawn)

## Is something loading?
static func on() -> bool:
	return _last != 0

static func go_on() -> void:
	if _last == 0 or _drawing:
		return
	var now := Time.get_ticks_usec()
	if now - _last < _wait:
		return
	_drawing = true
	var secs := (now - _last) / 1e6
	_last = now
	if now - _heard > ALIVE:             # Windows calls a game that is silent for five seconds hung
		_heard = now
		DisplayServer.force_process_and_drop_events()
	if _move.is_valid():
		_move.call(secs)
	RenderingServer.force_draw(true, secs)
	_wait = maxi(EACH, (Time.get_ticks_usec() - now) * SHARE)
	_drawing = false

static func _node(_n: Node) -> void:
	go_on()

## The engine drew one by itself.
static func _drawn() -> void:
	if not _drawing:
		_last = Time.get_ticks_usec()
		_heard = _last

static func ask(paths: Array) -> void:
	for p: String in paths:
		if not _held.has(p) and ResourceLoader.exists(p):
			_held[p] = null
			ResourceLoader.load_threaded_request(p)

static func have(path: String) -> Resource:
	ask([path])
	if not _held.has(path):
		return null
	if _held[path] == null:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await (Engine.get_main_loop() as SceneTree).process_frame
		if _held[path] == null:          # somebody else may have waited for the same
			_held[path] = ResourceLoader.load_threaded_get(path)
	return _held[path]
