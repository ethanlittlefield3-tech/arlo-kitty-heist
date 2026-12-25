class_name BigBody
extends RigidBody3D
## A big steel thing made of parts that are bolted together: a crane mast, its jib, the water
## tower, a car, a train car. While it stands it is frozen in its place (layer WORLD); when what
## holds it goes, it falls as a real body (layer LOOSE) and comes apart where it is hit.
##
## It does its own crashes in both directions (meta `own_crash`): what it hits takes the energy as
## a CRUSH hit, and the part of it that touched takes its share. Everybody else only pushes it.

signal hurt(part: BigPart, amount: float, hit: Hit)
signal part_cut(part: BigPart, hit: Hit)
signal pieces_made(pieces: Array[BigBody])
signal crashed(points: float, at: Vector3, other: Node3D)

const SLOWEST := 2.5          ## m/s below which a touch is only a touch
const AGAIN := 0.3            ## Seconds before the same two things count again
const SHARP := 4.0            ## m/s in one tick: more than any steady pull gives, so it was thrown

var parts: Array[BigPart] = []
var standing := false
var way: StringName = &""     ## How the player's list calls a robot beaten with it.
var tough := 0.35             ## Share of its own crash that hurts it.
var crash_scale := 1.0
var crash_radius := 0.0       ## Big things break more than the point they touch.
var pieces_stay := 40.0       ## Seconds small steel lies about before it may be cleaned up.

var _owner_part := {}         # shape owner id -> BigPart
var _looks := {}              # BigPart -> MeshInstance3D
var _whole: MeshInstance3D
var _was_v := Vector3.ZERO    # speeds before the last step
var _was_w := Vector3.ZERO
var _given := Vector3.ZERO    # what pushes added to its speed since the last step
var _touched := {}            # instance id -> tick
var _todo: Array[Dictionary] = []
var _groaned := 0
var _shared_look: StringName = &""
static var _shared := {}


## `look`: bodies with the same name look the same, and share one mesh.
static func make(some: Array[BigPart], stands: bool, a_way: StringName = &"", look: StringName = &"") -> BigBody:
	var b := BigBody.new()
	b.way = a_way
	b._shared_look = look
	b.take_parts(some)
	if stands:
		b.stand()
	else:
		b.let_go()
	return b


func _init() -> void:
	set_meta(&"surface", &"metal")
	set_meta(&"own_crash", true)
	set_meta(&"stay", true)
	add_to_group(&"big")
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = false
	linear_damp = 0.02
	angular_damp = 0.08
	var m := PhysicsMaterial.new()
	m.friction = 0.55
	m.bounce = 0.05
	physics_material_override = m


func _ready() -> void:
	if way != &"":
		set_meta(&"way", way)
	sleeping_state_changed.connect(_on_sleep)
	Wreck.changed.connect(_ground_changed)
	set_physics_process(not standing)


# ---------------------------------------------------------------- being put together

## `by_part`: drawn part by part. Making one mesh of them in the middle of a fall would cost a hitch.
func take_parts(some: Array[BigPart], by_part := false) -> void:
	for p in some:
		parts.append(p)
		p.holder = weakref(self)
		_add_shapes(p)
	if by_part:
		_draw_each()
	else:
		_draw_whole()
	_weigh()


func _add_shapes(p: BigPart) -> void:
	for i in p.box_xf.size():
		var id := create_shape_owner(self)
		var s := BoxShape3D.new()
		s.size = p.box_size[i]
		s.margin = 0.02
		shape_owner_add_shape(id, s)
		shape_owner_set_transform(id, p.xf * p.box_xf[i])
		_owner_part[id] = p


## One mesh for the whole thing as long as it is whole: one draw call.
func _draw_whole() -> void:
	_whole = MeshInstance3D.new()
	if parts.size() == 1:
		_whole.mesh = parts[0].mesh
		_whole.transform = parts[0].xf
	elif _shared_look != &"":
		if not _shared.has(_shared_look):
			_shared[_shared_look] = BigShape.merged(parts)
		_whole.mesh = _shared[_shared_look]
	else:
		_whole.mesh = BigShape.merged(parts)
	add_child(_whole)


