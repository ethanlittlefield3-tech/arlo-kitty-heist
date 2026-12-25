class_name BalloonistReact
extends FlyerReact
## Cloth, a fire under it and four bombs on a rack. Whoever drops onto the bag is caught by it.
## Water puts the burner out, and it comes down until it has lit it again. Current opens the clamps
## of the rack, two at a time, and what it lost in weight it goes up.

const RELIGHTS := 6.0          ## seconds until its burner burns again
const COLD_GAS := 0.70         ## of the gas that carries it, while it does not
const DENT := 0.22             ## of the speed somebody lands on the bag with goes on to the whole

var _dark := 0.0
var _dented := -9.0


func _more(dt: float) -> void:
	super(dt)
	if _dark > 0.0 and not robot.dead:
		_dark -= dt
		robot.set(&"gas", minf(float(robot.get(&"gas")), Balloonist.NOMINAL * COLD_GAS))
		robot.set(&"_burn", 0.0)
		if _n % 40 == 0:
			# It tries, and it only clicks and steams.
			Fx.play(&"steam", robot.core.global_transform * Balloonist.PIVOT, 0.5, Vector3.UP)


func soak(seconds := WETS) -> void:
	if wet <= 0.0:
		_dark = RELIGHTS
		_bare(&"water")
	super(seconds)


func zap(points: float, by: Node = null) -> void:
	super(points, by)
	if robot.dead:
		return
	for i in 2:
		_let_one_go(by)


## The next bomb falls off its clamp.
func _let_one_go(who: Node) -> void:
	var b := robot as Balloonist
	for i in 4:
		if b.bombs[i]:
			Fx.play(&"balloon_cut", b.bombs[i].lug(), 1.0, Vector3.DOWN)
			robot.call(&"_open", i, b.bombs[i].linear_velocity, who)
			return


# ------------------------------------------------------------ the player on it

func _gives_way(part: RobotPart) -> bool:
	return part.id == &"bag"


## The bag takes him like a cushion: a dent that runs out over the cloth, and all of it dips. Into
## the cab he goes like into anything else, and that shakes the bombs under it loose.
func _run_down(part: RobotPart, speed: float, _stomp: bool) -> void:
	if part.id != &"bag":
		return
	var exo := Elements.player()
	if speed < 3.0 or _t - _dented < 0.5 or exo == null:
		return
	_dented = _t
	var into := (part.global_position - exo.global_position).normalized()
	for p: RobotPart in [robot.core, part]:
		p.push(into * speed * DENT * p.mass)
	_call(&"_strike", [part.global_transform.affine_inverse() * exo.global_position, clampf(speed / 24.0, 0.2, 0.7)])
	# Heard, not seen: chips and a dent in the air, where the cloth was a moment ago, would be wrong.
	Sfx.strike(exo.global_position, clampf(speed / 24.0, 0.2, 0.8), &"cloth")
