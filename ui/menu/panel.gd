class_name MenuPanel
extends MenuPage
## Free play: put a robot in, take the harm away, build the block again.

const ROBOTS: Array[StringName] = [&"bulwark", &"paver", &"hive_truck", &"landlord", &"kites", &"balloonist", &"hornet", &"magpie"]

static var _no_harm := false
var groups: Array

func _init(some: Array) -> void:
	super()
	groups = some

func build() -> void:
	heading = "Free play"
	top = 236.0
	if groups.is_empty():
		for r in ROBOTS:
			_small(String(r).capitalize(), func() -> void:
				Sfx.ui(&"pick")
				Menu.spawn.emit(r))
		var i := _small("", Callable())
		i.does = func() -> void:
			_no_harm = not _no_harm
			i.text = "Nothing hurts: on" if _no_harm else "Nothing hurts: off"
			Sfx.ui(&"pick")
			Menu.no_harm.emit(_no_harm)
		i.text = "Nothing hurts: on" if _no_harm else "Nothing hurts: off"
		_small("Build the block again", func() -> void:
			Menu.close()
			Menu.reset_block.emit())
	for g: Dictionary in groups:
		add(MenuItem.Head.new(g.title))
		for it: Dictionary in g.items:
			var i := _small(it.title, Callable())
			if it.get("kind", &"button") == &"switch":
				i.set_meta(&"on", bool(it.get("on", false)))
				i.note = "on" if it.get("on", false) else "off"
				i.does = func() -> void:
					var on: bool = not i.get_meta(&"on")
					i.set_meta(&"on", on)
					it.on = on
					i.note = "on" if on else "off"
					Sfx.ui(&"pick")
					Menu.pick.emit(it.id, on)
			else:
				i.does = func() -> void:
					Sfx.ui(&"pick")
					Menu.pick.emit(it.id, true)
	_small("Back to it", Menu.back)

func _small(t: String, does: Callable) -> MenuItem:
	var i := say(t, does)
	i.size = 32
	i.tall = 50.0
	return i
