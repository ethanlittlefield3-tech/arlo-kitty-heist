extends TestCase
## Cutting the city's pieces into chunks takes seconds. That happens once: what is cut stays on the
## disk, and the next start reads it. A start that reads has to end up with the very same pieces,
## and whatever would be cut differently now has to be cut anew.

const FOLDER := "user://test_pieces"

func run() -> void:
	WreckShelf.folder = "%s_%d" % [FOLDER, OS.get_process_id()]
	WreckShelf.open()
	CityPlans.all()
	_twice()
	_changed()
	_damaged()
	_nowhere()
	_told_once()
	await _over_pictures()
	_clear()
	WreckShelf.folder = WreckShelf.FOLDER

## A piece of the kit as a new start of the game has it: its points read, nothing cut yet.
func new_start(id: StringName) -> WreckPiece:
	var p := CityKit.piece(id)
	if p.mesh.has_meta(&"surfaces"):
		p.mesh.remove_meta(&"surfaces")
	var w := WreckPiece.from_kit(p)
	w.read()
	return w

## All there is to know about a cut piece, as bytes.
func whole(w: WreckPiece) -> PackedByteArray:
	return var_to_bytes([w.n, w.mid, w.half, w.share, w.near, w.hulls, w._out])

## One piece that breaks for each stuff the kit has.
func some() -> Array[StringName]:
	var out: Array[StringName] = []
	var had := {}
	for p: CityPiece in CityKit.all():
		if p.cut != Vector3i.ONE and not had.has(p.stuff):
			had[p.stuff] = true
			out.append(p.id)
	return out

func _twice() -> void:
	var first := true
	var second := true
	var equal := true
	var typed := true
	var ids := some()
	for id in ids:
		var a := new_start(id)
		a.make()
		var b := new_start(id)
		b.make()
		var by_hand := new_start(id)
		by_hand.cut_up()
		first = first and not a.kept and a.n > 1
		second = second and b.kept
		equal = equal and whole(a) == whole(by_hand) and whole(b) == whole(by_hand)
		b.finish()
		typed = typed and b.ready and b.hull_rid.size() == b.n and b.chunk_mesh.get_surface_count() > 0
	check(ids.size() >= 4 and first, "the first start cuts a piece (%s)" % ", ".join(ids))
	check(second, "the next start takes it from the disk")
	check(equal, "a piece from the disk is the one that was cut, to the last corner")
	check(typed, "a piece from the disk gets its shapes and its drawing like any other")

func _changed() -> void:
	var id := some()[0]
	new_start(id).make()
	var w := new_start(id)
	var v: PackedVector3Array = (w._surf[0] as Array)[Mesh.ARRAY_VERTEX]
	v[0] += Vector3(0.01, 0, 0)
	w._surf[0] = (w._surf[0] as Array).duplicate()
	w._surf[0][Mesh.ARRAY_VERTEX] = v
	w.make()
	check(not w.kept, "a piece whose mesh has changed is cut anew")
	w = new_start(id)
	w.make()
	check(not w.kept, "one file a piece: the changed one took the place of the old one")
	w = new_start(id)
	w.box_size[0] *= 1.01
	w.make()
	check(not w.kept, "a piece whose boxes have changed is cut anew")
	new_start(id).make()
	w = new_start(id)
	w.cut += Vector3i(1, 0, 0)
	w.make()
	check(not w.kept, "a piece that is to break into more chunks is cut anew")
	new_start(id).make()
	w = new_start(id)
	w.stuff = &"wood" if w.stuff != &"wood" else &"brick"
	w.make()
	check(not w.kept, "a piece made of something else is cut anew")
	new_start(id).make()
	var was := WreckShelf.cutter
	WreckShelf.cutter = was + 1
	w = new_start(id)
	w.make()
	check(was != 0 and not w.kept, "a new version of the cutter cuts everything anew")
	WreckShelf.cutter = was
	for path in WreckShelf.CUTTERS:
		check(WreckShelf.text_of(path) != 0, "the shelf knows the cutter by its text: %s" % path)

func _damaged() -> void:
	var id := some()[0]
	var right := new_start(id)
	right.make()
	var path := WreckShelf.path_of(id)
	var good := FileAccess.get_file_as_bytes(path)
	check(good.size() > 100, "a cut piece is a file (%d bytes)" % good.size())
	var cases := {}
	cases["cut short"] = good.slice(0, good.size() / 2)
	cases["empty"] = PackedByteArray()
	var bad := good.duplicate()
	bad[good.size() / 2] ^= 0x55
	cases["with one wrong byte"] = bad
	var junk := PackedByteArray()
	junk.resize(5000)
	junk.fill(7)
	cases["full of something else"] = junk
	for what: String in cases:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(cases[what])
		f.close()
		var w := new_start(id)
		w.make()
		var again := new_start(id)
		again.make()
		check(not w.kept and whole(w) == whole(right) and again.kept, "a file that is %s is not used, and the piece is cut and written again" % what)

func _nowhere() -> void:
	var had := WreckShelf.folder
	WreckShelf.folder = "res://core/warm.gd/not_a_folder"
	WreckShelf.open()
	var id := some()[0]
	var w := new_start(id)
	w.make()
	var b := new_start(id)
	b.make()
	check(w.n > 1 and not w.kept and not b.kept and not b._out.is_empty(), "where nothing can be written, the game cuts at every start")
	WreckShelf.folder = had

func _told_once() -> void:
	var corners := 0
	var points := 0
	for id in some():
		var w := new_start(id)
		w.make()
		for a: Array in w._out:
			if a[Mesh.ARRAY_INDEX] == null:
				continue
			corners += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			points += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(points > 0 and points < corners * 0.85, "corners that triangles share are kept and drawn once (%d for %d)" % [points, corners])

func _over_pictures() -> void:
	var y := yard(false)
	Game.arena = y
	for plan in CityPlans.all():
		if plan.id != &"crane" and plan.id not in BigThings.MINE:
			Breakable.build(plan, y)
	var pictures := 0
	var from := Time.get_ticks_msec()
	while Wreck.fresh and Time.get_ticks_msec() - from < 60000:
		await get_tree().process_frame
		pictures += 1
	var ready_ := true
	for k: WreckPiece in Wreck._pieces.values():
		ready_ = ready_ and k.ready and (k.n == 1 or Wreck._cut_sets.has(k))
	check(ready_, "after a while every piece of the city is ready for the first hit (%d)" % Wreck._pieces.size())
	check(pictures > 5, "pictures go on being drawn while the pieces get ready (%d)" % pictures)
	y.queue_free()

func _clear() -> void:
	for f in DirAccess.get_files_at(WreckShelf.folder):
		DirAccess.remove_absolute(WreckShelf.folder.path_join(f))
	DirAccess.remove_absolute(WreckShelf.folder)
