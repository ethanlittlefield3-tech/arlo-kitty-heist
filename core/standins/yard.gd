extends Node3D
## A plain yard for test scenes: flat ground, sun, sky, a few loose blocks and a stand-in player.
##   var yard := (load("res://core/standins/yard.gd") as GDScript).new()
##   add_child(yard)            # then yard.exo, or yard.with_exo = false before adding it
var with_exo := true
var exo: Node3D

func _ready() -> void:
	Game.arena = self
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -50, 0)
	sun.light_color = Color(1.0, 0.8, 0.58)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.add_to_group(&"sun")
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.42, 0.6)
	sm.sky_horizon_color = Color(0.95, 0.72, 0.5)
	sm.ground_horizon_color = Color(0.6, 0.5, 0.42)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	add_child(we)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	floor_body.collision_mask = 0
	floor_body.set_meta(&"surface", &"asphalt")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(400, 2, 400)
	c.shape = s
	c.position.y = -1.0
	floor_body.add_child(c)
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.41, 0.4)
	p.material = mat
	m.mesh = p
	floor_body.add_child(m)
	add_child(floor_body)
	if with_exo:
		exo = (load("res://core/standins/dummy_exo.gd") as GDScript).new()
		add_child(exo)
