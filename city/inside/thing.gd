class_name InsideThing extends RigidBody3D
## The body of a thing in a room, for as long as the exo or a fight is near it. Asleep until
## something touches it. It has no picture of its own: CityInside draws it as a row of its kind.
## Hook, palm, puck, tether and piledriver treat it like any loose thing, also while it still
## hangs on a wall or a ceiling (`loose`): a good pull and it comes down.

const KICK := 32.0                    ## No single blow sends a thing off faster than this, m/s.
const SMACK := 9.0                    ## Thrown faster than this, also a light thing hurts, m/s.

var loose := true
var item := -1
var kind: InsideKind
var inside: CityInside
var hp := 1.0
var gone := false
var burn := 0.0                       ## seconds of jet it has left (a fire extinguisher that was hit)
var slow_for := 0.0                   ## seconds it has hardly moved
var _strain := 0.0
var _strain_at := 0
var _jet: Object                      # the sound and the cloud of an extinguisher

## Somebody else cleared it away (a Paver ate it): the room has to know, or it goes on drawing it.
func push_mass() -> float: return mass

## Somebody did away with it and never asked the rooms: the Paver's hopper swallowed it.
func _exit_tree() -> void:
	if item >= 0 and is_queued_for_deletion() and is_instance_valid(inside): inside.swallowed(self)

func push(impulse: Vector3, at := Vector3.INF) -> void:
	if gone: return
	var kick := impulse.length() / mass
	if freeze:
		var tick := Engine.get_physics_frames()
		_strain = kick + maxf(0.0, _strain - float(tick - _strain_at) * 0.2); _strain_at = tick
		if _strain < kind.cling: inside.sway.push(item, impulse * 0.3 / mass); return
		let_go()
	if kick > KICK: impulse *= KICK / kick
	sleeping = false
	apply_impulse(impulse, at - global_position if at != Vector3.INF else Vector3.ZERO)
	Wreck.pushed(self, impulse / mass)

## Off the wall, off the ceiling.
func let_go() -> void:
	if not freeze: return
	freeze = false; sleeping = false
	inside.hung[item] = 0; inside.sway.forget(item)
	Fx.play(&"metal_snap" if kind.stuff == &"metal" else &"crack", global_position, 0.4)
	inside.stir(self)

func take_hit(hit: Hit) -> float:
	if gone: return 0.0
	if hit.push > 0.0 and hit.dir != Vector3.ZERO: push(hit.dir * hit.push, hit.at)
	elif freeze and hit.amount > 6.0: let_go()
	else: sleeping = false
	if hit.amount < 2.0 or kind.hp > 1e5: return hit.amount
	hp -= hit.amount
	if hp <= 0.0 and kind.act == &"jet": hp = 1e9; burn = 2.8; _jet = Fx.loop(&"extinguisher", self, Vector3.ZERO); return hit.amount
	if hp <= 0.0:
		hit.broke = true
		inside.crumble(self, hit.dir, clampf(hit.amount / 40.0, 0.7, 2.5), hit.by)
	return hit.amount

## Wreck tells: it was stopped by something.
func crashed(points: float, at: Vector3, dir: Vector3, other: Object) -> void:
	if gone: return
	var speed := sqrt(maxf(points, 0.0) * 6000.0 / maxf(mass, 1.0))
	if speed > SMACK and has_meta(&"by"): _smack(points, speed, at, dir, other)
	if gone or speed < kind.snap: return
	if other is InsideThing and (other as InsideThing).mass < mass * 0.6: return     # it goes through small things
	inside.crumble(self, dir, clampf(speed / kind.snap, 0.8, 2.2), null)

## By its weight alone a chair is nothing to a robot, but it is a chair in the face: whatever somebody
## threw hurts, half a jab for a stool and two for a full fridge.
func _smack(points: float, speed: float, at: Vector3, dir: Vector3, other: Object) -> void:
	var by: Variant = get_meta(&"by")
	var worth := clampf(8.0 + mass * 0.22, 9.0, 38.0) * clampf(speed / 24.0, 0.6, 1.3)
	if worth <= points or Phys.robot_of(other) == null: return
	Hit.deal(other, Hit.make(Hit.CRUSH, worth - (points if points > 4.0 else 0.0), at, dir, by as Node if is_instance_valid(by) else null, self, mass * speed * 0.5))

## The jet is empty, or the thing is gone.
func hush() -> void:
	burn = 0.0
	if _jet: _jet.call(&"stop"); _jet = null

## The resonator: what is brittle does not take it for long.
func shake(at: Vector3, power: float, delta: float) -> void:
	var brittle := 60.0 if kind.stuff == &"glass" or kind.stuff == &"concrete" else 16.0
	take_hit(Hit.make(Hit.SHAKE, brittle * power * delta + 2.0, at))
