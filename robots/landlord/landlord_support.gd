class_name LandlordSupport
extends RobotPart
## One of the four glowing columns the Landlord's house stands on. Anything that pulls, strikes
## or shakes it makes it slide out of its shoes; all the way out it is a loose steel column.
##
## It answers for its own weight and not for the robot's, so the grapple yanks it out and swings
## it, where on any other part the grapple flies the exo to the robot.

const TRAVEL := 1.35           ## metres it slides before it is free
const NOTCHES := 3.0           ## it never slides back past one of these

## The gadgets take hold of the column, not of the robot it is in.
var for_itself := true
## 0 = seated, 1 = free.
var slid := 0.0
## The way out, in the deck's space.
var way := Vector3.RIGHT
## Who last worked on it.
var by: Node
var _rest_t := 0.0
var _creak := 0.0


func push_mass() -> float:
	return mass


## The robot does not go limp when the grapple has one of its columns.
func hauled(on: bool) -> void:
	if on and not loose:
		by = Game.exo
		Fx.play(&"landlord_support", global_position, 1.0)


## A blow moves it by its strength.
func knocked(points: float, who: Node) -> void:
	slid += points / 300.0
	_rest_t = 0.0
	if who:
		by = who


## Somebody has it in their hands and takes it out for good.
func yank(who: Node) -> void:
	slid = 1.0
	_rest_t = 0.0
	if who:
		by = who


## Every tick: a pull works it out, and left alone it settles back to its last notch.
func work(dt: float, deck: Basis) -> void:
	var f := pull.length()
	if f > 18000.0:
		# Straight out is best, but any hard pull works it loose.
		var good := 0.5 + 0.5 * maxf((pull / f).dot(deck * way), 0.0)
		slid += clampf(f / 150000.0, 0.15, 1.3) * good * 0.75 * dt
		_rest_t = 0.0
		_creak -= dt
		if _creak <= 0.0:
			_creak = 0.35
			Fx.play(&"landlord_support", global_transform * center_of_mass, 0.4 + slid, deck * way)
	else:
		_rest_t += dt
		if _rest_t > 1.2:
			slid = maxf(slid - 0.12 * dt, floorf(slid * NOTCHES) / NOTCHES)
