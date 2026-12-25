class_name HandBot
extends RefCounted
## A test player with two hands: turns the eye no faster than a wrist does, walks, and presses the
## real buttons. The challenges are won with it before anybody is asked to.

const TURN := 7.0              ## radians a second

var exo: Exo
var tree: SceneTree
var going: Callable            ## false: stop whatever it is doing

func _init(e: Exo, go: Callable) -> void:
	exo = e
	tree = e.get_tree()
	going = go

func belt() -> GadgetBelt:
	return exo.belt as GadgetBelt

func rest() -> void:
	for a: StringName in [&"guard", &"pile", &"grapple", &"tether", &"puck", &"resonator", &"jump", &"thrust", &"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(a)

func down(a: StringName) -> void:
	Input.action_press(a)

func up(a: StringName) -> void:
	Input.action_release(a)

func press(a: StringName, n := 4) -> void:
	down(a)
	await wait(n)
	up(a)

func wait(n: int) -> void:
	for i in n:
		if not going.call():
			return
		await tree.physics_frame

## Turns the eye a bit further towards it. How far off it still is, in radians.
func look(p: Vector3) -> float:
	var d := (p - exo.eye.eye_now()).normalized()
	var yaw := wrapf(atan2(-d.x, -d.z) - exo.eye.yaw, -PI, PI)
	var pitch := asin(clampf(d.y, -1.0, 1.0)) - exo.eye.pitch
	var by := TURN / 60.0
	exo.eye.yaw += clampf(yaw, -by, by)
	exo.eye.pitch += clampf(pitch, -by, by)
	return maxf(absf(yaw), absf(pitch))

## Turns there. True when it looks at it.
func turn(at: Vector3, most := 90, fine := 0.012) -> bool:
	for i in most:
		if not going.call():
			return false
		if look(at) < fine:
			return true
		await tree.physics_frame
	return false

## Runs until it is this near (over the ground); jumps when it does not get on.
func walk(to: Vector3, near: float, most := 600) -> bool:
	var was := exo.global_position
	down(&"move_forward")
	for i in most:
		var gap := (to - exo.global_position) * Vector3(1, 0, 1)
		if not going.call() or gap.length() < near:
			break
		look(Vector3(to.x, exo.eye.eye_now().y, to.z))
		if i % 40 == 39:
			if exo.global_position.distance_to(was) < 1.5:
				await press(&"jump", 4)
			was = exo.global_position
		await tree.physics_frame
	up(&"move_forward")
	return exo.global_position.distance_to(to) < near + 3.0

## Hooks a loose thing and keeps it on the hook. True when it hangs.
func hook(body: Node3D) -> bool:
	if not body.is_inside_tree() or not await turn(body.global_position + Vector3.UP * 0.7):
		return false
	if not is_instance_valid(body) or not body.is_inside_tree():
		return false
	down(&"grapple")
	for i in 120:
		if not going.call():
			break
		if belt().haul.is_active() and belt().haul.state != Haul.Is.YANK:
			return true
		await tree.physics_frame
	up(&"grapple")
	return false

## Throws what hangs on the hook at a place.
func throw_at(at: Vector3) -> void:
	await turn(at, 90, 0.008)
	await wait(5)
	look(at)
	await press(&"pile", 3)
	up(&"grapple")