## From the first break on every part is drawn by itself.
func _draw_parts() -> void:
	if _whole == null:
		return
	_whole.queue_free()
	_whole = null
	_draw_each()


func _draw_each() -> void:
	for p in parts:
		if p.mesh:
			var m := MeshInstance3D.new()
			m.mesh = p.mesh
			m.transform = p.xf
			add_child(m)
			_looks[p] = m


func _weigh() -> void:
	var kg := 0.0
	var mid := Vector3.ZERO
	for p in parts:
		kg += p.mass
		mid += (p.xf * p.middle()) * p.mass
	mass = maxf(kg, 1.0)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = mid / maxf(kg, 1.0)


## Frozen in its place. `moves`: something else moves it (a crane's top, a train).
func stand(moves := false) -> void:
	standing = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC if moves else RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	collision_layer = Layers.WORLD
	collision_mask = Layers.LOOSE_MASK
	add_to_group(&"breakable")
	remove_from_group(&"loose")
	_stop_scraping()
	if is_inside_tree():
		set_physics_process(false)


## Lets it fall, with the speed it had.
func let_go(v := Vector3.ZERO, w := Vector3.ZERO) -> void:
	standing = false
	freeze = false
	collision_layer = Layers.LOOSE
	collision_mask = Layers.LOOSE_MASK
	remove_from_group(&"breakable")
	add_to_group(&"loose")
	linear_velocity = v
	angular_velocity = w
	_was_v = v
	_was_w = w
	sleeping = false
	if is_inside_tree():
		set_physics_process(true)


# ---------------------------------------------------------------- asking about it

func has_part(shape: int) -> bool:
	return _part_of_shape(shape) != null


func part_info(shape: int) -> Dictionary:
	var p := _part_of_shape(shape)
	if p == null:
		return {}
	return {"role": -1, "tag": p.tag, "stuff": &"metal", "hp01": p.hp / p.max_hp, "carries": mass,
		"at": global_transform * (p.xf * p.middle())}


func _part_of_shape(shape: int) -> BigPart:
	if shape < 0:
		return null
	var n := 0
	for id in get_shape_owners():
		n += shape_owner_get_shape_count(id)
	if shape >= n:
		return null
	return _owner_part.get(shape_find_owner(shape))


func part_near(at: Vector3) -> BigPart:
	var l := global_transform.affine_inverse() * at
	var best: BigPart = null
	var best_d := INF
	for p in parts:
		var d := p.distance_to(l)
		if d < best_d:
			best_d = d
			best = p
	return best


func part_tagged(tag: StringName) -> BigPart:
	for p in parts:
		if p.tag == tag:
			return p
	return null


## What moves a thing that stands but gives way (a crane's top, a train): set by its owner.
var on_push: Callable         ## (impulse, at)
var on_velocity: Callable     ## (at) -> Vector3
var push_as := INF            ## How heavy it feels while it stands, kg.
var cutter: Callable          ## (part, hit) -> bool: true when the owner did the breaking itself


func push(impulse: Vector3, at: Vector3) -> void:
	if standing:
		if on_push.is_valid():
			on_push.call(impulse, at)
		return
	sleeping = false
	apply_impulse(impulse, at - global_position)
	_given += impulse / mass


func push_mass() -> float:
	return push_as if standing else mass


func velocity_at(at: Vector3) -> Vector3:
	if standing:
		return on_velocity.call(at) if on_velocity.is_valid() else Vector3.ZERO
	return linear_velocity + angular_velocity.cross(at - global_transform * center_of_mass)


# ---------------------------------------------------------------- being hurt

func take_hit(hit: Hit) -> float:
	if hit.push > 0.0:
		push(hit.dir * hit.push, hit.at)
	if hit.by and not standing:
		set_meta(&"by", hit.by)
	var p := _part_of_shape(hit.shape) if hit.shape >= 0 else null
	if p == null:
		p = part_near(hit.at)
	if p == null:
		return 0.0
	_hurt(p, hit.amount, hit)
	if hit.radius > 0.0:
		var l := global_transform.affine_inverse() * hit.at
		for q in parts.duplicate():
			if q != p and parts.has(q):
				var d: float = q.distance_to(l)
				if d < hit.radius:
					_hurt(q, hit.amount * (1.0 - d / hit.radius), hit)
	return hit.amount


