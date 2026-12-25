extends GadgetReal
## The hook on the city's own walls and cars: what the sign in the middle says is what happens.

func run() -> void:
	await _sound_wall()
	await _cracked_wall()
	await _feet()
	await all_done()

## The first whole wall of a storey, as seen from the street in front of it.
func _wall_of(b: Breakable, storey: int) -> int:
	for p in b.count:
		if b.role[p] == Breakable.WALL and b.level[p] == storey and b.box[p].size.x > 3.0 and b.state[p] == Breakable.WHOLE:
			var c := b.box[p].get_center()
			var hit := Phys.ray(exo, c + Vector3(0, 0, 12), c, Layers.WORLD)
			if not hit.is_empty() and hit.position.distance_to(c) < 1.5:
				return p
	return -1

func _face(b: Breakable, storey: int) -> Vector3:
	var p := _wall_of(b, storey)
	check(p >= 0, "the garage has a sound wall on storey %d" % storey)
	var c := b.box[p].get_center()
	exo.global_position = Vector3(c.x, 0.05, c.z + 11.0)
	exo.velocity = Vector3.ZERO
	await ticks(20)
	look(c)
	await ticks(8)
	return c

func _sound_wall() -> void:
	await start(Vector3(53.7, 0, -60.5))
	var b := house(&"garage")
	await ticks(20)
	var c: Vector3 = await _face(b, 2)
	check(exo.hands.mark.hook == &"go", "from the street, a sound wall up there: the ring says that the hook gets you to it")
	var from := exo.global_position.distance_to(c)
	press(&"grapple")
	await ticks(75)
	check(not belt.haul.is_active(), "and nothing comes off the wall")
	check(exo.global_position.distance_to(c) < from - 4.0, "it pulls the suit up (%.1f m, then %.1f m)" % [from, exo.global_position.distance_to(c)])
	press(&"grapple", false)
	await ticks(10)

func _cracked_wall() -> void:
	await start(Vector3(53.7, 0, -60.5))
	var b := house(&"garage")
	await ticks(20)
	var c: Vector3 = await _face(b, 1)
	var hit := exo.aim()
	Hit.deal(hit.collider, Hit.make(Hit.PILE, 45.0, hit.position, Vector3.FORWARD, exo))
	await ticks(20)
	look(c)
	await ticks(8)
	check(exo.hands.mark.hook == &"bring", "a wall that has cracks: the corners say that a piece of it comes to you (%s)" % exo.hands.mark.hook)
	press(&"grapple")
	await ticks(60)
	check(belt.haul.is_active(), "and a piece of it hangs on the hook")
	press(&"grapple", false)
	await ticks(20)

## The pull of what hangs overhead is less than the suit's own weight: the feet stay down.
func _feet() -> void:
	await start(Vector3(0, 0, 4))
	var c := car(Vector3(2, 0, -8), 0.2)
	await ticks(10)
	look(c.global_position + Vector3.UP * 0.6)
	press(&"grapple")
	await ticks(50)
	look(exo.eye.eye_now() + Vector3(0.0, 9.0, -6.0))
	var off := 0
	for i in 90:
		await ticks(1)
		off += int(not exo.on_foot)
	check(belt.haul.is_active(), "a car hangs over your head")
	check(off == 0, "and your feet stay on the ground (%d of 90 ticks in the air)" % off)
	press(&"grapple", false)
	await ticks(10)
