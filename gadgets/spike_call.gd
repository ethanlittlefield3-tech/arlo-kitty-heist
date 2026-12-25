class_name SpikeCall
extends Node3D
## The open palm calls the rail spikes back. With nothing else to catch, a spike that stands in a
## robot or a wall you look at tears loose and comes home, straight through whatever is in its way.
## In the hand it is one more piece on the ring; thrown, it stands in what it hits, and waits there
## for the hammer as if the fist had put it in.

const REACH := 45.0            ## metres
const NEAR := 5.5              ## closer than this the fist sees to it
const CONE := 0.42             ## radians
const START := 22.0            ## m/s, and faster all the way
const FASTER := 95.0           ## m/s²
const OUT := 38.0              ## points it tears out of what it stood in
const THROUGH := 60.0          ## and out of a robot it goes through
const THROWN := 45.0           ## and where it lands when it is thrown
const JOLT := 0.3              ## seconds a robot stops for it: too short to open it for the next blow
const KG := 45.0


class Flight extends RefCounted:
	var body: RigidBody3D
	var from: Node3D           ## what it stood in
	var v := START
	var t := 0.0
	var met: Array = []


var exo: Exo
var palm: MagnetPalm

var _home: Array[Flight] = []  ## on their way to the hand
var _out: Array[RigidBody3D] = []  ## thrown
var _loop: RefCounted


func _ready() -> void:
	exo = Game.exo as Exo
	if palm:
		palm.threw.connect(_on_threw)


func flying() -> int:
	return _home.size()


## The spike it would call now, or null.
func would_call() -> RailSpike:
	if exo == null or exo.pile == null:
		return null
	var xf := GadgetKit.eye(exo)
	var best: RailSpike = null
	var low := CONE
	for s in exo.pile.spikes:
		if not is_instance_valid(s) or not s.set_in or not is_instance_valid(s.on):
			continue
		var to := s.head() - xf.origin
		var far := to.length()
		if far < NEAR or far > REACH:
			continue
		var off := (-xf.basis.z).angle_to(to)
		if off < low:
			low = off
			best = s
	return best


## Calls one. False when none is in sight, or the hand would be too full.
func call_back() -> bool:
	if palm.held.size() + _home.size() >= MagnetPalm.MOST:
		return false
	var s := would_call()
	if s == null:
		return false
	var on := s.on
	var at := s.head()
	var way := (_hand() - at).normalized()
	exo.pile.spikes.erase(s)
	var f := Flight.new()
	f.from = Phys.owner_of(on)
	f.body = _make(Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), at))
	s.queue_free()
	_home.append(f)
	var h := Hit.make(Hit.SPIKE, OUT, at, way, exo, f.body, 2500.0, JOLT)
	h.shape = s.shape
	Hit.deal(on, h)
	Fx.play(&"spike_set", at, 1.0, way)
	Fx.play(&"magnet_on", _hand())
	return true


func _hand() -> Vector3:
	var m: Node3D = exo.palm_l
	return m.global_position if m else GadgetKit.eye(exo).origin


## A spike of its own: no weight to speak of, solid only once it is in the hand.
func _make(xf: Transform3D) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = KG
	b.name = &"Spike"
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze = true
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.set_meta(&"surface", &"metal")
	b.set_meta(&"spike", true)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.14, 0.14, RailSpike.LENGTH)
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = ExoParts.mesh(&"rail_spike")
	b.add_child(m)
	Game.home().add_child(b)
	b.global_transform = xf
	b.reset_physics_interpolation()
	return b


func _physics_process(dt: float) -> void:
	for f in _home.duplicate():
		_fly_home(f, dt)
	for n in range(_out.size() - 1, -1, -1):          # what is freed can't be erased from a typed list
		if n >= _out.size():
			continue
		if is_instance_valid(_out[n]):
			_fly_out(_out[n], dt)
		else:
			_out.remove_at(n)


func _fly_home(f: Flight, dt: float) -> void:
	if not is_instance_valid(f.body):
		_home.erase(f)
		return
	f.t += dt
	f.v += FASTER * dt
	var a := f.body.global_position
	var to := _hand() - a
	var step := f.v * dt
	if to.length() < step + 1.6:
		_home.erase(f)
		_arrive(f.body)
		return
	var way := to.normalized()
	var b := a + way * step
	_go_through(f, a, b, way)
	f.body.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), b)


## What it meets on its way takes it, and it goes on.
func _go_through(f: Flight, a: Vector3, b: Vector3, way: Vector3) -> void:
	var skip: Array[RID] = []
	for i in 3:
		var hit := Phys.ray(self, a, b, Layers.WORLD | Layers.ROBOTS | Layers.LOOSE, skip)
		if hit.is_empty():
			return
		skip.append(hit.rid)
		var who := Phys.owner_of(hit.collider)
		if f.met.has(who) or (who == f.from and f.t < 0.12):
			continue
		f.met.append(who)
		var h := Hit.make(Hit.SPIKE, THROUGH if who.is_in_group(&"robots") else 45.0, hit.position, way, exo, f.body, 3000.0, JOLT)
		h.shape = hit.shape
		h.radius = 0.4
		h.speed = f.v
		Hit.deal(hit.collider, h)
		Fx.play(&"spike_blast", hit.position, 0.7, -way)


## In the hand it is a thing like any other. A shut hand lets it fall.
func _arrive(b: RigidBody3D) -> void:
	b.freeze = false
	b.gravity_scale = 1.0
	Wreck.adopt(b, &"metal")
	if palm.on and palm.held.size() < MagnetPalm.MOST:
		palm.take(b)
		Fx.play(&"magnet_catch", b.global_position, 0.8)
	else:
		_goes_later(b)


func _goes_later(b: RigidBody3D) -> void:
	var tw := b.create_tween()
	tw.tween_interval(8.0)
	tw.tween_callback(b.queue_free)


func _on_threw(body: Node3D) -> void:
	if is_instance_valid(body) and body.has_meta(&"spike") and body is RigidBody3D:
		_out.append(body)
		(body as RigidBody3D).gravity_scale = 0.15


## Point first, and it stands in the first thing it meets.
func _fly_out(b: RigidBody3D, dt: float) -> void:
	var v := GadgetKit.speed(b)       # (its own `linear_velocity` is a step late: it has only just been thrown)
	if v.length() < 14.0:
		_out.erase(b)
		b.gravity_scale = 1.0
		_goes_later(b)
		return
	var way := v.normalized()
	b.angular_velocity = Vector3.ZERO
	b.global_basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var from := b.global_position - way * 0.5
	var hit := Phys.ray(self, from, b.global_position + v * dt * 1.6 + way * 0.6, Layers.WORLD | Layers.ROBOTS | Layers.LOOSE, [b.get_rid()])
	if hit.is_empty():
		return
	_out.erase(b)
	var h := Hit.make(Hit.SPIKE, THROWN, hit.position, way, exo, null, 3500.0, JOLT)
	h.shape = hit.shape
	h.speed = v.length()
	Hit.deal(hit.collider, h)
	Fx.play(&"spike_set", hit.position, 1.2, hit.normal)
	if is_instance_valid(hit.collider) and not h.broke:
		var s := RailSpike.new()
		s.exo = exo
		s.plant(hit.collider, hit.position, way, hit.shape)
		exo.pile.spikes.append(s)
		exo.spike_set.emit(s)
	b.queue_free()
