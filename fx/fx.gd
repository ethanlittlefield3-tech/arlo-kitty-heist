extends Node
## Autoload `Fx`: everything that puffs, smokes, burns, sparks, splashes, flashes and shakes. What is
## seen is heard too: every call hands its name on to `Sfx` once, also when there is no room for a picture.
##
##   Fx.play(&"wall_break", at, power, dir)      one moment; all names are in docs/calls/effects.md
##   Fx.hit(at, normal, power, surface)          something struck a surface
##   Fx.thud(at, kg, speed, surface)             something heavy landed
##   var l := Fx.loop(&"smoke", node, offset)    goes on until l.stop(); l.level 0..1, l.aim
##   Fx.shake(0.4, at)                           the camera reads Fx.shake_transform()
##
## How it is drawn: four particle systems for the whole game (clouds, chips, sparks, glows), one draw
## call each. A call only writes numbers into them, so nothing is made in play and a hundred calls in one
## picture are fine: when a system fills up, each call gets fewer particles and the oldest have to go first.

const TEX := "res://fx/tex/"
const SHADERS := "res://fx/shaders/"
const SHEETS: Array[String] = ["dust_burst", "smoke_loop", "fireball", "dust_wall", "splash", "flame_loop"]
enum {BURST, SMOKE, BALL, WALL, SPLASH, FLAME}
const ROUND := 10                ## Added to a sheet: its pictures go round and round.

const Sunlight := preload("res://fx/sunlight.gd")
const Marks := preload("res://fx/marks.gd")
const DustMap := preload("res://fx/dust_map.gd")
const Banks := preload("res://fx/banks.gd")
const PUFFS := 900               ## At most, on the best level. `Quality.fx` takes its part.
const CHIPS := 1200
const SPARKS := 1400
const GLOWS := 160
const LIGHTS := 6
const ALL := 31                  # place, shape, speed, colour and custom all come from the call

## What dust looks like in plain daylight (linear).
const DUST := {
	&"concrete": Color(0.50, 0.47, 0.43), &"plaster": Color(0.70, 0.67, 0.62), &"brick": Color(0.46, 0.27, 0.20),
	&"asphalt": Color(0.21, 0.20, 0.19), &"dirt": Color(0.33, 0.25, 0.17), &"wood": Color(0.42, 0.31, 0.20),
	&"metal": Color(0.26, 0.25, 0.24), &"glass": Color(0.60, 0.62, 0.64),
}
const CHIP := {
	&"concrete": Color(0.34, 0.30, 0.25), &"plaster": Color(0.60, 0.55, 0.47), &"brick": Color(0.30, 0.11, 0.07),
	&"asphalt": Color(0.055, 0.055, 0.06), &"dirt": Color(0.16, 0.11, 0.07), &"wood": Color(0.36, 0.22, 0.11),
	&"metal": Color(0.30, 0.30, 0.31), &"glass": Color(0.55, 0.68, 0.70),
}
## What a crater, drawn in concrete, is tinted with on something else.
const MARK := {
	&"brick": Color(1.0, 0.62, 0.50), &"asphalt": Color(0.42, 0.42, 0.44), &"dirt": Color(0.62, 0.48, 0.34), &"wood": Color(0.8, 0.6, 0.42),
	&"plaster": Color(1.15, 1.12, 1.05),
}
const RUIN := Color(0.345, 0.325, 0.298)       ## The dust of a house that comes down, and of its heart.
const HEART := Color(0.235, 0.212, 0.185)
const WATER := Color(0.62, 0.70, 0.76)
const SOOT := Color(0.045, 0.040, 0.036)
const FIRE := Color(1.0, 0.52, 0.18)
const HOT := Color(1.0, 0.78, 0.48)
const WEAK := Color(0.16, 0.90, 1.0)          ## The one colour that marks a weak spot, #6FF3FF, linear.
const SHOCK := Color(0.45, 0.66, 1.0)

## How far a cue shakes the ground: how much for each power, how many metres.
const SHAKES := {
	&"collapse": [0.10, 90.0], &"crush_ring": [0.05, 50.0], &"blast": [0.26, 45.0], &"car_blast": [0.30, 50.0], &"spike_blast": [0.22, 30.0],
	&"rocket_blast": [0.24, 40.0], &"tank_burst": [0.10, 50.0], &"crane_fall": [0.16, 90.0], &"crash": [0.12, 40.0], &"robot_step": [0.06, 25.0],
	&"landlord_step": [0.13, 60.0], &"landlord_slam": [0.20, 80.0], &"landlord_fall": [0.16, 120.0], &"landlord_mortar": [0.12, 40.0],
	&"robot_open": [0.12, 30.0], &"robot_open_hit": [0.34, 45.0], &"floor_break": [0.05, 20.0], &"robot_die_big": [0.14, 50.0], &"truck_burst": [0.30, 60.0], &"truck_ram": [0.14, 35.0],
}

## A falling tower makes five hundred calls a second. Who gets room: small things may fill half of a system,
## middling ones three quarters. And two of the same rank in one place at one moment are drawn once.
enum {SMALL, MID, BIG, OWN}
const LIMIT: Array[float] = [0.45, 0.72, 0.97, 1.0]
const PLACE: Array[float] = [2.5, 3.5, 6.0, 1.0]        # metres
const PAUSE: Array[float] = [0.16, 0.20, 0.30, 0.0]     # seconds
const RANK := {
	&"crack": SMALL, &"trim_break": SMALL, &"dust_fall": SMALL, &"building_groan": SMALL, &"metal_groan": SMALL, &"debris_break": SMALL,
	&"wall_break": MID, &"floor_break": MID, &"column_break": MID, &"glass_break": MID, &"crash": MID, &"car_crush": MID, &"robot_step": MID, &"splash": MID, &"bullet_hit": SMALL,
	&"collapse": BIG, &"crush_ring": BIG, &"building_down": BIG, &"blast": BIG, &"car_blast": BIG, &"tank_burst": BIG, &"crane_fall": BIG,
}

## Something that goes on: fire, smoke, a jet of water. Set `level` (0..1) and `aim` whenever you like.
class Loop extends RefCounted:
	var level := 1.0
	var aim := Vector3.ZERO
	var cue := &""
	var on: Node3D
	var offset := Vector3.ZERO
	var sound: Object
	var over := false
	var debt := 0.0              # how much is still to be drawn
	var was := Vector3.INF       # where it was the last time
	func stop() -> void:
		over = true

## One of the four systems: counts what is alive in it, because the card does not say.
class Pool:
	var node: GPUParticles3D
	var rid: RID
	var most := 0
	var alive := 0
	var _ends := PackedInt32Array()      # how many end in each quarter of a second to come
	var _now := 0
	func _init() -> void:
		_ends.resize(64)
	func take(seconds: float) -> bool:
		if alive >= most:
			return false
		alive += 1
		_ends[(_now + 1 + int(seconds * 4.0)) & 63] += 1
		return true
	func tick(quarter: int) -> void:
		while _now < quarter:
			_now += 1
			alive -= _ends[_now & 63]
			_ends[_now & 63] = 0
	func share(limit: float) -> float:       ## 1 while there is room, less when it fills up to `limit`.
		return clampf((limit - float(alive) / maxi(most, 1)) * 5.0, 0.0, 1.0)

var puffs := Pool.new()
var chips := Pool.new()
var sparks := Pool.new()
var glows := Pool.new()

var _does := {}                  # name of a cue -> what draws it
var _loops: Array[Loop] = []
var _lights: Array[OmniLight3D] = []
var _light_age := PackedFloat32Array()
var _light_for := PackedFloat32Array()
var _light_most := PackedFloat32Array()
var _lit := false                # a light burns now
var _puff_look: ShaderMaterial
var _bank_look: ShaderMaterial
var _chip_look: ShaderMaterial
var _puff_run: ShaderMaterial
var _t := Transform3D()          # written over for every particle, so none is made
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _eye := Vector3.ZERO
var _look := Vector3.FORWARD
var _now := 0.0
var _mote_debt := 0.0
var _through_debt := 0.0
var _missed := 0.0               # seconds in which nothing was drawn (tests)
var _trauma := 0.0
var _sun: DirectionalLight3D
var sunlight: Sunlight           ## where the sun reaches: sunlight.at(place)
var marks: Marks                 ## craters, cracks and soot on walls and streets
var coat: DustMap                ## the dust that stays on streets and cars
var banks: Banks                 ## the big clouds, a true volume
var _sun_look := 0.0
var _picture := true             # false without a screen: only the counting is done
var _tell := false               # --fx-tell: every call is printed
var _rank := OWN
var _spots := {}                 # place and rank -> when something was last drawn there
var _k := 1.0                    # how much of everything this call gets
var _high := 0.0                 # 0 near the street, 1 far up: dust up there comes down with what falls

func _ready() -> void:
	_picture = DisplayServer.get_name() != "headless"
	_tell = Game.args.has("fx-tell")
	_ray.collision_mask = Layers.WORLD
	_make_systems()
	_make_lights()
	_learn()
	if _picture:
		sunlight = Sunlight.new()
		add_child(sunlight)
		for m: ShaderMaterial in [_puff_look, _bank_look]:
			m.set_shader_parameter(&"shade_map", sunlight.shade)
			m.set_shader_parameter(&"shade_box", sunlight.box)
		marks = Marks.new()
		add_child(marks)
		coat = DustMap.new()
		add_child(coat)
	Quality.connect(&"changed", func(_l: int) -> void: _fit())
	_fit()

# ---------------------------------------------------------------- calls

func play(cue: StringName, at: Vector3, power := 1.0, dir := Vector3.UP) -> void:
	Sfx.cue(cue, at, power)
	if _tell:
		print("fx %.2f %s %.2f at %s" % [_now, cue, power, at.snappedf(0.1)])
	var s: Variant = SHAKES.get(cue)
	if s != null:
		shake(s[0] * power, at, s[1])
	var f: Variant = _does.get(cue)
	if f != null and (_fresh(at, RANK.get(cue, OWN)) or cue == &"collapse"):       # what falls is never lost among its own small change
		_k = _amount(at)
		_high = clampf((at.y - 5.0) / 12.0, 0.0, 1.0) if RANK.has(cue) else 0.0
		(f as Callable).call(at, power, dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP)

