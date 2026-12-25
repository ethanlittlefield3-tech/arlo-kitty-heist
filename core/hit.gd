class_name Hit
extends RefCounted
## One blow. Everything that can be hurt or broken has `take_hit(hit: Hit) -> float` and answers
## how much of it got through (0 = nothing: a blocked blow, a shut shield). It also sets
## `hit.broke` when something came off, fell or died of it.
## Deal one with `Hit.deal(whatever_was_touched, hit)`: it finds who takes it.
##
## Points: the exo has 100. A quick jab of the piledriver is 20, a full ram 140, a driven spike
## 260. Something heavy hits for its energy in kilojoules / 3 (`Hit.crush_points`): a 1,400 kg
## car at 20 m/s is about 93.

const PILE := &"pile"        ## The piledriver: a jab or a charged ram.
const SPIKE := &"spike"      ## A rail spike driven home: the second, bigger hit.
const SLAM := &"slam"        ## A body blow: a robot's fist or foot, the exo landing on something.
const REBOUND := &"rebound"  ## The Rebound Plate's shockwave.
const CRUSH := &"crush"      ## Something heavy hit it, or it was thrown into something.
const BLAST := &"blast"      ## A bomb or a rocket.
const SHOT := &"shot"        ## A turret's round.
const SHOCK := &"shock"      ## Electricity.
const BURN := &"burn"        ## Fire.
const SHAKE := &"shake"      ## The Resonator.
const TEAR := &"tear"        ## A taut cable pulled a part off.
const FALL := &"fall"        ## Landing badly.

var kind: StringName = CRUSH
var amount := 0.0
var at := Vector3.ZERO        ## Where, in the world.
var dir := Vector3.ZERO       ## The way the blow travels, length 1.
var push := 0.0               ## Knock along `dir`, in N s (kg m/s). The receiver applies it to itself.
var stun := 0.0               ## Seconds it staggers, if it can.
var radius := 0.0             ## 0 = a point; else everything this near is part of the blow.
var speed := 0.0              ## How fast it was going, for sound and sparks.
var by: Node = null           ## Who did it: the exo or a robot.
var via: Node = null          ## What touched: a thrown car, a bomb, a falling floor.
var shape := -1               ## Which shape of the collider, from the ray hit, when known.
var heavy := false            ## A blow somebody took time for: a full ram, a driven spike, a timed third punch.
var broke := false            ## Answer: something broke, came off or died of this blow.
var in_opening := false       ## Answer: it was a heavy blow and the robot stood open (docs/INTERFACES.md, "Openings").

static func make(a_kind: StringName, a_amount: float, a_at: Vector3, a_dir := Vector3.ZERO,
		a_by: Node = null, a_via: Node = null, a_push := 0.0, a_stun := 0.0) -> Hit:
	var h := Hit.new()
	h.kind = a_kind
	h.amount = a_amount
	h.at = a_at
	h.dir = a_dir.normalized() if a_dir.length_squared() > 0.0001 else Vector3.ZERO
	h.by = a_by
	h.via = a_via
	h.push = a_push
	h.stun = a_stun
	return h

## True when the player is behind it, also when the player only threw the thing that hit.
func by_player() -> bool:
	return is_instance_valid(by) and by.is_in_group(&"player")

## Gives the hit to `target`, or to the first parent of it that can take one.
## Returns what got through (0 when nothing there can be hurt).
static func deal(target: Object, hit: Hit) -> float:
	var r := Phys.receiver(target)
	return float(r.call(&"take_hit", hit)) if r else 0.0

## Points for `mass` kg arriving at `speed` m/s.
static func crush_points(mass: float, a_speed: float) -> float:
	return minf(0.5 * mass * a_speed * a_speed / 3000.0, 600.0)
