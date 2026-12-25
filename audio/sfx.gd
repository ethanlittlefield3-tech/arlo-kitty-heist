extends Node
## Autoload `Sfx`: everything you hear.
##
##   Sfx.cue(name, at, power, surface)   something happened; power 1 is ordinary, 0.3 small, 3 huge (Fx.play calls this)
##   Sfx.strike(at, power, surface)      something struck a surface (Fx.hit)
##   Sfx.thud(at, kg, speed, surface)    a loose thing landed, as often as you like (Fx.thud)
##   Sfx.loop(name, node, offset)        something goes on: set `level` 0..1 when you like, `stop()` fades it (Fx.loop)
##   Sfx.play(name, at, db, pitch)       the same without a size; at = null (in the suit), a place, or a node to follow
##   Sfx.ui(name), Sfx.music(mood), Sfx.duck(amount, seconds), Sfx.hush()
##   Sfx.heat, Sfx.inside                0..1, worked out by themselves; set one to ask for more
##
## What a name sounds like is written in cues/*.gd, the files are listed in bank.gd. A name nobody made yet is
## silent and says so once. Any number of calls a frame is fine: the quiet give way to the loud, and what is too
## much for single sounds becomes one roar.

const SHOTS_3D := 26              ## Voices in the world at once.
const SHOTS_EAR := 12             ## Voices inside the suit at once.
const LOOPS := 18                 ## Voices for things that go on.
const PER_FRAME := 12             ## New sounds in one frame, unless they are very loud.
const HUSH := -44.0               ## Quieter than this at the ear is not played.
const SOUND_SPEED := 340.0
const ARM := 8.0                  ## Metres: the suit's own sounds nearer than this are heard inside it.
const RING := 0.55                ## From this much daze on the ears ring.
const FRONT := 0.22               ## Seconds a sound may not be cut off for the next one of its kind.
## Signals that the music plays itself, on its beat (music.gd: STINGS).
const FIGURES := {&"task_done": &"task", &"wave_start": &"wave", &"boss_start": &"boss"}

## How deep inside a building the ear is, 0..1. Felt out by itself; a scene may ask for more by setting it.
## Its own dice: a sound must not change what the game rolls next.
static var _luck := RandomNumberGenerator.new()
var inside := 0.0
## How fierce the fight is, 0..1. Worked out by itself from robots, blows and the hull; set it to ask for more.
var heat := 0.0
## What the ear really has now.
var room := 0.0
var fierce := 0.0
## True when nobody listens (tests): names are still checked, nothing is loaded.
var silent := false
var listen := false               ## Set before it enters the tree: sound also without a window (its own tests).
var music_box: Node

var _cues := {}                   # name -> Cue
var _files := {}                  # file group -> Array[AudioStream]
var _last_take := {}
var _ear: Array[Voice] = []
var _world: Array[Voice] = []
var _loops: Array[Loop] = []
var _spare: Array[Voice] = []     # voices for loops
var _told := {}
var _later: Array[Dictionary] = []
var _thuds: Array[Dictionary] = []
var _thud_room := 0.0
var _now := 0.0
var _loudest := -80.0
var _frame := -1
var _this_frame := 0
var _cam: Camera3D
var _scene: Node
var _at := Vector3.ZERO           # where the ear is
var _going := Vector3.ZERO        # and how fast it moves
var _dip := 0.0
var _slow := 1.0
var _stun := 0.0
var _stun_back := 1.0
var _sense := 0.0
var _shut := 0.0
var _roar := 0.0                  # how much is breaking right now
var _roar_at := Vector3.ZERO
var _roar_loop: Loop
var _stir := 0.0
var _fx := {}


## One sound of a cue. The numbers come from the tables in cues/.
class Layer:
	var s: String                 # file group; %s is the surface
	var db := 0.0
	var grow := 5.0               # dB more for twice the power
	var deep := 0.06              # lower for more power
	var from := 0.0               # only for a power between these
	var to := 99.0
	var near := 0.0               # only from this far away ...
	var far := 9999.0             # ... to this far
	var ear := false              # in the suit, not in the world
	var reach := 12.0             # metres at which it has its full level
	var bus := &"Street"
	var wait := 0.0
	var vary := 0.05
	var chance := 1.0
	var id: StringName            # the cue it belongs to
	# only for loops:
	var p0 := 1.0                 # pitch at level 0 and at level 1
	var p1 := 1.0
	var q := -26.0                # dB at level 0
	var lo := 0.0                 # the part of the level this layer answers to
	var hi := 1.0
	var indoors := 0.0            # 1: only heard in a room, -1: only in the open


