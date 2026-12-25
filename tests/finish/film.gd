extends "res://tests/motion/film.gd"
## Films tearing, holding, throwing and finishing from inside the suit, like tests/motion/film.gd:
##   bash tests/finish/film.sh arm arm.png --from=0.0 --every=3 --count=12

func _ready() -> void:
	var a: Dictionary = Game.args
	take = str(a.get("take", "arm"))
	yard = (load("res://core/standins/yard.gd") as GDScript).new()
	yard.set(&"with_exo", false)
	add_child(yard)
	_grid(yard)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	FinishTakes.new().call("take_" + take, self)
	yard.add_child(exo)
	exo.eye.yaw = float(a.get("yaw", exo.get_meta(&"yaw", 0.0)))
	exo.eye.pitch = float(a.get("pitch", exo.get_meta(&"pitch", 0.0)))
	exo.brain = _drive
	clock = -lead
	await _film(a)

## Turns the eye to a place at once.
func look(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

func brute(at_: Vector3, yaw := PI) -> TestBrute:
	var r := TestBrute.new()
	r.position = at_
	r.rotation.y = yaw
	yard.add_child(r)
	return r