func hit(at: Vector3, normal: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	Sfx.strike(at, power, surface)
	_rank = OWN
	_high = 0.0
	_k = _amount(at)
	var of: StringName = Sfx.surface_of(surface)
	var p := clampf(power, 0.15, 4.0)
	var s := sqrt(p)
	match of:
		&"metal", &"steel", &"robot", &"car":
			_spray(at, normal, 9.0 * p, 5.0 + 4.0 * s, 0.5)
			_flash(at + normal * 0.05, 0.7 * s, 0.07, 9.0, HOT)
			_burst(at, normal, 0.45 * s, 1.0, 1.4, DUST.metal, 0.7, 0.35)
			if p > 0.7:
				_throw(at, normal, 2.5 * p, 0.035 * s, 5.0, 0.5, CHIP.metal)
		&"water":
			_splash(at, p)
		&"field":
			pass                                       # the field shows it itself
		&"glass":
			_throw(at, normal, 7.0 * p, 0.05 * s, 3.5, 1.0, CHIP.glass)
		_:
			var dust: Color = DUST.get(of, DUST.concrete)
			_burst(at, normal, 0.95 * s, 1.0 + p, 2.8 * s, dust, 1.1 + 0.4 * s, clampf(0.42 + 0.1 * p, 0.45, 0.7))
			_throw(at, normal, 9.0 * p, 0.050 * s, 4.0 + 1.5 * s, 0.0, CHIP.get(of, CHIP.concrete))
			_throw(at, normal, 9.0 * p, 0.022 * s, 5.5 + 1.5 * s, 0.0, CHIP.get(of, CHIP.concrete), 1.0)
			# A soft cloud under the crisp ones binds them together.
			_puff(at + normal * 0.25 * s, normal * 0.8, 0.9 * s, 2.6 * s, 1.6 + 0.8 * s, SMOKE + ROUND, _tone(dust, 0.40), 1.6, -0.05, 0.0, 0.3, -1000.0, _rng.randf_range(0, 63), 20.0, _rng.randf_range(-PI, PI), 0.2)
			if p > 0.9:
				_fan(at, normal, 1.15 * s, 2.0 + 2.5 * p, 2.5 + 1.8 * p, dust, 1.5, 0.42)
			if p > 1.6:
				_haze(at + normal * 0.5, 1.8 * s, 1.5, dust, 4.0, 0.25)
			if marks:
				var tint: Color = MARK.get(of, Color.WHITE)
				if p < 0.75:
					marks.put(&"chip", at, normal, 0.45 + 0.9 * p, surface, tint)
				else:
					marks.put(&"crater", at, normal, 1.0 + 0.85 * p, surface, tint)
				if p > 1.8:
					marks.put(&"crack", at, normal, 2.2 + 1.1 * p, surface, tint)

func thud(at: Vector3, kg: float, speed: float, surface: Variant = &"concrete") -> void:
	Sfx.thud(at, kg, speed, surface)
	if _tell:
		print("fx %.2f thud %.0f kg %.1f m/s at %s" % [_now, kg, speed, at.snappedf(0.1)])
	var of: StringName = Sfx.surface_of(surface)
	var s := clampf(pow(0.5 * kg * speed * speed / 40000.0, 0.3), 0.2, 3.2)
	if s < 0.012 * at.distance_to(_eye) or not _fresh(at, SMALL if s < 0.8 else (MID if s < 1.6 else BIG)):
		return
	_k = _amount(at)
	_high = 0.0
	var metal := of == &"metal" or of == &"steel" or of == &"robot" or of == &"car"
	if of == &"glass":
		_throw(at, Vector3.UP, 8.0 * s, 0.05, 2.5 + s, 1.0, CHIP.glass)
		return
	# The street gives dust too, whatever lands on it.
	var dust: Color = DUST.asphalt.lerp(DUST.concrete, 0.5) if metal else DUST.get(of, DUST.concrete)
	_skirt(at, 0.4 * s, 1.25 * s, 3.0 + 2.5 * s, 1.6 + 1.7 * s, dust, 1.1 + 0.75 * s, 0.8)
	if metal:
		_spray(at, Vector3.UP, 7.0 * s, 4.0 + 2.0 * s, 0.8)
	else:
		_throw(at, Vector3.UP, 5.0 * s, 0.05 + 0.02 * s, 2.5 + 1.4 * s, 0.0, CHIP.get(of, CHIP.concrete))
	if s > 1.0:
		_haze(at + Vector3.UP * s * 0.4, 2.2 * s, s, dust, 3.5 + s, 0.3)
		shake(0.10 * s, at, 14.0 * s)
		_crack_street(at, 1.6 + 1.3 * s)

func loop(cue: StringName, on: Node3D, offset := Vector3.ZERO) -> Loop:
	var l := Loop.new()
	l.cue = cue
	l.on = on
	l.offset = offset
	l.sound = Sfx.loop(cue, on, offset)
	_loops.append(l)
	return l

## 0.1 is a step nearby, 0.5 a blast nearby, 1 the worst. `reach`: metres until nothing is left of it.
func shake(amount: float, at := Vector3.INF, reach := 40.0) -> void:
	if at != Vector3.INF:
		var near := 1.0 - clampf(at.distance_to(_eye) / reach, 0.0, 1.0)
		amount *= near * near
	amount = clampf(amount, 0.0, 1.0)
	_trauma = minf(_trauma + amount * (1.0 - _trauma * 0.7), 1.0)

## What the camera adds to its own place, in its own axes.
func shake_transform() -> Transform3D:
	if _trauma < 0.004:
		return Transform3D.IDENTITY
	var a := _trauma * _trauma * clampf(float(Settings.get_value(&"shake")), 0.0, 1.0)
	var t := _now * 21.0
	var turn := Vector3(sin(t * 1.13) + 0.6 * sin(t * 2.31 + 1.0), sin(t * 0.97 + 2.0) + 0.6 * sin(t * 2.03 + 4.0), 0.7 * sin(t * 0.83 + 5.0)) * 0.030 * a
	var move := Vector3(sin(t * 0.91 + 3.0), sin(t * 1.21), 0.0) * 0.05 * a
	return Transform3D(Basis.from_euler(turn), move)

## Draws one of everything behind the loading cover, so nothing is made ready in play.
func warm_up() -> void:
	if not _picture:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_k = 1.0
	for i in 4:
		var at := cam.global_position - cam.global_basis.z * 4.0
		for s in SHEETS.size():
			_puff(at + cam.global_basis.x * (s - 2.5) * 0.3, Vector3.ZERO, 0.2, 0.2, 0.3, s, Color(1, 1, 1, 0.05))
		_throw(at, Vector3.UP, 2.0, 0.03, 0.2, 0.0, CHIP.concrete)
		_spray(at, Vector3.UP, 3.0, 0.3, 0.5)
		_flash(at, 0.2, 0.1, 0.1, HOT)
		_light(at, FIRE, 0.05, 3.0, 0.1)
		banks.add(at, 0.5, 0.5, 0.01, 0.2)
		await get_tree().process_frame

# ---------------------------------------------------------------- one particle
# Each also carries `_missed`: in a test that draws only now and then, how long after the last picture it was born.

func _puff(at: Vector3, v: Vector3, from: float, to: float, seconds: float, sheet: int, tint: Color, drag := 1.8, lift := 0.0, heat := 0.0, airy := 0.15, floor_y := -1000.0, first := 0.0, frames := 60.0, angle := 0.0, spin := 0.0) -> void:
	if not puffs.take(seconds) or not _picture:
		return
	_t.basis = Basis(Vector3(from, to, seconds), Vector3(drag, lift, sheet + _missed * 0.001), Vector3(first, frames, spin))
	_t.origin = at
	RenderingServer.particles_emit(puffs.rid, _t, v, tint, Color(heat, airy, floor_y, angle), ALL)

func _chip(at: Vector3, v: Vector3, size: Vector3, seconds: float, floor_y: float, kind: float, tint: Color, bounce := 0.32) -> void:
	if not chips.take(seconds) or not _picture:
		return
	_t.basis = Basis(size, Vector3(seconds, bounce, floor_y), Vector3(_rng.randf_range(-16, 16), _rng.randf_range(-16, 16), _rng.randf_range(-16, 16)))
	_t.origin = at
	RenderingServer.particles_emit(chips.rid, _t, v, Color(tint, kind * 0.5 + floorf(_missed * 1000.0)), Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()), ALL)

func _spark(at: Vector3, v: Vector3, seconds: float, floor_y: float, bright := 14.0, tint := Color.WHITE, white := 0.0, width := 0.010, fall := 11.0, smear := 0.028) -> void:
	if not sparks.take(seconds) or not _picture:
		return
	_t.basis = Basis(Vector3(seconds, width, smear), Vector3(0.9, fall, 0.42), Vector3(floor_y, bright, _missed))
	_t.origin = at
	RenderingServer.particles_emit(sparks.rid, _t, v, Color(tint, white), Color(0, 0, 0, 0), ALL)

func _glow(at: Vector3, from: float, to: float, seconds: float, picture: int, bright: float, tint: Color, facing := Vector3.ZERO, dies := 1.5) -> void:
	if not glows.take(seconds) or not _picture:
		return
	_t.basis = Basis(Vector3(from, to, seconds), facing, Vector3(picture, _rng.randf_range(-PI, PI), bright))
	_t.origin = at
	RenderingServer.particles_emit(glows.rid, _t, Vector3.ZERO, tint, Color(dies, _missed, 0, 0), ALL)

# ---------------------------------------------------------------- many of them

## Dust that shoots out along `dir` and hangs. `size` is about how wide each cloud gets, in metres.
func _burst(at: Vector3, dir: Vector3, size: float, n: float, speed: float, dust: Color, seconds: float, thick := 0.85) -> void:
	var low := _ground(at)
	var open := 0.0 if thick > 0.8 else 9.0       # thin dust begins as a cloud that is open already
	for i in _many(n, puffs):
		var way := (dir * 1.2 + _about()).normalized()
		var s := size * _rng.randf_range(0.8, 1.25)
		_puff(at + way * size * 0.18, way * speed * _rng.randf_range(0.4, 1.1) + Vector3.DOWN * 5.0 * _high, s * 1.0, s * 1.55, seconds * _rng.randf_range(0.8, 1.25) * (1.0 - 0.35 * _high), BURST,
			_tone(dust, thick * (1.0 - 0.25 * _high)), 2.2 - 1.2 * _high, -0.12 - 2.5 * _high, 0.0, 0.12, low, _rng.randf_range(0.0, open), 58.0 - open, _rng.randf_range(-PI, PI), _rng.randf_range(-0.25, 0.25))

## Dust pushed out sideways along the ground, all round.
func _skirt(at: Vector3, radius: float, size: float, n: float, speed: float, dust: Color, seconds: float, thick := 0.8, dir := Vector3.ZERO) -> void:
	var low := _ground(at)
	var y := maxf(at.y, low)
	var many := _many(n, puffs)
	var turn := _rng.randf() * TAU
	for i in many:
		var a := turn + TAU * (i + _rng.randf_range(-0.3, 0.3)) / many
		var way := Vector3(cos(a), 0, sin(a))
		var s := size * _rng.randf_range(0.8, 1.3)
		var v := (way + dir * 0.8) * speed * _rng.randf_range(0.7, 1.2) + Vector3.UP * speed * 0.12
		_puff(Vector3(at.x, y + s * 0.24, at.z) + way * radius, v, s, s * 1.8, seconds * _rng.randf_range(0.8, 1.3), BURST,
			_tone(dust, thick), 1.7, 0.05, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.3, 0.3))

## Dust that runs along a wall away from where it was struck.
func _fan(at: Vector3, normal: Vector3, size: float, n: float, speed: float, dust: Color, seconds: float, thick := 0.7) -> void:
	var x := normal.cross(Vector3.UP if absf(normal.y) < 0.8 else Vector3.RIGHT).normalized()
	var y := normal.cross(x)
	var many := _many(n, puffs)
	var turn := _rng.randf() * TAU
	for i in many:
		var a := turn + TAU * (i + _rng.randf_range(-0.3, 0.3)) / many
		var way := x * cos(a) + y * sin(a)
		var s := size * _rng.randf_range(0.7, 1.2)
		_puff(at + way * size * 0.3 + normal * s * 0.15, way * speed * _rng.randf_range(0.5, 1.2) + normal * speed * 0.12, s, s * 1.9, seconds * _rng.randf_range(0.8, 1.25), BURST,
			_tone(dust, thick), 3.0, -0.2, 0.0, 0.12, -1000.0, _rng.randf_range(8, 20), 42.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.3, 0.3))

## Cracks in the ground under a heavy landing.
func _crack_street(at: Vector3, size: float) -> void:
	if marks == null:
		return
	var h := _cast(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.5)
	if not h.is_empty() and (h.normal as Vector3).y > 0.6:
		marks.put(&"crack", h.position, h.normal, size, null, MARK.get(Sfx.surface_of(h.collider), Color.WHITE))

func _soot(at: Vector3, size: float) -> void:
	if marks == null:
		return
	var h := _cast(at + Vector3.UP * 0.5, at + Vector3.DOWN * size)
	if not h.is_empty() and (h.normal as Vector3).y > 0.6:
		marks.put(&"soot", h.position, h.normal, size, null, Color.WHITE, 0.9)

## What is left in the air afterwards: thin, slow, carried by the wind.
func _haze(at: Vector3, size: float, n: float, dust: Color, seconds: float, thick := 0.28) -> void:
	var low := _ground(at)
	for i in _many(n, puffs):
		var s := size * _rng.randf_range(0.8, 1.3)
		_puff(at + _about() * size * 0.35, _about() * 0.5 + Vector3.UP * (0.35 - 3.0 * _high), s, s * 1.9, minf(seconds * _rng.randf_range(0.8, 1.3) * (1.0 - 0.5 * _high), 14.0), SMOKE + ROUND,
			_tone(dust, thick * (1.0 - 0.4 * _high)), 0.9, 0.05 - 1.8 * _high, 0.0, 0.75 - 0.4 * _high, low, _rng.randf_range(0, 63), 50.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.1, 0.1))

