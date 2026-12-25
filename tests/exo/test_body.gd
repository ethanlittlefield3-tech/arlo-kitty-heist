extends ExoCase
## The suit's own body: legs that walk on the ground, and a shadow that is a whole suit.

const REACH := 0.945                   ## thigh and shin, hip to ankle, straight
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func run() -> void:
	await _what_is_seen()
	await _standing()
	await _running()
	await _other_ways()
	await _turning()
	await _uneven()
	await _in_the_air()
	await _arms()
	await _shadow()
	await _other_eyes()
	await _on_a_moving_floor()
	await _switched_off()

# --- what is there ------------------------------------------------------------

func _what_is_seen() -> void:
	await start()
	var s: ExoSuit = exo.suit
	check(s.upper.size() >= 3 and s.upper.all(func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and m.cast_shadow == ONLY),
		"from inside, the suit's chest, head and upper arms are only a shadow")
	check(s.legs.size() == 6 and s.legs.all(func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON),
		"the legs are there to be seen, and throw a shadow too")
	check(s.hips.cast_shadow == ONLY and s.lap.is_visible_in_tree() and s.lap.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"so are the hips, but looking down the pilot sees a narrower waist, that does not hide the legs")
	check(s.lap.mesh.get_aabb().size.x < 0.85 and s.lap.mesh.get_aabb().size.z < 0.42 and _picture(s.lap.mesh.surface_get_material(0)) != null,
		"in the suit's own paint")

# --- on the ground --------------------------------------------------------------

func _standing() -> void:
	await start()
	await ticks(20)
	var s: ExoSuit = exo.suit
	near(s.sole(0).y, 0.0, 0.025, "standing still the left sole is on the ground")
	near(s.sole(1).y, 0.0, 0.025, "and so is the right one")
	var apart := s.sole(1) - s.sole(0)
	check(apart.x > 0.3 and apart.x < 0.75 and absf(apart.z) < 0.35, "they stand side by side, right foot right (%.2f, %.2f)" % [apart.x, apart.z])
	var mid := (s.sole(0) + s.sole(1)) * 0.5
	check(Vector2(mid.x, mid.z).length() < 0.25, "under the suit")
	var was := [s.sole(0), s.sole(1)]
	await ticks(90)
	check(was[0].distance_to(s.sole(0)) < 0.01 and was[1].distance_to(s.sole(1)) < 0.01, "a suit that stands does not shuffle its feet")

## Follows both feet for some ticks: how far they slide while they are down, how high they go.
func _follow(n: int, ground := func(_p: Vector3) -> float: return 0.0) -> Dictionary:
	var s: ExoSuit = exo.suit
	var at := [s.sole(0), s.sole(1)]
	var from := [s.sole(0), s.sole(1)]
	var was := [s.down(0), s.down(1)]
	var out := {slid = 0.0, high = 0.0, low = 0.0, both_up = 0, one_down = 0, lifts = [0, 0], gap = 0.0, loose = 0.0, jump = 0.0}
	for i in n:
		await ticks(1)
		for f in 2:
			var p: Vector3 = s.sole(f)
			var on: bool = s.down(f)
			if on and not was[f]:
				from[f] = p
				out.lifts[f] += 1
			elif on:
				out.slid = maxf(out.slid, Vector2(p.x - from[f].x, p.z - from[f].z).length())
			var h: float = p.y - ground.call(p)
			out.high = maxf(out.high, h)
			out.low = minf(out.low, h)
			out.jump = maxf(out.jump, p.distance_to(at[f]) - exo.velocity.length() / 60.0)
			out.gap = maxf(out.gap, s.thighs[f].global_position.distance_to(s.feet[f].global_position))
			out.loose = maxf(out.loose, (s.thighs[f].global_transform * s.knee_at(f)).distance_to(s.shins[f].global_position))
			out.loose = maxf(out.loose, (s.shins[f].global_transform * s.ankle_at(f)).distance_to(s.feet[f].global_position))
			at[f] = p
			was[f] = on
		if not was[0] and not was[1]:
			out.both_up += 1
		if was[0] != was[1]:
			out.one_down += 1
	return out

