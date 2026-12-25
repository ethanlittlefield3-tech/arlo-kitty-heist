class_name KitesReact
extends FlyerReact
## Seven on one cable: whatever gets to one runs on to the others, as far as the cable is whole.
## Fire climbs along it like along a fuse. Current does so by itself (`Kites._part_hurt`). Water on
## the cable has the opposite effect: it can not get hot any more, and all they have left is to dive.

const LASTS := 3.2             ## seconds a kite burns
const NEXT := 0.65             ## seconds until the flame has reached the next one
const SINGES := 5.0            ## points a second that one loses
const COLD := 8.0              ## seconds a wet cable stays cold
const LOW := 1.7               ## metres over the street in which burning fuel gets at a kite

var _lit := {}                 # Kite -> [seconds left, seconds until it passes it on, its flames]
var _burnt := {}               # Kite -> true: this fire has been there
var _cold := 0.0
var _steam := 0.0


func _more(dt: float) -> void:
	super(dt)
	_fuse(dt)
	if _n % 6 == 0:
		_through_fire()
	_cool(dt)


# ------------------------------------------------------------ fire

## At the kite next to whatever burns, or the one that was hit.
func burn(seconds := BURNS, by: Node = null) -> void:
	if robot.dead or wet > 0.0:
		return
	if by:
		_fire_by = by
	var k: RobotPart = null
	var felt: Variant = robot.get(&"_felt")
	if is_instance_valid(felt) and (felt as Kites.Kite).alive:
		k = felt
	else:
		var some := (robot as Kites).living()
		k = some[-1] if some else null
	if k and light(k, seconds):
		_burnt = {k: true}


## Sets one of them alight. False: it burns already, or it can not.
func light(k: RobotPart, seconds := LASTS) -> bool:
	if _lit.has(k) or wet > 0.0 or not (k as Kites.Kite).alive:
		return false
	if _lit.is_empty():
		_burnt.clear()
		_caught_fire()
	_burnt[k] = true
	_lit[k] = [minf(seconds, LASTS), NEXT, Fx.loop(&"robot_burn", k)]
	return true


func _fuse(dt: float) -> void:
	if _lit.is_empty():
		fire = 0.0
		return
	var most := 0.0
	var by: Node = _fire_by if is_instance_valid(_fire_by) else null
	for k: Variant in _lit.keys():
		var f: Array = _lit[k]
		f[0] -= dt
		if not is_instance_valid(k) or not (k as Kites.Kite).alive or f[0] <= 0.0 or wet > 0.0:
			_out(k)
			continue
		most = maxf(most, f[0])
		f[1] -= dt
		if f[1] <= 0.0:
			f[1] = INF
			_pass_on(k)
		if _n % 20 == 0:
			var h := Hit.make(Hit.BURN, SINGES / 3.0, (k as Kites.Kite).global_position, Vector3.UP, by)
			(k as Kites.Kite).take_hit(h)
			if robot.dead:
				return
	fire = most


## The cable carries it to the neighbours, where it is whole.
func _pass_on(k: Kites.Kite) -> void:
	var all := (robot as Kites).kites
	for i: int in [k.place - 1, k.place + 1]:
		if i < 0 or i >= all.size() or not is_instance_valid(all[i]) or _burnt.has(all[i]):
			continue
		if robot.call(&"_joined", k, all[i]):
			light(all[i])


func _out(k: Variant) -> void:
	var f: Array = _lit[k]
	if f[2]:
		f[2].call(&"stop")
	_lit.erase(k)


func _put_out() -> void:
	for k: Variant in _lit.keys():
		_out(k)
	fire = 0.0


## None of the flames of a robot in one piece: `_fuse` sees to these.
func _burning(_dt: float) -> void:
	pass


## A chain that comes low over the street takes the fire along that burns there.
func _through_fire() -> void:
	if wet > 0.0 or FirePatch.all.is_empty() or not _lit.is_empty():
		return
	for k in (robot as Kites).living():
		for p in FirePatch.all:
			if p.strong() > 0.3 and p.reaches(k.global_position, 0.8, LOW):
				if is_instance_valid(p.by):
					_fire_by = p.by
				light(k)
				return


## No single kite races off: what is on one cable flies as one.
func _flee_fire(_dt: float) -> bool:
	return false


# ------------------------------------------------------------ water

func soak(seconds := WETS) -> void:
	super(seconds)
	_cold = COLD


## A wet cable steams, and stays dark.
func _cool(dt: float) -> void:
	if _cold <= 0.0:
		return
	_cold -= dt
	if float(robot.get(&"_heat_to")) > 0.0:
		_steam -= dt
		if _steam <= 0.0:
			_steam = 0.35
			var k: Kites.Kite = (robot as Kites).living().pick_random()
			if k:
				Fx.play(&"steam", k.global_position, 0.5, Vector3.UP)
	robot.set(&"_heat_to", 0.0)
	robot.set(&"_heat", 0.0)
