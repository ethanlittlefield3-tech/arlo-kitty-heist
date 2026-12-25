class_name LandlordHouse
extends Node3D
## The tenement on the Landlord's back: a real breakable house (destruction/breakable.gd) whose
## ground is the robot's tray, and the lit sign on its corner.

const BASE := 0.55             ## the tray's top over its origin
const TALL := 12.2            ## to the top of its parapet
const RED := Color(1.0, 0.30, 0.13)
## What each board of the sign says, from the street up.
const SAYS: PackedStringArray = ["CY", "ACAN", "NO V"]
const PITCH := 0.9

var tray: RobotPart
var live: Breakable
var _letters: Array[Dictionary] = []     ## {part, no, node}
var _on: StandardMaterial3D
var _no: StandardMaterial3D
var _check := 0.0
var _flicker := 0.0
## Once the first support is out there is a vacancy.
var vacant := false


func put_on(on: RobotPart) -> void:
	tray = on


## Builds it, once the tray is where it stands.
func placed() -> void:
	var plan := LandlordTenement.make()
	plan.xf = tray.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * BASE)
	live = Breakable.build(plan, self, tray)
	# It walks: never judge by the place where it was built whether it is in the picture.
	# (Newer houses on a tray see to it themselves, and ask for a list here.)
	if live.get_method_argument_count(&"_roam") == 0:
		live.call(&"_roam")
	_light(plan)


func _light(plan: CityPlan) -> void:
	_on = _tube()
	_no = _tube()
	var boards: Array[int] = []
	for i in plan.parts.size():
		if plan.parts[i].tag == &"sign":
			boards.append(i)
	for l in boards.size():
		var at := plan.parts[boards[l]].xf.origin + Vector3.UP * BASE
		var says := SAYS[l]
		for n in says.length():
			if says[n] == " ":
				continue
			# The top board is read from its top, the lowest hangs from the one above.
			var y := LandlordTenement.H - PITCH * (n + 0.5) + (0.35 if l == 2 else 0.0)
			for side: float in [-1.0, 1.0]:
				var m := MeshInstance3D.new()
				m.mesh = _letter(says[n])
				m.material_override = _no if l == 2 and n < 2 else _on
				m.transform = Transform3D(Basis(Vector3.UP, side * PI * 0.5), at + Vector3(side * 0.16, y, 0))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.visibility_range_end = 160.0
				tray.add_child(m)
				_letters.append({part = boards[l], node = m})


static var _meshes := {}

static func _letter(c: String) -> Mesh:
	if not _meshes.has(c):
		var t := TextMesh.new()
		t.text = c
		t.font_size = 96
		t.pixel_size = 0.0105
		t.depth = 0.06
		t.curve_step = 3.0
		_meshes[c] = t
	return _meshes[c]


static func _tube() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.06, 0.04)
	m.emission_enabled = true
	m.emission = RED
	m.emission_energy_multiplier = 3.2
	return m


func _physics_process(dt: float) -> void:
	if live == null or _letters.is_empty():
		return
	_flicker = maxf(_flicker - dt, 0.0)
	_on.emission_energy_multiplier = 3.2 if _flicker <= 0.0 or randf() > 0.45 else 0.3
	_no.emission_energy_multiplier = 0.05 if vacant and (_flicker <= 0.0 or randf() > 0.3) else 3.2
	_check -= dt
	if _check > 0.0:
		return
	_check = 0.15
	for e in _letters.duplicate():
		if live.state[e.part] != Breakable.WHOLE:
			if is_instance_valid(e.node):
				if e.node.is_inside_tree():
					Fx.play(&"spark", e.node.global_position, 0.8)
				e.node.queue_free()
			_letters.erase(e)


## It hit something hard: panes jump out and plaster cracks. `power` 1 is the end of a fall.
func jolt(power: float) -> void:
	_flicker = maxf(_flicker, 0.5 + power)
	if live == null or live.down:
		return
	for i in ceili(4.0 * power):
		var p := randi() % live.count
		if live.role[p] == Breakable.GLASS and live.state[p] == Breakable.WHOLE:
			live.shatter(p)
	if power > 0.7:
		# The ground floor takes the weight.
		var low := AABB(Vector3(-4.4, 0.0, -4.9), Vector3(8.8, LandlordTenement.H, 9.8))
		Wreck.crush(low, tray.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * BASE), 75.0, Vector3.DOWN * 5.0)


## The support under one corner is gone (0 front left, 1 front right, 2 back left, 3 back right).
func corner_out(i: int) -> void:
	vacant = true
	_flicker = 2.0
	if live == null or live.down:
		return
	var at := Vector3(3.6 * (-1.0 if i % 2 == 0 else 1.0), BASE + 1.2, 4.2 * (-1.0 if i < 2 else 1.0))
	Wreck.hit(tray.global_transform * at, tray.global_basis * Vector3(-signf(at.x), 1.0, -signf(at.z)).normalized(), 130.0, 1.9, Hit.CRUSH, null)
	jolt(0.6)


## Nothing holds it any more: the ground floor goes flat and the rest topples over it, `lean` way.
func let_go(velocity: Vector3, lean := Vector3.ZERO) -> void:
	_flicker = 3.0
	if live == null or not is_instance_valid(live):
		return
	if not live.down:
		var low := AABB(Vector3(-4.6, 0.4, -5.1), Vector3(9.2, LandlordTenement.H - 0.6, 10.2))
		Wreck.crush(low, tray.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * BASE), 420.0, lean * 6.0)
	live.let_all_go(velocity.limit_length(8.0) + Vector3.DOWN * 9.0 + lean * 5.5, Vector3.UP.cross(lean) * 1.3)