func _running() -> void:
	await start()
	var s: ExoSuit = exo.suit
	var heard: Array[int] = []
	var off := [0.0]
	exo.stepped.connect(func(foot: int, _speed: float, _at: Vector3) -> void:
		heard.append(foot)
		await get_tree().physics_frame
		await get_tree().physics_frame
		off[0] = maxf(off[0], absf(s.sole(foot).y) if s.down(foot) else 1.0))
	want.move = Vector2(0, 1)
	await ticks(40)
	var r := await _follow(120)
	check(heard.size() > 8 and heard[-1] != heard[-2] and heard[-2] != heard[-3], "at a run the feet come down in turn")
	check(r.lifts[0] > 3 and r.lifts[1] > 3, "both legs run")
	check(r.slid < 0.03, "a foot that is down stays where it is while the suit runs on (%.3f m)" % r.slid)
	check(off[0] < 0.05, "a step is heard when that foot comes down (%.3f)" % off[0])
	check(r.high > 0.16, "the foot in the air is lifted (%.2f m)" % r.high)
	check(r.low > -0.03, "no foot goes into the ground (%.3f)" % r.low)
	check(r.gap <= REACH, "no leg is pulled longer than it is (%.3f)" % r.gap)
	check(r.loose < 0.004, "thigh, shin and foot stay joined (%.4f)" % r.loose)
	check(r.jump < 0.45, "and no foot jumps from one place to another (%.2f m in a tick)" % r.jump)
	want.move = Vector2.ZERO
	await ticks(50)
	check(s.down(0) and s.down(1), "letting go of the stick puts both feet down")
	var mid := (s.sole(0) + s.sole(1)) * 0.5 - exo.global_position
	check(Vector2(mid.x, mid.z).length() < 0.25, "under the suit again")

func _other_ways() -> void:
	for way: Array in [[Vector2(1, 0), "sideways"], [Vector2(0, -1), "backwards"], [Vector2(-0.35, 0.35), "slowly"]]:
		await start()
		want.move = way[0]
		await ticks(40)
		var r := await _follow(90)
		check(r.lifts[0] > 1 and r.lifts[1] > 1 and r.slid < 0.03 and r.gap <= REACH and r.low > -0.03,
			"walking %s the feet hold on to the ground as well (slid %.3f, reach %.3f)" % [way[1], r.slid, r.gap])

func _turning() -> void:
	await start()
	await ticks(10)
	var s: ExoSuit = exo.suit
	exo.eye.yaw = PI * 0.5
	var r := await _follow(80)
	check(r.lifts[0] >= 1 and r.lifts[1] >= 1, "turned round on the spot, both feet step round after it")
	check(r.both_up == 0, "one after the other")
	var apart := s.sole(1) - s.sole(0)
	var right := Basis(Vector3.UP, exo.eye.yaw).x
	check(apart.dot(right) > 0.3, "and stand side by side again")
	var toe := -s.feet[0].global_basis.z
	check(Vector2(toe.x, toe.z).angle_to(Vector2(exo.facing().x, exo.facing().z)) < 0.75, "with the toes the way it looks")
	exo.eye.yaw += 0.3
	r = await _follow(50)
	check(r.lifts[0] + r.lifts[1] == 0 and r.slid < 0.005, "a small turn of the head leaves the feet where they are")

func _uneven() -> void:
	# A kerb under the right foot: the hips come down until the left one reaches the road.
	await start()
	box(Vector3(1.02, 0.1, 0), Vector3(2.0, 0.2, 4.0))
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0.05, 0.3, 0)))
	await ticks(50)
	var s: ExoSuit = exo.suit
	near(s.sole(1).y, 0.2, 0.03, "with a kerb under one foot, that foot stands on the kerb")
	near(s.sole(0).y, 0.0, 0.04, "and the other on the road")
	# Up a flight of low steps.
	await start()
	for i in 12:
		box(Vector3(0, 0.1 * (i + 1) - 1.0, -4.0 - 0.6 * i), Vector3(6, 2.0, 0.6))
	want.move = Vector2(0, 0.6)
	await ticks(30)
	var steps := func(p: Vector3) -> float:
		var i := floorf((-p.z - 3.7) / 0.6)
		return clampf(0.1 * (i + 1.0), 0.0, 1.2)
	var r := await _follow(60, steps)
	check(r.low > -0.12, "up a flight of steps the feet do not sink into them (%.2f)" % r.low)

