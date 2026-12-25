class_name AirBomb
extends RigidBody3D
## A fat iron bomb. It hangs on the Balloonist's rack, falls, rolls about, is stolen by the Magpie,
## and is caught, batted or thrown back by the player.
##
##   var b := AirBomb.put(at)          # hangs (nothing happens to it until it is let go)
##   b.let_go(velocity, robot)         # falls, and goes off where it hits something hard
##   b.set_off()                       # goes off now, or after some seconds
##
## A hit of 40 points sets it off, and any blast that is close (`NEAR` points or more of it). The piledriver and the Rebound Plate do not: they
## send it flying, for the player from then on. On the rack a spike or the pile only cuts it
## loose, and it drops straight down; something heavy that flies into it there sets it off.
## The Magnet Palm may take it out of the air, or off the rack while the Balloonist stands open (its
## `no_palm` says no until then): it is quiet as long as it is held.

signal went_off(at: Vector3)

enum State { RACK, AIR, LYING, HELD, GONE }

const KG := 90.0
const REACH := 6.5          ## Metres the blast reaches.
const HARM := 35.0          ## What the exo feels in the middle of it.
const HEAVY := 170.0        ## What robots and walls feel there on top of that.
const NEAR := 12.0
const HARD := 7.0           ## m/s that set an armed one off,
const HARD_RACK := 10.0     ## and one that still hangs, when something flies into it.
const TOUCH := 2.4          ## Metres from another blast that set one off on the rack. Farther away
                            ## its clamp lets go at most.
const ARM := 0.25           ## Seconds after it was let go.
const LUG := Vector3(0, 0.66, 0)
const RED := Color(1.0, 0.10, 0.04)

var state := State.RACK
## Who gets the credit: the Balloonist, or the player once they threw it.
var by: Node = null
var hp := 40.0

var _armed_in := 0.0
var _fuse := INF
var _age := 0.0
var _last_v := Vector3.ZERO
var _palm := false          # held by the palm, not by some other hand

var _look: MeshInstance3D
var _lit := -1.0

static var _skin: ShaderMaterial
static var _boomed := -1000 # the physics frame in which one went off last


static func put(at: Transform3D, home: Node = null) -> AirBomb:
	var b := AirBomb.new()
	b.transform = at
	(home if home else Game.home()).add_child(b)
	b.reset_physics_interpolation()
	return b


func _init() -> void:
	mass = KG
	collision_layer = Layers.SHOTS
	collision_mask = Layers.SHOT_MASK | Layers.SHOTS
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	angular_damp = 1.2
	linear_damp = 0.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE  # it has to land where the ring is
	var m := PhysicsMaterial.new()
	m.friction = 0.7
	m.bounce = 0.12
	physics_material_override = m
	set_meta(&"surface", &"metal")
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.56
	c.shape = s
	add_child(c)


func _ready() -> void:
	_look = AirModel.one(&"balloonist", &"Bomb")
	if _look == null:
		return
	if _skin == null:
		# The robots' paint, but what glows on a bomb is red.
		_skin = _look.material_override.duplicate() as ShaderMaterial
		_skin.set_shader_parameter(&"glow_color", RED)
		_skin.set_shader_parameter(&"glow_energy", 9.0)
	_look.material_override = _skin
	_look.transform = Transform3D.IDENTITY
	add_child(_look)
	_lamp(0.08)


func _lamp(level: float) -> void:
	if _look and level != _lit:
		_lit = level
		_look.set_instance_shader_parameter(&"glow", level)


## Whose doing it is: the player, when a thing of theirs pulled, cut or threw it.
func credit() -> Node:
	var m: Variant = get_meta(&"by") if has_meta(&"by") else null
	if is_instance_valid(m):
		return m
	return by if is_instance_valid(by) else null


## Where the lug is that it hangs by, in the world.
func lug() -> Vector3:
	return global_transform * LUG


## 0..1: how far a new one has come out of the hatch.
func grow(out: float) -> void:
	if _look:
		_look.scale = Vector3.ONE * clampf(0.25 + out * 2.5, 0.25, 1.0)