## One part loses `amount`. Cars, tanks and train cars answer in their own way.
func _hurt(p: BigPart, amount: float, hit: Hit) -> void:
	var before := p.hp
	p.hp -= amount
	hurt.emit(p, amount, hit)
	if p.hp > 0.0:
		if p.hp < p.max_hp * 0.5 and before >= p.max_hp * 0.5:
			Fx.play(&"metal_groan", hit.at, clampf(p.mass / 1500.0, 0.5, 3.0), hit.dir)
			Wreck.cracked.emit(hit.at, self, p.hp / p.max_hp)
		return
	hit.broke = true
	_cut(p, hit)


## The Resonator: about 2.5 seconds at full power for any one part.
func shake(at: Vector3, power: float, delta: float) -> void:
	var p := part_near(at)
	if p == null:
		return
	var now := Engine.get_physics_frames()
	if now - _groaned > 40:
		_groaned = now
		Fx.play(&"metal_groan", at, 0.4 + power)
	var h := Hit.make(Hit.SHAKE, p.max_hp * 0.45 * power * delta, at, Vector3.DOWN, Game.exo)
	_hurt(p, h.amount, h)


## Tears a part off when it is already half broken.
func rip(at: Vector3, toward: Vector3) -> RigidBody3D:
	var p := part_near(at)
	if p == null or parts.size() < 2 or p.hp > p.max_hp * 0.5:
		return null
	var h := Hit.make(Hit.TEAR, p.hp, at, toward - at, Game.exo)
	p.hp = 0.0
	return _cut(p, h)


# ---------------------------------------------------------------- coming apart

## Takes one part out. What no longer hangs on the ground (or on the biggest piece) falls as
## bodies of its own. Answers the body of the part that was cut out.
func _cut(p: BigPart, hit: Hit) -> BigBody:
	if cutter.is_valid() and cutter.call(p, hit):
		return null
	if parts.size() < 2:
		part_cut.emit(p, hit)
		return null
	Fx.play(&"metal_snap", hit.at, clampf(p.mass / 800.0, 0.6, 4.0), hit.dir)
	Wreck.broke.emit(hit.at, -1, &"metal", 2.0, self)
	_draw_parts()
	var rest := parts.duplicate()
	rest.erase(p)
	p.hp = p.max_hp * 0.4        # what is left of it, now a loose piece
	var groups := _groups(rest)
	groups.sort_custom(func(a: Array[BigPart], b: Array[BigPart]) -> bool: return _weight(a) > _weight(b))
	var stays: Array[BigPart] = []
	if standing:
		for g in groups:
			if g.any(func(q: BigPart) -> bool: return q.grounded):
				stays.append_array(g)
	elif groups:
		stays = groups[0]
	var made: Array[BigBody] = []
	var one: Array[BigPart] = [p]
	var v := Vector3.ZERO if standing else linear_velocity
	var w := Vector3.ZERO if standing else angular_velocity
	var com := global_transform * center_of_mass
	var out: Array = [one]
	for g in groups:
		if not g.all(func(q: BigPart) -> bool: return stays.has(q)):
			if g.all(func(q: BigPart) -> bool: return q.box_xf.is_empty()):
				one.append_array(g)      # braces and wires go with what carried them
			else:
				out.append(g)
	for g: Array[BigPart] in out:
		for q in g:
			_drop_part(q)
		var b := _new_piece(g, v, w)
		if b:
			made.append(b)
	if made and hit.push > 0.0 and made[0].mass < 4000.0:
		made[0].apply_impulse(hit.dir * minf(hit.push, made[0].mass * 12.0), hit.at - made[0].global_position)
	if parts.is_empty():
		queue_free()
	else:
		_weigh()
		if not standing:
			# The same turn about another middle.
			linear_velocity = v + w.cross(global_transform * center_of_mass - com)
	part_cut.emit(p, hit)
	pieces_made.emit(made)
	return made[0] if made else null


