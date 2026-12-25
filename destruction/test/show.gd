extends Node3D
## Breaks the city by a script, for pictures and for looking at how things fall.
##   godot --path . --fixed-fps 60 res://destruction/test/show.tscn -- --what=side --house=tower --dir=0,0,1 \
##         --times=0.5,1.5,3 --at=0,20,60 --look=0,10,0 --shots=/tmp/tower
## --what: side (the columns of one side of a storey), rams (blows on walls along a line),
## hit (one full blow from --from along --dir), blast, column (one), crush (a big foot walks through), nothing.
## --rows=2 how many rows of columns go. --storey=0. Between pictures nothing is drawn.

var house: Breakable
var cam: Camera3D

func _ready() -> void:
	var a: Dictionary = Game.args
	Game.arena = self
	RenderingServer.render_loop_enabled = false
	if a.has("toy"):
		var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
		y.set(&"with_exo", false)
		add_child(y)
		Breakable.build(ToyBuilding.plan(4, 3, 7), self)
	else:
		add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	await get_tree().process_frame
	Wreck.prepare()
	cam = Camera3D.new()
	cam.fov = float(a.get("fov", "65"))
	cam.far = 1200.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	for h in Wreck.houses:
		if h.plan.id == StringName(a.get("house", "tower")) or a.has("toy"):
			house = h
	for i in 10:
		await get_tree().physics_frame
	_act(str(a.get("what", "nothing")))
	var t := 0.0
	var times := str(a.get("times", "1")).split_floats(",")
	var ats := str(a.get("at", "0,20,60")).split(";")
	var looks := str(a.get("look", "0,10,0")).split(";")
	var slowest := 0.0
	for i in times.size():
		while t < times[i] - 0.001:
			var u := Time.get_ticks_usec()
			await get_tree().physics_frame
			slowest = maxf(slowest, (Time.get_ticks_usec() - u) / 1000.0)
			t += 1.0 / 60.0
		cam.global_position = _v(ats[mini(i, ats.size() - 1)])
		cam.look_at(_v(looks[mini(i, looks.size() - 1)]))
		print("t %.2f: loose %d, awake %d, slowest tick %.1f ms, cut pieces %d, biggest %s" % [t, Wreck.live.size(), Wreck._awake, slowest, _cut_pieces(), _biggest()])
		slowest = 0.0
		if a.has("awake"):
			_list_awake()
		if a.has("shots"):
			RenderingServer.render_loop_enabled = true
			for k in 3:
				await get_tree().process_frame
				t += 1.0 / 60.0
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%02d.jpg" % [a.shots, i], 0.9)
			_card()
			RenderingServer.render_loop_enabled = false
	get_tree().quit()

## What still moves, heaviest first: for finding out why a heap does not come to rest.
func _list_awake() -> void:
	var l := Wreck.moving.duplicate()
	l.sort_custom(func(x: Debris, z: Debris) -> bool: return x.kg > z.kg)
	for d: Debris in l.slice(0, 40):
		var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
		var with := {}
		for i in st.get_contact_count():
			var o := st.get_contact_collider_object(i)
			with[("%.0ft" % ((o as Debris).kg / 1000.0) + ("s" if (o as Debris).sleeping else "")) if o is Debris else str(o).left(12)] = true
		print("   %7.0f kg, %d parts %d bits, y %.1f, v %.2f w %.2f, quiet %.2f, %s" % [d.kg, d.parts.size(), d.bits.size(), d.global_position.y, d.linear_velocity.length(), d.angular_velocity.length(), d.quiet, with.keys()])

## What the card draws: the picture itself, and the sun's shadows.
func _card() -> void:
	var vp := get_viewport().get_viewport_rid()
	var n := []
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		n.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		n.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6)
	var used := 0
	for s: Wreck.CutSet in Wreck._cut_sets.values():
		used += 1 if s.used > s.spare.size() else 0
	print("   card: %d draws %.2f M triangles, shadows %d draws %.2f M, %d of %d cut sets in use" % (n + [used, Wreck._cut_sets.size()]))

