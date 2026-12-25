class_name ExoInput
extends RefCounted
## What the pilot wants this tick. The game fills it from keys, mouse and pad (`read`);
## a test or a demo fills it by script (`Exo.brain`).

var move := Vector2.ZERO      ## x right, y forward, length 0 to 1
var turn := Vector2.ZERO      ## radians this tick: x to the right, y up (scripts only: the mouse goes straight to the eye)
var jump := false
var thrust := false
var grapple := false
var pile := false
var plate := false            ## the left hand's button, `guard`

var _up := false

func clear() -> void:
	_up = false
	move = Vector2.ZERO
	turn = Vector2.ZERO
	jump = false
	thrust = false
	grapple = false
	pile = false
	plate = false

func read() -> void:
	move = PadFeel.move()
	turn = Vector2.ZERO
	jump = _down(&"jump")
	thrust = _down(&"thrust")
	grapple = _down(&"grapple")
	pile = _down(&"pile")
	plate = _guard()

## Held, or for a player who would rather not hold (setting `plate_hold` off): pressed once for up
## and once more for giving it all back.
func _guard() -> bool:
	if Controls.setting(&"plate_hold", true):
		_up = false
		return _down(&"guard")
	if Input.is_action_just_pressed(&"guard"):
		_up = not _up
	return _up

## The same presses as another one.
func take(o: ExoInput) -> void:
	move = o.move
	turn = o.turn
	jump = o.jump
	thrust = o.thrust
	grapple = o.grapple
	pile = o.pile
	plate = o.plate

## A press shorter than a tick still counts as one tick of holding.
func _down(action: StringName) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_just_pressed(action)
