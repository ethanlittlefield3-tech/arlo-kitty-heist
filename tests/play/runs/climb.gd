extends PlayRun
## Every flight of stairs, every piece of ramp and every doorway of the block, walked without
## a jump: what looks passable has to be passable for a body of 2.4 m.

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	var jobs: Array[Dictionary] = []
	for plan in CityPlans.all():
		var ramps: Array[CityPart] = []
		for p in plan.parts:
			var id := String(p.piece)
			var xf := plan.xf * p.xf
			if id.begins_with("stairs_"):
				jobs.append({"kind": "stairs", "id": plan.id, "from": xf * Vector3(0, 0.1, 2.5), "to": xf * Vector3(0, 0, -2.6), "up": float(id.split("_")[2]) / 100.0 - 0.35})
			elif id == "ga_ramp":
				ramps.append(p)
			elif id == "tw_door" or (id.begins_with("wall_") and _door(id) >= 1.2):
				jobs.append({"kind": "door", "id": "%s %s" % [plan.id, id], "from": xf * Vector3(0, 0.1, 1.9), "to": xf * Vector3(0, 0.1, -1.9), "up": 0.0})
		for i in range(0, ramps.size() - 6, 3):
			var a := _middle(plan, ramps[i])
			var via: Array[Vector3] = []
			for k in range(1, 7):
				via.append(_middle(plan, ramps[i + k]))
			jobs.append({"kind": "ramp", "id": plan.id, "from": a + Vector3.UP * 0.3, "via": via, "to": via[-1], "up": via[-1].y - a.y - 0.4})
	var good := {}
	var bad := {}
	var none := {}
	for i in jobs.size():
		if i % parts != part:
			continue
		var j := jobs[i]
		var how := await _walk(j)
		var into: Dictionary = good if how == "ok" else (none if how == "no room" else bad)
		into[j.kind] = into.get(j.kind, 0) + 1
		if how != "ok" and how != "no room":
			note("cannot walk through a %s without a jump" % j.kind, j.from, "%s: %s" % [j.id, how])
	for k: String in ["stairs", "ramp", "door"]:
		result(good.has(k) and not bad.has(k), "Every %s can be walked" % k, {"good": good.get(k, 0), "bad": bad.get(k, 0), "no_room_to_start": none.get(k, 0)})

## The width of the hole that reaches the floor, in metres; 0 when there is none.
func _door(id: String) -> float:
	var w := id.split("_")
	return float(w[6]) / 100.0 if w.size() > 8 and w[8] == "0" and w[6].is_valid_int() else 0.0

func _middle(plan: CityPlan, p: CityPart) -> Vector3:
	var piece := CityKit.piece(p.piece)
	var best := 0
	for q in piece.box_size.size():          # the floor of it is the widest box
		if piece.box_size[q].x * piece.box_size[q].z > piece.box_size[best].x * piece.box_size[best].z:
			best = q
	return plan.xf * p.xf * piece.box_xf[best] * Vector3(0, piece.box_size[best].y * 0.5, 0)

func _walk(j: Dictionary) -> String:
	var from: Vector3 = j.from
	var to: Vector3 = j.to
	if j.kind == "door" and (not fits(from) or ground(from.x, from.z, from.y + 1.0) < from.y - 0.7):
		var t := from
		from = to
		to = t
		if not fits(from) or ground(from.x, from.z, from.y + 1.0) < from.y - 0.7:
			return "no room"
	elif not fits(from + Vector3.UP * 0.15):
		return "no room"
	put(from)
	await ticks(8)
	var y0 := Game.exo.global_position.y
	var best := 0.0
	var via: Array = j.get("via", [to])
	var at := 0
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	for i in 60 * (1 + via.size()):
		var me := Game.exo.global_position
		var goal: Vector3 = via[at]
		if at < via.size() - 1 and Vector2(goal.x - me.x, goal.z - me.z).length() < 1.2:
			at += 1
		Game.exo.eye.yaw = atan2(-(goal.x - me.x), -(goal.z - me.z))
		bot.stick(Vector2(0, 0.6))
		await ticks(1)
		best = maxf(best, Game.exo.global_position.y - y0)
		if j.kind == "door":
			var gone := Game.exo.global_position - from
			gone.y = 0.0
			if gone.dot(way.normalized()) > way.length() * 0.8:
				bot.stick(Vector2.ZERO)
				return "ok"
		elif best >= j.up:
			bot.stick(Vector2.ZERO)
			return "ok"
	bot.stick(Vector2.ZERO)
	return "stopped at %s after %.1f m up (wanted %.1f)" % [Game.exo.global_position.snappedf(0.1), best, j.up]