## Lets it fall. `who` gets the credit for what it does.
func let_go(v: Vector3, who: Node = null, armed_in := ARM) -> void:
	if state == State.GONE:
		return
	if who:
		by = who
	linear_velocity = v
	_last_v = v
	_fly(armed_in)


func _fly(armed_in: float) -> void:
	state = State.AIR
	remove_meta(&"no_palm")      # off its clamps: whoever has a palm may have it
	_armed_in = armed_in
	_fuse = INF
	_age = 0.0
	collision_layer = Layers.SHOTS
	collision_mask = Layers.SHOT_MASK | Layers.SHOTS
	add_to_group(&"catchable")
	remove_from_group(&"loose")


## Goes off after `seconds` (0 = in the coming tick).
func set_off(seconds := 0.0, who: Node = null) -> void:
	if state == State.GONE:
		return
	if who:
		by = who
	_fuse = minf(_fuse, seconds)


## A hand has it: the fuse stops. Whoever it is lets go of it again with `thrown` or `let_go`;
## the palm need not, it only stops holding.
func caught(who: Node) -> void:
	if state == State.GONE:
		return
	var was := state
	state = State.HELD
	_taken_from(by, who, was)
	by = who
	_fuse = INF
	_palm = Wreck.is_kept(self)


## Caught or struck on its way down: that throws whoever dropped it out of step.
func _taken_from(whose: Variant, who: Node, was: State) -> void:
	if was == State.AIR and is_instance_valid(whose) and whose is Balloonist and is_instance_valid(who) and who.is_in_group(&"player"):
		(whose as Balloonist).robbed()


## In the ring of the Magnet Palm? It does not tell a bomb that it pulled off the rack.
func _in_palm() -> bool:
	var belt := get_tree().get_first_node_in_group(&"gadget_belt")
	var palm: Variant = belt.get(&"palm") if belt else null
	return palm is Node and palm.has_method(&"has") and palm.call(&"has", self)


## It is the player's now.
func thrown(who: Node, velocity: Vector3) -> void:
	set_meta(&"by", who)
	let_go(velocity, who, 0.12)


func take_hit(hit: Hit) -> float:
	if state == State.GONE:
		return 0.0
	match hit.kind:
		Hit.PILE, Hit.SPIKE, Hit.REBOUND, Hit.SLAM, Hit.TEAR:
			if state == State.RACK:
				_cut(hit)
			else:
				_batted(hit)
			return hit.amount
		Hit.BLAST when hit.amount >= NEAR and state == State.RACK and hit.at.distance_to(global_position) * 2.0 > TOUCH:
			# `hit.at` is half way to where it went off.
			if is_instance_valid(by) and by is Balloonist and (by as Balloonist).bomb_count() > Balloonist.KEEPS:
				_cut(hit)
			return hit.amount
		Hit.BLAST when hit.amount >= NEAR:
			set_off(randf_range(0.04, 0.11), hit.by)
			hit.broke = true
			return hit.amount
	if hit.push > 0.0:
		apply_impulse(hit.dir * hit.push, hit.at - global_position)
	if state == State.HELD:
		return 0.0
	hp -= hit.amount
	if hp <= 0.0:
		set_off(0.03, hit.by)
		hit.broke = true
	return hit.amount


## Knocked off its clamp: it falls, a little to the side.
func _cut(hit: Hit) -> void:
	if hit.by:
		set_meta(&"by", hit.by)
	Fx.play(&"balloon_cut", lug(), 1.0, hit.dir)
	let_go(linear_velocity + Vector3(hit.dir.x, 0.0, hit.dir.z) * 2.5, hit.by)


## Struck by the pile or the shockwave: it flies off that way and is live.
func _batted(hit: Hit) -> void:
	if is_instance_valid(hit.by):
		_taken_from(by, hit.by, state)
	var speed := clampf(maxf(hit.push, hit.amount * 14.0) / KG, 12.0, 34.0)
	var way := (hit.dir + Vector3.UP * 0.18).normalized() if hit.dir != Vector3.ZERO else Vector3.UP
	if hit.by:
		set_meta(&"by", hit.by)
	let_go(way * speed, hit.by, 0.05)
	angular_velocity = way.cross(Vector3.UP) * -6.0
	Fx.play(&"balloon_cut", global_position, 0.6, way)


