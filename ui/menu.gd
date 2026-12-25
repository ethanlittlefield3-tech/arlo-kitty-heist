extends CanvasLayer
## Stand-in for the Menu autoload: same calls and signals, does nothing.

signal start(mode: StringName)      # &"story" or &"free"
signal resume
signal restart
signal quit_to_title

func title() -> void: pass
func pause() -> void: pass
func end_card(_won: bool, _numbers := {}) -> void: pass
func close() -> void: pass