## Hand-sized pieces. `kind`: 0 stone, 0.5 steel, 1 glass.
func _throw(at: Vector3, dir: Vector3, n: float, size: float, speed: float, kind: float, tint: Color, wide := 0.8) -> void:
	var low := _ground(at)
	for i in _many(n, chips):
		var way := (dir + _about() * wide).normalized()
		var s := size * _rng.randf_range(0.5, 1.7)
		var shape := Vector3(s, s * _rng.randf_range(0.5, 0.9), s * _rng.randf_range(0.6, 1.2)) if kind < 0.75 else Vector3(s * 1.3, s * 0.09, s * _rng.randf_range(0.7, 1.6))
		_chip(at + way * 0.1, way * speed * _rng.randf_range(0.35, 1.3) + Vector3.UP * speed * 0.25, shape, _rng.randf_range(1.6, 3.4), low, kind, tint * _rng.randf_range(0.75, 1.2))

## Sparks in a cone.
func _spray(at: Vector3, dir: Vector3, n: float, speed: float, seconds: float, tint := Color.WHITE, white := 0.0, wide := 0.7, bright := 11.0) -> void:
	var low := _ground(at)
	for i in _many(n, sparks):
		var way := (dir + _about() * wide).normalized()
		_spark(at, way * speed * _rng.randf_range(0.3, 1.35), seconds * _rng.randf_range(0.5, 1.5), low, bright * _rng.randf_range(0.6, 1.3), tint, white)

func _flash(at: Vector3, size: float, seconds: float, bright: float, tint: Color) -> void:
	_glow(at, size * 0.8, size * 1.2, seconds, _rng.randi_range(0, 3), bright, tint)

## Fire that opens, turns black and rises. `size` in metres when it is widest.
func _fireball(at: Vector3, size: float, n: float, dir := Vector3.UP) -> void:
	var low := _ground(at)
	_soot(at, size * 1.5)
	_glow(at, size * 1.3, size * 1.9, 0.09, _rng.randi_range(0, 3), 26.0, HOT)
	_glow(at, size * 1.2, size * 2.6, 0.22, 5, 5.0, FIRE)
	_light(at + dir * size * 0.25, FIRE, 30.0 + size * 4.0, 8.0 + size * 3.0, 0.55)
	for i in _many(n, puffs, 1):
		var way := (dir * 0.7 + _about()).normalized()
		var s := size * _rng.randf_range(0.7, 1.05)
		_puff(at + way * size * 0.22, way * size * _rng.randf_range(0.5, 1.3), s, s * 1.6, _rng.randf_range(1.9, 2.8), BALL,
			_tone(SOOT * 1.6, 0.96), 2.6, 1.1, 1.0, 0.25, low, 0.0, 62.0, _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.3, 0.3))
	for i in _many(n * 0.8, puffs):
		var s := size * _rng.randf_range(0.7, 1.0)
		_puff(at + _about() * size * 0.3 + Vector3.UP * size * 0.2, Vector3.UP * _rng.randf_range(1.5, 3.0) + _about(), s, s * 2.4, _rng.randf_range(4.0, 6.5), SMOKE + ROUND,
			_tone(SOOT * 2.2, 0.6), 0.7, 0.25, 0.0, 0.8, low, _rng.randf_range(0, 63), 56.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.15, 0.15))
	_spray(at, dir, 14.0 * sqrt(size), 7.0 + size * 2.0, 0.9, Color.WHITE, 0.0, 1.1, 18.0)

func _splash(at: Vector3, p: float) -> void:
	var s := 1.6 + 1.3 * p
	var low := _ground(at)
	for i in _many(1.0 + p, puffs, 1):
		_puff(at + _about() * p * 0.4 + Vector3.UP * s * 0.29, Vector3.UP * 0.6 + _about() * 0.6, s, s * 1.25, _rng.randf_range(1.5, 2.1), SPLASH, _tone(WATER, 0.75), 1.5, -0.4, 0.0, 0.1, low - s, 0.0, 58.0, _rng.randf_range(-0.12, 0.12))
	_skirt(at, 0.3 * p, 0.9 + 0.5 * p, 2.0 + p, 2.0 + p, WATER, 1.2, 0.3)

func _light(at: Vector3, tint: Color, energy: float, reach: float, seconds: float) -> void:
	if not _picture:
		return
	var best := 0
	var least := INF
	for i in LIGHTS:
		var left := _light_most[i] * maxf(1.0 - _light_age[i] / _light_for[i], 0.0)
		if left < least:
			least = left
			best = i
	if least > energy:
		return
	var l := _lights[best]
	l.global_position = at
	l.light_color = tint.linear_to_srgb()
	l.omni_range = reach
	l.light_energy = energy
	l.visible = true
	_light_age[best] = 0.0
	_light_for[best] = seconds
	_light_most[best] = energy
	_lit = true

# ---------------------------------------------------------------- the cues