func _weight(g: Array[BigPart]) -> float:
	var kg := 0.0
	for q in g:
		kg += q.mass
	return kg


func _new_piece(g: Array[BigPart], v: Vector3, w: Vector3, clear := 0.5) -> BigBody:
	var kg := _weight(g)
	# The new body's origin sits in the middle of what it is made of.
	var mid := Vector3.ZERO
	for q in g:
		mid += (q.xf * q.middle()) * q.mass
	mid /= maxf(kg, 1.0)
	if not mid.is_finite():
		return null
	for q in g:
		q.xf.origin -= mid
		q.grounded = false
	if g.all(func(q: BigPart) -> bool: return q.box_xf.is_empty()) and g[0].mesh:
		# Wires and braces on their own: without a shape they would fall through the ground.
		var size := g[0].mesh.get_aabb().size
		var long := size.max_axis_index()
		var thin := Vector3.ONE * 0.3
		thin[long] = size[long] * 0.9
		g[0].box(thin, g[0].mesh.get_aabb().get_center())
	var b := BigBody.new()
	b.way = way
	b.crash_radius = crash_radius if kg > 4000.0 else 0.0
	b.crash_scale = crash_scale if kg > 4000.0 else 1.0
	b.max_contacts_reported = 16 if kg > 8000.0 else 8
	b.tough = tough
	b.take_parts(g, g.size() > 1)
	if has_meta(&"by"):
		b.set_meta(&"by", get_meta(&"by"))
	b.transform = Transform3D(global_basis, global_transform * mid)
	Game.home().add_child(b)
	b.reset_physics_interpolation()
	var at := b.global_transform * b.center_of_mass
	# What stands may still be on its way: a wagon on the rails, the crane's arm.
	b.let_go(velocity_at(at) if standing else v + w.cross(at - global_transform * center_of_mass), w)
	_apart(b, clear)
	if kg < 4000.0:
		b._goes_later(pieces_stay)
	return b


## The two do not touch for so long. Weak: a timer that holds a body itself reports an error when
## that body is gone before the time is up.
func _apart(b: BigBody, seconds: float) -> void:
	b.add_collision_exception_with(self)
	var one: WeakRef = weakref(b)
	var other: WeakRef = weakref(self)
	get_tree().create_timer(seconds, true, true).timeout.connect(func() -> void:
		if one.get_ref() and other.get_ref():
			(one.get_ref() as BigBody).remove_collision_exception_with(other.get_ref() as Node))


## Small steel goes after a while, when it lies still, nobody holds it and nobody looks. Big
## pieces stay as cover and as ammunition.
func _goes_later(seconds: float) -> void:
	remove_meta(&"stay")
	while true:
		await get_tree().create_timer(seconds, false, true).timeout
		seconds = 6.0
		if Wreck.is_kept(self) or linear_velocity.length() > 1.0:
			continue
		var cam := get_viewport().get_camera_3d()
		if cam == null or not cam.is_position_in_frustum(global_position) or cam.global_position.distance_to(global_position) > 70.0:
			queue_free()
			return


func _drop_part(p: BigPart) -> void:
	parts.erase(p)
	for id in _owner_part.keys():
		if _owner_part[id] == p:
			# Not taken out: the shapes behind it keep their numbers, and with them whatever hangs there.
			shape_owner_set_disabled(id, true)
			_owner_part.erase(id)
	if _looks.has(p):
		_looks[p].queue_free()
		_looks.erase(p)


## The sets of parts that still hang together.
func _groups(some: Array[BigPart]) -> Array:
	var by_n := {}
	for p in some:
		by_n[p.n] = p
	var seen := {}
	var out := []
	for p in some:
		if seen.has(p.n):
			continue
		var g: Array[BigPart] = []
		var open: Array[BigPart] = [p]
		seen[p.n] = true
		while open:
			var q: BigPart = open.pop_back()
			g.append(q)
			for k in q.links:
				if by_n.has(k) and not seen.has(k):
					seen[k] = true
					open.append(by_n[k])
		out.append(g)
	return out


