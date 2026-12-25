class_name FlyerReact
extends RobotReact
## What the four robots of the air have in common. Nothing trips them and nothing buries them. On
## fire they race off to blow it out, through water if there is some; what burns on the street
## carries them up, or sets them alight when they come too low; and an open palm has them down out
## of the sky, slowly, because there is nothing up there they could hold on to.

const RACE := 1.5              ## times as fast as it flies otherwise, when it burns
const WIND := 7.0              ## m/s: faster than this the wind takes the flames
const WATER := 45.0            ## metres it goes for water
const WARM := 13.0             ## metres over a fire at which its warm air is felt
const LIFTS := 6.0             ## m/s² that lifts a flyer over a good fire

## m/s² the open palm draws it with, on top of what the palm does to every robot.
var comes := 4.0
## Metres over the street in which flames get at it.
var singes := 2.2

var _flies := false            # a reaction has told it where to fly in this tick
var _jet: WaterJet
var _bend := 1.0
var _warm := 0.0               # how much warm air is under it


func _ready() -> void:
	walks = false
	stumbles = false
	falls = false
	smash = 0.0
	arms = 0.0
	top_speed = 11.0
	_bend = 1.0 if int(_phase * 100.0) % 2 == 0 else -1.0
	super()


func tick(dt: float) -> void:
	_flies = false
	super(dt)
	# Busy with its own body it hangs where it is.
	if busy and not _flies and not robot.dead:
		(robot as Flyer).brake()


## Flies there in place of what its brain has in mind.
func _fly(to: Vector3, speed: float) -> void:
	_flies = true
	(robot as Flyer).fly_to(to, speed, 2.0)


func _more(dt: float) -> void:
	if fire > 0.1:
		fire = maxf(fire - dt * clampf((robot.velocity().length() - WIND) / 4.0, 0.0, 1.5), 0.05)
	if _n % 6 == 0:
		_warm = _over_fire()
	if _warm > 0.0:
		robot.core.apply_central_force(Vector3.UP * robot.mass_total * LIFTS * _warm)


## How much warm air is under it, 0..1.5, and what burns there gets at it when it is low.
func _over_fire() -> float:
	var at := robot.center()
	var out := 0.0
	for p in FirePatch.all:
		out += _rises(at, p.global_position, p.wide) * p.strong()
		if fire <= 0.0 and not fireproof and p.strong() > 0.3 and p.reaches(foot(), reach() * 0.6, singes):
			burn(5.0, p.by if is_instance_valid(p.by) else null)
	for c in get_tree().get_nodes_in_group(&"car"):
		if c is BigCar and (c as BigCar).state == BigCar.BURNING:
			out += _rises(at, GadgetKit.middle(c), 2.4)
	return minf(out, 1.5)


func _rises(at: Vector3, from: Vector3, wide: float) -> float:
	var up := at.y - from.y
	if up < 0.0 or up > WARM:
		return 0.0
	return clampf(1.4 - Vector2(at.x - from.x, at.z - from.z).length() / (wide + reach() * 0.7), 0.0, 1.0) * (1.0 - up / WARM)


## Off, as fast as it can: into the water of a broken hydrant, or in wide bends until it is out.
func _flee_fire(_dt: float) -> bool:
	if _n % 15 == 0 or not is_instance_valid(_jet) or not _jet.runs():
		_jet = _water_ahead()
	var me := robot.core.global_position
	if _jet:
		var to := _jet.global_position + Vector3.UP * clampf(_jet.high() * 0.6, 1.5, 5.0)
		_fly(to, top_speed * RACE)
		looks_at = to
	else:
		var f := robot.velocity() * Vector3(1, 0, 1)
		f = f.normalized() if f.length() > 2.0 else -robot.core.global_basis.z
		var on := f.rotated(Vector3.UP, _bend * 0.5)
		_fly(me + on * 24.0 + Vector3.UP * (4.0 if me.y - (robot as Flyer).ground_at(me) < 9.0 else -1.0), top_speed * RACE)
	(robot as Flyer).face((robot as Flyer).want_vel)
	return true


func _water_ahead() -> WaterJet:
	var best: WaterJet = null
	var least := WATER
	for j in WaterJet.all:
		var d := j.global_position.distance_to(robot.center())
		if j.runs() and d < least:
			least = d
			best = j
	return best


## There is nothing up there it could hold on to: the magnet has it down, bit by bit.
func _lean_from_palm(dt: float) -> bool:
	super(dt)
	var belt := _belt()
	if belt == null or belt.palm == null:
		return false
	var hand: Vector3 = belt.palm.call(&"_palm")
	robot.core.apply_central_force((hand - robot.center()).normalized() * robot.mass_total * comes)
	return false
