class_name ExoArm
extends Node3D
## One arm of the suit: upper arm, forearm, hand and fingers, on springs, so it has weight.
## Whoever moves it writes `want` every frame and says how hard the arm follows (`hz`); a knock is
## added to the springs, and what must be exact to the frame (a strike) goes into `extra`.
##
## The forearm is what the pilot looks at, so it is the forearm that is posed. The upper arm hangs
## behind it, toward the shoulder, out of sight.

const FORE := 0.60                       ## elbow to wrist
const UPPER := 0.44                      ## shoulder to elbow
const PALM := Vector3(0.0, -0.026, -0.092)
const SHOULDER := Vector3(0.42, -0.42, 0.15)

var side := 1.0                          ## 1 right, -1 left
var want := ArmPose.new()
var hz := 5.0
var damp := 0.72
var extra := Transform3D.IDENTITY        ## on top of the springs, in the camera's space, exact
var shiver := 0.0                        ## metres of tremble

## A hand that something else holds: where its palm is (this node's space), and how much.
var held := Transform3D.IDENTITY
var held_w := 0.0

var at := ExoSpring.new(5.0, 0.72)
var turn := ExoSpring.new(5.0, 0.72)
var bend := ExoSpring.new(6.0, 0.6)      ## the hand on its wrist
var hold := ExoSpring.new(9.0, 0.7)      ## x grip, y spread, z thumb
var out := 0.0

var fore: MeshInstance3D
var upper: MeshInstance3D
var hand: MeshInstance3D
var skin: StandardMaterial3D
var glow: StandardMaterial3D

var _fingers: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _time := 0.0


