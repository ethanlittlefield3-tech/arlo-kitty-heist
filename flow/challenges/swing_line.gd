extends Challenge
## Swing line: rings through the whole block, against the clock and your own best run.
## From the roof of the garage, along the rails through the station, through Lot 9, under the
## crane, past the water tower, up Halden House and back to the roof.

## [where, the way through it, radius]
const RINGS: Array[Array] = [
	[Vector3(58, 26.5, -66), Vector3(-1.0, 0.0, 0.3), 3.4],         # off the roof
	[Vector3(42, 17.5, -44), Vector3(-0.75, -0.1, 0.65), 3.4],      # over the avenue
	[Vector3(26, 13.8, -30), Vector3(-1, 0, 0), 3.4],               # into the station, over the rails
	[Vector3(0, 13.4, -30), Vector3(-1, 0, 0), 3.0],
	[Vector3(-27, 13.8, -30), Vector3(-1, 0, 0.1), 3.4],
	[Vector3(-54, 18, -10), Vector3(-0.6, 0.1, 0.8), 3.4],          # round the bend
	[Vector3(-72.5, 16.2, 13), Vector3(0, 0, 1), 2.4],              # through Lot 9
	[Vector3(-72.5, 15.8, 48), Vector3(0.1, 0, 1), 2.8],
	[Vector3(-46, 17, 58), Vector3(1, 0, -0.1), 3.4],               # round the crane
	[Vector3(-18, 10, 44), Vector3(1, 0, -0.25), 3.4],              # low over the square
	[Vector3(12, 19, 33), Vector3(1, 0.2, -0.2), 3.4],
	[Vector3(49, 22, 25), Vector3(1, 0, 0), 3.4],                   # straight through Halden House
	[Vector3(84, 21.4, 24), Vector3(1, 0, -0.35), 3.4],
	[Vector3(95, 24, -8), Vector3(0, 0, -1), 3.4],                  # up its far side, over the rails
	[Vector3(92, 23, -44), Vector3(-0.1, 0, -1), 3.4],
	[Vector3(87, 24.4, -62), Vector3(-0.1, 0, -1), 3.4],            # and up to the roof again
]

const START := Vector3(74.5, 23.1, -70.5)

var rings: Array[Ring] = []
var next := 0
var top_speed := 0.0
var splits := PackedFloat32Array()
var _best_splits := PackedFloat32Array()
var _line: RouteLine
var _ghost: Ghost
var _was := Vector3.ZERO

func start_spot() -> Transform3D:
	var to := RINGS[0][0] as Vector3
	return Transform3D(Basis.IDENTITY, START).looking_at(Vector3(to.x, START.y, to.z), Vector3.UP)

static func way() -> PackedVector3Array:
	var pts := PackedVector3Array([START + Vector3.UP * 1.5])
	for r in RINGS:
		pts.append(r[0])
	return pts

func set_up() -> void:
	for r in RINGS:
		var g := Ring.make(r[0], r[1], r[2])
		add_child(g)
		rings.append(g)
	var ways_: PackedVector3Array = [Vector3(-1, 0.1, 0.3)]
	for r in RINGS:
		ways_.append(r[1])
	_line = RouteLine.new(way(), ways_)
	add_child(_line)
	_ghost = Ghost.new()
	add_child(_ghost)
	_lay_out()

func rewind() -> bool:
	_lay_out()
	return true

func _lay_out() -> void:
	next = 0
	top_speed = 0.0
	splits.clear()
	_best_splits = Bests.numbers_of(row.id, "splits")
	_ghost.load_run(Bests.numbers_of(row.id, "path"))
	_ghost.fly(0.0, Vector3.INF)
	_ghost.begin()
	_line.passed(0.0)
	for g in rings:
		g.put_back()
	rings[0].light_up(1.0)
	rings[1].light_up(0.3)
	_was = START + Vector3.UP * 1.44
	Hud.task("", rings[0])

func tick(_dt: float) -> void:
	var at := exo.global_position + Vector3.UP * 1.44
	top_speed = maxf(top_speed, (exo.get(&"velocity") as Vector3).length())
	if rings[next].passed(_was, at):
		_through()
	_was = at
	if running:
		_ghost.note(clock, exo.global_position, exo.eye.yaw if exo.get(&"eye") else 0.0)

func _process(_dt: float) -> void:
	if is_instance_valid(exo) and _ghost and (running or clock == 0.0):
		_ghost.fly(clock, exo.global_position)

func _through() -> void:
	rings[next].burst()
	Fx.play(&"ring_pass", rings[next].global_position, 1.0, -rings[next].global_basis.z)
	splits.append(clock)
	if _best_splits.size() == rings.size():
		var d := clock - _best_splits[next]
		get_tree().call_group(&"tally", &"note", "%+.1f" % d, d <= 0.0)
	next += 1
	if next == rings.size():
		score = clock
		Hud.task("")
		finish(true)
		return
	_line.passed(_line.along(rings[next - 1].global_position))
	rings[next].light_up(1.0)
	if next + 1 < rings.size():
		rings[next + 1].light_up(0.3)
	Hud.task("", rings[next])

func hint() -> Array:
	return [&"grapple", "Hook and swing"] if next < 2 else []

func tally() -> Array[String]:
	return [ChallengeList.clock(clock), "%d / %d" % [next, rings.size()]]

func lines() -> Array:
	return [["Top speed", "%d m/s" % roundi(top_speed)]]

func extra() -> Dictionary:
	return {"splits": splits, "path": _ghost.log_}
