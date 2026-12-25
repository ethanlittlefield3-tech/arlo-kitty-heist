extends Challenge
## Never land: through the block as far as you can without your feet touching anything. Walls are
## for kicking off. A minute and a half at the most.

const TAKE_OFF := 8.0                ## Seconds on foot before it counts as a lost try.

var up := false                      ## In the air since the start.
var top_speed := 0.0
var _was := Vector3.ZERO

func set_up() -> void:
	limit = 90.0
	rewind()

func rewind() -> bool:
	up = false
	top_speed = 0.0
	return true

func go() -> void:
	_was = exo.global_position

func tick(_dt: float) -> void:
	var p := exo.global_position
	var step := (p - _was) * Vector3(1, 0, 1)
	_was = p
	if not up:
		clock = 0.0 if exo.get(&"on_foot") else clock
		up = not exo.get(&"on_foot")
		return
	score += minf(step.length(), 2.0)
	top_speed = maxf(top_speed, (exo.get(&"velocity") as Vector3).length())
	if exo.get(&"on_foot"):
		Sfx.ui(&"lose")
		time_up()

func tally() -> Array[String]:
	return ["%d m" % roundi(score), ChallengeList.clock(maxf(0.0, limit - clock))]

func lines() -> Array:
	return [["In the air", ChallengeList.clock(clock)], ["Top speed", "%d m/s" % roundi(top_speed)]]
