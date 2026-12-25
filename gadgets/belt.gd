class_name GadgetBelt
extends Node3D
## Everything the exo carries that is not its fists: the tether, the gravity puck, the resonator,
## the magnet palm, and the grapple used as a wrecking ball (Haul). Put belt.tscn under the exo;
## it finds the rest by itself. Each gadget has its own button, so they chain.
##
## It is in the group `gadget_belt`, and says what was done with it, for the story and the tips.

signal hauling(body: Node3D)
signal threw(body: Node3D, speed: float)
signal tethered(a: Node3D, b: Node3D)
signal puck_thrown
signal resonator_stuck
signal palm_caught(body: Node3D)
signal palm_threw(body: Node3D)

var exo: Node3D
var haul: Haul
var tether: Tether
var puck: GravityPuck
var palm: MagnetPalm
var resonator: Resonator

var _aim := {}                 ## what the crosshair is on, asked every third step
var _aimed_at := -9


func _ready() -> void:
	add_to_group(&"gadget_belt")
	exo = _find_exo()
	haul = Haul.new()
	haul.name = "Haul"
	tether = Tether.new()
	tether.name = "Tether"
	puck = GravityPuck.new()
	puck.name = "Puck"
	puck.haul = haul
	palm = MagnetPalm.new()
	palm.name = "Palm"
	palm.leave = func(body: Node3D) -> bool: return haul.is_active() and haul.grip and haul.grip.body == body
	resonator = Resonator.new()
	resonator.name = "Resonator"
	resonator.tether = tether
	resonator.puck = puck
	for part: Node3D in [haul, tether, puck, palm, resonator]:
		part.set(&"exo", exo)
		add_child(part)
	if exo is Exo:
		palm.spikes = SpikeCall.new()
		palm.spikes.palm = palm
		palm.spikes.name = "Spikes"
		add_child(palm.spikes)
		(exo as Exo).plate_down.connect(puck.wave_comes)
		(exo as Exo).plate_let_go.connect(puck.blown)
		(exo as Exo).slammed.connect(palm.thrown_up)
	haul.hand = func(body: Node3D) -> bool: return palm.hand_over(body)
	haul.took.connect(func(g: Grip) -> void: hauling.emit(g.body))
	haul.threw.connect(func(body: Node3D, speed: float) -> void: threw.emit(body, speed))
	tether.tied.connect(func(a: Node3D, b: Node3D) -> void: tethered.emit(a, b))
	puck.thrown.connect(func() -> void: puck_thrown.emit())
	resonator.stuck.connect(func() -> void: resonator_stuck.emit())
	palm.caught.connect(func(body: Node3D) -> void: palm_caught.emit(body))
	palm.threw.connect(func(body: Node3D) -> void: palm_threw.emit(body))


func _find_exo() -> Node3D:
	var n := get_parent()
	while n:
		if n.is_in_group(&"player"):
			return n
		n = n.get_parent()
	return Game.exo


func _physics_process(_delta: float) -> void:
	GadgetKit.forget_ways()
	GadgetKit.harden_parts()
	if exo == null or exo.get(&"input_on") == false:
		haul.wind = false
		if palm:
			palm.drop()
		return
	for what: StringName in [&"tether", &"puck", &"resonator"]:
		var gadget: Object = get(what)
		if _asked(what, gadget.call(&"ready_in")) and gadget.call(&"press"):
			_pose(&"throw")
	# Who has which button is decided in one place, core/hands.gd: the palm is open while the left
	# hand guards, and what is on the hook or in the hand is thrown from there.
	var hands: Hands = exo.get(&"hands")
	if hands:
		palm.hold(hands.guard)
		haul.wind = hands.wind
	else:
		palm.hold((Input.is_action_pressed(&"palm") or Input.is_action_pressed(&"guard")) and exo.get(&"busy_l") != &"rip")
		haul.wind = haul.is_active() and Input.is_action_pressed(&"pile")
		if Input.is_action_just_pressed(&"pile") and not haul.is_active():
			palm.throw_one()
	# Extras that nobody needs to know: the wheel lets cables in and out, the cut button drops them.
	var wheel := int(Input.is_action_just_pressed(&"reel_in")) - int(Input.is_action_just_pressed(&"reel_out"))
	if wheel != 0:
		if haul.is_active():
			haul.reel(-1.1 * wheel)
		else:
			tether.reel(3.0 * wheel)
	if Input.is_action_just_pressed(&"cut"):
		tether.cut_all()


## Was its button pressed? A press a moment too early still counts: the exo remembers it.
func _asked(what: StringName, wait: float) -> bool:
	if not exo.has_method(&"early"):
		return Input.is_action_just_pressed(what)
	if wait <= 0.0:
		return exo.call(&"early", what)
	if wait > 0.24 and Input.is_action_just_pressed(what):
		Fx.play(&"gadget_empty", (exo.get(&"palm_l") as Node3D).global_position)
	return false


## Something hangs on the hook or in the left hand: the pile button throws that, it does not strike.
func hand_full() -> bool:
	return haul.is_active() or not palm.held.is_empty()


func _pose(called: StringName) -> void:
	if exo.has_method(&"pose_l") and not palm.on:
		exo.call(&"pose_l", called)


## For the display: what is ready, how many are left, what is on.
func hud_state() -> Array[Dictionary]:
	return [
		{id = &"tether", ready = tether.ready01(), left = tether.left(), on = tether.open != null},
		{id = &"puck", ready = puck.ready01(), left = 1, on = puck.state == GravityPuck.Is.PULL},
		{id = &"resonator", ready = resonator.ready01(), left = resonator.left, on = not resonator.forks.is_empty()},
		{id = &"magnet", ready = 1.0, left = palm.held.size(), on = palm.on},
	]


## What the crosshair is on, for the display: a loose thing, a robot, a part of a building.
func aim_state() -> Dictionary:
	var now := Engine.get_physics_frames()
	if now - _aimed_at >= 3 or now < _aimed_at:
		_aimed_at = now
		_aim = _look_at()
	return _aim


func _look_at() -> Dictionary:
	var hit := GadgetKit.aim(exo, Tether.REACH)
	if hit.is_empty():
		return {what = &"", kg = 0.0, name = "", dist = 0.0}
	var body: Node3D = hit.collider
	var who := Phys.owner_of(body)
	var robot := GadgetKit.robot_of(body)
	var what := &""
	if robot:
		what = &"robot"
	elif body is RigidBody3D:
		what = &"loose"
	elif body.is_in_group(&"breakable") or (who and who.is_in_group(&"breakable")):
		what = &"part"
	var kg := Phys.mass(body)
	return {
		what = what,
		kg = kg if kg < 1e7 else 0.0,
		name = str(robot.get(&"hud_name")) if robot and robot.get(&"hud_name") != null else "",
		dist = GadgetKit.eye(exo).origin.distance_to(hit.position),
	}
