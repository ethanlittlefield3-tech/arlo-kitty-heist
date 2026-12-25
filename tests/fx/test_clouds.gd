extends TestCase
## The big clouds of a falling house, and the dust that stays when they are gone.

const Banks := preload("res://fx/banks.gd")
const DustMap := preload("res://fx/dust_map.gd")

func run() -> void:
	await yard()
	var b := Banks.new()
	add_child(b)
	b.add(Vector3.ZERO, 12.0, 6.0, 0.2, 5.0)
	b.add(Vector3(4, 0, 0), 12.0, 6.0, 0.2, 5.0)
	check(b.all.size() == 1 and b.all[0].to_wide > 12.0, "What falls into a cloud that is there makes it bigger and not a second one")
	b.add(Vector3(60, 0, 0), 12.0, 6.0, 0.2, 5.0)
	check(b.all.size() == 2, "What falls somewhere else is a cloud of its own")
	b.add(Vector3.ZERO, 8.0, 4.0, 0.2, 5.0, Vector3(12, 0, 0))
	b.add(Vector3.ZERO, 8.0, 4.0, 0.2, 5.0, Vector3(-12, 0, 0))
	check(b.all.size() == 4, "Two that run off in different directions do not become one")
	for i in 60:
		b.run(1.0 / 60.0)
	check(b.all[2].at.x > 5.0 and b.all[3].at.x < -5.0, "and they run (%.1f m and %.1f m in a second)" % [b.all[2].at.x, b.all[3].at.x])
	check(b.out_of(Vector3(6, 0, 0)).x > 0.9 and b.out_of(Vector3(0, 0, 200)) == Vector3.ZERO, "Inside a fall every window knows which way is out; far from it there is no such way")
	for i in 60:
		b.add(Vector3(i * 40.0, 0, 0), 10.0, 5.0, 0.2, 5.0)
	check(b.all.size() <= Banks.MOST, "There are never more than the card draws in one go")
	var heavy := 0.0
	for c in b.all:
		heavy = maxf(heavy, maxf(c.to_wide / Banks.WIDEST, maxf(c.to_tall / Banks.TALLEST, c.most / Banks.THICKEST)))
	for i in 400:
		b.add(Vector3(randf() * 5.0, 0, 0), 30.0, 16.0, 0.3, 5.0)
	for c in b.all:
		heavy = maxf(heavy, maxf(c.to_wide / Banks.WIDEST, maxf(c.to_tall / Banks.TALLEST, c.most / Banks.THICKEST)))
	check(heavy <= 1.0, "However much falls into it, a cloud stays within its bounds")
	b.clear()
	b.add(Vector3.ZERO, 22.0, 10.0, 0.28, 12.0)
	for i in 16:
		b.add(Vector3.ZERO, 11.0, 6.0, 0.18, 8.0, Vector3(14, 0, 0).rotated(Vector3.UP, i * 1.3))
	for i in 12:
		b.add(Vector3(40 + i * 30.0, 0, 0), 9.0, 4.0, 0.17, 4.0)
	check(b.all.any(func(c: RefCounted) -> bool: return c.to_wide >= 22.0), "A falling tower keeps its great cloud from the first moment, whatever else breaks round it")
	b.run(0.1)
	b.clear()
	b.add(Vector3.ZERO, 9.0, 4.0, 0.17, 4.0)
	b.add(Vector3(6, 0, 0), 22.0, 10.0, 0.28, 12.0)
	check(b.all.size() == 1 and b.all[0].to_wide >= 22.0 and b.all[0].to_tall >= 10.0, "Something great that falls into a little dust is as great as anywhere else")
	for i in 60 * 13:
		b.run(1.0 / 60.0)
	check(b.all.is_empty() and not b.visible, "Then the air clears by itself and costs nothing any more")
	b.queue_free()

	var d := DustMap.new()
	add_child(d)
	d.fall(Vector3(10, 0, -20), 10.0, 0.6)
	check(_dust(d, 10, -20) < 0.05, "Dust does not lie there at once")
	for i in 60 * 5:
		d._process(1.0 / 60.0)
	var here := _dust(d, 10, -20)
	check(here > 0.45, "it settles within a few seconds (%.2f)" % here)
	check(_dust(d, 60, -20) == 0.0 and _dust(d, 10, 40) == 0.0, "and only where something fell")
	for i in 200:
		d.fall(Vector3(randf_range(-160, 160), 0, randf_range(-160, 160)), 20.0, 1.0)
	for i in 60:
		d._process(1.0 / 60.0)
	check(d._falls.size() <= DustMap.MOST, "A whole block may come down, also beyond its edge")
	d.clear()
	check(_dust(d, 10, -20) == 0.0, "A new start is a clean street")
	d.queue_free()

func _dust(d: DustMap, x: float, z: float) -> float:
	return d.image.get_pixel(int(x + 128.0), int(z + 128.0)).a