# ---------------------------------------------------------------- crashes

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if standing:
		return
	# Thrown at what it leans on, it is stopped before anybody sees it move: what it was given
	# counts as the speed it came with.
	var thrown := _given.length_squared() > SHARP * SHARP
	if not is_physics_processing():
		# Woken by code (a tether, a puck, a hook): `sleeping_state_changed` never says that, and
		# without this a parked car that is pulled into something would do no harm at all.
		set_physics_process(true)
		_was_v = _given if thrown else state.linear_velocity
		_was_w = state.angular_velocity
	elif thrown:
		_was_v += _given
	_given = Vector3.ZERO
	var c := state.get_contact_count()
	var now := Engine.get_physics_frames()
	for i in c:
		var other := state.get_contact_collider_object(i) as Node3D
		if other == null:
			continue
		var at := state.get_contact_collider_position(i)
		var normal := state.get_contact_local_normal(i)
		var mid := state.transform * center_of_mass
		var mine := _was_v + _was_w.cross(at - mid)
		var theirs := state.get_contact_collider_velocity_at_position(i)
		var own := absf(mine.dot(normal))
		var v := absf((mine - theirs).dot(normal))
		# Of all places where it touches the one the player can see best: the others lie behind it.
		if mass > 300.0 and (_skid.is_empty() or at.distance_squared_to(_eye) < (_skid[0] as Vector3).distance_squared_to(_eye)):
			var along := (mine - theirs).slide(normal)
			if along.length_squared() > SKID * SKID and _skids(normal, state.transform.basis):
				_skid = [at, along]
		if v < SLOWEST or (thrown and mine.dot(normal) > 0.0):
			continue                       # Only a touch, or it was thrown away from it.
		# A long thing lands bit by bit: each of its parts has a landing of its own.
		var mine_part := _part_of_shape(state.get_contact_local_shape(i))
		if mine_part == null and parts.size() > 1:
			continue                       # a touch of a shape that came off this very tick
		var key := hash([other.get_instance_id(), mine_part.n if parts.size() > 1 else 0])
		if now - int(_touched.get(key, -1000)) < (1.0 if thrown else AGAIN * 60.0):
			continue
		_touched[key] = now
		_todo.append({"other": other, "at": at, "own": own, "v": v, "dir": (mine - theirs).normalized(), "n": normal, "shape": state.get_contact_collider_shape(i), "mine": mine_part})
	if _touched.size() > 80:
		_touched.clear()


const SKID := 5.0             ## m/s along the ground from which steel throws sparks
const SCRAPES := 3            ## Most things that scrape at once, however much is sliding.
static var _scrapes := 0
static var _eye := Vector3.ZERO
var _skid: Array = []          # [where, how fast] this tick
var _scrape: Object            # its sparks and its sound, as long as it goes on
var _scraped := 0.0


## Does what touches there throw sparks? A car's tyres don't.
func _skids(_normal: Vector3, _b: Basis) -> bool:
	return true


func _physics_process(dt: float) -> void:
	if _skid or _scrape:
		_go_scraping(dt)
	if _todo:
		var now := _todo
		_todo = []
		for c in now:
			if is_instance_valid(c.other):
				_crash(c)
	if global_position.y < -30.0 and (global_transform * center_of_mass).y < -30.0:
		if Game.args.has("crashes"):
			print("%d %s %s fell out of the world" % [Engine.get_physics_frames(), name, parts.map(func(p: BigPart) -> StringName: return p.tag)])
		queue_free()
		return
	_was_v = linear_velocity
	_was_w = angular_velocity


