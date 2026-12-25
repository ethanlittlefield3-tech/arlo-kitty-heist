class_name SuitModel
extends RefCounted
## The suit seen from outside, and the frame that holds it on the building site. Two files made by
## flow/scenes/models/src with the exo's own workshop; the arms are the exo's (ExoParts).
## Every part is a node with its joint at its origin:
##   hips > torso > door_l, door_r, pauldron_l, pauldron_r, helmet > visor, helmet_back
##   hips > thigh_l > shin_l > foot_l, and the same on the right. The pose of the file is standing.
##   deck > pylon_l, pylon_r, clamp_low_l, clamp_low_r, clamp_high_l, clamp_high_r

const FILE := "res://flow/scenes/models/%s.glb"
const PAINT := "res://flow/scenes/models/%s_%s.png"
const SHOULDER := Vector3(0.535, 0.50, 0.0)       ## In the torso's space, right side.

static var _paints := {}

## The whole suit, soles at 0, looking along -Z, with its arms.
static func suit(with_arms := true) -> Node3D:
	var root := _open("suit")
	if with_arms and ExoParts.names().has(&"upperarm_r"):
		var torso := root.find_child("torso", true, false) as Node3D
		for s: float in [-1.0, 1.0]:
			torso.add_child(arm(s))
	return root

static func frame() -> Node3D:
	return _open("frame")

## One arm at rest: the upper arm hangs, the forearm is a little bent, the hand is half closed.
static func arm(s: float) -> Node3D:
	var tag := "r" if s > 0.0 else "l"
	var a := ExoParts.tree(StringName("upperarm_" + tag))
	a.position = Vector3(SHOULDER.x * s, SHOULDER.y, SHOULDER.z)
	a.rotation_degrees = Vector3(-78, 5 * s, 0)
	var f := ExoParts.tree(StringName("forearm_" + tag))
	f.position = Vector3(0, 0, -0.44)
	f.rotation_degrees = Vector3(34, -4 * s, 0)
	a.add_child(f)
	var h := ExoParts.tree(StringName("hand_" + tag))
	h.position = Vector3(0, 0, -0.60)
	h.rotation_degrees = Vector3(-8, 0, 0)
	f.add_child(h)
	for i in range(1, 4):
		var knuckle := h.find_child("f%da_%s" % [i, tag], true, false) as Node3D
		if knuckle:
			knuckle.rotation_degrees.x -= 34.0
			(knuckle.get_child(0) as Node3D).rotation_degrees.x -= 40.0
	if s < 0.0:                       # the Rebound Plate, folded on the outside of the forearm
		for i in 6:
			var slab := ExoParts.tree(StringName("slab_%d" % (i + 1)))
			slab.position = Vector3(-0.128 - 0.034 * i, 0.0, -0.285)
			f.add_child(slab)
	return a

static func _open(file: String) -> Node3D:
	var path := FILE % file
	if not ResourceLoader.exists(path):
		return Node3D.new()
	var root := (load(path) as PackedScene).instantiate() as Node3D
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var was := m.surface_get_material(i)
			if was and was.resource_name.begins_with("light"):
				m.surface_set_material(i, ExoParts.light())
			elif was == null or was.resource_name.begins_with("hull"):
				m.surface_set_material(i, LookPaint.like(paint(file)))
	return root

static func paint(file: String) -> StandardMaterial3D:
	if not _paints.has(file):
		var m := ExoParts.hull().duplicate() as StandardMaterial3D
		m.resource_name = "Paint_" + file
		var color := PAINT % [file, "color"]
		var orm := PAINT % [file, "orm"]
		if ResourceLoader.exists(color):
			m.albedo_texture = load(color)
		if ResourceLoader.exists(orm):
			var t := load(orm) as Texture2D
			m.ao_texture = t
			m.roughness_texture = t
			m.metallic_texture = t
		_paints[file] = m
	return _paints[file]