func setup(right: bool, skin_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	side = 1.0 if right else -1.0
	skin = skin_mat
	glow = glow_mat
	var tag := "r" if right else "l"
	upper = part(StringName("upperarm_" + tag), self)
	fore = part(StringName("forearm_" + tag), self)
	hand = part(StringName("hand_" + tag), fore)
	hand.position = Vector3(0, 0, -FORE)
	for n: String in ["f1a", "f1b", "f2a", "f2b", "f3a", "f3b", "ta", "tb"]:
		var f := hand.find_child("%s_%s" % [n, tag], true, false) as MeshInstance3D
		if f == null:                            # no model yet: nothing to bend
			f = MeshInstance3D.new()
			hand.add_child(f)
		_fingers.append(f)
		_rest.append(f.transform)
	jump()


## A part of the suit with everything on it, in this arm's paint.
func part(called: StringName, on: Node3D) -> MeshInstance3D:
	var t := ExoParts.tree(called)
	dress(t, skin, glow)
	on.add_child(t)
	return t


static func dress(n: Node, skin_mat: Material, glow_mat: Material) -> void:
	if n is MeshInstance3D:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var m: Mesh = n.mesh
		for i in m.get_surface_count():
			var was := m.surface_get_material(i)
			n.set_surface_override_material(i, glow_mat if was == ExoParts.light() else skin_mat)
	for c in n.get_children():
		dress(c, skin_mat, glow_mat)


## Puts it where it is wanted at once.
func jump() -> void:
	at.rest(_mirror(want.at))
	turn.rest(_mirror_turn(want.turn))
	bend.rest(_mirror_turn(want.hand))
	hold.rest(Vector3(want.grip, want.spread, want.thumb))
	out = want.elbow
	_place()


## A knock throws the arm this far (metres, radians), and the springs bring it back. Outward is +X,
## like in the poses. However stiff the arm is just then, it goes as far as it says here.
func knock(by: Vector3, way := Vector3.ZERO, wrist := Vector3.ZERO) -> void:
	var k := TAU * hz * 2.1
	at.v += _mirror(by) * k
	turn.v += _mirror_turn(way) * k * 0.94
	bend.v += _mirror_turn(wrist) * TAU * bend.hz * 1.9


func _mirror(p: Vector3) -> Vector3:
	return Vector3(p.x * side, p.y, p.z)


func _mirror_turn(t: Vector3) -> Vector3:
	return Vector3(t.x, t.y * side, t.z * side)


func step(dt: float) -> void:
	_time += dt
	at.hz = hz
	at.damp = damp
	turn.hz = hz * 0.94
	turn.damp = damp
	at.goal = _mirror(want.at)
	turn.goal = _mirror_turn(want.turn)
	bend.goal = _mirror_turn(want.hand)
	hold.goal = Vector3(want.grip, want.spread, want.thumb)
	at.step(dt)
	turn.step(dt)
	bend.step(dt)
	hold.step(dt)
	out = lerpf(out, want.elbow, 1.0 - exp(-hz * 2.5 * dt))
	_place()


func _place() -> void:
	var b := Basis.from_euler(turn.x)
	var wrist := at.x
	if shiver > 0.0:
		var t := _time * 61.0 + side
		wrist += Vector3(sin(t * 1.3) + sin(t * 2.17), sin(t * 1.71 + 1.0), sin(t * 0.93 + 2.0)) * shiver * 0.5
	var t := extra * Transform3D(b, wrist)
	var h := Basis.from_euler(bend.x)
	if held_w > 0.0:
		# The palm is given: the hand goes there, the forearm behind it as far as the wrist bends.
		var palm := Transform3D(t.basis * h, t.origin + t.basis * h * PALM)
		var to := palm.interpolate_with(held, held_w)
		var w := to.origin - to.basis * PALM
		var shoulder := _mirror(SHOULDER)
		var away := (w - _mirror(SHOULDER + Vector3(0.10 + out * 0.3, -0.16, 0.12))).normalized()
		var straight := -to.basis.z
		var way := away.slerp(straight, 0.45).normalized() if away.angle_to(straight) < 3.0 else away
		way = (-t.basis.z).slerp(way, held_w).normalized()
		var up := (to.basis.y if absf(to.basis.y.dot(way)) < 0.9 else to.basis.z).lerp(t.basis.y, 1.0 - held_w)
		t = Transform3D(Basis.looking_at(way, up), w)
		h = t.basis.inverse() * to.basis
		shoulder = shoulder
	fore.transform = Transform3D(t.basis, t.origin + t.basis.z * FORE)
	hand.transform = Transform3D(h, Vector3(0, 0, -FORE))
	var elbow := fore.position
	var to_shoulder := (_mirror(SHOULDER + Vector3(out * 0.25, 0.0, 0.0)) - elbow)
	if to_shoulder.length_squared() < 0.0004:
		to_shoulder = Vector3(0, 0, 1)
	var back := to_shoulder.normalized()
	var up_ref := t.basis.y if absf(t.basis.y.dot(back)) < 0.95 else t.basis.x
	upper.transform = Transform3D(Basis.looking_at(-back, up_ref), elbow + back * UPPER)
	_fold()


## Fingers: the knuckle first, the middle joint a little further, the outer ones a little less.
func _fold() -> void:
	var g := clampf(hold.x.x, -0.15, 1.1)
	var apart := hold.x.y
	for i in 3:
		var k := g * (1.0 + (i - 1) * -0.06 * side)
		_fingers[i * 2].transform = _rest[i * 2] * Transform3D(Basis.from_euler(Vector3(-1.35 * k, (1 - i) * 0.30 * apart, 0.0)), Vector3.ZERO)
		_fingers[i * 2 + 1].transform = _rest[i * 2 + 1] * Transform3D(Basis(Vector3.RIGHT, -1.62 * k), Vector3.ZERO)
	var th := clampf(hold.x.z, -0.2, 1.1)
	_fingers[6].transform = _rest[6] * Transform3D(Basis.from_euler(Vector3(-0.9 * th, -0.75 * th * side, 0.0)), Vector3.ZERO)
	_fingers[7].transform = _rest[7] * Transform3D(Basis(Vector3.RIGHT, -1.1 * th), Vector3.ZERO)


## The palm's middle now: -Z where the fingers point, +Y the back of the hand (this node's space).
func palm() -> Transform3D:
	var t := fore.transform * hand.transform
	return Transform3D(t.basis, t * PALM)


func wrist_at() -> Vector3:
	return fore.transform * Vector3(0, 0, -FORE)
