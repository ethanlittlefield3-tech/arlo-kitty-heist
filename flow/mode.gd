class_name Mode
extends Node
## One way to play: the story, free play, the training, a challenge. main.gd makes the node, hands
## it the exo and the counter of ways, adds it (pausing stops it) and calls `start`.
## The menu starts one by its word: `Menu.start.emit(&"challenge/swing")` runs MODES[&"challenge"]
## in main.gd with the argument "swing".

signal over(won: bool)          ## Shows the end card with what `numbers` answers.

var main: Node
var exo: Node3D
var ways: Ways
var deaths := 0
var alive := true               ## False as soon as the player leaves: loops ask it.

func start(_arg: StringName) -> void:
	pass

func stop() -> void:
	alive = false

## For the end card: seconds, robots, deaths, ways, ways_all, and what else the card should list
## as "lines": [["Best throw", "61 m/s"], ...]. "medal": 0 to 3 for a challenge.
func numbers() -> Dictionary:
	return {}

## The exo lost its hull. True: the mode deals with it itself. False: main puts up the next one.
func died() -> bool:
	deaths += 1
	return false

## The button that opens the free-play panel (Tab, View). In the story it skips the warm-up.
func panel() -> void:
	pass

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		alive = false
