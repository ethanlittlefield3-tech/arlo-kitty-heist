class_name ReboundPlate
extends Node
## The plate on the left forearm. Hold it up and it eats what comes from the front, and keeps it.
## Let go and everything it kept goes back out in one shockwave, the way you look.
## Up in the very moment a blow lands, it keeps double and sends shots back where they came from.
## It eats a fall too: look down, plate up, land, let go, and the street throws you.

var exo: Exo
var up := false
var open := 0.0                      ## how far it is unfolded, 0 to 1
var stored := 0.0                    ## points kept
var up_for := 0.0
var last_eat := 99.0
var let_go_t := 99.0
var gave := 0.0                      ## how full it was when it was let go, for a quarter of a second

var _loop: Object
var _wait := 0.0

func reset() -> void:
	up = false
	open = 0.0
	stored = 0.0
	gave = 0.0
	_quiet()

## Up, and in the way of what comes. It swings aside while the pile strikes past it.
func covers() -> bool:
	if not up:
		return false
	match exo.pile.state:
		PileDriver.State.LUNGE, PileDriver.State.STRIKE, PileDriver.State.SLAM:
			return false
		PileDriver.State.BACK:
			return exo.pile.t > exo.pile.back_time * 0.6
	return true

func level() -> float:
	return clampf(stored / exo.tune.plate_full, 0.0, 1.0)

func tick(dt: float) -> void:
	last_eat += dt
	let_go_t += dt
	_wait -= dt
	if let_go_t > 0.25:
		gave = 0.0
	var want := exo.inp.plate and exo.alive and _wait <= 0.0
	if want and not up:
		_raise()
	elif not want and up:
		_lower()
	var goal := 0.0
	if up:
		goal = 1.0 if covers() else 0.3
	open = move_toward(open, goal, dt / (0.11 if up else 0.16))
	if up:
		up_for += dt
		exo.slow = minf(exo.slow, 0.66)
		if _loop:
			_loop.set(&"level", 0.25 + level() * 0.75)
		_ram()
	else:
		up_for = 0.0

func _raise() -> void:
	up = true
	up_for = 0.0
	exo.plate_up.emit()
	_loop = Fx.loop(&"plate_hold", exo.palm_l)
	Fx.play(&"plate_up", exo.palm_l.global_position, 1.0, exo.eye.forward())
	exo.eye.push(Vector3(0.0, -0.25, 0.35), Vector3(-0.15, -0.1, 0.25))

func _lower() -> void:
	up = false
	_quiet()
	exo.plate_down.emit()
	if stored >= 10.0:
		_let_out()
	else:
		Fx.play(&"plate_down", exo.palm_l.global_position, 0.6)

func _quiet() -> void:
	if _loop:
		_loop.call(&"stop")
	_loop = null

## Asked by the exo for every blow. `dir` is the way the blow travels.
func eat(h: Hit, dir: Vector3) -> bool:
	if not covers():
		return false
	var f := exo.eye.forward()
	if not _in_front(h, dir, f):
		return false
	var perfect := up_for <= exo.tune.perfect
	var had := level()
	stored = minf(exo.tune.plate_full, stored + h.amount * (2.0 if perfect else 1.0) + 2.0)
	last_eat = 0.0
	var at := exo.eye.eye_now() + f * 0.9 - dir * 0.2
	var hard := clampf(h.amount / 40.0, 0.15, 1.5)
	exo.add_impulse(dir * h.push * (0.1 if perfect else 0.3))
	exo.eye.knock(dir, hard * 0.35)
	exo.plate_ate.emit(h.amount, at, perfect)
	exo.plate_stored.emit(level())
	Fx.play(&"plate_catch", at, clampf(hard * (1.6 if perfect else 1.0), 0.3, 2.5), -dir)
	if perfect:
		# Its own blow throws it out of step: the moment for the pile.
		var who := Phys.robot_of(h.by)
		if who and who.has_method(&"open_up"):
			who.call(&"open_up", 1.6, &"guard")
		exo.pile.gift = exo.tune.gift
		exo.pile_stage.emit(3)
		Game.slowmo(0.35, 0.16)
	elif h.amount >= 25.0:
		Game.hitstop(0.04)
	if level() >= 1.0 and had < 1.0:
		Fx.play(&"plate_full", at, 1.0, f)
	return true

