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
	say("Leave to title", Menu.leave_to_title)