func _crash(c: Dictionary) -> void:
	var other: Node3D = c.other
	if other is CollisionObject3D and (other as CollisionObject3D).collision_layer & Layers.FIELD:
		return
	var other_kg := Phys.mass(other)
	# What it falls on has the ground under it and cannot get out of the way.
	var kg := mass if other_kg == INF else mass * other_kg / (mass + other_kg)
	if other_kg < INF and absf((c.dir as Vector3).y) > 0.6 and absf((c.n as Vector3).y) > 0.6:
		kg = mass if c.dir.y < 0.0 else other_kg
	var points: float = Hit.crush_points(kg, c.v)
	Fx.thud(c.at, mass, c.v, other)
	if points < 5.0:
		return
	var by: Node = get_meta(&"by") if has_meta(&"by") and is_instance_valid(get_meta(&"by")) else null
	var broke := false
	if Game.args.has("crashes"):
		print("%d %s meets %s: %.0f points, own %.1f, %.1f m/s at %s" % [Engine.get_physics_frames(), name, other.name, points, c.own, c.v, (c.at as Vector3).round()])
	# (A thrown piece has given its blow already: robots/finish/piece_flight.gd says so with `struck`.)
	if c.own > SLOWEST and not other is BigBody and Wreck.now >= float(get_meta(&"struck", 0.0)):
		var h := Hit.make(Hit.CRUSH, minf(points * crash_scale, 600.0), c.at, c.dir, by, self)
		h.speed = c.v
		h.shape = c.shape
		h.radius = crash_radius
		if other_kg == INF or other is CharacterBody3D:
			h.push = minf(kg * c.v, 450.0 * 14.0)
		Hit.deal(other, h)
		broke = h.broke and other_kg == INF
	if broke and not freeze:
		# It went through: it keeps most of its speed instead of bouncing off what is gone.
		linear_velocity = _was_v * 0.8
		angular_velocity = _was_w * 0.8
	crashed.emit(points, c.at, other)
	# Rubble that is not ours tells us itself (Wreck does that for it).
	if other.is_in_group(&"loose") and not other is BigBody:
		return
	_crashed(points * (0.4 if broke else 1.0), c.at, c.dir, other, by, c.mine)


## What its own crash does to it.
func _crashed(points: float, at: Vector3, dir: Vector3, other: Node3D, by: Node, p: BigPart) -> void:
	if p == null or not parts.has(p):
		p = part_near(at)
	if p:
		if Game.args.has("crashes"):
			print("%d %s %s took %.0f of %.0f" % [Engine.get_physics_frames(), name, p.tag, points * tough, p.hp])
		var h := Hit.make(Hit.CRUSH, points * tough, at, -dir, by, other)
		_hurt(p, h.amount, h)


## Something broke nearby: it may have been what this rests on.
func _ground_changed(area: AABB) -> void:
	if sleeping and not standing and area.grow(4.0).has_point(global_position):
		sleeping = false


## Sparks and scraping where it slides. It goes on for a moment without touching: a body that
## slides hops, and a sound for each hop is a rattle.
func _go_scraping(dt: float) -> void:
	var hard := 0.0
	if _skid:
		if _scrape == null and _scrapes < SCRAPES:
			_scrapes += 1
			_scrape = Fx.loop(&"skid", self)
			_scraped = 0.0
		if _scrape:
			var cam := get_viewport().get_camera_3d()
			_eye = cam.global_position if cam else Vector3.ZERO
			# A little outside of it, or the thing itself hides its sparks.
			var out := (_skid[0] as Vector3) - global_transform * center_of_mass
			out.y = 0.0
			_scrape.set(&"offset", global_transform.affine_inverse() * ((_skid[0] as Vector3) + out.normalized() * 0.3 + Vector3.UP * 0.05))
		hard = clampf((_skid[1] as Vector3).length() / 14.0, 0.3, 1.0) * clampf(mass / 1400.0, 0.5, 1.0)
		_skid = []
	_scraped = maxf(hard, _scraped - dt * 4.0)
	if _scrape:
		_scrape.set(&"level", _scraped)
		if _scraped <= 0.0:
			_stop_scraping()


func _stop_scraping() -> void:
	if _scrape:
		_scrape.call(&"stop")
		_scrape = null
		_scrapes -= 1


func _exit_tree() -> void:
	_stop_scraping()


func _on_sleep() -> void:
	if sleeping:
		_stop_scraping()
	set_physics_process(not sleeping and not standing)
	if sleeping and has_meta(&"by"):
		remove_meta(&"by")
