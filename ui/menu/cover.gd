class_name MenuCover
extends CanvasLayer
## What is seen while the block is built: the name, whole, exactly where the title will have it,
## so that nothing jumps when the picture comes in and the spike strikes.

var _back := ColorRect.new()
var _word := MenuWord.new()
var _line: Label

func _init(words := "") -> void:
	layer = 90
	_back.color = Color(0.075, 0.066, 0.060)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_word.at = MenuTitle.WORD
	_back.add_child(_word)
	if words != "":
		_line = Look.label(28, Look.STONE)
		_line.text = words
		_line.position = Vector2(MenuTitle.WORD.x, MenuTitle.WORD.y + 44.0)
		_back.add_child(_line)

## The block is there: away with it.
func lift(seconds := 0.5) -> void:
	var t := create_tween()
	t.tween_property(_back, "modulate:a", 0.0, seconds)
	t.tween_callback(queue_free)
