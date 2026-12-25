extends HandsCase
## The Landlord with the real buttons: getting up on it, and what happens to somebody who pulls at
## its columns from up there.
var boss: Landlord

func run() -> void:
	await _over_an_edge()
	await _up_on_it()
	await _a_column()

func _over_an_edge() -> void:
	await start()
	var top := 11.0
	box(Vector3(0, top * 0.5, -40), Vector3(24, top, 12))
	var ways: Array[Vector2] = [Vector2(28, 0.3), Vector2(28, 1.6), Vector2(28, 3.0), Vector2(9, 0.3), Vector2(9, 1.6), Vector2(9, 3.0)]
	for w in ways:
		var t: int = await _hold_the_hook(Vector3(0, 0.05, -34 + w.x), Vector3(0, top - w.y, -34), func() -> bool: return exo.global_position.y > top - 0.2)
		check(t >= 0, "Hooked %.1f m under a roof's edge from %.0f m away, the suit ends up on the roof (%.1f s)" % [w.y, w.x, t / 60.0])
	# Far under the edge it is a wall like any other.
	await _hold_the_hook(Vector3(0, 0.05, -14), Vector3(0, top - 5.0, -34), func() -> bool: return exo.global_position.y > top - 0.2)
	check(exo.global_position.y < top - 5.0, "Hooked 5 m under it, the suit hangs at the hook")
	# Looking past the hook is a swing, and an edge over the hook changes nothing about that.
	var fast: Array[float] = []
	for h: float in [top - 5.0, top - 2.0]:
		exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -14)))
		exo.velocity = Vector3.ZERO
		await ticks(12)
		aim_at(Vector3(0, h, -34))
		await ticks(4)
		down(&"grapple")
		await ticks(20)
		aim_at(exo.eye.eye_now() + Vector3(10, 0.5, 1))
		var most := 0.0
		for i in 40:
			await ticks(1)
			if i > 12:
				most = maxf(most, exo.velocity.length())
		fast.append(most)
		up(&"grapple")
		await ticks(60)
	check(absf(fast[0] - fast[1]) < 4.0, "In a swing the edge does not pull (%.1f and %.1f m/s)" % [fast[0], fast[1]])

## Holds the hook and nothing else until `there` says yes: ticks, or -1.
func _hold_the_hook(from: Vector3, at: Vector3, there: Callable) -> int:
	exo.put(Transform3D(Basis.IDENTITY, from))
	exo.velocity = Vector3.ZERO
	exo.hands.reset()
	await ticks(12)
	aim_at(at)
	await ticks(4)
	down(&"grapple")
	var out := -1
	for i in 150:
		await ticks(1)
		if exo.on_foot and there.call():
			out = i
			break
	up(&"grapple")
	await ticks(6)
	return out

func _boss() -> void:
	await start(Vector3(0, 0, -30))
	boss = Game.spawn(&"landlord", Vector3.ZERO) as Landlord
	await ticks(60)
	_calm()

## It stands there and does nothing.
func _calm() -> void:
	boss._rest = 9999.0
	boss._next_act = -1
	boss.target = null
	boss._want = Vector3.ZERO

func _up_on_it() -> void:
	await _boss()
	var half := Landlord.DECK * 0.5
	var ways := {"its front": Vector3(0, 0, -1), "its side": Vector3(1, 0, 0), "its back": Vector3(0, 0, 1)}
	for side: String in ways:
		var way: Vector3 = ways[side]
		for h: float in [-0.8, 0.8]:
			_calm()
			var face := Vector3(way.x * half.x, h, way.z * half.z) + Vector3(way.z, 0, way.x).abs() * 0.8
			var from := boss.core.global_transform * (face + way * 16.0)
			from.y = 0.05
			var t: int = await _hold_the_hook(from, boss.core.global_transform * face, func() -> bool: return boss.has_aboard(exo) and exo.global_position.y > boss.core.global_position.y)
			check(t >= 0, "The hook alone brings the suit up on the Landlord's back over %s, aimed %s (%.1f s)" % [side, "high" if h > 0.0 else "low", t / 60.0])

func _a_column() -> void:
	await _boss()
	var s := boss.supports[1]
	exo.put(Transform3D(Basis.IDENTITY, boss.core.global_transform * Vector3(0.6, 1.2, -4.6)))
	await ticks(20)
	var mid := func() -> Vector3: return s.global_transform * s.center_of_mass
	aim_at(mid.call())
	await ticks(6)
	check(exo.hands.mark.hook == &"bring", "At one of its columns the sign says that it comes")
	down(&"grapple")
	down(&"move_back")
	var from := boss.core.global_position
	var fast := 0.0
	var out := 0.0
	var t := 0
	while not s.loose and t < 240:
		await ticks(1)
		_calm()
		fast = maxf(fast, boss.core.linear_velocity.slide(Vector3.UP).length())
		if not s.loose:
			out = maxf(out, s.global_position.distance_to(s.goal.origin))
		t += 1
	check(s.loose and t > 30, "Pulled at from its back, a column comes out, but not at once (%.1f s)" % (t / 60.0))
	check(fast < 1.5 and boss.core.global_position.distance_to(from) < 3.0, "The Landlord is not dragged along by that (%.1f m/s)" % fast)
	check(out < 1.0, "Until it is out, a column stays in its seat (%.2f m)" % out)
	fast = 0.0
	for i in 60:
		await ticks(1)
		if is_instance_valid(s):
			fast = maxf(fast, (s.linear_velocity - exo.velocity).length())
	check(fast < 45.0, "Then it is yanked in and stops in front of him (%.0f m/s at most)" % fast)
	check(exo.belt.haul.is_active() and exo.hands.mark.right == Hands.THROW, "and a click throws it")
	up(&"move_back")
	up(&"grapple")
	await ticks(4)
