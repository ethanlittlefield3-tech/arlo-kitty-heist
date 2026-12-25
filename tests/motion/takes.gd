class_name Takes
## The moves `film.gd` can film. Each sets the stage and says when which button is held.
## Time 0 is when the move begins.

const FAST := Vector2(0, 1)

func take_idle(_f: Node) -> void:
	pass

func take_look(f: Node) -> void:
	f.turn = func(t: float) -> Vector2: return Vector2(5.0, 0.0) if t > 0.0 and t < 0.25 else Vector2.ZERO

func take_run(f: Node) -> void:
	f.lead = 1.4
	f.move = func(_t: float) -> Vector2: return FAST

func take_stop(f: Node) -> void:
	f.lead = 1.4
	f.move = func(t: float) -> Vector2: return FAST if t < 0.0 else Vector2.ZERO

func take_strafe(f: Node) -> void:
	f.lead = 0.8
	f.move = func(t: float) -> Vector2: return Vector2(1, 0) if t < 0.0 else Vector2(-1, 0)

func take_jump(f: Node) -> void:
	f.press(&"jump", 0.0, 0.5)

func take_double(f: Node) -> void:
	f.press(&"jump", 0.0, 0.3)
	f.press(&"jump", 0.42, 0.7)

func take_land(f: Node) -> void:
	f.exo.position = Vector3(0, 14, 0)
	f.lead = 1.0

func take_thrust(f: Node) -> void:
	f.press(&"thrust", 0.0, 0.05)

func take_thrustside(f: Node) -> void:
	f.move = func(_t: float) -> Vector2: return Vector2(1, 0)
	f.press(&"thrust", 0.0, 0.05)

func take_wallkick(f: Node) -> void:
	f.block(Vector3(3.2, 6, -8), Vector3(2, 12, 30))
	f.lead = 0.9
	f.move = func(t: float) -> Vector2: return Vector2(0.6, 1).normalized() if t < 0.75 else FAST
	f.press(&"jump", 0.0, 0.25)
	f.press(&"jump", 0.6, 0.8)

func take_scrape(f: Node) -> void:
	f.exo.position = Vector3(0, 9, 0)
	f.block(Vector3(2.0, 6, -8), Vector3(2, 24, 40))
	f.move = func(_t: float) -> Vector2: return Vector2(0.8, 0.6)

func take_mantle(f: Node) -> void:
	f.block(Vector3(0, 1.5, -6.5), Vector3(8, 3.0, 6))
	f.lead = 0.35
	f.move = func(_t: float) -> Vector2: return FAST
	f.press(&"jump", 0.0, 0.3)

func take_jab(f: Node) -> void:
	f.block(Vector3(0, 3, -4.0), Vector3(10, 6, 1.4))
	f.press(&"pile", 0.0, 0.05)

func take_jabs(f: Node) -> void:
	f.crate(Vector3(0, 1.0, -3.6), Vector3(2, 2, 2), 1400.0)
	for i in 4:
		f.press(&"pile", i * 0.3, i * 0.3 + 0.05)

## One, two, and the third in its moment.
func take_third(f: Node) -> void:
	f.robot(Vector3(0, 0, -4.4))
	f.press(&"pile", 0.0, 0.05)
	f.press(&"pile", 0.28, 0.33)
	f.press(&"pile", 0.84, 0.89)

## One, two, three, with no ear for it.
func take_mash(f: Node) -> void:
	f.robot(Vector3(0, 0, -4.4))
	for i in 5:
		f.press(&"pile", i * 0.2, i * 0.2 + 0.05)

## A full ram into a robot that stands open.
func take_through(f: Node) -> void:
	var r: Robot = (load("res://tests/motion/strider.gd") as GDScript).new()
	r.position = Vector3(0, 0, -9.0)
	f.yard.add_child(r)
	f.at(0.9, func() -> void: r.open_up(3.0, &"trip"))
	f.press(&"pile", 0.0, 1.15)