# --- in the air -----------------------------------------------------------------

func _in_the_air() -> void:
	await start()
	var s: ExoSuit = exo.suit
	var touch := 9.0
	want.jump = true
	await ticks(20)
	want.jump = false
	check(not s.down(0) and not s.down(1), "in a jump both feet are off the ground")
	check(minf(s.sole(0).y, s.sole(1).y) > exo.global_position.y - 0.15, "they come up with the suit (%.2f at %.2f)" % [minf(s.sole(0).y, s.sole(1).y), exo.global_position.y])
	check(maxf(s.sole(0).y, s.sole(1).y) < s.lap.global_position.y - 0.3, "and hang under it")
	check(absf(s.sole(0).y - s.sole(1).y) > 0.05 or absf(s.sole(0).z - s.sole(1).z) > 0.1, "not both the same: it is a jump, not a lift")
	for i in 60:
		if exo.on_foot:
			break
		var suit_at := exo.feet_was.lerp(exo.feet_now, Engine.get_physics_interpolation_fraction()).y
		touch = maxf(absf(s.sole(0).y - suit_at), absf(s.sole(1).y - suit_at))
		await ticks(1)
	check(touch < 0.12, "coming down, the feet reach for the ground before the suit is there (%.2f m)" % touch)
	await ticks(20)
	check(exo.on_foot and s.down(0) and s.down(1), "and it stands on both")
	await start()
	s = exo.suit
	want.jump = true
	await ticks(8)
	want.jump = false
	exo.eye.pitch = 0.0
	want.thrust = true
	await ticks(14)
	var back := (s.sole(0) + s.sole(1)) * 0.5 - exo.global_position
	check(back.z > 0.35, "thrown forward by its thrusters, the legs trail behind (%.2f m)" % back.z)
	want.thrust = false

# --- the arms ---------------------------------------------------------------------

