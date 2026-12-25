class_name CityLife extends Node3D
## What moves and sounds in the block without anybody touching it: birds, wind, the air of a city,
## and the areas that say where "inside" is (group `inside`, for sound and light).

var flocks: Array[CityBirds] = []
var _air: Node3D
var _feet := Vector3.ZERO

func _ready() -> void:
	name = &"Life"
	flocks.append(CityBirds.pigeons(Vector3(-2, 0.12, 24), 9.0, 34, 3, self))
	flocks.append(CityBirds.pigeons(Vector3(16, 0.12, 100), 7.0, 18, 5, self))
	flocks.append(CityBirds.pigeons(Vector3(-14, 32.24, -36), 4.0, 12, 8, self))
	CityBirds.gulls(Vector3(-150, 34, 10), 46.0, 12, 11, self); CityBirds.gulls(Vector3(-40, 72, 10), 34.0, 7, 12, self)
	for p in CityPlans.all(): for b in p.insides: _inside(p, b)
	Wreck.broke.connect(_broke); Wreck.landed.connect(_landed)
	if Game.headless: return
	add_child(CityLitter.new())
	_air = Node3D.new(); _air.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(_air); Fx.loop(&"city_air", _air)
	for q in [[&"birds", Vector3(-17, 6, 101)], [&"birds", Vector3(17, 6, 101)], [&"birds", Vector3(-104, 6, -100)], [&"wires", Vector3(-60, 58, 34)], [&"wires", Vector3(-80, 72, -86)], [&"wires", Vector3(44, 9, 26)]]:
		var n := Node3D.new(); n.position = q[1]; add_child(n); Fx.loop(q[0], n)

func _broke(at: Vector3, _r: int, _s: StringName, size: float, _b: Object) -> void: loud(at, 16.0 + size * 3.0)

func _landed(at: Vector3, kg: float, speed: float) -> void:
	if kg * speed > 3000.0: loud(at, 22.0)

## A bang at `at`: every bird within `reach` goes up, and leaves, grass and cloth shake.
func loud(at: Vector3, reach: float) -> void:
	CityWind.blow(at, reach)
	for f in flocks: f.scare(at, reach)

func _inside(p: CityPlan, box: AABB) -> void:
	var a := Area3D.new(); a.collision_layer = Layers.ZONES; a.collision_mask = 0; a.monitoring = false; a.add_to_group(&"inside"); a.name = String(p.id).capitalize() + "Inside"
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = box.size; c.shape = s; a.add_child(c)
	a.transform = p.xf * Transform3D(Basis.IDENTITY, box.get_center()); a.set_meta(&"size", box.size); a.set_meta(&"plan", p.id); add_child(a, true)

func _process(dt: float) -> void:
	CityWind.tick(dt)
	if not _air or not is_instance_valid(Game.exo): return
	var at := (Game.exo as Node3D).global_position; _air.global_position = at + Vector3.UP * 6.0
	if at.distance_squared_to(_feet) > 0.0004: _feet = at; CityGrass.mat().set_shader_parameter(&"who", at)
