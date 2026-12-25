class_name Challenge
extends Node3D
## One challenge: a short run with one idea. Each has a script of its own in this folder and a row
## in ChallengeList. challenges.gd puts it in place, starts the clock with the player's first move,
## calls `tick` until it is `done`, and keeps the best result.

signal done(won: bool)

var row: Dictionary
var exo: Node3D
var ways: Ways
var clock := 0.0            ## Seconds since the first move.
var limit := 0.0            ## It is over after this many. 0: it takes as long as it takes.
var running := false
var score := 0.0            ## What the medal is for.
var card_wait := 1.6        ## Seconds between the end and the card, to see it happen.
var goes_on := false        ## Losing the hull costs time, not the run: the next suit comes at once.

## Where the exo stands before the first move.
func start_spot() -> Transform3D:
	return Game.city.call(&"spawn_point", &"start")

## Where the next suit stands, when the run goes on after the hull was lost: the first of these
## with room for it. Rubble may lie on the start by now.
func next_spots() -> Array[Transform3D]:
	return [start_spot(), Game.city.call(&"spawn_point", &"start")]

## The floor at this place of the plan (x, z), looked for from above.
func floor_at(place: Vector2, from := 60.0) -> Vector3:
	var hit := Phys.ray(self, Vector3(place.x, from, place.y), Vector3(place.x, -3.0, place.y), Layers.WORLD | Layers.LOOSE)
	return hit.position if not hit.is_empty() else Vector3(place.x, 0.1, place.y)

## Puts everything in place. May take a few frames.
func set_up() -> void:
	pass

## The first move was made: the clock runs from now on.
func go() -> void:
	pass

## Every physics tick while the clock runs.
func tick(_dt: float) -> void:
	pass

## The one thing to press now, as [button, words], six words at most; [] when there is nothing to
## say. It is asked a few times a second, and only until the first medal in this challenge.
func hint() -> Array:
	return []

## The readout at the top: the big line and the small one under it.
func tally() -> Array[String]:
	return [ChallengeList.clock(clock if limit <= 0.0 else maxf(0.0, limit - clock)), ""]

## The clock ran out.
func time_up() -> void:
	finish(earned())

## The exo lost its hull.
func died() -> void:
	finish(earned())

## What was done so far is worth a medal. A race that was not finished is worth nothing.
func earned() -> bool:
	return not row.less and ChallengeList.medal(row, score) > 0

func finish(won: bool) -> void:
	if running:
		running = false
		done.emit(won)

## Puts everything back for another go without building the block again. False: that takes a new block.
func rewind() -> bool:
	return false

## More lines for the end card: [["Top speed", "31 m/s"], ...]
func lines() -> Array:
	return []

## What is kept with a best result (see Bests.keep).
func extra() -> Dictionary:
	return {}