class Cue:
	var id: StringName
	var layers: Array[Layer] = []
	var gap := 0.035              # seconds between two of them
	var most := 5                 # at once
	var duck := 0.0               # dB the music steps back
	var daze := 0.0               # metres: nearer than this the ears are dull for a moment
	var stir := 0.0               # how much it heats the fight
	var mass := 0.0               # how much it adds to the roar of breaking
	var big := false              # far away it comes later, as sound does
	var rise := 0.08              # loops: seconds to follow a rising level
	var fall := 0.25
	var last := -9.0
	var last_loud := -80.0
	var on: Array[Vector2] = []   # the running ones: when they began, when they end


class Voice:
	var node: Node                # AudioStreamPlayer or AudioStreamPlayer3D
	var loud := -80.0             # at the ear
	var ends := 0.0
	var began := 0.0
	var pitch := 1.0
	var follow: Node3D            # goes along with this
	var id: StringName            # the cue it plays
	var leaving := false          # fades out in a moment: a newer one of its kind has come


## What Fx.loop and Sfx.loop hand back. Set `level` as often as you like.
class Loop extends RefCounted:
	var level := 1.0
	var aim := Vector3.FORWARD
	var pitch := 1.0              ## Extra pitch, 1 = as made.
	var cue: Cue
	var node: Node3D
	var offset := Vector3.ZERO
	var smooth := 0.0
	var voices: Array[Voice] = []
	var stopping := false
	var gone := false
	var at := Vector3.ZERO
	var was := Vector3.INF
	var bend := 1.0
	var placed := false           # stands somewhere: ends with its node
	func stop() -> void:
		stopping = true
	func playing() -> bool:
		return not gone and cue != null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	_read_cues()
	silent = not listen and Game.headless and not Game.args.has("sound")
	if silent:
		return
	_make_buses()
	_load_files()
	for i in SHOTS_3D:
		_world.append(_voice(true))
	for i in SHOTS_EAR:
		_ear.append(_voice(false))
	music_box = (load("res://audio/music.gd") as GDScript).new()
	music_box.name = "Music"
	add_child(music_box)
	add_child(SfxSuit.new())
	add_child(SfxPassing.new())
	Settings.changed.connect(func(n: StringName, _v: Variant) -> void:
		if String(n).begins_with("volume_"):
			_read_volumes())
	_read_volumes()


# ---------------------------------------------------------------- what to call

## Something happened. power 1 = ordinary, 0.3 small, 3 huge.
func cue(id: StringName, at: Variant = null, power := 1.0, surface: Variant = &"") -> void:
	var c: Cue = _cues.get(id)
	if c == null:
		_unknown(id)
		return
	if silent:
		return
	power = clampf(power, 0.02, 40.0)
	var where := _place(at)
	var d := where.distance_to(_at)
	_stir += c.stir * power
	if c.mass > 0.0:
		_add_roar(where, c.mass * power)
	# The same again too soon: only when it is clearly louder.
	var rough := 6.0 * log(power) / log(2.0) - 20.0 * log(maxf(d / 12.0, 0.7)) / log(10.0)
	if _now - c.last < c.gap and rough < c.last_loud + 5.0:
		return
	c.on = c.on.filter(func(t: Vector2) -> bool: return t.y > _now)
	if c.on.size() >= c.most:
		# As many as may be: the oldest gives way to the new one, once its front has been heard.
		if _now - c.on[0].x > FRONT and rough > c.last_loud - 12.0:
			_give_way(id, c.on[0].x)
			c.on.remove_at(0)
		elif rough < c.last_loud + 3.0:
			return
	var late := minf(d / SOUND_SPEED, 0.6) if c.big and d > 25.0 else 0.0
	var stuff := ""
	var played := 0.0
	for l in c.layers:
		if power < l.from or power >= l.to or (l.chance < 1.0 and _luck.randf() > l.chance):
			continue
		var g := l.db + clampf(l.grow * log(power) / log(2.0), -18.0, 9.0) + _by_distance(l, d)
		if g < -60.0:
			continue
		var p := pow(power, -l.deep) * (1.0 + _luck.randf_range(-l.vary, l.vary))
		var file := l.s
		if file.contains("%s"):
			if stuff == "":
				stuff = _stuff(surface, where)
			file = file % stuff
		if l.wait + late > 0.012:
			_later.append({"t": _now + l.wait + late, "l": l, "f": file, "at": at if at is Node3D else where, "g": g, "p": p, "ear": at == null})
			played = maxf(played, 0.4 + l.wait + late)
		else:
			played = maxf(played, _shot(l, file, at if at is Node3D else where, g, p, at == null))
	if played > 0.0:
		c.last = _now
		c.last_loud = rough
		c.on.append(Vector2(_now, _now + minf(played, 1.2)))
		if c.duck < 0.0:
			_dip = minf(_dip, c.duck * clampf(0.5 + power * 0.5, 0.4, 1.6) * clampf(1.0 - d / 160.0, 0.2, 1.0))
		if c.daze > 0.0 and power > 0.7 and d < c.daze * minf(sqrt(power), 1.8):
			duck(0.75 * clampf(1.4 - d / (c.daze * minf(sqrt(power), 1.8)), 0.4, 1.0), 1.6)


