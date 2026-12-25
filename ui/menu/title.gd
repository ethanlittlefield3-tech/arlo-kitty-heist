class_name MenuTitle
extends MenuPage
## The first thing one sees: the name, and what there is to play.

func build() -> void:
	top = 430.0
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

func _over_words() -> void:
	Look.write(self, "BREACH", Vector2(X - 6.0, 300.0), 168, Look.INK, 0.0, true)
