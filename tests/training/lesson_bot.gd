class_name LessonBot
extends RefCounted
## Goes through the warm-up the way a new player does: looks where the arrows are, walks there,
## presses the button that is asked for. Only real buttons; the eye turns no faster than a hand.

const TURN := 6.0              ## radians a second

var exo: Exo
var lessons: Lessons
var tree: SceneTree
var took := {}                 ## lesson -> seconds
var _down: Array[StringName] = []

func _init(e: Exo, l: Lessons) -> void:
	exo = e
	lessons = l
	tree = e.get_tree()

func play(most: float) -> void:
	var t := 0.0
	var on: StringName = &""
	while t < most and is_instance_valid(lessons):
		var now := lessons.asking
		if now != on:
			on = now
			if on != &"":
				var began := Engine.get_physics_frames()
				await call(on)
				rest()
				var secs := (Engine.get_physics_frames() - began) / 60.0
				took[on] = secs
				t += secs
				continue
		await tree.physics_frame
		t += 1.0 / 60.0
	rest()

func rest() -> void:
	for a in _down:
		Input.action_release(a)
	_down.clear()

func down(a: StringName) -> void:
	Input.action_press(a)
	_down.append(a)

func up(a: StringName) -> void:
	Input.action_release(a)
	_down.erase(a)

func press(a: StringName, n := 4) -> void:
	down(a)
	await wait(n)
	up(a)

func wait(n: int) -> void:
	for i in n:
		await tree.physics_frame

## Still asked?
func open(id: StringName) -> bool:
	return is_instance_valid(lessons) and lessons.asking == id

func look(p: Vector3) -> float:
	var d := (p - exo.eye.eye_now()).normalized()
	var yaw := wrapf(atan2(-d.x, -d.z) - exo.eye.yaw, -PI, PI)
	var pitch := asin(clampf(d.y, -1.0, 1.0)) - exo.eye.pitch
	var by := TURN / 60.0
	exo.eye.yaw += clampf(yaw, -by, by)
	exo.eye.pitch += clampf(pitch, -by, by)
	return maxf(absf(yaw), absf(pitch))

## Turns there; true when it looks at it.
func turn(id: StringName, at: Callable, most := 90) -> bool:
	for i in most:
		if not open(id):
			return false
		if look(at.call()) < 0.015:
			return true
		await tree.physics_frame
	return false

## Runs until it is this near (over the ground); jumps when it does not get on.
func walk(id: StringName, to: Vector3, near: float, most := 600) -> bool:
	var was := exo.global_position
	for i in most:
		if not open(id):
			break
		var gap := (to - exo.global_position) * Vector3(1, 0, 1)
		if gap.length() < near:
			break
		look(Vector3(to.x, exo.eye.eye_now().y, to.z))
		if not Input.is_action_pressed(&"move_forward"):
			down(&"move_forward")
		if i % 40 == 39:
			if exo.global_position.distance_to(was) < 1.5:
				await press(&"jump", 4)
			was = exo.global_position
		await tree.physics_frame
	up(&"move_forward")
	return open(id)

# ---------------------------------------------------------------- the lessons

func jump() -> void:
	down(&"move_forward")
	while open(&"jump"):
		await press(&"jump", 5)
		await wait(14)
		await press(&"jump", 5)
		await wait(20)

func thrust() -> void:
	down(&"move_forward")
	await wait(6)
	while open(&"thrust"):
		await press(&"thrust", 5)
		await wait(20)

func hook() -> void:
	while open(&"hook"):
		var spot := lessons._yard.crane.sign_at() + Vector3(0, -1.8, 0)
		if exo.eye.eye_now().distance_to(spot) > 66.0 or not await turn(&"hook", func() -> Vector3: return spot, 60):
			look(spot)
			if not Input.is_action_pressed(&"move_forward"):
				down(&"move_forward")
			await wait(2)
			continue
		down(&"grapple")
		for i in 200:
			if exo.grapple.state == ExoGrapple.State.HELD and exo.global_position.distance_to(spot) < 16.0:
				break
			await tree.physics_frame
		up(&"grapple")
		await wait(60)

