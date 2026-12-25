class_name TitleLife
extends Node3D
## What goes by behind the letters of the title: seven kites on their cable, a Hornet, and far off a
## Balloonist that takes its time. As the opening begins the kites come out of the sun, over the suit
## and away over the block, so the eye goes with them. Only their drawn shapes on a line: nothing in
## here thinks, falls or can be hit. In the frame's own space, so it follows the start place wherever
## the city puts it.

const MODELS := "res://robots/air/models/%s.glb"
const SHAPES := "res://robots/air/air_model.gd"
const FIRST := 2.5               ## Seconds until the first one, and between two.
const PAUSE := 5.5
## The kites' ways. The concrete tower stands left of the sun: whatever comes out of the light comes
## between it and the suit.
const PAST: Array[Vector3] = [Vector3(17.0, 5.0, 24.0), Vector3(12.0, 10.6, 20.0), Vector3(6.5, 10.2, 17.5), Vector3(0.5, 8.0, 15.0),
	Vector3(-5.5, 7.4, 10.5), Vector3(-11.0, 9.2, 4.0), Vector3(-20.0, 13.0, -6.0)]
const OVER: Array[Vector3] = [Vector3(13.0, 11.5, 24.0), Vector3(5.0, 9.5, 13.0), Vector3(0.0, 8.0, 3.5), Vector3(-6.0, 8.0, -7.0),
	Vector3(-12.0, 8.5, -20.0), Vector3(-16.0, 10.0, -38.0), Vector3(-14.0, 14.0, -62.0)]

var scenes: Scenes
var _shapes: GDScript
var _turn: Array[Callable] = []
var _next := 0
var _wait := FIRST
var _now: Flight
var _far: Flight
var _going := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = scenes._cradle().global_transform
	if not ResourceLoader.exists(SHAPES):
		return
	_shapes = load(SHAPES)
	if ResourceLoader.exists(MODELS % "kite"):
		_turn.append(func() -> Flight: return KiteLine.new(self, PAST, 13.0))
	if ResourceLoader.exists(MODELS % "hornet"):
		_turn.append(func() -> Flight: return HornetPass.new(self))
	if ResourceLoader.exists(MODELS % "balloonist"):
		_far = Drift.new(self)

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if _far:
		_far.move(dt)
	if _now:
		if not _now.move(dt):
			_now.gone()
			_now = null
			_wait = PAUSE
			if _going:
				queue_free()
	elif not _turn.is_empty() and not _going:
		_wait -= dt
		if _wait <= 0.0:
			send(_next)
			_next += 1

## The next one comes now: 0 the kites, 1 the Hornet.
func send(which: int) -> void:
	if _turn.is_empty():
		return
	_put(_turn[which % _turn.size()].call())

## The opening begins: the kites come over.
func over() -> void:
	if _shapes and ResourceLoader.exists(MODELS % "kite"):
		_put(KiteLine.new(self, OVER, 21.0))
	leave()

func _put(f: Flight) -> void:
	if _now:
		_now.gone()
	_now = f

## The title is over: the one in the air flies on, and nobody comes after it.
func leave() -> void:
	_going = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _now == null:
		queue_free()

func shape(id: StringName) -> Dictionary:
	return _shapes.call(&"pieces", id)

func rest(id: StringName, piece: StringName) -> Transform3D:
	return _shapes.call(&"at", id, piece)

# ---------------------------------------------------------------- the ones that fly