## Something struck a surface: `Fx.hit` calls it.
func strike(at: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	cue(&"strike", at, power, surface)

func hit(at: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	cue(&"strike", at, power, surface)


## A loose thing landed or hit something: `Fx.thud` calls it, once for every contact if you like.
func thud(at: Vector3, kg: float, speed: float, surface: Variant = &"concrete") -> void:
	if silent or speed < 0.8 or kg <= 0.0 or not at.is_finite():
		return
	var energy := 0.5 * minf(kg, 60000.0) * speed * speed
	if energy > 6000.0:
		_add_roar(at, energy / 400000.0)
	# 10 J (a brick at 3 m/s) is a tick, a million (a slab off the roof) is a blow.
	var loud := clampf(-27.0 + 5.4 * (log(maxf(energy, 1.0)) / log(10.0) - 1.0), -34.0, 3.0)
	var far := at.distance_to(_at)
	var heard := loud - 20.0 * log(maxf(far / 9.0, 0.7)) / log(10.0)
	if heard > HUSH and _thuds.size() < 64:
		_thuds.append({"at": at, "kg": kg, "g": loud, "h": heard, "s": surface})


## Something that goes on, following a node. Ends by itself with the node. Never null.
func loop(id: StringName, node: Node3D = null, offset := Vector3.ZERO) -> Loop:
	var lp := Loop.new()
	var c: Cue = _cues.get(StringName(str(id) + "_on"), _cues.get(id))     # a name can happen and go on
	if c == null:
		_unknown(id)
		return lp
	lp.cue = c
	lp.node = node
	lp.placed = node != null
	lp.offset = offset
	if not silent:
		_loops.append(lp)
	return lp


## A sound by itself. Without a place it is heard in the suit; a node is followed.
func play(id: StringName, at: Variant = null, db := 0.0, pitch := 1.0) -> void:
	var c: Cue = _cues.get(id)
	if c == null:
		_unknown(id)
		return
	if silent:
		return
	var where := _place(at)
	var d := where.distance_to(_at) if at != null else 0.0
	for l in c.layers:
		if l.from > 1.0 or l.to <= 1.0:
			continue
		var file := l.s % _stuff(&"", where) if l.s.contains("%s") else l.s
		var g := l.db + db + (_by_distance(l, d) if at != null else (-80.0 if l.near > 0.0 else 0.0))
		if g < -60.0:
			continue
		if l.wait > 0.012:
			_later.append({"t": _now + l.wait, "l": l, "f": file, "at": at if at is Node3D else where, "g": g, "p": pitch, "ear": at == null})
		else:
			_shot(l, file, at if at is Node3D else where, g, pitch, at == null)
	if c.duck < 0.0:
		_dip = minf(_dip, c.duck)


## Menus and messages. The signals of the game are the music's own, on its beat, when there is music.
func ui(id: StringName) -> void:
	if silent:
		if not _cues.has(id):
			_unknown(id)
		return
	if music_box and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")):
		if FIGURES.has(id):
			music_box.call(&"sting", FIGURES[id])
		elif id in [&"win", &"lose"]:
			music(id)
			return
	play(id)


## &"title", &"calm", &"fight", &"boss", &"win", &"lose", &"off".
func music(mood: StringName) -> void:
	if music_box:
		music_box.call(&"mood", mood)


## Dull ears after something far too loud: 0..1, coming back over some seconds.
func duck(amount := 0.7, seconds := 1.5) -> void:
	if silent or amount < _stun * 0.9:
		return
	if amount > RING and _stun < 0.2 and _cues.has(&"ears_ring"):
		play(&"ears_ring", null, (amount - 1.0) * 14.0)
	_stun = clampf(amount, 0.0, 1.0)
	_stun_back = _stun / maxf(seconds, 0.1)


## Silence in the world at once (a restart, back to the title). Menus and music go on.
func hush() -> void:
	for v in _world + _ear:
		v.node.call(&"stop")
		v.ends = 0.0
		v.follow = null
	for lp in _loops:
		lp.stopping = true
		lp.smooth = 0.0
	_later.clear()
	_thuds.clear()
	_roar = 0.0


## True when there is a sound by this name.
func knows(id: StringName) -> bool:
	return _cues.has(id)


# ---------------------------------------------------------------- one sound

func _place(at: Variant) -> Vector3:
	if at is Vector3:
		return at if (at as Vector3).is_finite() else _at
	if at is Node3D and is_instance_valid(at) and (at as Node3D).is_inside_tree():
		return (at as Node3D).global_position
	return _at


func _by_distance(l: Layer, d: float) -> float:
	var g := 0.0
	if l.near > 0.0:
		g += linear_to_db(clampf((d - l.near) / (l.near * 0.8) + 0.02, 0.001, 1.0))
	if l.far < 9000.0 and d > l.far:
		g += linear_to_db(clampf(1.0 - (d - l.far) / (l.far * 0.7), 0.001, 1.0))
	return g


func _shot(l: Layer, file: String, at: Variant, g: float, p: float, in_ear := false) -> float:
	var s := _take(file)
	if s == null:
		return 0.0
	var where := _place(at)
	var d := where.distance_to(_at)
	var ear := in_ear or (l.ear and d < ARM)
	var reach := l.reach if not l.ear else 9.0
	var loud := g if ear else g - 20.0 * log(maxf(d / reach, 0.7)) / log(10.0)
	if loud < HUSH or loud < _loudest - 46.0:
		return 0.0
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_this_frame = 0
	if _this_frame >= PER_FRAME and loud < -14.0:
		return 0.0
	var v := _free_voice(_ear if ear else _world, loud)
	if v == null:
		return 0.0
	_this_frame += 1
	p = clampf(p, 0.1, 4.0)
	var length := s.get_length() / p
	v.loud = loud
	v.began = _now
	v.ends = _now + length
	v.pitch = p
	v.id = l.id
	v.leaving = false
	v.follow = at as Node3D if at is Node3D and not ear else null
	_loudest = maxf(_loudest, loud)
	var n := v.node
	n.set(&"stream", s)
	n.set(&"volume_db", minf(g, 10.0))
	n.set(&"pitch_scale", clampf(p * _slow, 0.05, 4.0))
	if ear:
		n.set(&"bus", l.bus if l.bus != &"Street" else &"Exo")
	else:
		var n3 := n as AudioStreamPlayer3D
		n3.bus = _way(where, d, loud, l.bus)
		n3.unit_size = reach
		n3.max_db = clampf(g + 3.0, -20.0, 6.0)
		n3.attenuation_filter_cutoff_hz = lerpf(3400.0, 5200.0, clampf(12.0 / reach, 0.0, 1.0))
		n3.position = where
	n.call(&"play")
	return length


## What stands between: behind a wall a sound comes dull, through its own bus.
func _way(where: Vector3, d: float, loud: float, bus: StringName) -> StringName:
	if d < 7.0 or loud < -30.0 or _cam == null or bus == &"Ambience":
		return bus
	var to := where + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(_at, to, Layers.WORLD)
	var h := _cam.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.position as Vector3).distance_to(to) < 3.0:
		return bus
	return &"Behind"


## The quietest voice gives way, but never to something quieter still.
func _free_voice(list: Array[Voice], loud: float) -> Voice:
	var worst: Voice = null
	var worst_loud := loud
	for v in list:
		if v.ends <= _now:
			return v
		var faded := v.loud - 34.0 * (_now - v.began) / maxf(v.ends - v.began, 0.05)
		if faded < worst_loud:
			worst_loud = faded
			worst = v
	return worst


## Another take than last time.
func _take(file: String) -> AudioStream:
	var takes: Array = _files.get(file, [])
	if takes.is_empty():
		_unknown(StringName(file))
		return null
	if takes.size() == 1:
		return takes[0]
	var i := _luck.randi() % takes.size()
	if i == int(_last_take.get(file, -1)):
		i = (i + 1 + _luck.randi() % (takes.size() - 1)) % takes.size()
	_last_take[file] = i
	return takes[i]


## What something is made of: a word stays that word; a body has it as `surface`, by itself or from its parents.
static func surface_of(what: Variant) -> StringName:
	if what is StringName or what is String:
		return StringName(what)
	if typeof(what) == TYPE_OBJECT and is_instance_valid(what) and what is Node:
		var n: Node = what
		if n.is_in_group(&"field"):
			return &"field"
		return Phys.surface(n)
	return &"concrete"


## The word in our file names for a surface. With none given, the ground under `where` is asked.
func _stuff(surface: Variant, where: Vector3) -> String:
	var s := &"" if surface == null else surface_of(surface)
	if s == &"" and _cam:
		var q := PhysicsRayQueryParameters3D.create(where + Vector3.UP * 0.5, where + Vector3.DOWN * 0.9, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS)
		var h := _cam.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			s = surface_of(h.collider)
	return SfxCues.STUFF.get(s, "concrete")


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if silent:
		return
	var real := clampf(dt / maxf(Engine.time_scale, 0.02), 0.0, 0.25)
	_now += real
	var scene := get_tree().current_scene
	if scene != _scene:
		if _scene != null or scene == null:
			hush()
		_scene = scene
	_find_ear(real)
	_run_dip(real)
	if get_tree().paused:
		return
	_loudest = maxf(_loudest - 26.0 * real, -80.0)
	_bend_time(real)
	_play_later()
	_play_thuds(real)
	_run_roar(real)
	_run_loops(real)
	_go_along()
	_let_go(real)
	_feel_room(real)
	_feel_heat(real)


func _find_ear(dt: float) -> void:
	_cam = get_viewport().get_camera_3d()
	if _cam == null:
		return
	var p := _cam.global_position
	var v := (p - _at) / maxf(dt, 0.001)
	_going = _going.lerp(v, minf(1.0, dt * 8.0)) if v.length() < 120.0 else Vector3.ZERO
	_at = p


## The voices of a cue that began at that moment fade out within a twentieth of a second.
func _give_way(id: StringName, began: float) -> void:
	for list in [_world, _ear]:
		for v: Voice in list:
			if v.id == id and absf(v.began - began) < 0.02 and v.ends > _now + 0.05:
				v.leaving = true
				v.ends = _now + 0.05
				v.loud = -80.0


func _let_go(dt: float) -> void:
	for list in [_world, _ear]:
		for v: Voice in list:
			if v.leaving:
				if v.ends <= _now:
					v.leaving = false
					v.node.call(&"stop")
				else:
					v.node.set(&"volume_db", float(v.node.get(&"volume_db")) - 900.0 * dt)


func _go_along() -> void:
	for v in _world:
		if v.follow and v.ends > _now:
			if is_instance_valid(v.follow) and v.follow.is_inside_tree():
				(v.node as AudioStreamPlayer3D).position = v.follow.global_position
			else:
				v.follow = null


func _play_later() -> void:
	if _later.is_empty():
		return
	var rest: Array[Dictionary] = []
	for e in _later:
		if e.t <= _now:
			var at: Variant = e.at
			if not (at is Object) or is_instance_valid(at):
				_shot(e.l, e.f, at, e.g, e.p, e.ear)
		else:
			rest.append(e)
	_later = rest


## The loudest few of a frame's contacts, by the size of the thing.
func _play_thuds(dt: float) -> void:
	_thud_room = minf(_thud_room + dt * 26.0, 7.0)
	if _thuds.is_empty():
		return
	_thuds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.h > b.h)
	for t: Dictionary in _thuds:
		if _thud_room < 1.0:
			break
		_thud_room -= 1.0
		var kg: float = t.kg
		var size := "l" if kg > 900.0 else ("m" if kg > 70.0 else "s")
		var usual := 2600.0 if size == "l" else (260.0 if size == "m" else 14.0)
		var c: Cue = _cues[StringName("thud_" + size)]
		var stuff := ""
		for l in c.layers:
			var file := l.s
			if file.contains("%s"):
				if stuff == "":
					stuff = _stuff(t.s, t.at)
				file = file % stuff
			var g: float = l.db + float(t.g) + _by_distance(l, (t.at as Vector3).distance_to(_at))
			_shot(l, file, t.at, minf(g, 6.0), _luck.randf_range(0.88, 1.13) * clampf(pow(kg / usual, -0.10), 0.72, 1.3))
	_thuds.clear()