func take_ram(f: Node) -> void:
	f.robot(Vector3(0, 0, -10.0))
	f.press(&"pile", 0.0, 1.15)

func take_ramwall(f: Node) -> void:
	f.block(Vector3(0, 3, -4.6), Vector3(10, 6, 1.4))
	f.press(&"pile", 0.0, 1.1)

func take_slam(f: Node) -> void:
	f.exo.position = Vector3(0, 12, 0)
	f.exo.set_meta(&"pitch", -1.1)
	f.lead = 0.02
	f.press(&"pile", 0.0, 0.5)
	f.crate(Vector3(1.5, 0.5, -3), Vector3.ONE, 300.0)

func take_plate(f: Node) -> void:
	f.press(&"plate", 0.0, 1.2)
	for i in 3:
		f.at(0.45 + i * 0.16, func() -> void: f.hit(18.0, f.exo.global_position + Vector3(0, 2, -20), 300.0))

func take_perfect(f: Node) -> void:
	f.press(&"plate", 0.0, 0.8)
	f.at(0.1, func() -> void: f.hit(45.0, f.exo.global_position + Vector3(3, 2, -20), 2000.0))

func take_grapple(f: Node) -> void:
	f.block(Vector3(0, 12, -34), Vector3(16, 24, 4))
	f.exo.set_meta(&"pitch", 0.34)
	f.press(&"grapple", 0.0, 6.0)

func take_swing(f: Node) -> void:
	f.block(Vector3(-4, 26, -22), Vector3(5, 3, 5))
	f.exo.position = Vector3(0, 14, 0)
	f.exo.set_meta(&"pitch", 0.55)
	f.exo.set_meta(&"yaw", 0.16)
	f.lead = 0.1
	f.press(&"grapple", 0.0, 2.6)
	f.turn = func(t: float) -> Vector2: return Vector2(0.4, -2.4) if t > 0.2 and t < 0.5 else Vector2.ZERO

func take_haul(f: Node) -> void:
	f.crate(Vector3(-2, 0.8, -22), Vector3(2.0, 1.5, 4.2), 1400.0)
	f.exo.set_meta(&"yaw", 0.09)
	f.exo.set_meta(&"pitch", -0.05)
	f.press(&"grapple", 0.0, 4.0)
	f.press(&"pile", 1.6, 3.6)

func take_throw(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"throw"))

func take_palm(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"palm"))
	f.at(1.2, func() -> void: f.exo.pose_l(&""))

func take_tether(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"tether"))

func take_puck(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"puck"))

func take_stay(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"stay"))

func take_flip(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"flip"))

func take_resonator(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pose_l(&"resonator"))

func take_gift(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.pile.gift = f.exo.tune.gift)

func take_refused(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.thrust_refused.emit())

func take_worn(f: Node) -> void:
	f.at(-0.3, func() -> void:
		f.exo.hull = f.exo.tune.hull * 0.12
		f.exo.set(&"_since_hurt", -99.0))
	f.at(0.0, func() -> void: f.exo.arms._glitch_in = 0.0)

## Straight into a wall, and there it stands.
func take_crowd(f: Node) -> void:
	f.block(Vector3(0, 3, -7.0), Vector3(12, 6, 1))
	f.lead = 0.4
	f.move = func(_t: float) -> Vector2: return Vector2(0, 1)

## What the hands do for want of anything else: --what=0 to 3.
func take_bored(f: Node) -> void:
	var what := int(str(Game.args.get("what", "0")))
	f.at(0.0, func() -> void:
		f.exo.arms._did = what
		f.exo.arms.quiet = 60.0)

func take_hurt(f: Node) -> void:
	f.at(0.0, func() -> void: f.hit(25.0, f.exo.global_position + Vector3(20, 2, -8), 1500.0))

func take_death(f: Node) -> void:
	f.at(0.0, func() -> void: f.hit(150.0, f.exo.global_position + Vector3(4, 2, -20), 2500.0))

func take_respawn(f: Node) -> void:
	f.at(0.0, func() -> void: f.exo.respawn(Transform3D.IDENTITY))
