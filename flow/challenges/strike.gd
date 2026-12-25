extends Challenge
## Strike: seven heaps of barrels round the scrap yard, one after the other, each in a harder
## place. Cars to throw stand round the start and keep coming. The clock counts.

const START := Vector3(2.0, Yard.FLOOR + 0.1, -90.0)
const ENOUGH := 8                    ## Of ten barrels: the rest goes along.
const HEAPS: Array[Vector2] = [
	Vector2(-19.5, -80.0),           # on the ground
	Vector2(6.5, -76.0),             # on the roof of the tin office
	Vector2(2.3, -113.5),            # up on two containers
	Vector2(-17.0, -93.5),           # behind the brick wall: go through it
	Vector2(42.0, -93.0),            # out on the avenue, under the crane
	Vector2(-22.6, -109.8),          # on the roof of the bus
	Vector2(24.1, -98.6),            # on top of the crane
]
const RACK: Array[Vector2] = [Vector2(-7.5, -99.0), Vector2(-1.5, -102.0), Vector2(8.5, -98.5), Vector2(-4.5, -82.0)]
const KINDS: Array[StringName] = [&"sedan", &"hatch", &"pickup", &"sedan"]
const LEFT_OVER := 3                 ## Thrown cars that stay lying about.

var at := 0                          ## which heap
var foot := Vector3.ZERO             ## and the middle of its foot
var heap: Array = []
var cars: Array = [null, null, null, null]
var throws := 0

var _old_heap: Array = []
var _old_cars: Array = []
var _point: Pointer
var _wait := 0.0
var _look := 0.0

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(Vector3(HEAPS[0].x, START.y, HEAPS[0].y), Vector3.UP)

func set_up() -> void:
	_point = Pointer.new()
	add_child(_point)
	var belt := exo.get(&"belt") as Node
	if belt:
		belt.connect(&"threw", func(_b: Node3D, _v: float) -> void: throws += int(running))
	_lay_out()

func rewind() -> bool:
	_lay_out()
	return true

func _lay_out() -> void:
	at = 0
	throws = 0
	_wait = 0.0
	var y := Yard.here
	y.clear_pins()
	y.empty_magnet()
	y.tidy()
	_free(heap)
	_free(_old_heap)
	_free(_old_cars)
	_free(cars)
	cars = [null, null, null, null]
	for i in RACK.size():
		_bring(i, 0.0)
	_stack()

func _free(what: Array) -> void:
	for i in what.size():
		if is_instance_valid(what[i]):
			(what[i] as CollisionObject3D).collision_layer = 0      # no floor for the next heap
			(what[i] as Node).queue_free()
	what.clear()

## Ten barrels in a pyramid, broad side to the player. The red ones go up.
func _stack() -> void:
	_free(_old_heap)
	_old_heap = heap
	heap = []
	foot = floor_at(HEAPS[at])
	var way := (START - foot) * Vector3(1, 0, 1)
	var side := way.normalized().cross(Vector3.UP)
	for row in 4:
		for i in 4 - row:
			var fuel := (row == 0 and i == 1) or (row == 1 and i == 1) or row == 3
			var p := foot + side * (i - (3 - row) * 0.5) * 0.72 + Vector3.UP * (row * 0.925 + 0.01)
			var b := CityThings.put(&"yard_fuel" if fuel else &"barrel", Transform3D(Basis(Vector3.UP, i * 1.7 + row), p), self)
			b.set_meta(&"stood", p)
			heap.append(b)
	# The arrow hangs high enough to be seen from the start, also over a wall.
	var high := 4.5
	while high < 12.0 and not Phys.ray(self, START + Vector3.UP * 2.0, foot + Vector3.UP * high, Layers.WORLD).is_empty():
		high += 1.0
	_point.show_at(foot + Vector3.UP * high)
	Fx.play(&"dust_fall", foot + Vector3.UP, 0.4)

func _down(b: Variant) -> bool:
	return not is_instance_valid(b) or b.global_position.distance_to(b.get_meta(&"stood")) > 0.8 or b.global_basis.y.y < 0.5

func tick(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.4
		_restock()
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_stack()
		return
	if heap.filter(_down).size() >= ENOUGH:
		_cleared()

func _cleared() -> void:
	for b: Variant in heap:
		if is_instance_valid(b) and not _down(b):
			b.sleeping = false
			b.linear_velocity = Vector3(randf_range(-3, 3), randf_range(5, 8), randf_range(-3, 3))
			b.angular_velocity = Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	at += 1
	_point.leave(true)
	Sfx.ui(&"task_done")
	get_tree().call_group(&"tally", &"note", "Strike!", true)
	if at == HEAPS.size():
		score = clock
		finish(true)
	else:
		_wait = 0.4

## A car that was taken is replaced as soon as its place is free.
func _restock() -> void:
	for i in RACK.size():
		var c: Variant = cars[i]
		var spot := floor_at(RACK[i], 3.0)
		if is_instance_valid(c) and (c.global_position as Vector3).distance_to(spot) < 2.2:
			continue
		if is_instance_valid(c):
			_old_cars.append(c)
		cars[i] = null
		if Phys.around(self, spot + Vector3.UP * 1.6, 2.4, Layers.LOOSE | Layers.PLAYER, 1).is_empty():
			_bring(i, 2.2)
	while _old_cars.size() > LEFT_OVER:
		var old: Variant = _old_cars.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func _bring(i: int, high: float) -> void:
	var spot := floor_at(RACK[i], 3.0)
	var turn := atan2(START.x - spot.x, START.z - spot.z) + 0.9
	var c := BigCar.park(KINDS[i], Transform3D(Basis(Vector3.UP, turn), spot + Vector3.UP * high), YardParts.CAR_COLORS[(i + throws) % YardParts.CAR_COLORS.size()])
	add_child(c)
	c.reset_physics_interpolation()
	if high > 0.0:
		c.sleeping = false
	cars[i] = c

func hint() -> Array:
	if at > 0:
		return []
	var belt := exo.get(&"belt") as GadgetBelt
	return [&"pile", "Throw it"] if belt and belt.haul.is_active() else [&"grapple", "Hook a car"]

func tally() -> Array[String]:
	return [ChallengeList.clock(clock), "%d / %d" % [at, HEAPS.size()]]

func lines() -> Array:
	return [["Throws", str(throws)]]