class Flight:
	var life: TitleLife
	var way: SceneShot.Way
	var t := 0.0
	var _nodes: Array[Node3D] = []

	func _init(of: TitleLife) -> void:
		life = of

	## False when it is out of the picture for good.
	func move(_dt: float) -> bool:
		return false

	func gone() -> void:
		for n in _nodes:
			n.queue_free()
		_nodes.clear()

	func add(to: Node3D, called := "") -> Node3D:
		var n := Node3D.new()
		n.name = called if called != "" else "Flyer"
		to.add_child(n)
		if to == life:
			_nodes.append(n)
		return n

	static func plain(n: Node) -> void:
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(n as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED

## Seven kites, the first a third bigger, on a cable.
class KiteLine extends Flight:
	const COUNT := 7
	const STEP := 5.4            ## metres of the way between two
	const LEADER := 1.35
	var kites: Array[Node3D] = []
	var flaps: Array[Node3D] = []
	var wires: Array[MeshInstance3D] = []

	var speed := 13.0

	func _init(of: TitleLife, on: Array[Vector3], fast: float) -> void:
		super(of)
		speed = fast
		way = SceneShot.Way.new(on)
		var wire := CylinderMesh.new()
		wire.top_radius = 0.035
		wire.bottom_radius = 0.035
		wire.height = 1.0
		wire.radial_segments = 6
		wire.rings = 1
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.07, 0.07, 0.08)
		steel.roughness = 0.5
		wire.material = steel
		for i in COUNT:
			var k := add(life, "Kite")
			var look := life.shape(&"kite")
			for piece: StringName in look:
				var m: MeshInstance3D = look[piece]
				m.transform = life.rest(&"kite", piece)
				plain(m)
				k.add_child(m)
				if String(piece).begins_with("Flap"):
					flaps.append(m)
			k.scale = Vector3.ONE * (LEADER if i == 0 else 1.0)
			kites.append(k)
			if i > 0:
				var w := MeshInstance3D.new()
				w.mesh = wire
				plain(w)
				life.add_child(w)
				_nodes.append(w)
				wires.append(w)
		Sfx.loop(&"kite_loop", kites[0])
		move(0.0)

	func move(dt: float) -> bool:
		t += dt
		var long := way.long()
		var head := t * speed
		for i in COUNT:
			var s := head - i * STEP
			var k := kites[i]
			k.visible = s > 0.0 and s < long
			if not k.visible:
				continue
			var at := way.at(s / long)
			var on := way.at((s + 1.2) / long)
			var off := way.at((s - 1.2) / long)
			var dir := (on - off).normalized()
			var bend := on + off - at * 2.0                    # it leans into its turn
			var up := (Vector3.UP * 0.55 + bend * 2.2).normalized()
			at += Vector3(sin(t * 1.9 + i * 1.3) * 0.10, sin(t * 2.7 + i * 0.9) * 0.14, 0.0)
			var big := k.scale.x
			k.transform = Transform3D(Basis.looking_at(dir, up).rotated(dir, sin(t * 2.2 + i * 0.7) * 0.10), at)
			k.scale = Vector3.ONE * big
			flaps[i * 2].rotation.x = sin(t * 7.0 + i) * 0.22
			flaps[i * 2 + 1].rotation.x = -sin(t * 7.0 + i) * 0.22
		for i in wires.size():
			var w := wires[i]
			w.visible = kites[i].visible and kites[i + 1].visible
			if w.visible:
				var a := kites[i].transform * Vector3(0, 0, 0.90)
				var b := kites[i + 1].transform * Vector3(0, -0.04, -0.93)
				w.transform = _between(a, b)
		return head - (COUNT - 1) * STEP < long

	static func _between(a: Vector3, b: Vector3) -> Transform3D:
		var y := b - a
		var long := maxf(y.length(), 0.01)
		var x := y.cross(Vector3.FORWARD if absf(y.normalized().dot(Vector3.UP)) > 0.9 else Vector3.UP).normalized()
		return Transform3D(Basis(x, y, x.cross(y / long)), (a + b) * 0.5)

