class_name MenuTitle
extends MenuPage
## The first thing one sees: the name is a hole in a wall (ui/menu/wall.gd), and under it stands what there is
## to play. The lines come with the first light through the letters.

func build() -> void:
	top = 604.0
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

func _process(dt: float) -> void:
	super(dt)
	if depth >= 0 and not Menu.wall.through():
		_t = 0.0                         # nothing to read yet, but a pick counts already
	elif depth >= 0 and _expected != at:
		_expected = at
		Menu.wall.expect(tip())

var _expected := -1

func _draw_spike() -> void:
	if _t > 0.15 or depth < 0:
		super()