## When very much breaks at once, single sounds turn into one roar that follows the middle of it.
func _add_roar(at: Vector3, amount: float) -> void:
	var w := amount / maxf(_roar + amount, 0.001)
	_roar_at = at if _roar < 0.05 else _roar_at.lerp(at, w)
	_roar = minf(_roar + amount, 60.0)


func _run_roar(dt: float) -> void:
	_roar *= exp(-dt / 0.75)
	if _roar > 0.8 and _roar_loop == null and _cues.has(&"roar"):
		_roar_loop = loop(&"roar")
		_roar_loop.placed = true
		_roar_loop.at = _roar_at
		_roar_loop.level = 0.0
	if _roar_loop:
		_roar_loop.at = _roar_loop.at.lerp(_roar_at, minf(1.0, dt * 6.0)) if _roar_loop.smooth > 0.02 else _roar_at
		_roar_loop.level = clampf(log(1.0 + _roar) / log(2.0) / 5.0, 0.0, 1.0)
		if _roar < 0.05:
			_roar_loop.stop()
			_roar_loop = null


func _run_loops(dt: float) -> void:
	var gone := false
	for lp in _loops:
		if lp.node != null or lp.placed and lp != _roar_loop and lp.was != Vector3.INF:
			if is_instance_valid(lp.node):
				if lp.node.is_inside_tree():
					lp.at = lp.node.global_transform * lp.offset
			else:
				lp.stopping = true
				lp.node = null
		var want := 0.0 if lp.stopping else clampf(lp.level, 0.0, 1.3)
		var k := lp.cue.rise if want > lp.smooth else lp.cue.fall
		lp.smooth = lerpf(lp.smooth, want, 1.0 - exp(-dt / maxf(k, 0.005)))
		_run_loop(lp, dt)
		if lp.stopping and lp.smooth < 0.012:
			for v in lp.voices:
				if v:
					_give_back(v)
			lp.voices.clear()
			lp.gone = true
			gone = true
	if gone:
		_loops = _loops.filter(func(l: Loop) -> bool: return not l.gone)


