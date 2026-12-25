class_name MenuTitle
extends MenuPage
## The first thing one sees: the name, and what there is to play. The spike that shows the picked
## line comes in once with full force: into the name.

const WORD := Vector2(118.0, 312.0)
const HIT := 0.80                ## seconds until the spike is in the name: the loading picture is gone by then
const OUT := 0.30                ## how long it stays there

static var _seen := false

var word: MenuWord
var _struck := false

func build() -> void:
	top = 440.0
	say("Play", func() -> void: Menu.play(&"story"))
	say("Free play", func() -> void: Menu.play(&"free"))
	say("Training", func() -> void: Menu.play(&"training"))
	if ResourceLoader.exists("res://flow/challenges/challenge_list.gd"):
		say("Challenges", func() -> void:
			Sfx.ui(&"pick")
			Menu.go(func() -> MenuPage: return MenuChallenges.new()))
	say("Settings", func() -> void:
		Sfx.ui(&"pick")
		Menu.go(func() -> MenuPage: return MenuSettings.new()))
	say("Quit", func() -> void: get_tree().quit())

func _ready() -> void:
	super()
	word = MenuWord.new()
	word.at = WORD
	add_child(word)
	if _seen:
		_struck = true
		word.already()
	else:
		_words_from = HIT + 0.10
		modulate.a = 1.0

func shade() -> float:
	return 0.42

func deep() -> float:
	return 0.66

func leave(done := false) -> void:
	super(done)
	if done and is_instance_valid(word):
		_seen = true
		word.reparent(Menu.root)
		word.fall()

func _process(dt: float) -> void:
	super(dt)
	if not _struck and not _gone and _t >= HIT:
		_struck = true
		_seen = true
		word.strike()
		jolt(1.0)
		Sfx.ui(&"title_hit")

func press() -> void:
	word.knock()
	super()

## Coming in, in, and out again: until then the list has no spike of its own.
func _draw_spike() -> void:
	if _seen and _t > HIT + OUT + 0.12 or not _busy():
		super()
		return
	var to := word.at + MenuWord.spike()
	var u := clampf((_t - HIT + 0.075) / 0.075, 0.0, 1.0)
	var back := clampf((_t - HIT - OUT) / 0.12, 0.0, 1.0)
	if u <= 0.0:
		return
	spike(Vector2(lerpf(-40.0, to.x, u * u) - back * back * 200.0, to.y))

## The first seconds of the first time.
func _busy() -> bool:
	return _words_from > 0.0 and _t < HIT + OUT + 0.12
