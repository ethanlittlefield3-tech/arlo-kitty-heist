class_name InsideThing extends RigidBody3D
## The body of a thing in a room, for as long as the exo or a fight is near it. Asleep until
## something touches it. It has no picture of its own: CityInside draws it as a row of its kind.
## Hook, palm, puck, tether and piledriver treat it like any loose thing, also while it still
## hangs on a wall or a ceiling (`loose`): a good pull and it comes down.

const KICK := 22.0                    ## No single blow sends a thing off faster than this, m/s.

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

func push_mass() -> float: return mass

func push(impulse: Vector3, at := Vector3.INF) -> void:
	if gone: return
	var kick := impulse.length() / mass
	if freeze:
		var tick := Engine.get_physics_frames()
		_strain = kick + maxf(0.0, _strain - float(tick - _strain_at) * 0.2); _strain_at = tick
		if _strain < 1.6: return
		let_go()
	if kick > KICK: impulse *= KICK / kick
	sleeping = false
	apply_impulse(impulse, at - global_position if at != Vector3.INF else Vector3.ZERO)
	Wreck.pushed(self, impulse / mass)

## Off the wall, off the ceiling.
func let_go() -> void:
	if not freeze: return
	freeze = false; sleeping = false
	Fx.play(&"metal_snap" if kind.stuff == &"metal" else &"crack", global_position, 0.4)
	inside.stir(self)

func take_hit(hit: Hit) -> float:
	if gone: return 0.0
	if hit.push > 0.0 and hit.dir != Vector3.ZERO: push(hit.dir * hit.push, hit.at)
	elif freeze and hit.amount > 6.0: let_go()
	else: sleeping = false
	if hit.amount < 2.0 or kind.hp > 1e5: return hit.amount
	hp -= hit.amount
	if hp <= 0.0 and kind.act == &"jet": hp = 1e9; burn = 2.8; Fx.loop(&"extinguisher", self, Vector3.ZERO); return hit.amount
	if hp <= 0.0:
		hit.broke = true
		inside.crumble(self, hit.dir, clampf(hit.amount / 40.0, 0.7, 2.5), hit.by)
	return hit.amount

## Wreck tells: it was stopped by something.
func crashed(points: float, _at: Vector3, dir: Vector3, other: Object) -> void:
	if gone or kind.snap == INF: return
	var speed := sqrt(maxf(points, 0.0) * 6000.0 / maxf(mass, 1.0))
	if speed < kind.snap: return
	if other is InsideThing and (other as InsideThing).mass < mass * 0.6: return     # it goes through small things
	inside.crumble(self, dir, clampf(speed / kind.snap, 0.8, 2.2), null)

## The resonator: what is brittle does not take it for long.
func shake(at: Vector3, power: float, delta: float) -> void:
	var brittle := 60.0 if kind.stuff == &"glass" or kind.stuff == &"concrete" else 16.0
	take_hit(Hit.make(Hit.SHAKE, brittle * power * delta + 2.0, at))