## The Hornet comes in from the right, stops to look at what hangs in the frame, and leaves over the tower.
class HornetPass extends Flight:
	const SECONDS := 9.5
	const BUILT := "res://robots/air/hornet.gd"      ## knows where its rotors and its turret sit
	var body: Node3D
	var turret: Node3D
	var rotors: Array[Node3D] = []
	var _was := Vector3.INF
	var _speed := Vector3.ZERO
	var _lean := Vector3.ZERO

	func _init(of: TitleLife) -> void:
		super(of)
		way = SceneShot.Way.new([Vector3(-19.0, 5.0, 14.0), Vector3(-9.0, 7.6, 13.0), Vector3(-2.0, 8.4, 12.5), Vector3(4.2, 8.0, 12.0),
				Vector3(8.0, 9.6, 14.0), Vector3(15.0, 14.0, 22.0)])
		body = add(life, "Hornet")
		var look := life.shape(&"hornet")
		var pod: MeshInstance3D = look[&"Pod"]
		var rotor: MeshInstance3D = look[&"Rotor"]
		var built := (load(BUILT) as GDScript).get_script_constant_map()
		for i in 4:
			var seat: Vector3 = built.POD_AT[i]
			var arm: Vector3 = built.ARM_FROM[i] - seat
			var p := pod.duplicate() as MeshInstance3D
			p.transform = Transform3D(Basis(Vector3.UP, atan2(-arm.z, arm.x) + PI), seat)
			body.add_child(p)
			plain(p)
			var r := rotor.duplicate() as MeshInstance3D
			r.transform = Transform3D(Basis.IDENTITY, seat + Vector3(0, 0.06, 0))
			body.add_child(r)
			plain(r)
			rotors.append(r)
		turret = add(body, "Turret")
		turret.position = built.YAW_AT
		for piece: StringName in look:
			var m: MeshInstance3D = look[piece]
			if piece in [&"Pod", &"Rotor", &"Rocket"]:
				m.free()
				continue
			plain(m)
			if piece in [&"TurretYaw", &"TurretPitch", &"Barrels"]:
				m.transform = Transform3D(Basis.IDENTITY, Vector3.ZERO if piece == &"TurretYaw" else built.PITCH_AT)
				turret.add_child(m)
			else:
				m.transform = life.rest(&"hornet", piece)
				body.add_child(m)
		Sfx.loop(&"hornet_loop", body)
		move(0.0)

	func move(dt: float) -> bool:
		t += dt
		var u := t / SECONDS
		# Quick in, slow in the middle, quick out.
		var k := 0.5 + 0.5 * (0.42 * (2.0 * u - 1.0) + 0.58 * pow(2.0 * u - 1.0, 3.0))
		var at := way.at(k) + Vector3(0, sin(t * 1.6) * 0.16, 0)
		if dt > 0.0 and _was != Vector3.INF:
			var v := (at - _was) / dt
			var push := (v - _speed) / dt
			_speed = _speed.lerp(v, 1.0 - exp(-dt * 6.0))
			# It leans the way it is pushed, and a little the way it flies.
			var want := (push * 0.02 + _speed * 0.055).limit_length(0.5)
			_lean = _lean.lerp(want, 1.0 - exp(-dt * 4.0))
		_was = at
		var look := Vector3(0, 2.4, 0) - at
		look.y = 0.0
		var away := smoothstep(0.62, 0.85, u)
		var face := look.normalized().slerp(Vector3(0.75, 0, 0.66), away) if away < 1.0 else Vector3(0.75, 0, 0.66)
		body.transform = Transform3D(Basis.looking_at(face, (Vector3.UP + _lean).normalized()), at)
		turret.rotation.x = clampf(-atan2(at.y - 2.4, Vector2(at.x, at.z).length()), -0.9, 0.2) * (1.0 - away)
		for i in 4:
			rotors[i].rotate_y((1.0 if i == 0 or i == 3 else -1.0) * dt * 27.0)
		return u < 1.0

## A Balloonist, far off, on its way across the whole sky: it is always there, and never twice in the
## same letter.
class Drift extends Flight:
	const SECONDS := 110.0
	var ship: Node3D

	func _init(of: TitleLife) -> void:
		super(of)
		way = SceneShot.Way.new([Vector3(24.0, 9.0, 40.0), Vector3(8.0, 11.5, 38.0), Vector3(-10.0, 10.0, 34.0), Vector3(-30.0, 12.0, 26.0)])
		ship = add(life, "Balloonist")
		var look := life.shape(&"balloonist")
		for piece: StringName in look:
			var m: MeshInstance3D = look[piece]
			if piece == &"Bomb":
				m.free()
				continue
			m.transform = life.rest(&"balloonist", piece)
			plain(m)
			ship.add_child(m)
		t = SECONDS * 0.22
		move(0.0)

	func move(dt: float) -> bool:
		t = fmod(t + dt, SECONDS)
		var k := t / SECONDS
		var at := way.at(k) - Vector3(0, 5.35, 0)
		var dir := way.at(minf(k + 0.02, 1.0)) - way.at(maxf(k - 0.02, 0.0))
		dir.y = 0.0
		ship.transform = Transform3D(Basis.looking_at(dir.normalized()).rotated(Vector3.UP, sin(t * 0.21) * 0.25), at)
		ship.rotate_object_local(Vector3.FORWARD, sin(t * 0.7) * 0.035)
		return true
