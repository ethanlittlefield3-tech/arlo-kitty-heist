class_name MenuPause
extends MenuPage

func build() -> void:
	heading = "Paused"
	top = 400.0
	say("Go on", Menu.go_on)
	say("Start over", Menu.again)
	say("Settings", func() -> void:
		Sfx.ui(&"pick")
		Menu.go(func() -> MenuPage: return MenuSettings.new()))
	MenuWays.line(self)
	say("Leave to title", Menu.leave_to_title)

func shade() -> float:
	return 1.25

func deep() -> float:
	return 0.80

func _over_words() -> void:
	MenuManual.paint(self, Vector2(maxf(size.x - 700.0, 720.0), 250.0), _t)
