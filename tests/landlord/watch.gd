extends Node
## The Landlord in the real city against somebody who stands still; tells every few seconds what it
## does. tools/godot/godot --headless --path . --fixed-fps 60 res://tests/landlord/watch.tscn -- --secs=60 --at=start|x,y,z
## --boss=x,y,z puts it somewhere else, --do=slam|stomp|volley|die makes it do that after --in=2 seconds.

var r: Landlord
var exo: Node3D


func _ready() -> void:
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	exo = (load("res://tests/yard_exo.gd").new() if ResourceLoader.exists("res://tests/yard_exo.gd") else (load("res://exo/exo.tscn") as PackedScene).instantiate())
	add_child(exo)
	await get_tree().physics_frame
	var where := str(Game.args.get("at", "start"))
	var at: Vector3 = Game.city.call(&"spawn_point", StringName(where)).origin if not where.contains(",") else _v(where)
	exo.global_position = at
	if &"no_harm" in exo:
		exo.set(&"no_harm", true)
	var got := []
	if exo.has_signal(&"hurt"):
		exo.connect(&"hurt", func(h: Hit) -> void: got.append("%d by %s" % [h.amount, h.kind]))
	r = Game.spawn(&"landlord", _v(str(Game.args.boss)) if Game.args.has("boss") else (Game.city.call(&"spawn_point", &"boss") as Transform3D).origin)
	r.acted.connect(func(w: StringName) -> void: if w != &"walk": print("          ", w))
	var force := str(Game.args.get("do", "")).to_upper()
	for i in int(float(Game.args.get("secs", "60"))) * 60:
		await get_tree().physics_frame
		if force and i == int(float(Game.args.get("in", "2")) * 60.0):
			if force == "DIE":
				r.die(null)
			else:
				r._start(Landlord.Do[force])
		if i % 180 == 0 and is_instance_valid(r) and not r.dead:
			var d := exo.global_position - r.core.global_position
			print("%3d s  at %s  player %.0f m away, %.0f up  want %.1f m/s  roof %.1f  rest %.1f  map %s  hull %.2f  house %.2f  hits %s" % [i / 60,
				Vector3i(r.core.global_position), Vector2(d.x, d.z).length(), exo.global_position.y, r._want.length(), r._perch_t, r._rest, r.path.ready, r.hull / r.max_hull, r.house.live.stands_kg / r.house.live.full_kg, got])
			got.clear()
	get_tree().quit()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])
