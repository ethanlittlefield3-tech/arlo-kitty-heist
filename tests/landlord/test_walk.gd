extends TestCase
## The Landlord on its feet.

func run() -> void:
	var y := yard()
	var exo: Node3D = y.exo
	exo.global_position = Vector3(0, 0, -60)
	var r: Landlord = Game.spawn(&"landlord", Vector3.ZERO)
	await ticks(5)
	near(r.core.global_position.y, Landlord.STAND, 0.3, "It stands at its full height")
	var top := 0.0
	for p in r.parts:
		top = maxf(top, p.global_position.y)
	var slip := 0.0
	var up := 0
	var worst_leg := 0.0
	var before: Array[Vector3] = []
	for l in r.legs:
		before.append(l.at)
	for i in 480:
		await ticks(1)
		var off := 0
		for k in 4:
			var l := r.legs[k]
			if l.state == LandlordLeg.Is.STANDS:
				if before[k].distance_to(l.at) < 0.3:
					slip = maxf(slip, before[k].distance_to(l.at))
			else:
				off += 1
			before[k] = l.at
			worst_leg = maxf(worst_leg, l.foot.global_position.distance_to(l.at + Vector3.UP * LandlordLeg.ANKLE))
		up = maxi(up, off)
	check(r.core.global_position.z < -12.0, "It walks at the player (%.1f m in 8 s)" % -r.core.global_position.z)
	near(slip, 0.0, 0.05, "A foot that stands does not slide")
	check(up <= 2, "At least two feet are on the ground (%d in the air at most)" % up)
	check(worst_leg < 0.6, "Every foot is where its leg reaches (%.2f m off)" % worst_leg)
	near(r.core.global_position.y, Landlord.STAND, 1.0, "It keeps its height while it walks")
