class_name GadgetReal
extends ExoCase
## The gadgets on the real exo, among the real things of the block: cars, buildings, the crane,
## the train, the robots. The bench (bench.gd) asks if a gadget works; this asks if it still does
## in the game.

const BUTTONS := [&"jump", &"thrust", &"grapple", &"pile", &"plate"]

var belt: GadgetBelt
var caught: PlayCatch


func start(at := Vector3.ZERO, yaw := 0.0) -> void:
	caught = PlayCatch.new()
	OS.add_logger(caught)
	for a: StringName in [&"tether", &"puck", &"resonator", &"palm", &"plate", &"pile", &"grapple", &"guard"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	await super.start(at, yaw)
	Game.arena = place
	belt = exo.belt as GadgetBelt


## Presses or lets go of a button, for the exo and for the belt.
func press(what: StringName, down := true) -> void:
	for a: StringName in ([&"plate", &"palm"] if what == &"guard" else [what]):
		if a in BUTTONS:
			want.set(a, down)
		if down:
			Input.action_press(a)
		else:
			Input.action_release(a)


func click(what: StringName, n := 2) -> void:
	press(what)
	await ticks(n)
	press(what, false)
	await ticks(1)


func look(at: Vector3) -> void:
	var d := (at - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))


func car(at: Vector3, turn := 0.0, kind := &"sedan") -> BigCar:
	var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, turn), at))
	place.add_child(c)
	return c


## A real building of the city, alone in the yard.
func house(id: StringName) -> Breakable:
	var b := Breakable.build(CityPlans.get_plan(id), place)
	Wreck.prepare()
	return b


func all_done() -> void:
	for a: StringName in [&"tether", &"puck", &"resonator", &"palm", &"plate", &"pile", &"grapple"]:
		press(a, false)
	want.clear()
	if place:
		place.queue_free()
		place = null
	await ticks(3)
	if caught:
		OS.remove_logger(caught)
		for e: Dictionary in caught.list():
			if e.kind != "warning":
				check(false, "No error: %s (%s) %d times" % [e.text, e.where, e.count])
		caught = null
