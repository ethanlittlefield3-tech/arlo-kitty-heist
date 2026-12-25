class_name HudPart
extends Control
## One part of the display. `Hud` calls `tick` every frame with the player's state; a part draws
## again only when something it shows has changed.

var hud: Node               ## the autoload
var ink := Ink.new()

func tick(_dt: float, _s: Dictionary) -> void:
	pass

func mid() -> Vector2:
	return size * 0.5

## How big the player wants the display.
func k() -> float:
	return float(Settings.get_value(&"hud_size"))

## The same for words, which never get too small to read.
func words_big() -> float:
	return maxf(k(), 0.85)