func _run_loop(lp: Loop, dt: float) -> void:
	var c := lp.cue
	if lp.voices.size() != c.layers.size():
		lp.voices.resize(c.layers.size())
	var d := lp.at.distance_to(_at)
	for i in c.layers.size():
		var l := c.layers[i]
		var part := clampf((lp.smooth - l.lo) / maxf(l.hi - l.lo, 0.01), 0.0, 1.3)
		var g := l.db + lerpf(l.q, 0.0, sqrt(part)) if part > 0.003 else -80.0
		if lp.stopping:
			g += linear_to_db(clampf(lp.smooth * 3.0, 0.0001, 1.0))
		if l.indoors != 0.0:
			g += linear_to_db(clampf(room if l.indoors > 0.0 else 1.0 - room, 0.0001, 1.0))
		var ear := not lp.placed or l.ear and d < ARM * 1.5 or l.bus == &"Ambience" and l.ear
		if not ear:
			g += _by_distance(l, d)
		var loud := g if ear else g - 20.0 * log(maxf(d / l.reach, 0.7)) / log(10.0)
		var v := lp.voices[i]
		if loud < HUSH - 4.0 or v and (v.node is AudioStreamPlayer3D) == ear:
			if v:
				_give_back(v)
				lp.voices[i] = null
			if loud < HUSH - 4.0:
				continue
			v = null
		if v == null:
			v = _borrow(loud, not ear)
			if v == null:
				continue
			var s := _take(l.s)
			if s == null:
				_give_back(v)
				continue
			lp.voices[i] = v
			var n0 := v.node
			n0.set(&"stream", s)
			n0.set(&"bus", l.bus)
			n0.set(&"volume_db", -60.0)
			if not ear:
				var n3 := n0 as AudioStreamPlayer3D
				n3.unit_size = l.reach
				n3.attenuation_filter_cutoff_hz = 4200.0
				n3.position = lp.at
			n0.call(&"play", _luck.randf() * s.get_length())
		v.loud = loud
		var pitch := lerpf(l.p0, l.p1, part) * lp.pitch
		if not ear:
			var p3 := v.node as AudioStreamPlayer3D
			p3.position = lp.at
			p3.max_db = clampf(g + 3.0, -40.0, 6.0)
			if i == 0:
				_doppler(lp, dt)
			pitch *= lp.bend
		v.node.set(&"volume_db", minf(g, 10.0))
		v.node.set(&"pitch_scale", clampf(pitch * _slow, 0.05, 6.0))
	lp.was = lp.at


