class_name GadgetBelt
extends Node3D
## Everything the exo carries that is not its fists: the tether, the gravity puck, the resonator,
## the magnet palm, and the grapple used as a wrecking ball (Haul). Put belt.tscn under the exo;
## it finds the rest by itself. Each gadget has its own button, so they chain.
##
## Tether, puck and fork share three charges. Each comes back by itself, one after the other, as the
## dashes do: three at once for the plan you have, and then the right one, not all of them.
##
## It is in the group `gadget_belt`, and says what was done with it, for the story and the tips.

signal hauling(body: Node3D)
signal threw(body: Node3D, speed: float)
signal tethered(a: Node3D, b: Node3D)
signal puck_thrown
signal resonator_stuck
signal palm_caught(body: Node3D)
signal palm_threw(body: Node3D)
signal charge_changed(charges: float)
signal refused(what: StringName)     ## pressed, and it cannot go yet

const FIRED: Array[StringName] = [&"tether", &"puck", &"resonator"]
const CHARGES := 3
const REFILL := 3.0            ## seconds until a charge is back

var exo: Node3D
var charges := float(CHARGES)  ## for all that is FIRED; the part after the point is the next one on its way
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
	tether.let_go.connect(give_charge)
	Game.robot_died.connect(_robot_down)
	if exo and exo.has_signal(&"respawned"):
		exo.connect(&"respawned", _full)
	palm.caught.connect(func(body: Node3D) -> void: palm_caught.emit(body))
	palm.threw.connect(func(body: Node3D) -> void: palm_threw.emit(body))


func _find_exo() -> Node3D:
	var n := get_parent()
	while n:
		if n.is_in_group(&"player"):
			return n
		n = n.get_parent()
	return Game.exo


func _physics_process(delta: float) -> void:
	GadgetKit.forget_ways()
	GadgetKit.harden_parts()
	_refill(delta)
	if exo == null or exo.get(&"input_on") == false:
		haul.wind = false
		if palm:
			palm.drop()
		return
	for what in FIRED:
		var gadget: Object = get(what)
		var pays: bool = gadget.call(&"pays")
		var wait: float = gadget.call(&"ready_in")
		if _asked(what, maxf(wait, next_charge()) if pays else wait) and gadget.call(&"press"):
			if pays:
				charges -= 1.0
				charge_changed.emit(charges)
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
	var early := exo.has_method(&"early")
	if wait <= 0.0:
		return exo.call(&"early", what) if early else Input.is_action_just_pressed(what)
	if (wait > 0.24 or not early) and Input.is_action_just_pressed(what):
		Fx.play(&"gadget_empty", _hand())
		refused.emit(what)
	return false


func _hand() -> Vector3:
	var m: Node3D = exo.get(&"palm_l")
	return m.global_position if m else GadgetKit.eye(exo).origin


# ------------------------------------------------------------ charges

func _refill(delta: float) -> void:
	if charges >= CHARGES:
		return
	var had := int(charges)
	charges = minf(CHARGES, charges + delta / REFILL)
	if int(charges) > had:
		_back()


## Seconds until there is one; 0 when there is.
func next_charge() -> float:
	return (1.0 - charges) * REFILL if charges < 1.0 else 0.0


## One back at once: for an end that was let go again, for a robot brought down.
func give_charge() -> void:
	charges = minf(CHARGES, charges + 1.0)
	charge_changed.emit(charges)


func _robot_down(_robot: Node3D, _hit: Hit) -> void:
	if charges < CHARGES:
		give_charge()
		_back()


func _back() -> void:
	charge_changed.emit(charges)
	if exo:
		Fx.play(&"gadget_ready", _hand())


func _full() -> void:
	charges = CHARGES
	charge_changed.emit(charges)


## Something hangs on the hook or in the left hand: the pile button throws that, it does not strike.
func hand_full() -> bool:
	return haul.is_active() or not palm.held.is_empty()


func _pose(called: StringName) -> void:
	if exo.has_method(&"pose_l") and not palm.on:
		exo.call(&"pose_l", called)


## For the display: what is ready, how many are left, what is on. `charges` is what the first three
## share: how many there are, and how far the next one has come.
func hud_state() -> Array[Dictionary]:
	var has := int(charges)
	var next := 1.0 if charges >= CHARGES else fposmod(charges, 1.0)
	var go := 1.0 if has > 0 else next
	return [
		{id = &"tether", ready = go, left = has, on = tether.open != null},
		{id = &"puck", ready = minf(puck.ready01(), go) if puck.pays() else puck.ready01(), left = mini(has, 1), on = puck.state == GravityPuck.Is.PULL},
		{id = &"resonator", ready = go, left = has, on = not resonator.forks.is_empty()},
		{id = &"magnet", ready = 1.0, left = palm.held.size(), on = palm.on},
		{id = &"charges", ready = next, left = has, most = CHARGES, on = false},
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
