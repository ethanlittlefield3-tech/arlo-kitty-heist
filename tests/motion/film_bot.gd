extends "res://tests/motion/film.gd"
## Films a robot from outside: how it walks, takes a blow, sags, hangs on the hook, falls.
##   bash tests/motion/film.sh --bot walk walk.png --from=0 --every=6 --count=10 --kind=strider
## `kind` is strider, flyer, or any robot of the game. `cam=x,y,z` is where the camera stands,
## seen from the robot. `kit=0` films it without the kit, to compare. `at=x,y,z` is where the robot
## starts, and `exo=x,y,z` puts the stand-in player there for it to fight. `fov=30` looks closer.

var bot: Robot
var cam: Camera3D
var from_bot := Vector3(-8.0, 0.2, -3.0)
var follow := true
var pull_to := Vector3.INF
var start := Vector3.ZERO          # where its middle was at first
var _mid := Vector3.ZERO

func _ready() -> void:
	var a: Dictionary = Game.args
	take = str(a.get("take", "stand"))
	yard = (load("res://core/standins/yard.gd") as GDScript).new()
	yard.set(&"with_exo", a.has("exo"))
	add_child(yard)
	_grid(yard)
	if a.has("exo"):
		Game.exo.global_position = _place(a.exo)
	var kind := str(a.get("kind", "strider"))
	match kind:
		"strider": bot = MotionStrider.new()
		"flyer": bot = MotionFlyer.new()
		_: bot = Game.spawn(StringName(kind), _place(a.get("at", "0,0,0"))) as Robot
	if bot.get_parent() == null:
		bot.position = Vector3(0, 9, 0) if kind == "flyer" else Vector3.ZERO
		yard.add_child(bot)
	if kind == "flyer":
		bot.react.walks = false
	if str(a.get("kit", "1")) == "0":
		bot.motion.on = false
	if a.has("cam"):
		from_bot = _place(a.cam)
	BotTakes.new().call("take_" + take, self)
	cam = Camera3D.new()
	cam.fov = float(a.get("fov", "52"))
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_mid = bot.center()
	start = _mid
	clock = -lead
	await _film(a)

static func _place(from: Variant) -> Vector3:
	var c := str(from).split(",")
	return Vector3(float(c[0]), float(c[1]), float(c[2]))

func _physics_process(dt: float) -> void:
	clock += dt
	for e: Array in events:
		if e.size() == 2 and clock >= e[0]:
			e.append(true)
			(e[1] as Callable).call()
	if pull_to.is_finite() and is_instance_valid(bot) and not bot.dead:
		var c := bot.core
		bot.hauled(true)
		c.linear_velocity += ((pull_to - c.global_position) * 14.0 - c.linear_velocity * 2.4) * dt + Vector3.UP * 9.8 * dt

func _process(_dt: float) -> void:
	if is_instance_valid(bot) and is_instance_valid(bot.core) and follow and not bot.core.loose:
		_mid = _mid.lerp(bot.center(), 0.2)
	cam.look_at_from_position(_mid + from_bot, _mid + Vector3.DOWN * 0.7)

## A blow of so many points on the part of that name, from that side.
func strike(id: StringName, points: float, dir: Vector3, push := 0.0, kind := Hit.PILE) -> void:
	if not is_instance_valid(bot) or bot.dead:
		return
	var p := bot.part(id) if bot.part(id) else bot.core
	var at := p.global_transform * p.center_of_mass - dir * 0.6
	p.take_hit(Hit.make(kind, points, at, dir, null, null, push))

func _row() -> String:
	return ""