func _biggest() -> String:
	var b: Debris = null
	for d in Wreck.live:
		if b == null or d.kg > b.kg:
			b = d
	return "%d parts %.0f t at %s leans %d%s" % [b.count(), b.kg / 1000.0, b.global_position.round(), rad_to_deg(b.lean()), " topple" if b.topple else (" settled" if b.settled else "")] if b else "-"

func _cut_pieces() -> int:
	var n := 0
	for h in Wreck.houses:
		n += h.bits.size()
	return n

func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])

func _act(what: String) -> void:
	var a: Dictionary = Game.args
	var dir := _v(str(a.get("dir", "0,0,1"))).normalized()
	match what:
		"side":
			knock_side(house, dir, int(a.get("rows", "1")), int(a.get("storey", "0")))
		"column":
			var c := outer_columns(house, dir, 1, int(a.get("storey", "0")))
			_kill(house, c[c.size() / 2])
		"rams":
			var from := _v(str(a.get("from", "0,2,40")))
			for i in int(a.get("n", "6")):
				var r := Phys.ray(self, from, from + dir * 60.0, Layers.WORLD)
				if not r.is_empty():
					var h := Hit.make(Hit.PILE, float(a.get("amount", "140")), r.position, dir)
					h.shape = r.shape
					Hit.deal(r.collider, h)
				from += _v(str(a.get("step", "2,0,0")))
				for k in 12:
					await get_tree().physics_frame
		"hit":
			# One blow of the piledriver at full power, as the exo gives it.
			var from := _v(str(a.get("from", "0,2,40")))
			var r := Phys.ray(self, from, from + dir * 60.0, Layers.WORLD)
			if not r.is_empty():
				var h := Hit.make(Hit.PILE, float(a.get("amount", "140")), r.position, dir)
				h.radius = float(a.get("radius", "1.5"))
				h.push = 11000.0
				h.shape = r.shape
				print("hit at %s: used %.0f points" % [(r.position as Vector3).snappedf(0.1), Hit.deal(r.collider, h)])
		"blast":
			Wreck.blast(_v(str(a.get("from", "0,4,40"))), float(a.get("radius", "6")), float(a.get("amount", "220")))
		"crush":
			var p := _v(str(a.get("from", "0,3,40")))
			for i in 200:
				Wreck.crush(AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6)), Transform3D(Basis.IDENTITY, p), 100.0, dir * 5.0)
				p += dir * 5.0 / 15.0
				for k in 4:
					await get_tree().physics_frame

## The bearing parts of a storey that stand furthest towards `dir`, `rows` rows deep.
static func outer_columns(h: Breakable, dir: Vector3, rows: int, storey: int) -> PackedInt32Array:
	var L: int = h._levels[storey]
	while not h._bear.has(L):
		L += 1
	var far := {}
	for p: int in h._bear[L]:
		if h.stands[p]:
			far[p] = snappedf(h.box[p].get_center().dot(dir), 0.5)
	var lines := far.values()
	lines.sort()
	var uniq := []
	for v: float in lines:
		if uniq.is_empty() or v - uniq[-1] > 2.0:
			uniq.append(v)
	var limit: float = uniq[maxi(uniq.size() - rows, 0)] - 0.6
	var out := PackedInt32Array()
	for p: int in far:
		if far[p] >= limit:
			out.append(p)
	return out

static func knock_side(h: Breakable, dir: Vector3, rows: int, storey: int) -> void:
	for p in outer_columns(h, dir, rows, storey):
		_kill(h, p)

static func _kill(h: Breakable, p: int) -> void:
	h.strike(h.box[p].get_center(), Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), h.kind[p].hp * 1.6, 1.7, h.storey_of[h.level[p]], p)