func _throwing(n: Node) -> int:
	var all := 0
	for m in n.find_children("*", "MeshInstance3D", true, false) + [n]:
		all += int((m as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return all

func _arms() -> void:
	await start()
	await ticks(10)
	var s: ExoSuit = exo.suit
	for look: Array in [[0.0, "looking ahead"], [-1.0, "looking down"]]:
		exo.eye.pitch = look[0]
		await ticks(30)
		for f in 2:
			var arm: ExoArm = exo.arms.l if f == 0 else exo.arms.r
			var side := -1.0 if f == 0 else 1.0
			var shoulder: Vector3 = s.trunk.global_transform * Vector3(SuitModel.SHOULDER.x * side, SuitModel.SHOULDER.y, SuitModel.SHOULDER.z)
			var tip: Vector3 = s.arms[f].global_transform * Vector3(0, 0, -ExoArm.UPPER)
			var elbow: Vector3 = arm.fore.global_position + s.aside
			check(s.arms[f].global_position.distance_to(shoulder) < 0.01 and tip.distance_to(elbow) < 0.03,
				"%s, the %s upper arm goes from the shoulder to the elbow of the arm the pilot sees (%.2f m off)" % [look[1], ["left", "right"][f], tip.distance_to(elbow)])
	check(_throwing(exo.arms.l.upper) + _throwing(exo.arms.r.upper) == 0, "the upper arms behind the pilot's eye throw no second shadow")
	check(_throwing(exo.arms.l.fore) > 5 and _throwing(exo.arms.r.fore) > 5, "forearms and hands throw their own")

# --- the shadow -----------------------------------------------------------------

func _shadow() -> void:
	await start()
	await ticks(5)
	var s: ExoSuit = exo.suit
	var sun := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	var rays := -sun.global_basis.z
	check(s.aside.length() > 1.0 and s.aside.normalized().dot(rays) > 0.999,
		"head and chest throw their shadow from further along the sun's rays, so it falls the same but never on the pilot's own arms")
	check(s.aside.y > -s.lap.global_position.y + 0.3, "and never from inside the ground")
	var flat := Vector3(rays.x, 0, rays.z).normalized()
	box(flat * 1.3 + Vector3.UP * 2.0, Vector3(0.3, 4, 0.3), Layers.WORLD)
	await ticks(20)
	check(s.aside.length() < 1.3, "with a wall that close it falls on the wall (%.2f m)" % s.aside.length())
	sun.remove_from_group(&"sun")
	sun.free()
	await ticks(20)
	check(s.aside.length() < 0.01, "where no sun is there is nothing to keep away")

func _other_eyes() -> void:
	await start()
	var s: ExoSuit = exo.suit
	var c := Camera3D.new()
	place.add_child(c)
	c.position = Vector3(3, 2, 3)
	c.make_current()
	await ticks(3)
	check(not s.visible, "when somebody else's camera shows the scene, the suit's body is out of the way of the one the scene shows")
	s.outside = true
	await ticks(3)
	check(s.visible and s.upper.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "a scene that asks for it sees the whole suit")
	check(s.aside == Vector3.ZERO, "in its true place")
	check(not s.lap.visible and s.hips.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not exo.arms.l.upper.visible, "with the waist and the arms it really has")
	check(not _drawn_nearer(exo.arms.l.skin), "and the arms are not drawn through the chest")
	exo.cam.make_current()
	await ticks(3)
	check(s.visible and s.upper.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == ONLY), "back inside, head and chest are a shadow again")
	check(s.lap.visible and exo.arms.l.upper.visible and _drawn_nearer(exo.arms.l.skin), "and the pilot's own view is as it was")

func _on_a_moving_floor() -> void:
	await start()
	var b := AnimatableBody3D.new()
	b.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = Vector3(8, 0.5, 8)
	c.shape = x
	b.add_child(c)
	b.position = Vector3(30, 1, 0)
	place.add_child(b)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(30, 1.4, 0)))
	await ticks(30)
	var s: ExoSuit = exo.suit
	var was: Vector3 = s.sole(0) - b.global_position
	var r := {lifts = 0}
	for i in 60:
		b.position.x += 3.0 / 60.0
		await ticks(1)
		if not s.down(0) or not s.down(1):
			r.lifts += 1
	check(exo.global_position.x > 32.0 and r.lifts == 0 and (s.sole(0) - b.global_position).distance_to(was) < 0.12, "on a moving train the feet stay where they stand (%.2f m, %d)" % [(s.sole(0) - b.global_position).distance_to(was), r.lifts])

func _switched_off() -> void:
	await start()
	var s: ExoSuit = exo.suit
	near(s.lap.global_position.y, 1.07, 0.09, "standing, the hips are where the legs are nearly straight")
	exo.take_hit(Hit.make(Hit.SHOT, 500.0, exo.chest(), Vector3.BACK))
	await ticks(110)
	check(not exo.alive and s.lap.global_position.y < 0.85, "switched off, it goes down on its knees (hips at %.2f m)" % s.lap.global_position.y)
	var knee: Vector3 = s.shins[0].global_position
	check(knee.y > 0.0 and knee.y < 0.5, "and a knee is on the ground, not in it (%.2f)" % knee.y)
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(12, 0.1, 0)))
	await ticks(90)
	check(s.lap.global_position.y > 0.98 and s.sole(0).distance_to(exo.global_position) < 0.7, "switched on again it stands up, feet and all, where it is now")

## What the pilot holds before the eye is drawn nearer than it is, so that it never goes into a wall:
## a plain material and the paint that stands in the light volume each have their own way to say so.
func _drawn_nearer(m: Material) -> bool:
	if m is ShaderMaterial:
		return float(m.get_shader_parameter(&"nearer")) < 0.9
	return (m as StandardMaterial3D).use_z_clip_scale

## The colors painted on it, whichever of the two paints it has (see ExoSuit._lit).
func _picture(m: Material) -> Texture2D:
	return m.get_shader_parameter(&"t_color") if m is ShaderMaterial else (m as StandardMaterial3D).albedo_texture
