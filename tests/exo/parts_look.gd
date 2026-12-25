extends Node3D
## Not a test: the suit's parts laid out to look at.
##   bash scripts/shot.sh res://tests/exo/parts_look.tscn out.png --at=-0.75,0.75,0.35 --look=-0.05,0.05,-0.35 --fov=40

func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.50, 0.62)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.65, 0.85)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 2.2
	add_child(sun)
	put(&"forearm_r", Vector3.ZERO)
	put(&"hand_r", Vector3(0, 0, -0.6))
	put(&"rail_spike", Vector3(0.45, 0.1, -0.3))
	put(&"forearm_l", Vector3(-0.75, 0, 0))
	put(&"hand_l", Vector3(-0.75, 0, -0.6))
	put(&"upperarm_l", Vector3(-0.75, 0.0, 0.44))
	for i in 6:
		put(StringName("slab_%d" % (i + 1)), Vector3(-1.35, 0.12 - 0.24 * (i / 3), -0.3 - 0.29 * (i % 3 - 1)))

func put(name: StringName, at: Vector3) -> void:
	var t := ExoParts.tree(name)
	t.position = at
	add_child(t)
