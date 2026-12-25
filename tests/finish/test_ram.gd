extends FinishCase
## A chimney is longer than he is tall. He takes it at the height of his chest, carries it under
## his arm like a ram, and throws it like a spear.

const LONG := 6.0
const THICK := 0.62

func run() -> void:
	await carried()
	await across()
	await like_a_spear()
	await at_the_chest()

## A length of pipe on end in front of him, and his left hand on it.
func in_hand() -> RigidBody3D:
	await start(Vector3(0, 0, 6))
	var b := RigidBody3D.new()
	b.mass = 900.0
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = THICK
	s.height = LONG
	c.shape = s
	b.add_child(c)
	b.position = Vector3(0, LONG * 0.5, 4.2)
	place.add_child(b)
	moves.take(b, Transform3D(Basis.IDENTITY, Vector3(0, -1.2, THICK)), &"chimney")
	return b

## The two ends of it, seen from the eye: x right, y up, -z ahead. The one further ahead first.
func ends(b: RigidBody3D) -> Array[Vector3]:
	var cam := exo.cam.global_transform.affine_inverse()
	var up := b.global_transform * Vector3(0, LONG * 0.5, 0)
	var down := b.global_transform * Vector3(0, -LONG * 0.5, 0)
	var out: Array[Vector3] = [cam * up, cam * down]
	if out[0].z > out[1].z:
		out.reverse()
	return out

func carried() -> void:
	var b := await in_hand()
	await ticks(60)
	var e := ends(b)
	var way := (e[0] - e[1]).normalized()
	check(way.angle_to(Vector3.FORWARD) < deg_to_rad(16), "A chimney lies along his arm and points ahead (%.0f degrees off)" % rad_to_deg(way.angle_to(Vector3.FORWARD)))
	check(e[1].z > 0.2 and e[0].z < -1.8, "One end is behind him, the other in front (%.1f, %.1f)" % [e[1].z, e[0].z])
	# How high its upper side comes in the picture, at any place along it that he can see.
	var highest := -90.0
	for i in 21:
		var p := e[1].lerp(e[0], i / 20.0) + Vector3.UP * THICK
		if p.z < -0.7:
			highest = maxf(highest, rad_to_deg(atan2(p.y, -p.z)))
	check(highest < -5.0, "He sees over it (its top is %.0f degrees under the crosshair)" % -highest)

func across() -> void:
	var b := await in_hand()
	want.plate = true
	await ticks(60)
	var e := ends(b)
	var way := (e[0] - e[1]).normalized()
	check(absf(way.x) > 0.5, "Guard held: it swings across, in front of him")
	var mid := e[1] + way * (-e[1].x / way.x)
	check(mid.z < -1.2 and mid.z > -3.5 and mid.y < -0.4, "a step ahead, and low enough to look over (%.1f, %.1f)" % [mid.y, mid.z])
	exo.hull = 100.0
	var f := exo.eye.forward()
	exo.take_hit(Hit.make(Hit.SHOT, 30.0, exo.chest() + f, -f))
	check(exo.hull == 100.0, "and stops what comes from the front")
	want.plate = false

func like_a_spear() -> void:
	var b := await in_hand()
	await ticks(40)
	var foe := brute(Vector3(0, 0, -18))
	await ticks(6)
	look_at_point(foe.center())
	await ticks(3)
	var hits: Array[Hit] = []
	foe.hurt_taken.connect(func(h: Hit) -> void: hits.append(h))
	await click()
	await until(func() -> bool: return moves.holding() == null, 30)
	var worst := 0.0
	while hits.is_empty() and worst < 90.0 and b.linear_velocity.length() > 20.0:
		worst = maxf(worst, rad_to_deg(acos(clampf(absf(b.global_basis.y.normalized().dot(b.linear_velocity.normalized())), 0.0, 1.0))))
		await ticks(1)
	await ticks(3)
	check(worst < 12.0, "Thrown it flies like a spear (%.0f degrees off its way at the most)" % worst)
	check(hits.size() > 0 and hits[0].via == b, "and hits what he looks at")

func at_the_chest() -> void:
	await start(Vector3(0, 0, 40))
	var r := (load("res://robots/landlord/landlord.tscn") as PackedScene).instantiate() as Landlord
	place.add_child(r)
	r._rest = 9999.0
	await ticks(5)
	r.kneel()
	await until(func() -> bool: return r.core.global_position.y < Landlord.KNELT + 0.3, 240)
	var c := r.chimneys[1]
	c.hp = c.max_hp * 0.4
	exo.global_position = r.core.global_transform * Vector3(3.4, 1.15, 3.2)
	exo.velocity = Vector3.ZERO
	await ticks(4)
	look_at_point(c.global_transform * Vector3(0, 1.6, 0))
	await ticks(3)
	await guard()
	var high := INF
	var low := -INF
	var near := INF
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	while moves.state == RipMoves.Is.PULL:
		var at := exo.cam.global_transform.affine_inverse() * exo.palm_l.global_position
		high = minf(high, at.y)
		low = maxf(low, at.y)
		var tip := exo.cam.global_transform.affine_inverse() * exo.hand_r.global_position
		near = minf(near, -tip.z)
		await ticks(1)
	check(high > -1.0 and low < 0.1, "He takes the Landlord's chimney at the height of his chest (%.2f to %.2f m from the eye)" % [high, low])
	check(near > 0.5, "His right arm keeps out of his face (%.2f m ahead)" % near)
	check(moves.holding() == c, "and it is off")
