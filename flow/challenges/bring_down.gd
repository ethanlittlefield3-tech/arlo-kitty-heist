extends Challenge
## Bring it down: one minute, the whole block, as many tonnes as you can. What still falls when
## the time is up counts too.

const START := Vector3(44.0, 0.1, -8.0)
const RUN_OUT := 4.0                 ## Seconds that what is falling may go on falling.

var _houses: Array[Breakable] = []
var _stood := 0.0
var _look := 0.0
var _late := 0.0

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(Vector3(70, START.y, 20), Vector3.UP)

## Far enough from one another that no house falls on them all.
func next_spots() -> Array[Transform3D]:
	var out: Array[Transform3D] = [start_spot()]
	for at: Vector3 in [Vector3(44, 0.1, 66), Vector3(0, 0.1, 20), Vector3(-44, 0.1, -8)]:
		out.append(Transform3D(Basis.IDENTITY, at).looking_at(Vector3(0, at.y, -30), Vector3.UP))
	out.append(Game.city.call(&"spawn_point", &"start"))
	return out

func set_up() -> void:
	limit = 60.0
	card_wait = 2.4
	goes_on = true
	for b: Variant in (Game.city.get(&"buildings") as Dictionary).values():
		if b is Breakable:
			_houses.append(b)
	_stood = _standing()

func _standing() -> float:
	var kg := 0.0
	for i in _houses.size():
		if is_instance_valid(_houses[i]):
			kg += _houses[i].stands_kg
	return kg

func tick(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.15
		score = maxf(score, (_stood - _standing()) / 1000.0)
	if _late > 0.0:
		_late -= dt
		if _late <= 0.0:
			super.time_up()

func time_up() -> void:
	if _late == 0.0:
		_late = RUN_OUT
		Sfx.ui(&"wave_start")
		get_tree().call_group(&"tally", &"note", "Time!", false)

func hint() -> Array:
	return [&"pile", "Ram the columns"] if score < 20.0 else []

func tally() -> Array[String]:
	return ["%d t" % roundi(score), ChallengeList.clock(maxf(0.0, limit - clock))]
