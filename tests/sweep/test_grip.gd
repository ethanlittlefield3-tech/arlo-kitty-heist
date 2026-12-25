extends TestCase
## A hook or cable on a part that breaks off goes with that part.

func _first_shape_of(b: BigBody, p: BigPart) -> int:
	var n := 0
	for id in b.get_shape_owners():
		n += b.shape_owner_get_shape_count(id)
	for i in n:
		if b._part_of_shape(i) == p:
			return i
	return -1

func _try(b: BigBody, p: BigPart, what: String) -> void:
	var idx := _first_shape_of(b, p)
	var at := b.global_transform * (p.xf * p.middle())
	var g := Grip.on(b, at, Vector3.UP, idx)
	var before := g.alive()
	var h := Hit.make(Hit.PILE, 99999.0, at, Vector3.DOWN)
	h.shape = idx
	b.take_hit(h)
	await ticks(3)
	var still_in := is_instance_valid(b) and b.parts.has(p)
	check(still_in or not g.alive(), "%s: a grip on a part that broke off is no longer alive, so the cable goes with the piece" % what)

func run() -> void:
	var y := yard()
	await ticks(10)
	# A steel wagon as the train makes it, standing: frame + 4 coils.
	var w := BigBody.make(TrainLook.parts(&"steel"), true, &"train", &"steel")
	w.position = Vector3(20, 0.2, 0)
	y.add_child(w)
	await ticks(5)
	await _try(w, w.parts[2], "Steel wagon, second coil of four")
	# The same, loose on the ground (a derailed one).
	var w2 := BigBody.make(TrainLook.parts(&"boxes"), false, &"train", &"boxes")
	w2.position = Vector3(40, 0.3, 0)
	y.add_child(w2)
	await ticks(60)
	await _try(w2, w2.parts[1], "Derailed box wagon, first container of two")
	# The crane's mast: a section in the middle.
	var crane := BigThings.make(CityPlans.get_plan(&"crane"), y) as BigCrane
	await ticks(20)
	var top := crane.top
	var jib: BigPart = null
	for p in top.parts:
		if not p.box_xf.is_empty() and p != top.parts[-1] and p.tag != &"cab" and _first_shape_of(top, p) >= 0:
			jib = p
	if jib:
		await _try(top, jib, "Crane top, part '%s'" % jib.tag)