func _physics_process(dt: float) -> void:
	if state == State.GONE:
		return
	_age += dt
	_armed_in -= dt
	if state == State.HELD:
		if _palm and not Wreck.is_kept(self):
			_fly(0.12)
	elif state != State.RACK and Wreck.is_kept(self) and _in_palm():
		caught(credit())
	if _fuse < INF:
		_fuse -= dt
		if _fuse <= 0.0:
			_blow()
			return
	_last_v = linear_velocity
	if global_position.y < -30.0:
		queue_free()
		return
	# The lamp: dark on the rack, steady while it falls, faster and faster when it is about to go.
	var lit := 0.08
	match state:
		State.AIR:
			lit = 1.0
		State.LYING:
			var rate := 3.0 + 9.0 * clampf(1.0 - _fuse / 4.0, 0.0, 1.0)
			lit = 1.0 if fmod(_age * rate, 1.0) < 0.5 else 0.05
		State.HELD:
			lit = 0.35
	_lamp(lit)


func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	if state == State.RACK:
		for i in s.get_contact_count():
			# A slab, a car, a wall it is swung into. Not the exo that lands on it.
			if s.get_contact_collider_object(i) is CharacterBody3D or s.get_contact_collider_object(i) is AirBomb:
				continue
			var hard := (_last_v - s.get_contact_collider_velocity_at_position(i)).dot(s.get_contact_local_normal(i))
			if absf(hard) > HARD_RACK:
				_fuse = minf(_fuse, 0.0)
		return
	if state != State.AIR and state != State.LYING:
		return
	for i in s.get_contact_count():
		var other := s.get_contact_collider_object(i)
		if other is AirBomb and other.state == State.RACK:
			continue
		var n := s.get_contact_local_normal(i)
		var rel := _last_v - s.get_contact_collider_velocity_at_position(i)
		var speed := absf(rel.dot(n))
		if _armed_in <= 0.0 and speed > HARD:
			_fuse = minf(_fuse, 0.0)
			return
		if state == State.AIR and _age > 0.1:
			_lie_down.call_deferred()
			return


func _lie_down() -> void:
	if state != State.AIR:
		return
	state = State.LYING
	remove_from_group(&"catchable")
	Wreck.adopt(self, &"metal")
	add_to_group(&"catchable")  # the palm may still take it
	_fuse = minf(_fuse, 4.0)
	_age = 0.0


func _blow() -> void:
	if state == State.GONE:
		return
	state = State.GONE
	var at := global_position
	var cause := credit()
	collision_layer = 0
	collision_mask = 0
	went_off.emit(at)
	if Game.home().is_inside_tree():
		boom(at, cause, self)
	# Out of the world now, freed a little later: the palm that threw it may still have it on a
	# list of things that pass through each other, and stumbles over a freed one.
	get_tree().create_timer(1.0).timeout.connect(queue_free)
	get_parent().remove_child.call_deferred(self)


## The explosion by itself: the exo feels `HARM`, robots and walls a good deal more. A whole rack that
## goes off in one moment is one big blow for the exo, not four.
static func boom(at: Vector3, cause: Node = null, via: Node = null) -> void:
	var now := Engine.get_physics_frames()
	Wreck.blast(at, REACH, HARM * (0.25 if absi(now - _boomed) < 40 else 1.0), 1500.0, cause)
	_boomed = now
	Wreck.hit(at, Vector3.DOWN, HEAVY, 3.4, Hit.BLAST, cause)
	var done: Array[Node] = []
	for n in Phys.around(Game.home(), at, REACH, Layers.ROBOTS, 32):
		var r := Phys.receiver(n)
		if r == null or done.has(r):
			continue
		done.append(r)
		var away := n.global_position - at
		var near := clampf(1.0 - away.length() / (REACH * 1.25), 0.12, 1.0)
		var h := Hit.make(Hit.BLAST, HEAVY * near, n.global_position, away, cause, via, 900.0 * near)
		h.radius = REACH
		Hit.deal(r, h)
