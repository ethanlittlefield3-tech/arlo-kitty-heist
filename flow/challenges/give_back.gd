extends Challenge
## Give it back: the machine in the scrap yard throws barrels at you, faster and faster. Catch
## them and send them into the signs. One minute.

const START := Vector3(-4.0, Yard.FLOOR + 0.1, -97.5)
const AT_ONCE := 3                   ## So many signs stand at a time.
const SLOW := 2.1                    ## Seconds from one barrel to the next, at the start
const QUICK := 1.15                  ## and at the end.
## [where its foot stands, how tall]
const SIGNS: Array[Array] = [
	[Vector2(-10.6, -113.4), 2.4],   # on the container beside the machine
	[Vector2(3.4, -113.5), 2.2],     # on the two containers
	[Vector2(-17.0, -105.0), 3.2],
	[Vector2(12.5, -103.0), 3.4],
	[Vector2(-4.0, -116.4), 9.4],    # over the machine
	[Vector2(-23.5, -106.5), 5.6],
	[Vector2(19.5, -98.0), 4.4],
	[Vector2(-12.5, -109.5), 3.0],
	[Vector2(9.5, -115.0), 7.0],
]

var signs: Array[Bullseye] = []
var caught := 0

var _machine: YardThrower
var _next := 0

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(START + Vector3.FORWARD, Vector3.UP)

func set_up() -> void:
	limit = 60.0
	for q in SIGNS:
		var b := Bullseye.make(floor_at(q[0]), q[1], START)
		add_child(b)
		b.struck.connect(_hit)
		signs.append(b)
	var belt := exo.get(&"belt") as Node
	if belt:
		belt.connect(&"palm_caught", func(_b: Node3D) -> void: caught += int(running))
	_lay_out()

func rewind() -> bool:
	_lay_out()
	return true

func _lay_out() -> void:
	caught = 0
	_next = 0
	var y := Yard.here
	if not is_instance_valid(y.thrower) or y.thrower.hp <= 0.0:
		y.renew(&"thrower")
	_machine = y.thrower
	_machine.hp = INF
	_machine.awake = false
	_machine.sweep()
	for b in signs:
		if b.up:
			b.lie_down()
	for i in AT_ONCE:
		_another()

func go() -> void:
	_machine.pause = SLOW
	_machine.awake = true

func tick(_dt: float) -> void:
	_machine.pause = lerpf(SLOW, QUICK, clock / limit)

## The next sign that lies down, always in the same order: it can be learned.
func _another() -> void:
	for i in signs.size():
		var b := signs[_next % signs.size()]
		_next += 1
		if not b.up:
			b.stand()
			return

func _hit(at: Vector3) -> void:
	if not running:
		return
	score += 1.0
	Sfx.ui(&"task_done")
	get_tree().call_group(&"tally", &"note", "%d m" % roundi(at.distance_to(exo.global_position)), true)
	_another()

func finish(won: bool) -> void:
	_machine.awake = false
	super(won)

func hint() -> Array:
	if score >= 2.0:
		return []
	var belt := exo.get(&"belt") as GadgetBelt
	return [&"guard", "Catch the barrel"] if belt == null or belt.palm.held.is_empty() else [&"pile", "Throw it at a sign"]

func tally() -> Array[String]:
	return [str(roundi(score)), ChallengeList.clock(maxf(0.0, limit - clock))]

func lines() -> Array:
	return [["Caught", str(caught)]]