func ram() -> void:
	while open(&"ram"):
		var side := 1.0 if exo.global_position.x > Yard.WALL.x else -1.0
		await walk(&"ram", Yard.WALL + Vector3(9.0 * side, 0, 0), 2.5)
		if not await turn(&"ram", func() -> Vector3: return Yard.WALL + Vector3(0, 1.4, 0)):
			continue
		await press(&"pile", 55)
		await wait(50)

func haul() -> void:
	while open(&"haul"):
		var car: Variant = lessons._yard.car
		if not await turn(&"haul", func() -> Vector3: return car.global_position + Vector3(0, 0.6, 0) if is_instance_valid(car) else Vector3.ZERO):
			continue
		down(&"grapple")
		await wait(40)
		if open(&"haul"):
			up(&"grapple")
			await walk(&"haul", car.global_position, 24.0, 60)
	# it stays on the hook for the next lesson
	_down.erase(&"grapple")

func throw() -> void:
	_down.append(&"grapple")
	await wait(30)
	while open(&"throw"):
		if not lessons._belt.get(&"haul").call(&"is_active"):
			up(&"grapple")
			# It fell off: hook it again.
			if await turn(&"throw", func() -> Vector3: return lessons._yard.car.global_position + Vector3(0, 0.6, 0)):
				down(&"grapple")
				await wait(50)
			continue
		await turn(&"throw", func() -> Vector3: return Yard.PINS + Vector3(0, 1.5, 0))
		await wait(20)
		await press(&"pile", 4)
		await wait(20)

func guard() -> void:
	while open(&"guard"):
		await turn(&"guard", func() -> Vector3: return _machine())
		down(&"guard")
		for i in 300:
			if not open(&"guard"):
				break
			look(_machine())
			await tree.physics_frame
	_down.erase(&"guard")

func give_back() -> void:
	_down.append(&"guard")
	while open(&"give_back"):
		await turn(&"give_back", _machine)
		up(&"guard")
		await wait(60)
		if open(&"give_back"):
			down(&"guard")
			for i in 200:
				look(_machine())
				if not lessons._belt.get(&"palm").get(&"held").is_empty():
					break
				await tree.physics_frame

func _machine() -> Vector3:
	var m: Variant = lessons._yard.thrower
	return m.global_position + Vector3(0, 1.7, 0) if is_instance_valid(m) else Yard.THROWER

func tie() -> void:
	while open(&"tie"):
		var y := lessons._yard
		await walk(&"tie", Yard.OFFICE + Vector3(0, 0, -9.0), 2.0)
		for car: Variant in [y.left, y.right]:
			if is_instance_valid(car) and await turn(&"tie", func() -> Vector3: return car.global_position + Vector3(0, 0.8, 0)):
				await press(&"tether")
				await wait(12)
		await wait(40)

func pull() -> void:
	while open(&"pull"):
		if exo.global_position.distance_to(Yard.HEAP) > 24.0:
			await walk(&"pull", Yard.HEAP, 18.0)
		await turn(&"pull", func() -> Vector3: return Yard.HEAP + Vector3(0, 1.0, 0))
		await press(&"puck")
		await wait(40)

func push() -> void:
	await press(&"puck")
	await wait(20)

func shake() -> void:
	while open(&"shake"):
		var c := lessons._yard.crane
		if exo.global_position.distance_to(c.leg_near(exo.global_position)) > 26.0:
			await walk(&"shake", c.leg_near(exo.global_position), 20.0)
		await turn(&"shake", func() -> Vector3: return c.leg_near(exo.global_position) if c.leg_near(exo.global_position).is_finite() else Yard.CRANE)
		await press(&"resonator")
		for i in 330:
			if not open(&"shake"):
				return
			await tree.physics_frame
