class_name SlowFall
extends Node
## When a big block of a building lets go in front of the player, time slows for a moment: you
## see it come, you can still get out from under it, and the machine has time for the work.

const SLOW := 0.32           ## This much of the usual speed,
const IN := 0.1              ## reached within so many seconds (all of them on the player's clock),
const HOLD := 0.95           ## held for so long,
const OUT := 0.55            ## and gone again within so many.
const AGAIN := 14.0          ## Seconds until the next one: more often it is a habit, not a moment.
const HEAVY := 700_000.0     ## A block of this weight is worth it (kg). So is
const PART := 0.35           ## this much of a whole building,
const LEAST := 120_000.0     ## if it weighs this much.
const FAR := 130.0           ## Metres. Further away it is part of the view.
const OVER_YOU := 28.0       ## Metres. Nearer than this it counts wherever you look.
const WIDE := 0.55           ## How far off the middle of the picture he still sees it (a cosine).

var rest := 0.0              ## Seconds until the next one may come.
var _t := INF                ## Seconds since it began.

func _ready() -> void:
	Wreck.let_go.connect(_on_let_go)

func _on_let_go(building: Node, at: Vector3, kg: float) -> void:
	if rest <= 0.0 and _is_big(building, kg) and _in_view(at) and bool(Controls.setting(&"slow_falls", true)):
		rest = AGAIN
		_t = 0.0

static func _is_big(building: Node, kg: float) -> bool:
	if kg >= HEAVY:
		return true
	var whole: Variant = building.get(&"full_kg") if is_instance_valid(building) else null
	return kg >= LEAST and whole != null and kg >= float(whole) * PART

func _in_view(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or (is_instance_valid(Game.exo) and Game.exo.get(&"alive") == false):
		return false
	var way := at - cam.global_position
	var far := way.length()
	return far < OVER_YOU or (far < FAR and way.dot(-cam.global_basis.z) > far * WIDE)

func _process(_dt: float) -> void:
	rest -= Game.real
	if _t > IN + HOLD + OUT:
		return
	_t += Game.real
	var deep := smoothstep(0.0, IN, _t) * (1.0 - smoothstep(IN + HOLD, IN + HOLD + OUT, _t))
	if deep > 0.0:
		Game.slowmo(lerpf(1.0, SLOW, deep), 0.1, true)
