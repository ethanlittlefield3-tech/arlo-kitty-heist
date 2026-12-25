class_name Rumble
extends Node
## What the hands feel on a controller: short knocks for blows, landings and catches, and a hum for
## what goes on (a ram that charges, a car going round on the cable). Two motors: `low` is the
## heavy one, `high` the light one. Off with the setting `rumble`, and with mouse and keys.
##   Controls.rumble.knock(0.6, 0.2, 0.15)      Controls.rumble.hum(&"pile", 0.0, 0.2)   0, 0 ends it

const STEP := 0.045            ## seconds between two words to the controller

## What the two motors do now, 0 to 1: tests read them.
var low := 0.0
var high := 0.0

var _knocks: Array[Dictionary] = []
var _hums := {}
var _wait := 0.0
var _shaking := false
var _exo: Node3D
var _dashes := 3.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.exo_changed.connect(_listen)
	Game.robot_spawned.connect(_listen_robot)
	if is_instance_valid(Game.exo):
		_listen(Game.exo)


func knock(heavy: float, light: float, seconds: float) -> void:
	if heavy < 0.03 and light < 0.03:
		return
	_knocks.append({low = clampf(heavy, 0.0, 1.0), high = clampf(light, 0.0, 1.0), left = seconds, all = seconds})
	if _knocks.size() > 12:
		_knocks.pop_front()


func hum(what: StringName, heavy: float, light: float) -> void:
	if heavy < 0.01 and light < 0.01:
		_hums.erase(what)
	else:
		_hums[what] = Vector2(clampf(heavy, 0.0, 1.0), clampf(light, 0.0, 1.0))


func still() -> void:
	_knocks.clear()
	_hums.clear()


func _process(dt: float) -> void:
	var real := minf(dt / maxf(Engine.time_scale, 0.02), 0.1)
	low = 0.0
	high = 0.0
	if get_tree().paused:
		still()
	elif is_instance_valid(_exo):
		_feel()
	for h: Vector2 in _hums.values():
		low = maxf(low, h.x)
		high = maxf(high, h.y)
	for i in range(_knocks.size() - 1, -1, -1):
		var k := _knocks[i]
		if float(k.get("wait", 0.0)) > 0.0:
			k.wait -= real
			continue
		k.left -= real
		if k.left <= 0.0:
			_knocks.remove_at(i)
			continue
		# Full at first, then it runs out.
		var fade: float = clampf(k.left / k.all * 1.6, 0.0, 1.0)
		low = maxf(low, k.low * fade)
		high = maxf(high, k.high * fade)
	_wait -= real
	if _wait > 0.0:
		return
	_wait = STEP
	var much := float(Controls.setting(&"rumble", 1.0)) if Controls.pad else 0.0
	if much > 0.0 and maxf(low, high) > 0.02:
		Input.start_joy_vibration(Controls.device, high * much, low * much, STEP * 3.0)
		_shaking = true
	elif _shaking:
		Input.stop_joy_vibration(Controls.device)
		_shaking = false


# ------------------------------------------------------------ the exo

