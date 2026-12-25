extends TestCase
## What the camera and the sun are told about broken pieces. A piece outside the box its drawing was
## given is simply not in the picture, so the boxes have to be right at every moment of a fall.

var y: Node3D
var b: Breakable

func column(x: int, z: int) -> Vector3:
	return Vector3(-9.75 + x * 6.5, 2.0, -9.75 + z * 6.5)

func knock_out(x: int, z: int) -> void:
	for p in b.count:
		if b.role[p] == Breakable.COLUMN and b.level[p] == 0 and b.box[p].has_point(column(x, z)):
			b.strike(column(x, z), Vector3(0, 0, 1), 400.0, 1.6, b.storey_of[0], p)

## The loose pieces that lie outside the box of what draws them, as text.
func outside() -> PackedStringArray:
	var bad := PackedStringArray()
	for d in Wreck.live:
		if d.house != b:
			continue
		var m := d.at_rest()
		for p in d.parts:
			var i := b._mm_of[p]
			if i >= 0 and not b._mi[i].custom_aabb.grow(0.1).encloses(m * b.box[p]):
				bad.append("part %d at %s" % [p, m * b.middle[p]])
		for e in d.bits:
			var s: Object = Wreck._cut_sets[b.kind[e >> 6]]
			if not (s.node.custom_aabb as AABB).grow(0.1).encloses(m * b._chunk_box(e >> 6, e & 63)):
				bad.append("chunk %d of %d at %s" % [e & 63, e >> 6, m * b._chunk_box(e >> 6, e & 63).get_center()])
	return bad

func run() -> void:
	y = yard(false)
	Game.arena = y
	b = Breakable.build(ToyBuilding.plan(3, 3, 6), y)
	Wreck.prepare()
	await ticks(10)
	for x in 4:
		knock_out(x, 0)
	var bad := PackedStringArray()
	var most := 0
	for i in 60 * 16:
		await get_tree().process_frame
		most = maxi(most, Wreck.live.size())
		if i % 5 == 0 and bad.is_empty():
			bad = outside()
	print("most loose pieces %d, outside their box: %d %s" % [most, bad.size(), bad.slice(0, 4)])
	check(most > 60 and bad.is_empty(), "while a building falls, no piece of it leaves the box it is drawn in")

	var cut := 0
	var off := 0
	for p: int in b.bits:
		var t: Breakable.Bits = b.bits[p]
		var k := b.kind[p]
		for c in k.n:
			var i := t.base + c
			var buf := Wreck._shade._blocks[i / ChunkShade.BLOCK].buf
			var o := (i % ChunkShade.BLOCK) * 16
			cut += 1
			if not Vector3(buf[o + 3], buf[o + 7], buf[o + 11]).is_equal_approx(b.rest[p] * k.mid[c]) or int(buf[o + 12]) != i:
				off += 1
	print("%d chunks, %d with a wrong shadow box" % [cut, off])
	check(cut > 200 and off == 0, "every chunk of a broken piece throws the shadow of a box in its place")

	var flew: Array[int] = []
	for q in [0, 2]:
		Wreck.quality = q
		var room := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
		room.name = "for_%d" % q
		Wreck.prepare()
		await ticks(3)
		for x in 3:
			for l in 4:
				Wreck.blast(room.global_position + Vector3(-7.0 + x * 6.5, 2.0 + l * 4.6, -10.0), 5.0, 400.0, 6.0)
				await ticks(1)
		flew.append(Wreck._awake)
		check(Wreck.live.size() <= Wreck.room + 12, "on %s no more pieces lie about than it allows" % ["Low", "Medium", "High"][q])
		room.queue_free()
		await ticks(4)
	Wreck.quality = 1
	print("pieces in the air on Low and High: ", flew)
	check(flew[0] < flew[1], "on Low fewer pieces are in the air than on High")
