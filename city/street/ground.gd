class_name CityGround extends Node3D
## Streets, pavements and lots. Flat at y = 0; pavements are 0.12 m higher with sloped edges.

func _ready() -> void:
	name = &"Ground"
	var body := StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0; body.set_meta(&"surface", &"asphalt")
	var o := body.create_shape_owner(body); var s := BoxShape3D.new(); s.size = Vector3(400, 4, 400)
	body.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, Vector3(0, -2, 0))); body.shape_owner_add_shape(o, s)
	add_child(body)
	var m := CityMesher.new()
	m.mat(&"asphalt").quad(Vector3(-200, 0, -200), Vector3(200, 0, -200), Vector3(200, 0, 200), Vector3(-200, 0, 200))
	m.mat(&"paving", CityKit.WARM).box(Vector3(0, 0.0, 25), Vector3(66, 0.24, 66), 0.1)
	var mi := MeshInstance3D.new(); mi.mesh = m.mesh(); add_child(mi)
