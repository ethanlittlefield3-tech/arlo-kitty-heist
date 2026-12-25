extends Challenge
## Off the rails: with the first step a goods train sets out for the block, and after it the next
## one. Get to the line, break it or put something heavy on it. The clock stops when the train
## leaves the rails: the first one is there after a quarter of a minute.

const START := Vector3(44.0, 0.1, 62.0)      ## the far end of the avenue, the bridge straight ahead

const BRIDGE := Vector3(42.0, 11.0, -30.0)   ## over its pillar in the avenue

var _train: BigTrain
var _trains := 0
var _stood := 0.0
var _point: Pointer
var _look := 0.0
var _open := false                   ## something big of the line is gone

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(START + Vector3.FORWARD, Vector3.UP)

func set_up() -> void:
	card_wait = 5.0                  # that is worth watching
	goes_on = true
	_train = Game.city.get(&"train") as BigTrain
	_train.auto = false
	_train.derailed.connect(_on_derailed)
	_stood = _standing()
	_point = Pointer.new()
	add_child(_point)
	_point.show_at(BRIDGE)

## As long as nothing is broken it starts over at once: only the train goes back.
func rewind() -> bool:
	if not is_instance_valid(_train) or _train.broken or absf(_standing() - _stood) > 50.0:
		return false
	if _train.running:
		_train._gone()
	_train.wait = 60.0
	_trains = 0
	_point.show_at(BRIDGE)
	return true

func _standing() -> float:
	var kg := 0.0
	for b: Variant in (Game.city.get(&"buildings") as Dictionary).values():
		if b is Breakable:
			kg += (b as Breakable).stands_kg
	return kg

func go() -> void:
	_call()

func tick(dt: float) -> void:
	if not _train.running and _train.wait > 2.0:
		_call()
	_look -= dt
	if _look <= 0.0 and not _open:
		_look = 0.3
		_open = _standing() < _stood - 9000.0
		if _open or exo.global_position.distance_to(BRIDGE) < 24.0:
			_point.leave(_open)

func hint() -> Array:
	return [] if _open else [&"pile", "Ram the bridge's pillar"]

func _call() -> void:
	_trains += 1
	_train.call_now()

func _on_derailed(_at: Vector3) -> void:
	if running:
		score = clock
		finish(true)

func tally() -> Array[String]:
	return [ChallengeList.clock(clock), ""]

func lines() -> Array:
	return [["Trains", str(_trains)]]
