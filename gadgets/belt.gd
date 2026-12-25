class_name GadgetBelt
extends Node3D
## Everything the exo carries that is not its fists: the tether, the gravity puck, the resonator,
## the magnet palm, and the grapple used as a wrecking ball (Haul). Put belt.tscn under the exo;
## it finds the rest by itself. Each gadget has its own button, so they chain.

var exo: Node3D
var haul: Haul
var tether: Tether


func _ready() -> void:
	exo = _find_exo()
	haul = Haul.new()
	haul.name = "Haul"
	tether = Tether.new()
	tether.name = "Tether"
	for part: Node3D in [haul, tether]:
		part.set(&"exo", exo)
		add_child(part)


func _find_exo() -> Node3D:
	var n := get_parent()
	while n:
		if n.is_in_group(&"player"):
			return n
		n = n.get_parent()
	return Game.exo


func _physics_process(_delta: float) -> void:
	if exo == null or exo.get(&"input_on") == false:
		haul.wind = false
		tether.let_go()
		return
	if Input.is_action_just_pressed(&"tether") and _hand_free():
		if tether.press():
			_pose(&"throw")
	if Input.is_action_just_released(&"tether"):
		tether.let_go()
	haul.wind = haul.is_active() and Input.is_action_pressed(&"pile")
	var wheel := int(Input.is_action_just_pressed(&"reel_in")) - int(Input.is_action_just_pressed(&"reel_out"))
	if wheel != 0:
		if haul.is_active():
			haul.reel(-1.1 * wheel)
		else:
			tether.reel(3.0 * wheel)
	if Input.is_action_just_pressed(&"cut"):
		tether.cut_all()


## The plate covers the left arm: no gadgets behind it.
func _hand_free() -> bool:
	return exo.get(&"busy_l") != &"plate"


func _pose(called: StringName) -> void:
	if exo.has_method(&"pose_l"):
		exo.call(&"pose_l", called)


## For the display: what is ready, how many are left, what is on.
func hud_state() -> Array[Dictionary]:
	return [
		{id = &"tether", ready = tether.ready01(), left = tether.left(), on = tether.open != null},
	]


## What the crosshair is on, for the display: a loose thing, a robot, a part of a building.
func aim_state() -> Dictionary:
	var hit := GadgetKit.pick(exo, Tether.REACH)
	if hit.is_empty():
		return {what = &"", kg = 0.0, name = "", dist = 0.0}
	var body: Node3D = hit.collider
	var who := Phys.owner_of(body)
	var what := &""
	if who and who.is_in_group(&"robots"):
		what = &"robot"
	elif body is RigidBody3D:
		what = &"loose"
	elif body.is_in_group(&"breakable") or (who and who.is_in_group(&"breakable")):
		what = &"part"
	var kg := Phys.mass(body)
	return {
		what = what,
		kg = kg if kg < 1e7 else 0.0,
		name = str(who.get(&"hud_name")) if what == &"robot" and who.get(&"hud_name") != null else "",
		dist = GadgetKit.eye(exo).origin.distance_to(hit.position),
	}