## A thing that comes closer sounds higher.
func _doppler(lp: Loop, dt: float) -> void:
	var to := _at - lp.at
	var d := to.length()
	var v := (lp.at - lp.was) / maxf(dt * Engine.time_scale, 0.0005) if lp.was != Vector3.INF else Vector3.ZERO
	if d < 0.5 or v.length() > 140.0:
		return
	var closing := clampf((v - _going).dot(to / d), -90.0, 90.0)
	lp.bend = lerpf(lp.bend, clampf(SOUND_SPEED / (SOUND_SPEED - closing), 0.75, 1.36), 1.0 - exp(-dt / 0.08))


func _borrow(loud: float, in_world: bool) -> Voice:
	for i in _spare.size():
		if (_spare[i].node is AudioStreamPlayer3D) == in_world:
			return _spare.pop_at(i)
	var used := _spare.size()
	var worst: Loop = null
	var worst_i := 0
	var worst_loud := loud - 3.0
	for lp in _loops:
		for i in lp.voices.size():
			var v := lp.voices[i]
			if v:
				used += 1
				if v.loud < worst_loud and (v.node is AudioStreamPlayer3D) == in_world:
					worst = lp
					worst_i = i
					worst_loud = v.loud
	if used < LOOPS + 6:
		return _voice(in_world)
	if worst:
		var v := worst.voices[worst_i]
		worst.voices[worst_i] = null
		v.node.call(&"stop")
		return v
	return null


func _give_back(v: Voice) -> void:
	v.node.call(&"stop")
	v.loud = -80.0
	_spare.append(v)


func _voice(in_world: bool) -> Voice:
	var v := Voice.new()
	if in_world:
		var n := AudioStreamPlayer3D.new()
		n.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		n.attenuation_filter_db = -24.0
		n.area_mask = 0
		n.max_distance = 0.0
		n.panning_strength = 1.1
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		v.node = n
	else:
		v.node = AudioStreamPlayer.new()
	v.node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(v.node)
	return v


# ---------------------------------------------------------------- the place, the fight, time