## Does it come from where the plate is held? What comes up out of the street or down on the head has
## no side of its own: there it counts who dealt it, so that looking at him is always enough.
func _in_front(h: Hit, dir: Vector3, f: Vector3) -> bool:
	var arc := deg_to_rad(exo.tune.plate_arc)
	if (-dir).angle_to(f) <= arc:
		return true
	if absf(dir.y) < 0.75 * dir.length() or not h.by is Node3D or h.by == exo:
		return false
	var who: Vector3 = h.by.call(&"center") if h.by.has_method(&"center") else (h.by as Node3D).global_position
	return (who - exo.eye.eye_now()).angle_to(f) <= arc

## Plate first into something at speed: the thing takes the ram, the plate keeps the shock.
func _ram() -> void:
	var speed := exo.velocity.length()
	if speed < 13.0 or _wait > 0.0:
		return
	var way := exo.velocity / speed
	var f := exo.eye.forward()
	if way.dot(f) < 0.5:
		return
	var from := exo.chest()
	var r := exo.ray(from, from + way * (1.25 + speed / 60.0), Layers.ROBOTS | Layers.LOOSE)
	if r.is_empty():
		return
	_wait = 0.0
	if last_eat < 0.35:
		return
	last_eat = 0.0
	var h := Hit.make(Hit.SLAM, 1.6 * speed, r.position, way, exo, exo, exo.tune.mass * speed * 0.9, 0.7)
	h.speed = speed
	PileDriver.deal(r.collider, h)
	stored = minf(exo.tune.plate_full, stored + speed * 0.8)
	exo.plate_stored.emit(level())
	exo.velocity *= 0.45
	Fx.play(&"plate_catch", r.position, 1.4, r.normal)
	Game.hitstop(0.06)

func on_land(speed: float) -> void:
	if up and speed > 9.0 and exo.eye.pitch < -0.7:
		stored = minf(exo.tune.plate_full, stored + (speed - 6.0) * 2.4)
		last_eat = 0.0
		exo.plate_stored.emit(level())
		Fx.play(&"plate_catch", exo.global_position + Vector3.UP * 0.4, clampf(speed / 20.0, 0.5, 2.0), Vector3.UP)

func _let_out() -> void:
	var p := level()
	stored = 0.0
	gave = p
	let_go_t = 0.0
	_wait = 0.12
	var f := exo.eye.forward()
	var at := exo.eye.eye_now() + f * 0.8 + Vector3.DOWN * 0.25
	var reach := lerpf(7.0, 17.0, p)
	exo.blast(at, reach, lerpf(3500.0, 15000.0, p), lerpf(45.0, 200.0, p), Hit.REBOUND, f, deg_to_rad(lerpf(38.0, 52.0, p)))
	_send_back(at, f, reach)
	# The wave pushes both ways: away from what you face, or up off the street.
	var hit := exo.ray(at, at + f * 4.5)
	var firm := 0.35 if hit.is_empty() else lerpf(1.0, 0.45, hit.distance / 4.5)
	exo.kick(-f * lerpf(5.0, 21.0, p) * firm)
	exo.air_jumps = exo.tune.air_jumps
	exo.plate_let_go.emit(at, f, p)
	exo.plate_stored.emit(0.0)
	Fx.play(&"plate_release", at, 0.6 + p * 2.2, f)
	if not hit.is_empty():
		Fx.hit(hit.position, hit.normal, 1.0 + p * 2.0, hit.collider)
	Game.hitstop(0.03 + 0.05 * p)
	exo.eye.push(Vector3(0, 0, 1.0 + p * 2.0), Vector3(0.8 + p, 0.0, 0.0))

## Rockets and bombs in the wave fly back the way you look.
func _send_back(at: Vector3, f: Vector3, reach: float) -> void:
	for b in Phys.around(exo, at + f * reach * 0.5, reach * 0.6, Layers.SHOTS, 24):
		if b.is_in_group(&"catchable") and b.has_method(&"thrown") and (b.global_position - at).normalized().dot(f) > 0.4:
			b.call(&"thrown", exo, f * 45.0)

## Everything it has kept, for the fist: answers how full it was.
func spend() -> float:
	var p := level()
	if stored > 0.0:
		stored = 0.0
		exo.plate_stored.emit(0.0)
	return p

## Down without giving anything back: the left hand is needed for something else (core/hands.gd).
## What it has stored waits for the next time.
func fold() -> void:
	if not up:
		return
	up = false
	_quiet()
	exo.plate_down.emit()
	Fx.play(&"plate_down", exo.palm_l.global_position, 0.6)

func hud_state() -> Dictionary:
	return {up = up, charge = level()}
