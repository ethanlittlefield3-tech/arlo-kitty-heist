extends Challenge
## Off the rails: a goods train comes through the block, and after it the next one. Break the line
## or put something heavy on it. The clock stops when it leaves the rails.

const START := Vector3(30.0, 0.1, -12.0)

var _train: BigTrain
var _trains := 0

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(START + Vector3.FORWARD, Vector3.UP)

func set_up() -> void:
	card_wait = 5.0                  # that is worth watching
	_train = Game.city.get(&"train") as BigTrain
	_train.auto = false
	_train.derailed.connect(_on_derailed)

func go() -> void:
	_call()

func tick(_dt: float) -> void:
	if not _train.running and _train.wait > 2.0:
		_call()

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