func _listen(exo: Node3D) -> void:
	still()
	_exo = exo
	if exo == null or not exo.has_signal(&"pile_hit"):
		return
	exo.connect(&"landed", func(speed: float) -> void: knock((speed - 5.0) / 24.0, (speed - 9.0) / 60.0, 0.1 + clampf(speed / 160.0, 0.0, 0.15)))
	exo.connect(&"thrusted", func(_d: Vector3, _n: int) -> void: knock(0.28, 0.4, 0.13))
	exo.connect(&"thrust_refused", func() -> void: knock(0.2, 0.0, 0.07))
	# None left, and now there is one again: the only one of them that is news.
	_dashes = float(exo.get(&"charges"))
	exo.connect(&"thrust_changed", func(left: float) -> void:
		if _dashes < 1.0 and left >= 1.0:
			knock(0.0, 0.25, 0.05)
		_dashes = left)
	exo.connect(&"hurt", func(h: Hit) -> void: knock(0.35 + h.amount / 45.0, 0.3, 0.16 + clampf(h.amount / 300.0, 0.0, 0.2)))
	exo.connect(&"died", func() -> void: knock(1.0, 0.8, 0.7))
	exo.connect(&"grapple_fired", func() -> void: knock(0.0, 0.22, 0.05))
	exo.connect(&"grapple_bit", func(_a: Vector3, _n: Vector3, _t: Node) -> void: knock(0.25, 0.5, 0.08))
	exo.connect(&"pile_charge", func(level: float) -> void: hum(&"pile", level * 0.12, level * 0.24))
	exo.connect(&"pile_stage", func(_s: int) -> void: knock(0.0, 0.5, 0.05))
	exo.connect(&"pile_hit", func(h: Hit) -> void: knock(0.22 + h.amount / 150.0, 0.45, 0.09 + clampf(h.amount / 900.0, 0.0, 0.2)))
	if exo.has_signal(&"pile_beat"):             # the moment for the third punch
		exo.connect(&"pile_beat", func(n: int) -> void:
			if n == 3:
				knock(0.0, 0.6, 0.06))
	exo.connect(&"spike_driven", func(_s: Node3D) -> void: knock(1.0, 0.8, 0.3))
	exo.connect(&"slammed", func(_at: Vector3, level: float) -> void: knock(0.8 + level * 0.2, 0.5, 0.3))
	exo.connect(&"plate_ate", func(amount: float, _at: Vector3, perfect: bool) -> void: knock(0.25 + amount / 60.0, 0.9 if perfect else 0.3, 0.16 if perfect else 0.11))
	exo.connect(&"plate_let_go", func(_at: Vector3, _d: Vector3, power: float) -> void: knock(0.45 + power * 0.55, 0.5, 0.16 + power * 0.14))
	_listen_belt.call_deferred(exo)


func _listen_belt(exo: Node3D) -> void:
	if not is_instance_valid(exo):
		return
	var belt: Object = exo.get(&"belt")
	if not is_instance_valid(belt):
		return
	belt.connect(&"hauling", func(_b: Node3D) -> void: knock(0.5, 0.4, 0.14))
	belt.connect(&"threw", func(_b: Node3D, speed: float) -> void: knock(clampf(speed / 60.0, 0.2, 0.9), 0.4, 0.16))
	belt.connect(&"tethered", func(_a: Node3D, _b: Node3D) -> void: knock(0.2, 0.5, 0.08))
	belt.connect(&"puck_thrown", func() -> void: knock(0.1, 0.4, 0.07))
	belt.connect(&"palm_caught", func(_b: Node3D) -> void: knock(0.3, 0.45, 0.07))
	belt.connect(&"palm_threw", func(_b: Node3D) -> void: knock(0.4, 0.45, 0.1))


## It stands open for a heavy blow: two light ticks, when it is near enough to go for it.
func _listen_robot(r: Node3D) -> void:
	if not r.has_signal(&"opened"):
		return
	r.connect(&"opened", func(_why: StringName, _s: float) -> void:
		if is_instance_valid(_exo) and r.global_position.distance_to(_exo.global_position) < 35.0:
			knock(0.0, 0.55, 0.05)
			_knocks.append({low = 0.0, high = 0.7, left = 0.07, all = 0.07, wait = 0.13}))


## What goes on and on: read every frame, so it always ends when it ends.
func _feel() -> void:
	var haul: Object = null
	var belt: Object = _exo.get(&"belt")
	if is_instance_valid(belt):
		haul = belt.get(&"haul")
	if haul and haul.call(&"is_active"):
		hum(&"haul", float(haul.get(&"tension")) * 0.45, float(haul.get(&"tension")) * 0.1)
	else:
		hum(&"haul", 0.0, 0.0)
	if _exo.get(&"alive") == false:
		_hums.clear()