## Five short rays: what is overhead and how far the walls are. In a building's own area that counts in full.
func _feel_room(dt: float) -> void:
	_sense -= dt
	if _sense <= 0.0 and _cam:
		_sense = 0.22
		var space := _cam.get_world_3d().direct_space_state
		var shut := 0.0
		for dir: Vector3 in [Vector3.UP, Vector3(0.7, 0.35, 0.0), Vector3(-0.7, 0.35, 0.0), Vector3(0.0, 0.35, 0.7), Vector3(0.0, 0.35, -0.7)]:
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(_at, _at + dir.normalized() * 24.0, Layers.WORLD))
			if not h.is_empty():
				var near := 1.0 - clampf(_at.distance_to(h.position) / 24.0, 0.0, 1.0)
				shut += (0.55 if dir == Vector3.UP else 0.1125) * (0.4 + 0.6 * near)
		_shut = clampf((shut - 0.28) / 0.45, 0.0, 1.0)
		var areas := get_tree().get_nodes_in_group(&"inside")
		if not areas.is_empty() and not areas.any(func(a: Node) -> bool: return _holds(a, _at)):
			_shut *= 0.55
	room = lerpf(room, maxf(_shut, inside), 1.0 - exp(-dt / 0.35))
	if _fx.is_empty():
		return
	(_fx.slap as AudioEffectDelay).tap1_level_db = lerpf(-15.0, -50.0, room)
	(_fx.slap as AudioEffectDelay).tap2_level_db = lerpf(-19.5, -50.0, room)
	(_fx.open as AudioEffectReverb).wet = lerpf(0.06, 0.0, room)
	(_fx.room as AudioEffectReverb).wet = lerpf(0.0, 0.24, room)
	(_fx.own as AudioEffectReverb).wet = lerpf(0.02, 0.12, room)


func _holds(area: Node, at: Vector3) -> bool:
	for c in area.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var p: Vector3 = (c as CollisionShape3D).global_transform.affine_inverse() * at
			var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
			if absf(p.x) < h.x and absf(p.y) < h.y and absf(p.z) < h.z:
				return true
	return false


## Robots that are close, blows that land and a hull that goes: that is a fight.
func _feel_heat(dt: float) -> void:
	_stir = minf(_stir, 14.0) * exp(-dt / 5.0)
	var foes := 0.0
	var me := Game.exo
	if is_instance_valid(me) and me.is_inside_tree():
		for r in get_tree().get_nodes_in_group(&"robots"):
			if r is Node3D and is_instance_valid(r) and r.get(&"dead") != true:
				var d := (r as Node3D).global_position.distance_to(me.global_position)
				foes += clampf(1.3 - d / 90.0, 0.0, 1.0) * (0.32 if r.get(&"alert") != false else 0.04)
	var hull := 1.0
	if is_instance_valid(me) and me.get(&"hull") != null:
		hull = clampf(float(me.get(&"hull")) / 100.0, 0.0, 1.0)
	var want := clampf(minf(foes, 0.6) + _stir * 0.06 + (0.22 * (1.0 - hull) if foes > 0.0 else 0.0), 0.0, 1.0)
	want = maxf(want, heat)
	fierce = lerpf(fierce, want, 1.0 - exp(-dt / (1.6 if want > fierce else 7.0)))


## In slow motion every sound of the world sinks; a hitstop is too short to hear. The music keeps its beat.
func _bend_time(dt: float) -> void:
	var t := clampf(Engine.time_scale, 0.45, 1.0)
	var was := _slow
	_slow = lerpf(_slow, lerpf(1.0, t, 0.85), 1.0 - exp(-dt / (0.22 if t < _slow else 0.10)))
	if absf(_slow - 1.0) < 0.004:
		_slow = 1.0
	if _slow != was:
		for v in _world + _ear:
			if v.ends > _now:
				v.node.set(&"pitch_scale", clampf(v.pitch * _slow, 0.05, 4.0))
	_stun = maxf(_stun - dt * _stun_back, 0.0)
	var shut := maxf(_stun, (1.0 - _slow) * 1.1)
	var bus := AudioServer.get_bus_index(&"World")
	if bus >= 0 and _fx.has("ears"):
		AudioServer.set_bus_effect_enabled(bus, 0, shut > 0.02)
		(_fx.ears as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(0.03, clampf(shut, 0.0, 1.0))


## The music and the city's air bow to a big blow.
func _run_dip(dt: float) -> void:
	_dip = minf(_dip + dt * 9.0, 0.0)
	var loud := clampf((_loudest + 6.0) / 12.0, 0.0, 1.0) * -2.5
	var g := maxf(_dip + loud, -12.0)
	_set_db(&"Music", _vol(&"volume_music") + g * 0.8 - _stun * 6.0)
	_set_db(&"Ambience", g)


# ---------------------------------------------------------------- setting up

func _bus(what: StringName, into: StringName) -> int:
	var i := AudioServer.get_bus_index(what)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, what)
	AudioServer.set_bus_send(i, into)
	return i


