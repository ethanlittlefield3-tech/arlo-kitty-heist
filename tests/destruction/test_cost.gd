extends TestCase
## What must never happen while somebody plays, because it stops the picture.

const FOLDER := "res://destruction/"
## Each of these makes the game wait until the graphics card has finished every picture on its way.
const WAITS := ["set_instance_transform(", "set_instance_color(", "set_instance_custom_data(",
		"get_instance_transform(", "get_instance_custom_data(", "get_instance_color("]

func run() -> void:
	var bad := PackedStringArray()
	for f in DirAccess.get_files_at(FOLDER):
		if not f.ends_with(".gd"):
			continue
		var n := 0
		for line in FileAccess.get_file_as_string(FOLDER + f).split("\n"):
			n += 1
			if not line.strip_edges().begins_with("#"):
				for w: String in WAITS:
					if line.contains(w):
						bad.append("%s:%d %s" % [f, n, w])
	if not bad.is_empty():
		print(bad)
	check(bad.is_empty(), "no piece is ever read back from the graphics card")

	var y := yard(false)
	Game.arena = y
	var b := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
	Wreck.prepare()
	await ticks(5)
	var from := Vector3(-8.75, 2.0, -14.0)
	var r := Phys.ray(y, from, from + Vector3(0, 0, 4.6), Layers.AIM)
	var p: int = (r.collider as BreakBody).part_info(r.shape).part
	var h := Hit.make(Hit.PILE, 140.0, r.position, Vector3(0, 0, 1))
	h.shape = r.shape
	Hit.deal(r.collider, h)
	await get_tree().process_frame
	await get_tree().process_frame
	var o := b._at[p] * 20 + 17
	check(h.broke and b._mm[b._mm_of[p]].buffer[o] == 2.0, "a wall that breaks is gone from the picture one picture later")
	var same := true
	for m in b._mm.size():
		same = same and b._mm[m].buffer == b._mm_buf[m]
	check(same and Wreck.redraw.is_empty(), "the card has been told about every change")
