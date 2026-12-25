extends Node3D
## What the rooms draw, place by place, without a window (2 seconds):
##   tools/godot/godot --headless --path . res://tests/inside/cost.tscn
## near: real meshes and their triangles; far and shade: plain boxes in use, and drawn (what was given
## back leaves a hole until the last of them is).
## --cams=x,y,z:x,y,z;...   places of your own

const PLACES := {
	"tower, lobby": [Vector3(-96, 2.5, -73), Vector3(-76, 2.6, -84)], "tower 2, offices": [Vector3(-96, 11.5, -74), Vector3(-70, 10.5, -95)], "tower 4, offices": [Vector3(-92, 20.6, -78), Vector3(-66, 20, -95)],
	"tower 5, canteen": [Vector3(-96, 25.3, -74), Vector3(-70, 24.3, -95)], "tower 7, servers": [Vector3(-96, 34.5, -74), Vector3(-70, 33.5, -95)], "tower 9, gym": [Vector3(-96.5, 43.7, -99), Vector3(-82, 42.7, -92)], "tower 12, club": [Vector3(-83, 57.5, -94.4), Vector3(-96, 56.5, -97)],
	"exchange 0, hall": [Vector3(17, 2.3, -28), Vector3(-20, 1.3, -30)], "exchange 2, parcels": [Vector3(-20, 11.5, -32), Vector3(18, 10.5, -28)], "exchange 5, club": [Vector3(-19, 25.3, -20), Vector3(10, 24.3, -34)],
	"halden 3, a flat": [Vector3(59.7, 17.9, 17), Vector3(65.5, 16.9, 21)], "garage 0": [Vector3(81, 2.3, -98), Vector3(98, 1.3, -78)], "garage 2, market": [Vector3(81, 11.5, -76), Vector3(94, 10.5, -96)], "lot 9": [Vector3(-95.4, 11.5, 42), Vector3(-79, 10.5, 26)],
	"the square": [Vector3(0, 2.2, 56), Vector3(-10, 16, -30)], "where the game begins": [Vector3(72.5, 25.6, -70.5), Vector3(-60, 22, 30)], "the Exchange from the square": [Vector3(6, 2.2, 14), Vector3(0, 14, -30)],
}

func _ready() -> void:
	var city: City = (load("res://city/city.tscn") as PackedScene).instantiate()
	city.still = true
	add_child(city)
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var list := PLACES.duplicate()
	if Game.args.has("cams"):
		list = {}
		for c in str(Game.args.cams).split(";", false): var f := c.get_slice(":", 0).split_floats(","); var t := c.get_slice(":", 1).split_floats(","); list[c.get_slice(":", 0)] = [Vector3(f[0], f[1], f[2]), Vector3(t[0], t[1], t[2])]
	var me := CityInside.me
	print("%-30s %6s %9s | %13s | %13s | %s" % ["", "kinds", "triangles", "far boxes", "shade boxes", "most triangles"])
	for id: String in list:
		cam.global_position = list[id][0]; cam.look_at(list[id][1])
		for i in 4: await get_tree().process_frame
		var by := []
		for k: StringName in me._rows: var r: InsideRows = me._rows[k]; if r.n > 0: by.append([r.n * CityInside._tris_of(InsideKit.kind(k)), k, r.n])
		by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var top := ""
		for q in by.slice(0, 6): top += "%s %d x%d  " % [q[1], q[0], q[2]]
		print("%-30s %6d %9d | %5d of %5d | %5d of %5d | %s" % [id, by.size(), me._tris, me._boxes.used, me._boxes.mm.visible_instance_count, me._shade.used, me._shade.mm.visible_instance_count, top])
	get_tree().quit()