func _learn() -> void:
	# The exo
	_does[&"driver_fire"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at + d * 0.7, 0.5 + 0.3 * p, 0.06, 10.0, HOT)
		_burst(at + d * 0.4, d, 0.5 + 0.2 * p, 1.0 + p, 4.0, Color(0.6, 0.6, 0.6), 0.6, 0.35)
	_does[&"driver_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at + d * 0.1, 0.9 + 0.6 * p, 0.08, 13.0, HOT)
		if p > 1.2:
			_glow(at + d * 0.06, 0.6, 2.0 + 1.2 * p, 0.14, 4, 0.22, HOT, d, 1.8)
		_spray(at, d, 26.0 * p, 7.0 + 3.0 * p, 0.6, Color.WHITE, 0.0, 0.9, 18.0)
		_light(at + d * 1.3, HOT, 5.0 + 3.5 * p, 7.0 + 2.0 * p, 0.16)
		_glow(at + d * 0.2, 0.5 + 0.4 * p, 1.4 + 0.9 * p, 0.14, 5, 5.0, FIRE)
	_does[&"spike_set"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 14.0 * p, 6.0, 0.45)
		_flash(at + d * 0.05, 0.8, 0.07, 9.0, HOT)
		_burst(at, d, 0.6, 2.0, 2.2, DUST.concrete, 1.0, 0.55)
		if marks:
			marks.put(&"hole", at, d, 0.8)
	_does[&"spike_blast"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_fireball(at + d * 0.3, 1.6 + 0.8 * p, 2.0 + p, d)
		_glow(at + d * 0.2, 0.8, 4.0 + 2.0 * p, 0.3, 4, 4.0, HOT, d, 1.8)
	_does[&"thrust_burst"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_jet(at, d, p)
		# From inside the suit the jets are out of sight: their light lies on the arms, and the air is torn past the pilot.
		_light(_eye + Vector3.UP * 0.8 + d * 0.5, FIRE, 7.0 * p, 5.0, 0.22)
		for i in _many(34.0 * p, sparks):
			var off := _about()
			off = (off - d * off.dot(d)).normalized() * _rng.randf_range(0.9, 4.2)
			_spark(_eye - d * _rng.randf_range(2.0, 13.0) + off, d * 3.0, 0.36, -1000.0, _rng.randf_range(0.7, 1.7), Color(1.0, 0.96, 0.90), 0.95, _rng.randf_range(0.018, 0.045), 0.0, _rng.randf_range(0.4, 1.2))
		_glow(_eye - d * 6.0, 2.0, 9.0, 0.26, 4, 0.35, Color(1.0, 0.95, 0.88), d, 1.6)
	_does[&"double_jump"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_jet(at, Vector3.DOWN, p * 0.9)
	_does[&"jump"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 0.3, 0.7, 4.0 * p, 1.8, DUST.asphalt * 1.6, 0.9, 0.4)
	_does[&"wall_kick"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.9, 3.0 * p, 2.0, DUST.concrete, 1.1, 0.6)
		_throw(at, d, 5.0, 0.04, 3.0, 0.0, CHIP.concrete)
	_does[&"land"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		if p > 0.25:
			_skirt(at, 0.4, 0.6 + 0.6 * p, 3.0 + 3.0 * p, 1.6 + 1.6 * p, DUST.asphalt.lerp(DUST.concrete, 0.5), 0.9 + 0.4 * p, 0.45 + 0.12 * p)
		if p > 1.0:
			_throw(at, Vector3.UP, 5.0 * p, 0.05, 2.5 + p, 0.0, CHIP.concrete)
			_crack_street(at, 0.8 + 1.0 * p)
	_does[&"step"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 0.1, 0.45, 1.0 + p, 0.8, DUST.asphalt * 1.5, 0.7, 0.28)
	_does[&"step_heavy"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 0.15, 0.6, 1.5 + 1.5 * p, 1.3, DUST.asphalt * 1.5, 0.8, 0.36)
	_does[&"hurt"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 8.0 * p, 5.0, 0.4)
	_does[&"plate_catch"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 0.8 + 0.5 * p, 0.07, 10.0, HOT)
		_glow(at, 0.4, 1.6 + p, 0.25, 4, 3.5, HOT, d, 1.6)
		_spray(at, d, 16.0 * p, 8.0, 0.5)
		_light(at + d * 0.4, HOT, 8.0 * p, 7.0, 0.15)
	_does[&"plate_release"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at + d * 0.5, 1.2 + 0.6 * p, 0.08, 14.0, HOT)
		_glow(at + d * 0.8, 0.8, 3.0 + 2.0 * p, 0.32, 6, 2.4, HOT, d, 1.7)
		_glow(at + d * 2.2, 0.6, 2.4 + 1.6 * p, 0.40, 4, 2.4, HOT, d, 1.7)
		_light(at + d, HOT, 14.0 * p, 10.0 + 2.0 * p, 0.2)
		var low := _ground(at)
		if at.y - low < 3.5:
			for i in _many(3.0 + 3.0 * p, puffs):
				var way := (d + _about() * 0.45)
				way.y = 0.05
				var s := _rng.randf_range(1.0, 1.7) * (0.8 + 0.3 * p)
				_puff(Vector3(at.x, low + s * 0.26, at.z) + way * _rng.randf_range(0.8, 2.5), way * _rng.randf_range(5.0, 11.0) * (0.6 + 0.3 * p), s, s * 1.9, _rng.randf_range(1.2, 2.0), BURST,
					_tone(DUST.asphalt.lerp(DUST.concrete, 0.6), 0.65), 2.0, 0.1, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI))
	# Gadgets
	_does[&"grapple_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 8.0 * p, 4.5, 0.4)
		_burst(at, d, 0.5, 1.0 + p, 1.6, DUST.concrete, 0.9, 0.55)
		_throw(at, d, 4.0 * p, 0.03, 3.0, 0.0, CHIP.concrete)
	_does[&"tether_link"] = _does[&"grapple_hit"]
	_does[&"tether_snap"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_flash(at, 0.7, 0.06, 9.0, HOT)
		_spray(at, Vector3.UP * 0.2, 14.0 * p, 7.0, 0.5, Color.WHITE, 0.0, 1.6)
	_does[&"puck_land"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.8, 2.0 * p, 1.5, DUST.concrete, 1.0, 0.5)
		_spray(at, d, 6.0, 3.0, 0.3)
	_does[&"puck_pull"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_glow(at, 9.0 * p, 1.0, 0.45, 6, 0.9, Color(0.55, 0.45, 1.0), Vector3.ZERO, 0.6)
		_light(at, Color(0.5, 0.42, 1.0), 9.0, 9.0, 0.4)
	_does[&"puck_push"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_flash(at, 1.6 * p, 0.09, 12.0, Color(0.7, 0.6, 1.0))
		_glow(at, 1.0, 8.0 * p, 0.35, 6, 1.8, Color(0.6, 0.5, 1.0), Vector3.ZERO, 1.6)
		_light(at, Color(0.55, 0.45, 1.0), 20.0, 14.0, 0.3)
		_skirt(at, 1.0, 1.6 + 0.6 * p, 6.0 + 4.0 * p, 6.0 + 3.0 * p, DUST.concrete, 1.8, 0.65)
		_throw(at, Vector3.UP, 12.0 * p, 0.06, 7.0, 0.0, CHIP.concrete, 1.4)
	_does[&"puck_end"] = func(at: Vector3, _p: float, _d: Vector3) -> void:
		_flash(at, 0.8, 0.08, 6.0, Color(0.6, 0.5, 1.0))
	_does[&"resonator_stick"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 7.0 * p, 3.5, 0.3)
		_burst(at, d, 0.5, 1.0, 1.0, DUST.concrete, 0.8, 0.5)
	_does[&"resonator_pulse"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.7 + 0.4 * p, 2.0 + p, 1.2, DUST.concrete, 1.1, 0.4)
		_throw(at, d, 3.0 * p, 0.04, 2.0, 0.0, CHIP.concrete)
	_does[&"resonator_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 1.4 * p, 0.08, 10.0, Color(0.9, 0.95, 1.0))
		_glow(at + d * 0.2, 0.8, 5.0 * p, 0.35, 4, 2.6, Color(0.9, 0.95, 1.0), d, 1.6)
		_burst(at, d, 2.4 * sqrt(p), 4.0 * p, 5.0, DUST.concrete, 2.2, 0.85)
		_throw(at, d, 18.0 * p, 0.08, 8.0, 0.0, CHIP.concrete)
		_haze(at + d, 4.0 * sqrt(p), 2.0 * p, DUST.concrete, 5.0, 0.3)
	_does[&"magnet_catch"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 5.0 * p, 3.0, 0.3)
		_burst(at, d, 0.5, 1.0 + p, 1.0, DUST.concrete, 0.8, 0.4)
	_does[&"magnet_throw"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_glow(at + d * 0.6, 0.5, 1.8 + p, 0.25, 4, 2.0, Color(1.0, 0.8, 0.6), d, 1.6)
		_burst(at, d, 0.8, 2.0 + p, 3.0, DUST.concrete, 1.0, 0.4)
	# Robots
	_does[&"robot_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 0.5 + 0.4 * p, 0.07, 9.0, HOT)
		_spray(at, d, 9.0 * p, 6.0, 0.55)
		_throw(at, d, 2.0 * p, 0.04, 4.0, 0.5, CHIP.metal)
	_does[&"robot_weak_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 1.2 + 0.7 * p, 0.10, 12.0, WEAK)
		_glow(at, 0.5, 2.6 + p, 0.3, 4, 3.0, WEAK, Vector3.ZERO, 1.6)
		_spray(at, d, 16.0 * p, 8.0, 0.7, WEAK, 0.6)
		_spray(at, d, 8.0 * p, 6.0, 0.6)
		_light(at + d * 0.5, WEAK, 10.0 + 4.0 * p, 9.0, 0.22)
	_does[&"robot_blocked"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 0.4, 0.06, 6.0, HOT)
		_spray(at, d, 6.0 * p, 7.0, 0.35)
	_does[&"robot_part_off"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 1.0 + 0.5 * p, 0.09, 12.0, HOT)
		_spray(at, d, 18.0 * p, 7.0, 0.8)
		_throw(at, d, 6.0 * p, 0.06, 5.0, 0.5, CHIP.metal)
		_smoke(at, 0.8 * sqrt(p), 2.0, 2.4)
		_light(at, FIRE, 8.0 * p, 8.0, 0.2)
	_does[&"robot_stagger"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_spray(at, Vector3.UP, 12.0 * p, 5.0, 0.7, Color.WHITE, 0.0, 1.4)
		_smoke(at + Vector3.UP * p * 0.4, 0.7 * p, 2.0, 2.0)
	# Thrown out of step: its armour gapes, steam and sparks burst out all round. It has to be seen from 30 m, through
	# dust. `at` is deep inside of it, so all of this begins outside its hull, and the light on the side of the eye.
	_does[&"robot_open"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		p = minf(p, 3.0)
		var hull := 0.7 + 1.1 * p
		var out := at + (_eye - at).normalized() * minf(hull + 0.5, at.distance_to(_eye) * 0.5)
		# At arm's length it would turn the whole view white, just when there is something to hit.
		var near := minf(out.distance_to(_eye) * 1.4 / (2.2 + 1.4 * p), 1.0)
		_flash(out, (2.2 + 1.4 * p) * near, 0.18, 9.0, WEAK)
		_glow(out, (1.5 + p) * near, (5.0 + 3.6 * p) * near, 0.42, 6, 1.6, WEAK, Vector3.ZERO, 1.5)
		_glow(out, (1.0 + p) * near, (3.0 + 1.6 * p) * near, 0.60, 5, 1.1, WEAK, Vector3.ZERO, 1.2)
		_light(out + Vector3.UP * p, WEAK, 16.0 + 8.0 * p, 9.0 + 5.0 * p, 0.5)
		var many := _many(34.0 * p, sparks, 14)
		for i in many:
			var a := TAU * (i + _rng.randf_range(-0.4, 0.4)) / many
			var way := Vector3(cos(a), _rng.randf_range(-0.1, 0.55), sin(a))
			_spark(at + way * hull, way * _rng.randf_range(6.0, 12.0) * sqrt(p), _rng.randf_range(0.45, 0.9), -1000.0, 14.0, WEAK if i % 3 else Color.WHITE, 0.45 if i % 3 else 0.0, 0.022)
		many = _many(9.0, puffs, 4)
		for i in many:
			var a := TAU * (i + _rng.randf_range(-0.3, 0.3)) / many
			var way := Vector3(cos(a), _rng.randf_range(0.0, 0.5), sin(a))
			var s := _rng.randf_range(0.7, 1.0) * sqrt(p)
			_puff(at + way * hull, way * _rng.randf_range(5.0, 8.0) * sqrt(p), s, s * 2.6, _rng.randf_range(0.9, 1.6), BURST, _tone(Color(0.80, 0.84, 0.88), 0.62), 3.0, 0.8, 0.0, 0.4, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
		_throw(at + Vector3.UP * hull, Vector3.UP, 5.0 * p, 0.07 * sqrt(p), 4.5, 0.5, CHIP.metal, 1.4)
	# The one heavy blow into the opening: nothing hits harder but a falling house.
	_does[&"robot_open_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		var s := clampf(sqrt(p), 0.8, 1.7)
		# It lands an arm's length from the eye: two pictures of white, then fire and steel that can be seen.
		_flash(at, 1.7 * s, 0.05, 13.0, WEAK.lerp(Color.WHITE, 0.6))
		_glow(at, 0.8 * s, 7.0 * s, 0.34, 4, 1.4, WEAK.lerp(Color.WHITE, 0.5), d, 1.5)
		_glow(at, 1.0 * s, 9.0 * s, 0.50, 6, 0.6, WEAK, Vector3.ZERO, 1.6)
		_light(at + d * 1.8, WEAK.lerp(Color.WHITE, 0.6), 8.0, 13.0, 0.14)
		for i in _many(3.0 + p, puffs, 2):
			var way := (d + _about() * 0.9).normalized()
			var b := _rng.randf_range(0.9, 1.3) * s
			_puff(at + way * b * 0.4, way * _rng.randf_range(4.0, 8.0), b, b * 1.9, _rng.randf_range(0.7, 1.1), BALL, _tone(SOOT * 1.6, 0.9), 3.0, 1.6, 1.0, 0.25, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.4, 0.4))
		_spray(at, d, 46.0 * s, 13.0, 0.9, Color.WHITE, 0.0, 1.1, 18.0)
		_spray(at, d, 24.0 * s, 10.0, 0.8, WEAK, 0.5, 1.4, 16.0)
		_throw(at, d, 14.0 * s, 0.10 * s, 9.0, 0.5, CHIP.metal, 1.1)
		var low := _ground(at)
		if at.y - low < 5.0:                      # the blow goes through it into the street
			_skirt(Vector3(at.x, low, at.z), 1.6 * s, 1.4 * s, 7.0 + 4.0 * s, 6.0 * s, DUST.asphalt.lerp(DUST.concrete, 0.5), 1.6, 0.6)
	_does[&"robot_die"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_fireball(at, 2.0 + 1.6 * p, 3.0 + p, Vector3.UP)
		_throw(at, d, 14.0 * p, 0.09, 8.0, 0.5, CHIP.metal, 1.5)
		_skirt(at, 1.0, 1.6 + p, 5.0, 4.0, DUST.concrete, 1.8, 0.55)
	_does[&"robot_die_big"] = _does[&"robot_die"]
	_does[&"robot_die_small"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_fireball(at, 1.5 + p, 2.0, Vector3.UP)
		_throw(at, Vector3.UP, 8.0, 0.06, 6.0, 0.5, CHIP.metal, 1.6)
	_does[&"kite_zap"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_glow(at, 0.6 + p, 1.4 + 1.2 * p, 0.10, 7, 16.0, SHOCK)
		_flash(at, 0.6 + 0.5 * p, 0.08, 12.0, SHOCK)
		_spray(at, d * 0.5, 14.0 * p, 5.5, 0.5, SHOCK, 0.85, 1.4, 16.0)
		_light(at, SHOCK, 14.0 * p, 10.0, 0.12)
	_does[&"robot_step"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 0.25 + 0.2 * p, 0.6 + 0.55 * p, 3.0 + 2.5 * p, 1.4 + 0.9 * p, DUST.concrete.lerp(DUST.asphalt, 0.4), 1.0 + 0.35 * p, 0.55)
		if p > 1.2:
			_throw(at, Vector3.UP, 4.0 * p, 0.05, 2.0 + p, 0.0, CHIP.asphalt)
	_does[&"rocket_fire"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 1.2 + 0.5 * p, 0.08, 14.0, HOT)
		_light(at, FIRE, 12.0 * p, 9.0, 0.18)
		_burst(at, -d, 1.4 * sqrt(p), 4.0, 3.5, Color(0.55, 0.53, 0.5), 1.6, 0.6)
	# The Landlord
	_does[&"landlord_step"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 1.7, 1.9 + 0.7 * p, 8.0 + 5.0 * p, 3.0 + 1.8 * p, DUST.concrete, 2.0 + 0.6 * p, 0.8)
		_throw(at, Vector3.UP, 12.0 * p, 0.09, 4.0 + p, 0.0, CHIP.asphalt, 1.3)
		if banks:
			banks.add(at, 4.5 + 1.2 * p, 1.6 + 0.4 * p, 0.07 + 0.02 * p, 3.6)
		_crack_street(at, 4.0 + p)
	_does[&"landlord_slam"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_glow(at + Vector3.UP * 0.4, 3.0, 12.0 + 3.0 * p, 0.4, 6, 1.6, HOT, Vector3.UP, 1.8)
		_surge(at, 2.6 + 0.8 * p)
		_throw(at, Vector3.UP, 30.0 * p, 0.13, 9.0, 0.0, CHIP.asphalt, 0.9)
	_does[&"landlord_mortar"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at + d, 4.0 * p, 0.10, 22.0, HOT)
		_glow(at + d, 2.0, 7.0, 0.25, 5, 5.0, FIRE)
		_light(at + d * 1.5, FIRE, 40.0, 22.0, 0.3)
		for i in _many(9.0 * p, puffs, 3):
			var s := _rng.randf_range(2.2, 3.4)
			_puff(at + d * i * 0.5, d * (13.0 - i * 1.1) + _about() * 1.4, s, s * 2.2, _rng.randf_range(2.6, 4.6), BURST, _tone(Color(0.32, 0.30, 0.28), 0.85), 1.9, 0.25, 0.0, 0.4, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
		_spray(at, d, 30.0, 14.0, 0.9)
	_does[&"rocket_blast"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_fireball(at + Vector3.UP * 0.5, 2.6 + 1.6 * p, 4.0 + p, d)
		_surge(at, 1.0 + 0.7 * p)
		_throw(at, d, 26.0 * p, 0.09, 10.0, 0.0, CHIP.concrete, 1.0)
	_does[&"landlord_stagger"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_spray(at, Vector3.UP, 40.0 * p, 9.0, 1.0, Color.WHITE, 0.0, 1.6)
		_smoke(at, 2.6 * p, 5.0, 4.0)
	_does[&"landlord_support"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_burst(at, Vector3.DOWN, 1.8, 3.0 * p, 1.5, DUST.concrete, 2.2, 0.6)
		_spray(at, Vector3.DOWN, 14.0 * p, 4.0, 0.7, Color.WHITE, 0.0, 1.2)
	_does[&"landlord_support_off"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 2.5, 0.09, 12.0, HOT)
		_spray(at, d, 36.0 * p, 9.0, 0.9, Color.WHITE, 0.0, 1.2)
		_burst(at, d, 2.6, 6.0 * p, 4.0, DUST.concrete, 2.6, 0.8)
		_throw(at, d, 20.0 * p, 0.12, 6.0, 0.0, CHIP.concrete, 1.2)
	_does[&"landlord_tilt"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_burst(at, Vector3.DOWN, 2.4, 4.0 * p, 2.0, DUST.concrete, 2.6, 0.55)
	_does[&"landlord_fall"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_fireball(at, 5.0 + p, 6.0, Vector3.UP)
		_surge(at, 3.5 + p)
	# Things that break
	_does[&"wall_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_wall(at, p, d, &"concrete")
	_does[&"debris_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_wall(at, p * 0.6, d, &"concrete")
	_does[&"floor_break"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_burst(at, Vector3.DOWN, 2.0 + 0.9 * p, 3.0 + 2.0 * p, 2.5, DUST.concrete, 2.2 + 0.4 * p, 0.85)
		_throw(at, Vector3.DOWN, 10.0 * p, 0.09, 3.0, 0.0, CHIP.concrete, 1.4)
		_haze(at, 3.0 + 1.2 * p, 1.0 + p * 0.5, DUST.concrete, 5.0, 0.3)
		_breath(at, 1.0 + 0.5 * p)
	_does[&"trim_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.7 + p, 1.0 + p, 1.6, DUST.plaster, 1.3, 0.7)
		_throw(at, d, 5.0 * p + 2.0, 0.05, 3.0, 0.0, CHIP.plaster)
	_does[&"crack"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.7 + 0.9 * p, 1.5 + 1.5 * p, 1.4, DUST.concrete, 1.6, 0.65)
		_throw(at, d, 7.0 * p, 0.05, 2.0, 0.0, CHIP.concrete)
		_haze(at + d * 0.4, 1.4 + 1.2 * p, 0.5 + p, DUST.concrete, 4.0, 0.22)
	_does[&"glass_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_throw(at, d, 26.0 * p, 0.10, 3.0 + p, 1.0, CHIP.glass, 1.0)
		_throw(at, d, 18.0 * p, 0.04, 4.5, 1.0, CHIP.glass, 1.2)
		_breath(at, 1.0)
	_does[&"dust_fall"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		var low := _ground(at)
		for i in _many(2.0 + 2.0 * p, puffs):
			var s := _rng.randf_range(0.7, 1.3) * (0.8 + 0.5 * p)
			_puff(at + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * (0.4 + p), Vector3(0, _rng.randf_range(-3.0, -0.5), 0), s, s * 2.0, _rng.randf_range(1.6, 2.8), BURST,
				_tone(DUST.concrete, 0.6), 0.9, -1.6, 0.0, 0.3, low, 0.0, 62.0, _rng.randf_range(-PI, PI))
		_throw(at, Vector3.DOWN, 5.0 * p, 0.04, 0.8, 0.0, CHIP.concrete, 1.6)
	_does[&"building_groan"] = func(at: Vector3, p: float, d: Vector3) -> void:
		for i in 3:
			_does[&"dust_fall"].call(at + _about() * (1.0 + p), minf(0.4 + p * 0.2, 2.0), d)
	_does[&"collapse"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		if sunlight:
			sunlight.something_fell()
		if at.y > 7.0:
			_curtain(at, p)
		else:
			_surge(at, 1.5 + 0.62 * p)
		_throw(at, Vector3.UP, 12.0 + 6.0 * p, 0.12, 5.0 + p, 0.0, CHIP.concrete, 1.4)
	# A floor is pressed out: the air in the rooms shoots out of every window with the dust.
	_does[&"crush_ring"] = func(at: Vector3, p: float, d: Vector3) -> void:
		var s := 1.9 + 0.75 * p
		var low := _ground(at)
		var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.9 else Vector3.RIGHT
		for i in _many(4.0 + 2.0 * p, puffs, 2):
			var a := _rng.randf() * TAU
			var way := Vector3(cos(a), _rng.randf_range(-0.12, 0.06), sin(a))
			if absf(d.y) < 0.9 and way.dot(d) < -0.2:
				way = -way
			_puff(at + side * _rng.randf_range(-1.0, 1.0) * p + way * 0.8, way * _rng.randf_range(6.0, 12.0) * (0.7 + 0.12 * p) + Vector3.DOWN * 3.0 * _high, s * 0.8, s * 2.0, _rng.randf_range(2.4, 4.2) * (1.0 - 0.4 * _high), BURST,
				_tone(RUIN.lerp(HEART, _rng.randf_range(0.0, 0.8)), 0.92 - 0.2 * _high), 2.1 - 0.9 * _high, -0.35 - 3.0 * _high, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI))
		_throw(at, d, 10.0 * p, 0.10, 6.0, 0.0, CHIP.concrete, 1.3)
		if banks and low > -900.0:
			banks.add(Vector3(at.x, low, at.z), s * 1.9, s + 4.0 * _high, 0.15, 5.0)
		if coat:
			coat.fall(at, 3.0 + 1.8 * s, 0.25)
	_does[&"blast"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_fireball(at, 3.0 + 2.2 * p, 3.5 + 2.5 * p, d)
		_glow(at, 1.0, 9.0 * p, 0.22, 4, 0.8, HOT, Vector3.ZERO, 1.8)
		_skirt(at, 1.6, 1.3 + 0.7 * p, 6.0 + 3.0 * p, 7.0 + 2.0 * p, DUST.asphalt.lerp(DUST.concrete, 0.5), 1.9, 0.55)
		_throw(at, Vector3.UP, 20.0 * p, 0.08, 9.0, 0.0, CHIP.concrete, 1.5)
		if banks:
			banks.add(at, 3.0 + 1.8 * p, 1.6 + 0.7 * p, 0.11, 3.4)
	_does[&"car_blast"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_does[&"blast"].call(at, p * 1.1, d)
		_throw(at, Vector3.UP, 16.0 * p, 0.10, 9.0, 0.5, CHIP.metal, 1.5)
		_throw(at, Vector3.UP, 14.0 * p, 0.05, 8.0, 1.0, CHIP.glass, 1.6)
	_does[&"truck_burst"] = _does[&"car_blast"]
	_does[&"car_crush"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 10.0 * p, 5.0, 0.5)
		_throw(at, d, 6.0 * p, 0.05, 4.0, 1.0, CHIP.glass, 1.2)
		_throw(at, d, 3.0 * p, 0.06, 4.0, 0.5, CHIP.metal, 1.0)
	_does[&"crash"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 1.0 + p, 0.09, 12.0, HOT)
		_spray(at, d, 24.0 * p, 9.0, 0.8, Color.WHITE, 0.0, 1.2)
		_burst(at, d, 1.4 + 0.5 * p, 3.0 * p, 4.0, DUST.concrete, 1.8, 0.7)
		_throw(at, d, 9.0 * p, 0.08, 7.0, 0.5, CHIP.metal, 1.2)
	_does[&"metal_snap"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 0.7 + 0.4 * p, 0.07, 11.0, HOT)
		_spray(at, d, 14.0 * p, 7.0, 0.7, Color.WHITE, 0.0, 1.1)
	_does[&"metal_groan"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_spray(at, Vector3.DOWN, 3.0 * p, 2.0, 0.9, Color.WHITE, 0.0, 1.0)
	_does[&"crane_fall"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_skirt(at, 1.5, 2.6, 6.0 * p, 5.0, DUST.concrete, 3.0, 0.8)
		_spray(at + Vector3.UP * 2.0, d, 24.0 * p, 9.0, 0.9, Color.WHITE, 0.0, 1.3)
	_does[&"tank_burst"] = func(at: Vector3, p: float, d: Vector3) -> void:
		for i in _many(5.0 * p, puffs, 4):
			var s := _rng.randf_range(3.0, 5.0)
			_puff(at + _about() * p, d * _rng.randf_range(3.0, 9.0) + _about() * 3.0, s, s * 1.6, _rng.randf_range(1.6, 2.6), SPLASH, _tone(WATER, 0.85), 0.6, -6.0, 0.0, 0.05, -1000.0, 4.0, 52.0, _rng.randf_range(-0.8, 0.8))
		for i in _many(6.0 * p, puffs, 3):
			var s := _rng.randf_range(2.0, 4.0)
			_puff(at + _about() * p, d * _rng.randf_range(2.0, 7.0) + _about() * 3.0, s, s * 2.4, _rng.randf_range(1.8, 3.4), BURST, _tone(WATER, 0.5), 0.8, -3.0, 0.0, 0.2, _ground(at), 0.0, 62.0, _rng.randf_range(-PI, PI))
	_does[&"splash"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_splash(at, p)
	_does[&"steam"] = func(at: Vector3, p: float, d: Vector3) -> void:
		for i in _many(4.0 * p, puffs, 1):
			var s := _rng.randf_range(0.7, 1.2) * sqrt(p)
			_puff(at + d * 0.2 * i, d * _rng.randf_range(2.0, 5.0) + _about() * 0.4, s, s * 2.6, _rng.randf_range(1.4, 2.6), BURST, _tone(Color(0.8, 0.8, 0.82), 0.6), 1.8, 1.0, 0.0, 0.5, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
	_does[&"strings"] = func(at: Vector3, p: float, d: Vector3) -> void:       # a piano gives up
		_throw(at, d, 12.0 * p, 0.09, 3.2, 0.0, CHIP.wood, 1.0)
		_burst(at, d, 0.9, 1.5 * p, 1.2, DUST.wood, 1.2, 0.45)
		for i in _many(7.0 * p, sparks):                                       # the strings whip round
			_spark(at + _about() * 0.4, d * 2.0 + _about() * 5.0, _rng.randf_range(0.3, 0.6), -1000.0, 0.8, Color(1.0, 0.84, 0.6), 0.6, 0.004, 4.0, 0.10)
	_does[&"spark"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at, 0.4, 0.06, 8.0, HOT)
		_spray(at, d, 12.0 * p, 4.5, 0.7, Color.WHITE, 0.0, 1.2)
	_does[&"repair"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_spray(at, Vector3.UP, 10.0 * p, 2.0, 0.8, WEAK, 0.4, 1.4)
	_does[&"ring_pass"] = func(at: Vector3, _p: float, d: Vector3) -> void:
		_glow(at, 2.0, 7.0, 0.4, 4, 3.0, HOT, d, 1.6)
	_does[&"column_break"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_wall(at, p * 1.25, d, &"concrete")
		_fan(at, Vector3.UP, 1.4 + 0.6 * p, 3.0 + 2.0 * p, 2.5 + p, DUST.concrete, 2.4, 0.7)
	_does[&"building_down"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_surge(at, 2.5 + 0.7 * p)
	_does[&"bullet_shot"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_flash(at + d * 0.3, 0.7 * p, 0.05, 11.0, HOT)
	_does[&"hornet_shot"] = _does[&"bullet_shot"]
	_does[&"bullet_hit"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_burst(at, d, 0.5, 1.0 + p, 2.2, DUST.concrete, 0.8, 0.55)
		_spray(at, d, 4.0 * p, 5.0, 0.3)
		_throw(at, d, 3.0 * p, 0.03, 3.5, 0.0, CHIP.concrete)
	_does[&"bulwark_slam"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 0.9, 1.5 + 0.5 * p, 7.0 + 4.0 * p, 4.0 + 2.0 * p, DUST.concrete, 1.9, 0.8)
		_throw(at, Vector3.UP, 14.0 * p, 0.08, 5.0, 0.0, CHIP.asphalt, 1.1)
		_glow(at + Vector3.UP * 0.2, 1.0, 5.0 + 2.0 * p, 0.3, 6, 1.4, HOT, Vector3.UP, 1.8)
		_crack_street(at, 3.0 + p)
	_does[&"bulwark_trip"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_skirt(at, 0.8, 1.4, 7.0 * p, 3.0, DUST.concrete, 1.8, 0.7, d)
		_spray(at, d, 12.0 * p, 5.0, 0.6, Color.WHITE, 0.0, 1.2)
	_does[&"bulwark_charge"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_skirt(at, 0.6, 1.1, 5.0 * p, 2.5, DUST.asphalt.lerp(DUST.concrete, 0.4), 1.4, 0.6, -d)
	_does[&"crawler_bite"] = _does[&"spark"]
	_does[&"crawler_die"] = _does[&"robot_die_small"]
	_does[&"hornet_crash"] = _does[&"car_blast"]
	_does[&"kite_snag"] = _does[&"spark"]
	_does[&"grapple_fire"] = func(at: Vector3, _p: float, d: Vector3) -> void:
		_flash(at + d * 0.5, 0.35, 0.05, 5.0, HOT)
		_puff(at + d * 0.6, d * 3.0, 0.25, 0.8, 0.5, BURST, Color(0.7, 0.7, 0.7, 0.25), 3.0, 0.2)
	_does[&"tether_fire"] = _does[&"grapple_fire"]
	_does[&"puck_throw"] = _does[&"grapple_fire"]
	_does[&"magnet_drop"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_spray(at, Vector3.DOWN, 3.0 * p, 1.5, 0.3)
	_does[&"magpie_grab"] = _does[&"magnet_catch"]
	_does[&"balloon_pop"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_flash(at, 2.0 * p, 0.07, 8.0, HOT)
		_glow(at, 1.0, 6.0 * p, 0.3, 4, 1.6, HOT, Vector3.ZERO, 1.6)
		_burst(at, Vector3.UP, 2.0 * p, 4.0, 4.0, Color(0.8, 0.8, 0.8), 1.4, 0.45)
	_does[&"balloon_cut"] = _does[&"metal_snap"]
	_does[&"paver_lay"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_does[&"steam"].call(at, 0.8 * p, Vector3.UP)
		_skirt(at, 0.8, 1.0, 3.0 * p, 1.5, DUST.asphalt * 1.3, 1.5, 0.5)
	_does[&"slide_start"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_skirt(at, 0.2, 0.7, 3.0 * p, 1.6, DUST.asphalt * 1.5, 0.9, 0.4)
		_spray(at, d + Vector3.UP * 0.4, 9.0 * p, 5.0, 0.45)
	_does[&"death"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_fireball(at, 1.6, 2.0 * p, Vector3.UP)
	_does[&"respawn"] = func(at: Vector3, _p: float, _d: Vector3) -> void:
		_glow(at, 3.0, 0.6, 0.35, 6, 1.4, HOT, Vector3.ZERO, 0.8)
	_does[&"truck_jam"] = _does[&"metal_snap"]
	_does[&"train_brake"] = func(at: Vector3, p: float, d: Vector3) -> void:
		_spray(at, d, 30.0 * p, 8.0, 0.9, Color.WHITE, 0.0, 0.8)
	_does[&"landlord_call"] = func(_at: Vector3, _p: float, _d: Vector3) -> void:
		pass
	_does[&"paver_jam"] = _does[&"metal_snap"]
	_does[&"paver_burst"] = _does[&"car_blast"]
	_does[&"paver_wall_up"] = func(at: Vector3, p: float, _d: Vector3) -> void:
		_skirt(at, 1.2, 1.6, 7.0 * p, 3.0, DUST.asphalt.lerp(DUST.concrete, 0.4), 1.8, 0.75)
		_throw(at, Vector3.UP, 14.0 * p, 0.09, 4.0, 0.0, CHIP.asphalt, 1.2)
	_does[&"truck_ram"] = _does[&"crash"]
	_does[&"crawler_leap"] = _does[&"jump"]
	_does[&"bulwark_shell"] = _does[&"rocket_fire"]
	_does[&"bulwark_guard"] = _does[&"robot_blocked"]

## A piece of wall comes out.
func _wall(at: Vector3, p: float, d: Vector3, of: StringName) -> void:
	var s := 0.9 + 0.8 * p
	var dust: Color = DUST[of]
	_burst(at, d, 1.6 * s, 2.0 + 2.2 * p, 3.0 + 1.5 * p, dust, 2.0 + 0.6 * p, 0.88)
	_burst(at, Vector3.DOWN, 1.3 * s, 1.0 + 1.2 * p, 1.6, dust, 3.0 + 0.6 * p, 0.6)
	_throw(at, d, 12.0 * p + 4.0, 0.085, 4.0 + 2.0 * p, 0.0, CHIP[of], 1.0)
	_haze(at + d * 0.6, 2.8 * s, 1.0 + 1.0 * p, dust, 6.0 + p, 0.32)

## A house comes down: the air under it is pressed out and rolls down the streets as a wall of dust, low and
## heavy, as far as the houses let it. In the middle a dark heap stands up and sinks together again.
func _surge(at: Vector3, s: float) -> void:
	var low := _ground(at)
	var foot := Vector3(at.x, maxf(at.y, low), at.z)
	var many := _many(4.0 + 1.3 * s, puffs, 3)
	var turn := _rng.randf() * TAU
	# What stands close by belongs to what comes down: the dust bursts out of it. Only a house further off stops it.
	var skin := 3.0 + 1.6 * s
	for i in many:
		var a := turn + TAU * (i + _rng.randf_range(-0.35, 0.35)) / many
		var way := Vector3(cos(a), 0, sin(a))
		var v := (5.0 + 2.0 * s) * _rng.randf_range(0.75, 1.2)
		var run := v / 0.95
		var h := _cast(foot + Vector3.UP * 1.6 + way * skin, foot + Vector3.UP * 1.6 + way * maxf(run, skin + 1.0))
		if not h.is_empty():
			v = minf(v, foot.distance_to(h.position) * 0.95)
		if i % 3 == 0 and banks:
			banks.add(foot + way * s, 1.0 + 1.5 * s, 0.8 + 0.75 * s, 0.12 + 0.01 * s, 4.0 + 0.7 * s, way * v * 0.8)
		var tall := (1.3 + 0.62 * s) * _rng.randf_range(0.8, 1.25)
		var tone := RUIN.lerp(HEART, _rng.randf_range(0.0, 0.5))
		_puff(foot + way * s * 0.7 + Vector3.UP * tall * 0.40, way * v, tall, tall * 1.75, (3.6 + 0.35 * s) * _rng.randf_range(0.8, 1.25), WALL + ROUND,
			_tone(tone, 0.96), 0.95, 0.0, 0.0, 0.1, low + tall * 0.2, _rng.randf_range(0, 63), 58.0, _rng.randf_range(-0.12, 0.12), 0.0)
		# What is left standing in the air behind the front.
		if i % 2 == 0:
			var b := tall * _rng.randf_range(1.0, 1.4)
			_puff(foot + way * s * 0.5 + Vector3.UP * b * 0.3, way * v * 0.55 + Vector3.UP * 0.6, b, b * 1.8, (4.0 + 0.4 * s) * _rng.randf_range(0.8, 1.2), BURST,
				_tone(tone, 0.85), 1.0, -0.15, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.12, 0.12))
	for i in _many(1.0 + 0.40 * s, puffs, 1):
		var b := s * _rng.randf_range(1.3, 1.9)
		_puff(foot + _about() * s * 0.6 + Vector3.UP * s * _rng.randf_range(0.4, 0.9), Vector3.UP * _rng.randf_range(1.5, 3.2) * sqrt(s) + _about() * s * 0.4, b, b * 1.7, (3.6 + 0.5 * s) * _rng.randf_range(0.8, 1.2), BURST,
			_tone(HEART.lerp(RUIN, _rng.randf_range(0.0, 0.6)), 0.95), 1.2, -0.75, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.12, 0.12))
	if banks:
		banks.add(foot, 2.0 + 3.2 * s, 1.0 + 1.4 * s, 0.15 + 0.02 * s, 6.5 + 1.3 * s)
	if coat:
		coat.fall(foot, 5.0 + 2.8 * s, 0.35 + 0.10 * s)

## A house comes down here: whatever breaks in its front lets out what is squeezed inside.
func _breath(at: Vector3, n: float) -> void:
	var out := banks.out_of(at) if banks else Vector3.ZERO
	if out == Vector3.ZERO:
		return
	var low := _ground(at)
	for i in _many(1.7 * n, puffs):
		var s := _rng.randf_range(1.5, 2.6)
		var way := (out + _about() * 0.45).normalized()
		_puff(at + way * 0.8, way * _rng.randf_range(6.0, 13.0) + Vector3.DOWN * 1.5, s, s * 2.3, _rng.randf_range(1.5, 2.7), BURST,
			_tone(RUIN.lerp(HEART, _rng.randf_range(0.0, 0.7)), 0.88), 1.9, -2.4, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2))

## Something breaks far up: the dust comes down after it in a long veil.
func _curtain(at: Vector3, p: float) -> void:
	var s := 1.4 + 0.45 * p
	var low := _ground(at)
	for i in _many(4.0 + 1.6 * p, puffs, 2):
		var b := s * _rng.randf_range(0.8, 1.3)
		var off := _about() * (1.0 + 0.5 * p)
		_puff(at + Vector3(off.x, off.y * 0.4, off.z), Vector3(off.x * 0.8, -_rng.randf_range(2.0, 7.0), off.z * 0.8), b, b * 2.0, _rng.randf_range(1.8, 3.2), BURST,
			_tone(RUIN.lerp(HEART, _rng.randf_range(0.0, 0.6)), 0.72), 0.7, -2.6, 0.0, 0.2, low, _rng.randf_range(0, 12), 48.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2))
	if banks and low > -900.0:
		banks.add(Vector3(at.x, low, at.z), 2.0 + 1.6 * s, clampf((at.y - low) * 0.45, 3.0, 12.0), 0.10, 5.0)
	if coat:
		coat.fall(at, 3.0 + 2.0 * s, 0.3)

## Breaking through a wall: the dust and the rubble come along for a moment and are left behind.
func _through(dt: float) -> void:
	if not is_instance_valid(Game.exo):           # between two rounds there is none
		return
	var exo := Game.exo as CharacterBody3D
	if exo == null or float(exo.get(&"through")) <= 0.0:
		return
	var v := exo.velocity
	var to := v.normalized()
	_k = Quality.fx
	_rank = OWN
	_through_debt += dt * 46.0 * _k
	while _through_debt >= 1.0:
		_through_debt -= 1.0
		var off := _about()
		off = (off - to * off.dot(to)).normalized() * _rng.randf_range(0.7, 1.7)
		var at := _eye + to * _rng.randf_range(1.2, 3.4) + off
		_chip(at, v * _rng.randf_range(0.75, 1.15) + _about() * 2.5, Vector3(_rng.randf_range(0.03, 0.09), _rng.randf_range(0.03, 0.07), _rng.randf_range(0.03, 0.08)), 2.2, exo.global_position.y, 0.0, CHIP.concrete)
		if _rng.randf() < 0.55:
			var s := _rng.randf_range(0.5, 0.9)
			_puff(at + off * 0.3, v * _rng.randf_range(0.45, 0.8) + _about(), s, s * 2.4, _rng.randf_range(0.6, 1.1), BURST, _tone(DUST.concrete, 0.5), 1.6, -0.2, 0.0, 0.2, -1000.0, _rng.randf_range(4, 18), 44.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.6, 0.6))

## The jets of the suit: a short hot cone, and the street blown clean under it.
func _jet(at: Vector3, d: Vector3, p: float) -> void:
	_flash(at + d * 0.5, 0.7 + 0.5 * p, 0.07, 9.0, HOT)
	_glow(at + d * 0.7, 0.8, 2.0 * p, 0.16, 5, 4.0, FIRE)
	for i in _many(4.0 * p, puffs, 1):
		var s := _rng.randf_range(0.5, 0.8)
		_puff(at + d * (0.4 + 0.35 * i), d * _rng.randf_range(6.0, 13.0) + _about() * 0.8, s, s * 2.8, _rng.randf_range(0.5, 0.9), BURST, _tone(Color(0.6, 0.58, 0.55), 0.42), 3.2, 0.4, 0.0, 0.2, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
	var on := _cast(at, at + d * 6.0)
	if not on.is_empty():
		var near := 1.0 - at.distance_to(on.position) / 7.0
		var n: Vector3 = on.normal
		for i in _many(7.0 * p * near, puffs):
			var way := _about()
			way = (way - n * way.dot(n)).normalized()
			var s := _rng.randf_range(0.8, 1.3)
			_puff(on.position + n * s * 0.25 + way * 0.3, way * _rng.randf_range(4.0, 8.0) * near, s, s * 1.9, _rng.randf_range(0.9, 1.6), BURST, _tone(DUST.asphalt.lerp(DUST.concrete, 0.5), 0.5), 2.6, 0.2, 0.0, 0.25, on.position.y if n.y > 0.6 else -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))

func _smoke(at: Vector3, size: float, n: float, seconds: float, tint := SOOT) -> void:
	for i in _many(n, puffs):
		var s := size * _rng.randf_range(0.8, 1.2)
		_puff(at + _about() * size * 0.3, Vector3.UP * _rng.randf_range(1.0, 2.0) + _about() * 0.4, s, s * 3.0, seconds * _rng.randf_range(0.8, 1.3), SMOKE + ROUND, _tone(tint * 2.0, 0.55), 0.8, 0.3, 0.0, 0.8, -1000.0, _rng.randf_range(0, 63), 50.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2))

# ---------------------------------------------------------------- what goes on

func _run_loops(dt: float) -> void:
	for i in range(_loops.size() - 1, -1, -1):
		var l := _loops[i]
		var there := is_instance_valid(l.on) and l.on.is_inside_tree()
		if l.over or not there:
			if is_instance_valid(l.sound):
				l.sound.call(&"stop")
			_loops.remove_at(i)
			continue
		if is_instance_valid(l.sound):
			l.sound.set(&"level", minf(l.level, 1.0))
		if l.level > 0.01:
			_go_on(l, l.on.get_global_transform_interpolated() * l.offset, dt)

func _go_on(l: Loop, at: Vector3, dt: float) -> void:
	_k = _amount(at)
	_rank = MID
	var was := l.was if l.was != Vector3.INF else at
	l.was = at
	var v := (at - was) / maxf(dt, 0.001)
	if v.length_squared() > 3600.0:
		v = Vector3.ZERO
	match l.cue:
		&"fire", &"robot_burn":
			var big := (1.5 if l.cue == &"fire" else 1.0) * (0.45 + 0.55 * l.level)
			for i in _due(l, 11.0 * _k, dt):
				var s := big * _rng.randf_range(0.9, 1.5)
				var here := at + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)) * big
				_puff(here + Vector3.UP * s * 0.35, Vector3.UP * 1.1 + v * 0.4, s, s * 1.25, _rng.randf_range(0.7, 1.1), FLAME, Color(0.10, 0.09, 0.08, 0.9), 0.6, 0.9, 1.0, 0.1, -1000.0, _rng.randf_range(0, 40), 22.0, _rng.randf_range(-0.15, 0.15))
				if _rng.randf() < 0.42:
					_puff(here + Vector3.UP * s * 0.9, Vector3.UP * 2.2 + v * 0.3, s, s * 3.6, _rng.randf_range(2.8, 4.4), SMOKE + ROUND, _tone(SOOT * 1.5, 0.62), 0.5, 0.25, 0.0, 0.8, -1000.0, _rng.randf_range(0, 63), 50.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2))
				if _rng.randf() < 0.5:
					_spark(here, Vector3.UP * _rng.randf_range(1.5, 4.0) + _about() * 1.2 + v * 0.3, _rng.randf_range(0.8, 1.8), -1000.0, 7.0, Color.WHITE, 0.0, 0.012, -0.8, 0.012)
			if _rng.randf() < dt * 9.0:
				_light(at + Vector3.UP * 0.6 * big, FIRE, _rng.randf_range(5.0, 9.0) * big, 9.0 * big, 0.3)
		&"smoke":
			for i in _due(l, 4.0 * _k, dt):
				var s := (0.5 + 0.7 * l.level) * _rng.randf_range(0.8, 1.2)
				_puff(at + _about() * 0.2, Vector3.UP * (1.4 + l.level) + _about() * 0.3 + v * 0.3, s, s * 4.0, _rng.randf_range(3.0, 5.0), SMOKE + ROUND, _tone(SOOT * 2.2, 0.35 + 0.35 * l.level), 0.5, 0.2, 0.0, 0.85, -1000.0, _rng.randf_range(0, 63), 50.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2))
		&"water_pour":
			var out := l.aim if l.aim != Vector3.ZERO else Vector3.UP * 0.2
			for i in _due(l, 16.0 * _k * l.level, dt):
				var s := _rng.randf_range(0.6, 1.1)
				_puff(at + _about() * 0.3, out * 3.0 + _about() * 1.2, s, s * 2.2, _rng.randf_range(0.9, 1.5), BURST, _tone(WATER, 0.5), 0.3, -8.0, 0.0, 0.05, -1000.0, 4.0, 50.0, _rng.randf_range(-PI, PI))
		&"wind":
			# Streaks in the air: they stand still, the player flies past them.
			var sp := v.length()
			if sp < 8.0:
				return
			var to := v / sp
			for i in _due(l, 90.0 * l.level * Quality.fx, dt):
				var off := _about()
				off = (off - to * off.dot(to)).normalized() * _rng.randf_range(1.3, 7.0)
				_spark(at + to * (sp * 0.25 + _rng.randf_range(2.0, 22.0)) + off, to * 0.5, 0.45, -1000.0, 0.10 + 0.16 * l.level, Color(1.0, 0.95, 0.88), 0.95, 0.006, 0.0, sp * _rng.randf_range(0.02, 0.05))
		&"slide", &"debris_slide":
			var low := at.y if l.cue == &"slide" else _ground(at)
			var foot := Vector3(at.x, low + 0.05, at.z)
			for i in _due(l, 16.0 * _k * l.level, dt):
				var s := _rng.randf_range(0.5, 0.8)
				_puff(foot + Vector3.UP * s * 0.2, _about() * 0.6 + v * 0.25, s, s * 2.0, _rng.randf_range(0.7, 1.2), BURST, _tone(DUST.asphalt * 1.5, 0.35), 2.0, 0.1, 0.0, 0.2, low, 2.0, 60.0, _rng.randf_range(-PI, PI))
				_spark(foot, v * 0.5 + _about() * 2.0 + Vector3.UP, _rng.randf_range(0.2, 0.5), low, 11.0)
		&"haul":
			if v.length() > 3.0:
				var low := _ground(at)
				if at.y - low < 2.2:
					for i in _due(l, 14.0 * _k, dt):
						var s := _rng.randf_range(0.9, 1.5)
						_puff(Vector3(at.x, low + s * 0.24, at.z) + _about() * 0.6, v * 0.2 + _about(), s, s * 2.0, _rng.randf_range(1.0, 1.8), BURST, _tone(DUST.asphalt.lerp(DUST.concrete, 0.5), 0.5), 2.0, 0.1, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI))
						_spark(Vector3(at.x, low + 0.05, at.z), v * 0.4 + _about() * 2.0 + Vector3.UP, 0.5, low, 11.0)
		&"hornet_loop":
			var low := _ground(at)
			if at.y - low < 9.0:
				var a := _rng.randf() * TAU
				var way := Vector3(cos(a), 0, sin(a))
				for i in _due(l, 9.0 * _k * (1.0 - (at.y - low) / 9.0), dt):
					var s := _rng.randf_range(1.2, 1.9)
					_puff(Vector3(at.x, low + s * 0.24, at.z) + way * 1.6, way * 6.0, s, s * 1.9, _rng.randf_range(1.0, 1.6), BURST, _tone(DUST.asphalt.lerp(DUST.concrete, 0.5), 0.38), 2.2, 0.1, 0.0, 0.2, low, 0.0, 62.0, _rng.randf_range(-PI, PI))
		&"skid":                                   # steel dragged over the street: a car on its roof, a hook
			for i in _due(l, 80.0 * _k * l.level, dt):
				_spark(at + _about() * 0.35, v * _rng.randf_range(0.2, 0.9) + Vector3.UP * _rng.randf_range(0.6, 3.2) + _about() * 2.4, _rng.randf_range(0.35, 0.9), at.y - 0.05, 15.0)
				if _rng.randf() < 0.16:
					var s := _rng.randf_range(0.6, 1.0)
					_puff(at + Vector3.UP * s * 0.2, v * 0.3 + _about() * 0.5, s, s * 2.2, _rng.randf_range(0.8, 1.4), BURST, _tone(DUST.asphalt * 1.6, 0.4), 2.0, 0.1, 0.0, 0.2, at.y, 2.0, 60.0, _rng.randf_range(-PI, PI))
		&"train_brake":
			for i in _due(l, 60.0 * _k * l.level, dt):
				_spark(at + _about(), _about() * 3.0 + v * 0.4 + Vector3.UP * 2.0, _rng.randf_range(0.5, 1.1), at.y - 1.0)
		&"live_wire":
			for i in _due(l, 5.0 * _k * l.level, dt):
				_flash(at, _rng.randf_range(0.5, 1.1), 0.06, 14.0, SHOCK)
				_spray(at, Vector3.UP, 12.0, 4.5, 0.9, SHOCK, 0.8, 1.3, 14.0)
				_light(at + Vector3.UP * 0.3, SHOCK, 10.0, 8.0, 0.1)
		&"robot_open":                             # as long as it is open: it flickers, spits and steams
			var hull := 0.7 + 1.1 * l.level
			for i in _due(l, 13.0 * _k, dt):
				var spot := at + ((_eye - at).normalized() + _about() * 1.1).normalized() * hull
				_glow(spot, _rng.randf_range(1.2, 2.6) * sqrt(l.level), _rng.randf_range(1.6, 3.0) * sqrt(l.level), _rng.randf_range(0.10, 0.20), 7 if _rng.randf() < 0.6 else _rng.randi_range(0, 3), _rng.randf_range(6.0, 12.0), WEAK)
				_spray(spot, spot - at, 4.0, 5.0, 0.6, WEAK, 0.5, 1.0, 13.0)
				if i == 0:
					_light(spot + Vector3.UP * 0.5, WEAK, _rng.randf_range(7.0, 14.0), 7.0 + 3.0 * l.level, 0.14)
					var s := _rng.randf_range(0.35, 0.6)
					_puff(spot, (spot - at) * 1.6 + Vector3.UP * 2.2 + v * 0.5, s, s * 3.4, _rng.randf_range(0.7, 1.2), BURST, _tone(Color(0.80, 0.84, 0.88), 0.45), 1.8, 0.8, 0.0, 0.5, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
		&"rocket_fly":
			var far := at.distance_to(was)
			for i in _due(l, clampf(far / maxf(dt, 0.001) * 1.6, 12.0, 60.0) * _k, dt):
				var s := _rng.randf_range(0.7, 1.0)
				_puff(was.lerp(at, _rng.randf()), _about() * 0.5, s, s * 2.6, _rng.randf_range(1.8, 3.0), BURST, _tone(Color(0.50, 0.48, 0.46), 0.75), 1.2, 0.15, 0.0, 0.5, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))
			_glow(at, 1.3, 1.1, 0.05, 5, 9.0, FIRE)
			_spark(at, _about() * 2.0 - v * 0.1, 0.4, -1000.0, 10.0)
		&"extinguisher":
			var out := l.aim if l.aim != Vector3.ZERO else (-v.normalized() if v.length() > 1.0 else Vector3.UP)
			for i in _due(l, 34.0 * _k * l.level, dt):
				var s := _rng.randf_range(0.22, 0.38)
				_puff(was.lerp(at, _rng.randf()), out * _rng.randf_range(5.0, 9.0) + _about(), s, s * 4.5, _rng.randf_range(0.9, 1.9), BURST, _tone(Color(0.84, 0.85, 0.88), 0.72), 3.5, -0.1, 0.0, 0.3, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI), _rng.randf_range(-0.5, 0.5))
		&"thrust":
			var d := l.aim if l.aim.length_squared() > 0.01 else (Vector3.DOWN - v.limit_length(20.0) * 0.12).normalized()
			for i in _due(l, 26.0 * _k * l.level, dt):
				var s := _rng.randf_range(0.35, 0.55)
				_puff(at + d * 0.5, d * _rng.randf_range(7.0, 12.0) + v * 0.6, s, s * 3.0, _rng.randf_range(0.35, 0.6), BURST, _tone(Color(0.6, 0.58, 0.55), 0.3 * l.level), 3.0, 0.3, 0.0, 0.1, -1000.0, 0.0, 62.0, _rng.randf_range(-PI, PI))

## Dust that always hangs in the air of this block and lights up where the low sun comes in.
func _motes(dt: float) -> void:
	_mote_debt += dt * 16.0 * Quality.fx
	while _mote_debt >= 1.0:
		_mote_debt -= 1.0
		var at := _eye + _look * 5.0 + Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-3, 4), _rng.randf_range(-7, 7))
		if sunlight.at(at) > 0.6:
			_spark(at, Vector3(0.12, _rng.randf_range(-0.05, 0.08), -0.08) + _about() * 0.1, _rng.randf_range(3.0, 5.0), -1000.0, _rng.randf_range(0.4, 1.2), Color(1.0, 0.80, 0.55), 0.95, 0.0035, 0.0, 0.01)

## How many are due this picture at so many a second.
func _due(l: Loop, each_second: float, dt: float) -> int:
	l.debt += each_second * dt
	var n := int(l.debt)
	l.debt -= n
	return mini(n, 6)

# ---------------------------------------------------------------- small help

## How much of everything a call gets: less far away, behind the back and on a lower level.
func _amount(at: Vector3) -> float:
	var d := at.distance_to(_eye)
	var k: float = Quality.fx * clampf(1.25 - d / 180.0, 0.35, 1.0)
	if d > 14.0 and (at - _eye).dot(_look) < 0.0:
		k *= 0.5
	return k

## Nothing like it was drawn right here just now.
func _fresh(at: Vector3, rank: int) -> bool:
	_rank = rank
	if rank == OWN:
		return true
	var c := PLACE[rank]
	var here := Vector4i(floori(at.x / c), floori(at.y / c), floori(at.z / c), rank)
	if _now - float(_spots.get(here, -9.0)) < PAUSE[rank]:
		return false
	if _spots.size() > 600:
		_spots.clear()
	_spots[here] = _now
	return true

func _many(n: float, from: Pool, at_least := 0) -> int:
	n *= _k * from.share(LIMIT[_rank])
	return maxi(int(n) + (1 if _rng.randf() < fposmod(n, 1.0) else 0), at_least)

func _about() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).limit_length(1.0)

func _tone(c: Color, thick: float) -> Color:
	var k := _rng.randf_range(0.88, 1.12)
	return Color(c.r * k, c.g * k, c.b * k, thick)

func _cast(a: Vector3, b: Vector3) -> Dictionary:
	_ray.from = a
	_ray.to = b
	return get_viewport().world_3d.direct_space_state.intersect_ray(_ray)

## How high the ground is under a place.
func _ground(at: Vector3) -> float:
	var h := _cast(at + Vector3.UP * 0.4, at + Vector3.DOWN * 40.0)
	return (h.position as Vector3).y if not h.is_empty() else -1000.0

func _process(dt: float) -> void:
	_now += dt
	if _picture:
		_catch_up(dt)
	var quarter := int(_now * 4.0)
	puffs.tick(quarter)
	chips.tick(quarter)
	sparks.tick(quarter)
	glows.tick(quarter)
	_trauma = maxf(_trauma - dt * (0.9 + _trauma), 0.0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_eye = cam.global_position
		_look = -cam.global_basis.z
	_run_loops(dt)
	if _picture and cam:
		_motes(dt)
		_through(dt)
	if _picture:
		_dim(dt)
		banks.run(dt)
		_sun_look -= dt
		if _sun_look < 0.0:
			_sun_look = 1.0
			_see_sun()

## Clouds move when a picture is drawn. A test that draws only now and then gets the time in between at once.
func _catch_up(dt: float) -> void:
	if not RenderingServer.render_loop_enabled:
		_missed += dt
	elif _missed > 0.0:
		for p: Pool in [puffs, chips, sparks, glows]:
			p.node.request_particles_process(0.0, _missed)
		_missed = 0.0

## Everything in the air is gone at once: a new start.
func clear() -> void:
	_trauma = 0.0
	if banks:
		banks.clear()
	for p: Pool in [puffs, chips, sparks, glows]:
		p.node.amount = 1
	_fit()
	if marks:
		marks.clear()
	if coat:
		coat.clear()

func _dim(dt: float) -> void:
	if not _lit:
		return
	_lit = false
	var at := PackedVector4Array()
	var tint := PackedVector4Array()
	for i in LIGHTS:
		var l := _lights[i]
		if not l.visible:
			continue
		_light_age[i] += dt
		var left := 1.0 - _light_age[i] / _light_for[i]
		if left <= 0.0:
			l.visible = false
			_light_most[i] = 0.0
			continue
		_lit = true
		l.light_energy = _light_most[i] * left * left
		if at.size() < 3:
			var c := l.light_color.srgb_to_linear() * l.light_energy * 0.15
			at.append(Vector4(l.global_position.x, l.global_position.y, l.global_position.z, l.omni_range))
			tint.append(Vector4(c.r, c.g, c.b, 0.0))
	while at.size() < 3:
		at.append(Vector4.ZERO)
		tint.append(Vector4.ZERO)
	for m: ShaderMaterial in [_puff_look, _bank_look]:
		m.set_shader_parameter(&"blast_at", at)
		m.set_shader_parameter(&"blast_light", tint)

## The clouds take their light from the city's own sun.
func _see_sun() -> void:
	var s := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	if s == null or s == _sun:
		return
	_sun = s
	var c := s.light_color.srgb_to_linear() * s.light_energy
	var to := s.global_basis.z
	sunlight.look(to)
	for m: ShaderMaterial in [_puff_look, _chip_look, _bank_look]:
		m.set_shader_parameter(&"sun_to", to)
		m.set_shader_parameter(&"sun_light", Vector3(c.r, c.g, c.b))

# ---------------------------------------------------------------- made once, at the start

func _make_systems() -> void:
	_puff_run = _run("puff_run")
	_puff_run.set_shader_parameter(&"curl", load(TEX + "curl_tile.png"))
	_puff_look = _surface("puff")
	if _picture:
		for part: String in ["a", "b"]:
			var layers: Array[Image] = []
			for s in SHEETS:
				layers.append(load("%s%s_%s.res" % [TEX, s, part]))
			var t := Texture2DArray.new()
			t.create_from_images(layers)
			_puff_look.set_shader_parameter("sheet_" + part, t)
	_puff_look.set_shader_parameter(&"heat_ramp", load(TEX + "gradient_heat.png"))
	_chip_look = _surface("chip")
	_chip_look.set_shader_parameter(&"noise", load(TEX + "noise_tile.png"))
	var spark := _surface("spark")
	var glow := _surface("glow")
	glow.set_shader_parameter(&"shapes", load(TEX + "glow.png"))
	_puff_look.render_priority = 2
	spark.render_priority = 3
	glow.render_priority = 4
	var quad := QuadMesh.new()
	if _picture:
		var bank := _surface("bank")
		bank.render_priority = 1                  # over the glass of the city, under the puffs
		banks = Banks.new()
		banks.dress(bank)
		banks.looks.append_array([_puff_look, spark, glow])
		_bank_look = bank
		add_child(banks)
	_system(puffs, _puff_run, _puff_look, _octagon())
	_system(chips, _run("chip_run"), _chip_look, _chunk())
	_system(sparks, _run("spark_run"), spark, quad)
	_system(glows, _run("glow_run"), glow, quad)
	puffs.node.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH

func _run(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("%s%s.gdshader" % [SHADERS, file])
	return m

func _surface(file: String) -> ShaderMaterial:
	return _run(file)

func _system(pool: Pool, run: ShaderMaterial, look: ShaderMaterial, mesh: Mesh) -> void:
	var p := GPUParticles3D.new()
	p.emitting = false
	p.amount = 8
	p.lifetime = 1.0e6             # a system that does not emit goes to sleep after its lifetime
	p.explosiveness = 0.0
	p.fixed_fps = 0
	p.interpolate = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.process_material = run
	p.draw_pass_1 = mesh
	p.material_override = look
	add_child(p)
	pool.node = p
	pool.rid = p.get_base()

## As many as this level of quality lets there be.
func _fit() -> void:
	for x: Array in [[puffs, PUFFS], [chips, CHIPS], [sparks, SPARKS], [glows, GLOWS]]:
		var pool: Pool = x[0]
		pool.most = int(x[1] * Quality.fx)
		pool.node.amount = maxi(pool.most, 1)
		pool.alive = 0
		pool._ends.fill(0)

func _make_lights() -> void:
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.light_specular = 0.4
		l.omni_attenuation = 1.0
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l)
		_lights.append(l)
		_light_age.append(0.0)
		_light_for.append(1.0)
		_light_most.append(0.0)

## A frame without its corners: nothing is in them, and every empty pixel costs.
func _octagon() -> ArrayMesh:
	var c := 0.18
	var ring := PackedVector2Array([Vector2(c, 0), Vector2(1 - c, 0), Vector2(1, c), Vector2(1, 1 - c), Vector2(1 - c, 1), Vector2(c, 1), Vector2(0, 1 - c), Vector2(0, c)])
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(1, 7):
		for p: Vector2 in [ring[0], ring[i], ring[i + 1]]:
			v.append(Vector3(p.x - 0.5, 0.5 - p.y, 0.0))
			uv.append(p)
	return _mesh(v, uv, PackedVector3Array())

## A rough lump, one metre across, every face its own: a ball of 80 faces, pushed in and cut flat here and there.
func _chunk() -> ArrayMesh:
	var g := (1.0 + sqrt(5.0)) * 0.5
	var p: Array[Vector3] = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var cuts: Array[Plane] = []
	for i in 9:
		cuts.append(Plane(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized(), r.randf_range(0.26, 0.40)))
	var shaped := func(q: Vector3) -> Vector3:
		q = q.normalized() * 0.58
		for c in cuts:
			var over := c.distance_to(q)
			if over > 0.0:
				q -= c.normal * over
		return q
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(0, f.size(), 3):
		var a := p[f[i]].normalized()
		var b := p[f[i + 1]].normalized()
		var c := p[f[i + 2]].normalized()
		var ab := (a + b).normalized()
		var bc := (b + c).normalized()
		var ca := (c + a).normalized()
		for t: Array in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
			var x: Vector3 = shaped.call(t[0])
			var y: Vector3 = shaped.call(t[1])
			var z: Vector3 = shaped.call(t[2])
			var o := (y - x).cross(z - x)
			if o.length_squared() < 1.0e-8:
				continue
			o = o.normalized()
			var out := o.dot(x + y + z) > 0.0
			# Clockwise is the front here.
			for q: Vector3 in ([x, z, y] if out else [x, y, z]):
				v.append(q)
				n.append(o if out else -o)
				uv.append(Vector2.ZERO)
	return _mesh(v, uv, n)

func _mesh(v: PackedVector3Array, uv: PackedVector2Array, n: PackedVector3Array) -> ArrayMesh:
	if n.is_empty():
		n.resize(v.size())
		n.fill(Vector3.BACK)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
