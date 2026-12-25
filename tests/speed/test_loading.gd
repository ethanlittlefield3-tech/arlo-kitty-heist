extends TestCase
## Building the block keeps the script busy for a second or two at a time. The loading picture must
## not stand still meanwhile: it gets its turn in between, and what can be read from the disk is
## read by other threads.

var moved := 0.0
var turns := 0

func run() -> void:
	_goes_on()
	_slow_card()
	_by_itself()
	_off()
	await _reads_ahead()

func move(dt: float) -> void:
	moved += dt
	turns += 1

## Something that takes this long and looks at nothing else.
func busy(ms: float) -> void:
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	while Time.get_ticks_usec() < until:
		pass

func _goes_on() -> void:
	moved = 0.0
	turns = 0
	Loading.begin(move)
	var from := Time.get_ticks_usec()
	while Time.get_ticks_usec() - from < 400000:
		busy(1.0)
		Loading.go_on()
	var secs := (Time.get_ticks_usec() - from) / 1e6
	check(turns >= 8 and turns <= secs * 62.0 + 1.0, "in the middle of long work the loading picture goes on, sixty times a second at most (%d in %.2f s)" % [turns, secs])
	check(moved > secs - 0.06 and moved < secs + 0.02, "it moves by the time that really passed (%.2f s in %.2f s)" % [moved, secs])
	Loading.end()

## On a machine that needs long for a picture the pictures must not eat the time of the work.
func _slow_card() -> void:
	turns = 0
	Loading.begin(func(dt: float) -> void:
		move(dt)
		busy(30.0))
	var from := Time.get_ticks_usec()
	while Time.get_ticks_usec() - from < 700000:
		busy(1.0)
		Loading.go_on()
	Loading.end()
	check(turns >= 3 and turns * 30.0 < 700.0 * 0.3, "slow pictures come more rarely: they take a quarter of the time at most (%d of 30 ms in 0.7 s)" % turns)

func _by_itself() -> void:
	turns = 0
	Loading.begin(move)
	for i in 60:
		busy(4.0)
		var n := Node.new()
		add_child(n)
		n.queue_free()
	check(turns >= 6, "every node that comes into the game gives the picture its turn, so nobody has to think of it (%d turns for 60 nodes)" % turns)
	Loading.end()

func _off() -> void:
	turns = 0
	for i in 30:
		busy(2.0)
		Loading.go_on()
		var n := Node.new()
		add_child(n)
		n.queue_free()
	check(turns == 0, "when nothing is loading, nothing is drawn in between")

func _reads_ahead() -> void:
	var what := "res://city/textures/ground_marks.webp"
	Loading.ask([what, "res://nowhere/nothing.tscn"])
	var got: Resource = await Loading.have(what)
	check(got is Texture2D and got.resource_path == what, "what was asked for is there when it is needed")
	check(await Loading.have("res://nowhere/nothing.tscn") == null, "what does not exist is not waited for")
	check(await Loading.have(what) == got, "it can be asked for again")