## Master < Music, UI, World. World < Street (an echo off the fronts, and the room you stand in), Exo (close and dry),
## Ambience. Street < Robots, and Behind for what a wall keeps off.
func _make_buses() -> void:
	_bus(&"Music", &"Master")
	_bus(&"UI", &"Master")
	var world := _bus(&"World", &"Master")
	var street := _bus(&"Street", &"World")
	var exo := _bus(&"Exo", &"World")
	_bus(&"Robots", &"Street")
	var behind := _bus(&"Behind", &"Street")
	_bus(&"Ambience", &"World")
	if AudioServer.get_bus_effect_count(world) > 0:
		return
	var guard := AudioEffectHardLimiter.new()
	guard.ceiling_db = -0.6
	guard.release = 0.12
	AudioServer.add_bus_effect(0, guard)

	var ears := AudioEffectLowPassFilter.new()
	ears.cutoff_hz = 20000.0
	ears.resonance = 0.4
	AudioServer.add_bus_effect(world, ears)
	AudioServer.set_bus_effect_enabled(world, 0, false)
	var glue := AudioEffectCompressor.new()   # keeps ten things at once from tearing
	glue.threshold = -7.0
	glue.ratio = 2.5
	glue.attack_us = 8000.0
	glue.release_ms = 160.0
	AudioServer.add_bus_effect(world, glue)

	var slap := AudioEffectDelay.new()
	slap.dry = 1.0
	slap.tap1_active = true
	slap.tap1_delay_ms = 118.0
	slap.tap1_level_db = -15.0
	slap.tap1_pan = -0.5
	slap.tap2_active = true
	slap.tap2_delay_ms = 243.0
	slap.tap2_level_db = -19.5
	slap.tap2_pan = 0.55
	slap.feedback_active = false
	AudioServer.add_bus_effect(street, slap)
	var open := AudioEffectReverb.new()
	open.predelay_msec = 70.0
	open.room_size = 0.86
	open.damping = 0.8
	open.spread = 1.0
	open.hipass = 0.12
	open.dry = 1.0
	open.wet = 0.06
	AudioServer.add_bus_effect(street, open)
	var in_room := AudioEffectReverb.new()
	in_room.predelay_msec = 14.0
	in_room.room_size = 0.55
	in_room.damping = 0.38
	in_room.spread = 0.9
	in_room.dry = 1.0
	in_room.wet = 0.0
	AudioServer.add_bus_effect(street, in_room)

	var own := AudioEffectReverb.new()
	own.predelay_msec = 20.0
	own.room_size = 0.4
	own.damping = 0.5
	own.hipass = 0.05
	own.dry = 1.0
	own.wet = 0.02
	AudioServer.add_bus_effect(exo, own)

	var wall := AudioEffectLowPassFilter.new()
	wall.cutoff_hz = 1100.0
	wall.resonance = 0.35
	AudioServer.add_bus_effect(behind, wall)
	AudioServer.set_bus_volume_db(behind, -2.0)
	_fx = {ears = ears, slap = slap, open = open, room = in_room, own = own}


func _vol(id: StringName) -> float:
	var v: Variant = Settings.get_value(id)
	return linear_to_db(clampf(pow(float(v) if v != null else 1.0, 1.6), 0.0001, 1.0))


func _set_db(bus: StringName, db: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, db)


func _read_volumes() -> void:
	for pair: Array in [[&"volume_all", &"Master"], [&"volume_world", &"World"], [&"volume_music", &"Music"], [&"volume_ui", &"UI"]]:
		_set_db(pair[1], _vol(pair[0]))
		AudioServer.set_bus_mute(AudioServer.get_bus_index(pair[1]), float(Settings.get_value(pair[0])) <= 0.001)


## Only what a table names is loaded, all of it now: nothing is read from the disk in play.
func _load_files() -> void:
	for file: String in wanted():
		var info: Array = SfxBank.FILES.get(StringName(file), [])
		var takes: Array[AudioStream] = []
		if not info.is_empty():
			for i in int(info[0]):
				var path := "res://audio/sounds/%s%s.res" % [file, "_%d" % (i + 1) if int(info[0]) > 1 else ""]
				var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
				if s:
					takes.append(s)
		_files[file] = takes


## Every file group the tables name, surfaces written out.
func wanted() -> Array[String]:
	var out := {}
	for id: StringName in _cues:
		for l: Layer in (_cues[id] as Cue).layers:
			if l.s.contains("%s"):
				for stuff: String in SfxCues.STUFF.values():
					out[l.s % stuff] = true
			else:
				out[l.s] = true
	var list: Array[String] = []
	list.assign(out.keys())
	return list


func _read_cues() -> void:
	for table: Dictionary in SfxCues.tables():
		for id: StringName in table:
			var row: Dictionary = table[id]
			var c := Cue.new()
			c.id = id
			for key: String in row:
				if key != "layers":
					c.set(key, row[key])
			for r: Dictionary in row.layers:
				var l := Layer.new()
				l.id = id
				for key: String in r:
					l.set(key, r[key])
				c.layers.append(l)
			_cues[id] = c


func _unknown(id: StringName) -> void:
	if not _told.has(id):
		_told[id] = true
		print("Sfx: no sound called '%s' yet" % id)
