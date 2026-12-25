extends Node3D
## Pictures of the reactions, for judging how they look. Drawn in software: a few seconds a frame.
##   ... res://tests/react/look.tscn -- --act=street --out=/tmp/look --at=100,200,300

var cam: Camera3D
var house: Breakable
var _n := 0


func _ready() -> void:
	Game.arena = self
	add_child(CitySky.new())
	add_child(CityGround.new())
	house = Breakable.build(CityStreet.make(), self)
	Wreck.prepare()
	add_child(Mains.new())
	cam = Camera3D.new()
	cam.far = 900.0
	cam.near = 0.08
	cam.fov = float(Game.args.get("fov", "75"))
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	var shots: Array = Array(str(Game.args.get("at", "60")).split(",")).map(func(s: String) -> int: return int(s))
	for i in 5:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	await call(StringName(str(Game.args.get("act", "street"))))
	for s: int in shots:
		while _n < s:
			await get_tree().physics_frame
			_n += 1
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s_%d.jpg" % [Game.args.get("out", "/tmp/look"), Game.args.get("act", "street"), s], 0.92)
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func see(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to, Vector3.UP)


## Breaks the part of the street that stands nearest to that place.
func knock(at: Vector3) -> void:
	var best := -1
	var least := 3.0
	for i in house.count:
		var d := house.rest[i].origin.distance_to(at)
		if d < least and house.role[i] == Breakable.PROP:
			least = d
			best = i
	if best >= 0:
		house.take_hit(Hit.make(Hit.PILE, 60.0, house.middle[best], Vector3(1, 0, 0.3), null, null, 700.0), house.storeys[0])


func walker(at: Vector3, kg := 5000.0) -> ReactWalker:
	var r := ReactWalker.new()
	r.kg = kg
	r.position = at
	add_child(r)
	return r


## Water and current out of the street.
func street() -> void:
	see(Vector3(47, 2.4, 14), Vector3(54, 3.4, 4))
	knock(Vector3(56.0, 0, 10))
	knock(Vector3(57, 0, 20))
	walker(Vector3(53, 0.1, 8))
	walker(Vector3(56, 0.1, 9.4), 300.0)
	await get_tree().physics_frame


## A power box that was torn off, and one robot too near.
func current() -> void:
	see(Vector3(51, 2.4, 25), Vector3(57.4, 1.2, 19))
	knock(Vector3(57, 0, 20))
	walker(Vector3(60.5, 0.1, 19))
	await get_tree().physics_frame


## Burning fuel: what a car leaves, and a trail.
func fuel() -> void:
	see(Vector3(49, 2.4, 12), Vector3(54, 0.6, 6))
	FirePatch.start(Vector3(52.0, 0.5, 7.0), 2.2, 60.0)
	for i in 5:
		FirePatch.start(Vector3(55.0 + i * 0.4, 0.5, 9.0 - i * 2.4), 1.3, 60.0)
	walker(Vector3(56, 0.1, 9.4), 300.0)
	await get_tree().physics_frame


## A burning Paver drives down the street.
func paver_fire() -> void:
	see(Vector3(43, 3.4, 12), Vector3(52, 1.2, 20))
	var p := Game.spawn(&"paver", Vector3(51, 0.1, 26), Vector3.ZERO) as Paver
	p.begin_nothing()
	var goal := Node3D.new()
	goal.position = Vector3(51, 0, -40)
	add_child(goal)
	p.set_target(goal)
	for i in 30:
		await get_tree().physics_frame
	p.react.burn(30.0)
	for i in 230:
		await get_tree().physics_frame


## A cable round its roller.
func paver_cable() -> void:
	see(Vector3(47.5, 1.9, 8), Vector3(53, 1.2, 13))
	var p := Game.spawn(&"paver", Vector3(54, 0.1, 19), Vector3.ZERO) as Paver
	p.begin_nothing()
	for i in 30:
		await get_tree().physics_frame
	var w := (p.react as PaverReact).winder
	for k in 2:
		var l := w._laps(p.part(&"drum"), Paver.DRUM_R, -0.7 + k * 1.5)
		l.multimesh.visible_instance_count = 14 - k * 8


## Flashes of current, in the sun and in the shade.
func arcs() -> void:
	see(Vector3(49, 2.4, 14), Vector3(54, 1.8, 6))
	for i in 5:
		Arc.between(Vector3(50.5 + i, 0.4, 9.0 - i * 2.4), Vector3(52.0 + i, 1.0 + i * 0.7, 8.0 - i * 2.4))
	await get_tree().physics_frame
