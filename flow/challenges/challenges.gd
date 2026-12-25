extends Mode
## Runs one challenge: puts it up, starts its clock with the first move, keeps the best result and
## hands the end card its numbers. Tab (View) starts it over at once.

const MOVED := 0.7              ## Metres from the start spot that count as the first move.
const CARD_WAIT := 1.6          ## Seconds between the end and the card, to see it happen.

var ch: Challenge
var row: Dictionary
var waiting := false
var medal := 0
var new_best := false
var _spot := Transform3D.IDENTITY
var _tally: Tally
var _began := 0

func start(arg: StringName) -> void:
	row = ChallengeList.find(arg)
	if row.is_empty():
		push_warning("No challenge '%s'" % arg)
		row = ChallengeList.ROWS[0]
	Game.stage = &"challenge"
	Sfx.music(&"calm")
	_tally = Tally.new()
	add_child(_tally)
	ch = (load(row.script) as GDScript).new()
	ch.row = row
	ch.exo = exo
	ch.ways = ways
	Game.home().add_child(ch)
	ch.done.connect(_on_done)
	await ch.set_up()
	if alive:
		_ready_up()

## At the start, looking the right way: nothing counts until the player moves.
func _ready_up() -> void:
	_spot = ch.start_spot()
	if exo.has_method(&"respawn"):
		exo.call(&"respawn", _spot)
	else:
		exo.global_transform = _spot
	exo.reset_physics_interpolation()
	ch.clock = 0.0
	ch.score = 0.0
	ch.running = false
	waiting = true
	Hud.say("%s. %s" % [row.title, row.line], 5.0)
	_tally.show_it(ch.tally())

func _physics_process(dt: float) -> void:
	if ch == null or not is_instance_valid(exo):
		return
	if waiting and exo.global_position.distance_to(_spot.origin) > MOVED:
		waiting = false
		_began = Time.get_ticks_msec()
		ch.running = true
		Sfx.music(&"fight")
		Sfx.ui(&"wave_start")
		ch.go()
	if ch.running:
		ch.clock += dt
		ch.tick(dt)
		if ch.running and ch.limit > 0.0 and ch.clock >= ch.limit:
			ch.time_up()
		_tally.show_it(ch.tally())

func _on_done(won: bool) -> void:
	medal = ChallengeList.medal(row, ch.score) if won else 0
	new_best = medal > 0 and Bests.keep(row, ch.score, ch.extra())
	_tally.show_it(ch.tally())
	_tally.shine(medal)
	Sfx.ui(&"win" if medal > 0 else &"lose")
	Sfx.music(&"calm")
	Game.slowmo(0.3, 0.9)
	await get_tree().create_timer(CARD_WAIT, false, false, true).timeout
	if alive:
		_tally.hide()
		over.emit(won)

func numbers() -> Dictionary:
	var more := ch.lines()
	var b := Bests.best(row.id)
	return {
		seconds = ch.clock, robots = ways.beaten if ways else 0, deaths = deaths,
		ways = [], ways_all = 0,
		challenge = row.id, title = row.title, score = ChallengeList.text(row, ch.score),
		medal = medal, new_best = new_best, best = "" if is_nan(b) else ChallengeList.text(row, b),
		next = ChallengeList.next_mark(row, medal), lines = more,
	}

func died() -> bool:
	deaths += 1
	if ch and ch.running:
		ch.died()
		return true
	return false

## Again, at once.
func panel() -> void:
	if ch == null:
		return
	if ch.rewind():
		_ready_up()
	else:
		Menu.emit_signal(&"restart")

func stop() -> void:
	super()
	if is_instance_valid(ch):
		ch.queue_free()
