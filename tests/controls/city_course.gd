extends Node
## Plays the eight buttons in the real city, with real presses, and takes pictures of what the
## player sees: is the sign in the middle right, and does the press do what it says?
##   bash tests/exo/drive.sh ../../controls/city_course /tmp/out --from=warmup_1 [--dry]
var d: Node
var exo: Exo
var mark: AimMark

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	var over := CanvasLayer.new()
	add_child(over)
	mark = AimMark.new()
	mark.book = "user://city_course.cfg"
	over.add_child(mark)
	mark.forget()
	await d.ticks(30)
	tell("standing at the start")
	await d.snap("street")
	await _car()
	await _wall()
	await _robot()
	mark.forget()

func tell(what: String) -> void:
	var m: Dictionary = exo.hands.mark
	d.say("%s | hook %s, left %s, right %s | button %s | left hand %s, right hand %s, holds %d" % [what, m.hook, m.left, m.right, mark.button_for(),
		exo.hands.left, exo.hands.right, exo.belt.palm.held.size() if exo.belt else 0])

func what_is(hit: Dictionary) -> String:
	if hit.is_empty() or not is_instance_valid(hit.collider):
		return "nothing"
	var g := Grip.from_hit(hit)
	return "%s (%s, %.0f kg, %s) %.1f m away" % [hit.collider.get_path(), hit.collider.get_class(), Phys.mass(hit.collider), "loose" if g and g.is_haulable() else "fixed", exo.eye.eye_now().distance_to(hit.position)]

func nearest(group: StringName, most := 200.0, test := Callable()) -> Node3D:
	var best: Node3D = null
	var far := most
	for n in get_tree().get_nodes_in_group(group):
		if n is Node3D and is_instance_valid(n):
			var s: float = n.global_position.distance_to(exo.global_position)
			if s < far and (not test.is_valid() or test.call(n)):
				far = s
				best = n
	return best

func _car() -> void:
	var car := nearest(&"car")
	if car == null:
		d.say("no car")
		return
	d.say("nearest car %s, %.0f kg, %.0f m away" % [car.name, Phys.mass(car), car.global_position.distance_to(exo.global_position)])
	# Run up to it with the stick.
	for i in 420:
		var to := car.global_position - exo.global_position
		to.y = 0.0
		if to.length() < 13.0:
			break
		d.look_at_point(car.global_position + Vector3.UP * 0.6)
		Input.action_press(&"move_forward")
		await d.ticks(1)
	Input.action_release(&"move_forward")
	await d.ticks(24)
	d.look_at_point(car.global_position + Vector3.UP * 0.5)
	await d.ticks(24)
	tell("at a car")
	await d.snap("car")
	Input.action_press(&"grapple")
	await d.ticks(66)
	tell("the car on the hook")
	await d.snap("car_on_hook")
	d.look(rad_to_deg(exo.eye.yaw), 8.0)
	await d.ticks(20)
	Input.action_press(&"pile")
	await d.ticks(3)
	Input.action_release(&"pile")
	await d.ticks(10)
	tell("the car thrown")
	await d.snap("car_thrown")
	Input.action_release(&"grapple")
	await d.ticks(30)

func _wall() -> void:
	# The first wall that the hook can reach, round about and a bit up.
	for i in 24:
		d.look(rad_to_deg(exo.eye.yaw) + 15.0, 24.0)
		await d.ticks(5)
		if exo.hands.mark.hook == &"go":
			break
	await d.ticks(24)
	tell("at a wall")
	d.say("aiming at %s" % what_is(exo.grapple.can_hit))
	await d.snap("wall")
	Input.action_press(&"grapple")
	for i in 20:
		await d.ticks(2)
		d.say("  .. state %d, haul %s, place %s, on foot %s, body %s" % [exo.grapple.state, exo.belt.haul.is_active(), exo.global_position.snapped(Vector3.ONE * 0.01), exo.on_foot, exo.grapple.grip.body if exo.grapple.grip else null])
	tell("swinging")
	d.say("hook state %d on %s, haul %s" % [exo.grapple.state, exo.grapple.grip.body if exo.grapple.grip else null, exo.belt.haul.is_active()])
	await d.snap("swing")
	Input.action_release(&"grapple")
	await d.ticks(100)

func _robot() -> void:
	var way := -exo.eye.basis_now().z
	way.y = 0.0
	way = way.normalized()
	var r: Node3D = Game.spawn(&"bulwark", exo.global_position + way * 9.0 + Vector3.UP * 0.5)
	await d.ticks(20)
	if not is_instance_valid(r):
		d.say("no bulwark")
		return
	for i in 40:
		d.look_at_point((r.call(&"center") if r.has_method(&"center") else r.global_position) as Vector3)
		await d.ticks(1)
	tell("a bulwark, 9 m ahead")
	await d.snap("bulwark")
	Input.action_press(&"guard")
	for i in 90:
		if is_instance_valid(r) and r.has_method(&"center"):
			d.look_at_point(r.call(&"center"))
		await d.ticks(1)
	tell("the guard is up")
	await d.snap("guard")
	Input.action_release(&"guard")
	await d.ticks(20)
	if is_instance_valid(r) and r.has_method(&"stun"):
		r.call(&"stun", 4.0)
	await d.ticks(10)
	for i in 30:
		if is_instance_valid(r):
			d.look_at_point(r.call(&"center"))
		await d.ticks(1)
	tell("the bulwark reels")
	await d.snap("reels")
