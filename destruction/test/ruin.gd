extends Node3D
## A house shot to pieces, then one more blow at a time: what a wreck costs when nothing happens,
## and what it costs to hit it again.
##   godot --headless --path . --fixed-fps 60 res://destruction/test/ruin.tscn -- --house=exchange --blows=400
## --keep hits no columns and nothing that is half gone, so the house still stands with a hole in every wall.
## --fall also takes a row of columns out first, so that most of it lies on the street.

var clock := SpeedClock.new()
var house: Breakable
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var a: Dictionary = Game.args
	Game.arena = self
	RenderingServer.render_loop_enabled = false
	rng.seed = int(a.get("seed", "5"))
	seed(5)
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	await get_tree().process_frame
	Wreck.prepare()
	add_child(clock)
	for h in Wreck.houses:
		if h.plan.id == StringName(a.get("house", "exchange")):
			house = h
	await _wait(20)
	await _rest("whole")
	if a.has("fall"):
		preload("res://destruction/test/show.gd").knock_side(house, Vector3(0, 0, 1), int(a.get("rows", "2")), 0)
		await _wait(60 * 12)
		await _rest("fallen")
	var n := int(a.get("blows", "400"))
	for i in n:
		_blow()
		if i % 4 == 3:
			await get_tree().physics_frame
	await _wait(60 * 9)
	await _rest("shot to pieces")
	if a.has("shots"):
		await _picture(str(a.shots), str(a.get("at", "40,16,24")).split_floats(","), str(a.get("look", "0,11,-24")).split_floats(","))
	await _more(int(a.get("more", "40")))
	get_tree().quit()

func _wait(ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame

## A full blow of the piledriver on something that stands: walls and floors, now and then a column.
func _blow() -> float:
	var p := -1
	for i in 200:
		p = rng.randi() % house.count
		if house.state[p] > Breakable.CUT or house.role[p] > Breakable.SLAB or house.level[p] > 4:
			continue
		if house.role[p] <= Breakable.CORE and (rng.randf() < 0.8 or Game.args.has("keep")):
			continue
		if Game.args.has("keep") and house.state[p] == Breakable.CUT and (house.bits[p] as Breakable.Bits).held < house.kind[p].n * 0.8:
			continue
		break
	var b := house.box[p]
	var at := b.position + b.size * Vector3(rng.randf(), rng.randf(), rng.randf())
	var body: Node = house.storey_of[house.level[p]]
	var h := Hit.make(Hit.PILE, 140.0, house._home() * at, Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1)).normalized())
	h.radius = 1.5
	var from := Time.get_ticks_usec()
	Hit.deal(body, h)
	return (Time.get_ticks_usec() - from) / 1000.0

func _rest(what: String) -> void:
	clock.clear()
	await _wait(60)
	var shapes := 0
	var most := 0
	for b: BreakBody in house.storeys:
		var n := PhysicsServer3D.body_get_shape_count(b.get_rid())
		shapes += n
		most = maxi(most, n)
	var cut := house.bits.size()
	var chunks := 0
	for b: Breakable.Bits in house.bits.values():
		for c in b.where:
			chunks += 1 if c == house.home_slot else 0
	var rows := 0
	var tris := 0.0
	var sets := 0
	for k: WreckPiece in Wreck._cut_sets:
		var s: Wreck.CutSet = Wreck._cut_sets[k]
		if s.used <= s.spare.size():
			continue
		sets += 1
		rows += s.used
		for i in k.chunk_mesh.get_surface_count():
			tris += s.used * k.chunk_mesh.surface_get_array_index_len(i) / 3e6
	print("REST %-15s scripts %4.1f (worst %4.1f), physics %4.1f (worst %4.1f) ms | %d parts cut, %d chunks stand, shapes %d (one storey %d) | loose %d, awake %d | cut sets %d, rows %d, %.2f M corners/3" % [
		what, _mean(clock.scripts), _most(clock.scripts), _mean(clock.physics), _most(clock.physics), cut, chunks, shapes, most, Wreck.live.size(), Wreck._awake, sets, rows, tris])

## One picture of it, and what the card had to draw for it: looking at it, and looking away.
func _picture(file: String, at: PackedFloat64Array, look: PackedFloat64Array) -> void:
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 1200.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.global_position = Vector3(at[0], at[1], at[2])
	cam.make_current()
	for away in 2:
		cam.look_at(Vector3(look[0], look[1], look[2]))
		if away == 1:
			cam.rotate_y(PI)
		for i in 40:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [file, away], 0.9)
		var n := []
		for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			n.append(RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
			n.append(RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6)
		RenderingServer.render_loop_enabled = false
		print("CARD %s: %d draws, %.2f M triangles | shadows %d draws, %.2f M" % ([["looking at it", "looking away"][away]] + n))

func _more(n: int) -> void:
	var blow := PackedFloat32Array()
	var tick := PackedFloat32Array()
	var after := PackedFloat32Array()
	var phys := PackedFloat32Array()
	for i in n:
		await _wait(8)
		clock.clear()
		blow.append(_blow())
		await _wait(8)
		tick.append(_most(clock.scripts))
		phys.append(_most(clock.physics))
		after.append(_mean(clock.scripts))
	print("BLOW %d more: the blow itself %4.1f ms (worst %4.1f) | the slowest tick after it %4.1f (worst %4.1f) | the slowest step of the physics %4.1f (worst %4.1f)" % [
		n, _mean(blow), _most(blow), _mean(tick), _most(tick), _mean(phys), _most(phys)])

func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / maxi(a.size(), 1)

func _most(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a:
		s = maxf(s, x)
	return s
