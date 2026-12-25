extends Node
## The music. All pieces share one tempo (104.17 beats a minute) and one bar line, so any of them can take over from any other
## on the bar: the new one starts silently in its own last bar, which is a drum fill, and lands on its first bar when the old
## one's bar ends. The fight, the Landlord and the calm are several layers that come in with `heat`.
##
## Use: add this node once (the Sfx autoload does), then
##   set_mood(&"title" | &"calm" | &"fight" | &"boss" | &"win" | &"lose" | &"off")
##   heat = 0..1                 how fierce it is; if nobody sets it, the layers come and go by themselves
##   sting(&"task_new" | &"task_done" | &"wave_start" | &"boss_start")
##   dip(8.0, 1.2)               make room for a big blast: down 8 dB at once, back over 1.2 s

signal ended(mood: StringName)      ## win or lose has played to its end

const DIR := "res://audio/music/"
const BUS := &"Music"
const BPM := 48000.0 * 60.0 / (6912.0 * 4.0)
const BEAT := 6912.0 * 4.0 / 48000.0
const BAR := BEAT * 4.0
const SILENT := -60.0
## Endings and signals begin with this much silence, so they can be started early and land exactly on the beat.
const LEAD := 13824.0 / 48000.0

## Layers of each mood: file, heat where it starts to come in, heat where it is full, loudness before it starts (dB).
const MOODS := {
	&"title": [["title", 0.0, 0.0, 0.0]],
	&"calm": [["calm_pad", 0.0, 0.0, 0.0], ["calm_walk", 0.12, 0.45, SILENT]],
	&"fight": [["fight_bass", 0.0, 0.0, 0.0], ["fight_drums", 0.0, 0.25, -14.0], ["fight_metal", 0.28, 0.5, SILENT], ["fight_brass", 0.55, 0.78, SILENT]],
	&"boss": [["boss_steps", 0.0, 0.0, 0.0], ["boss_low", 0.0, 0.15, -8.0], ["boss_metal", 0.25, 0.5, SILENT], ["boss_brass", 0.5, 0.72, SILENT]],
}
const ONCE := [&"win", &"lose"]
const STINGS := [&"task_new", &"task_done", &"wave_start", &"boss_start"]
## What the layers do while nobody sets `heat`: one value for every eight bars, round and round.
const OWN_HEAT := {&"calm": [0.0, 0.3, 0.5, 0.2], &"fight": [0.5, 0.85, 0.65, 1.0], &"boss": [0.45, 0.8, 0.6, 1.0]}
## The calm stops now and then and leaves the city to itself, so a long free play does not wear it out.
const CALM_BARS := 64.0
const CALM_REST := 45.0

var heat := 0.0:
	set(v):
		heat = clampf(v, 0.0, 1.0)
		_told = true
var mood: StringName = &"off"
## How far the World bus pushes the music down by itself when something big is going off (dB, 0 = never).
var room_for_blasts := 5.0
## 0..1: heard through a wall. Goes to 1 by itself while the game is paused.
var muffled := 0.0

class Voice:
	var mood: StringName
	var player: AudioStreamPlayer
	var sync: AudioStreamSynchronized      # null for a single file
	var layers: Array
	var level := 0.0                       # linear, faded towards `want`
	var want := 1.0
	var speed := 1.0                       # how much of the level a second
	var length := 0.0
	var bars := 0.0                        # played so far
	var leaving := false
	var lands_in := 0.0                    # seconds until its first bar
	var out_fade := 1.0
	var warmth := []                       # the layers' own loudness now, linear

var _voices: Array[Voice] = []
var _streams := {}
var _stings: Array[AudioStreamPlayer] = []
var _wall := AudioEffectLowPassFilter.new()
var _wall_now := 0.0
var _rest := 0.0
var _told := false
var _warm := 0.0
var _dip := 0.0
var _dip_back := 1.0
var _world := -1
var _ticks := 0
var _stung := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var bus := AudioServer.get_bus_index(BUS)
	for i in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, i)
		if e is AudioEffectCompressor and (e as AudioEffectCompressor).sidechain != &"":
			room_for_blasts = 0.0           # Sfx already makes the music bow to the world
	_wall.cutoff_hz = 20000.0
	_wall.resonance = 0.4
	AudioServer.add_bus_effect(bus, _wall)
	AudioServer.set_bus_effect_enabled(bus, AudioServer.get_bus_effect_count(bus) - 1, false)
	for m in MOODS:
		for l in MOODS[m]:
			_stream(l[0], true)
	for s in ONCE + STINGS:
		_stream(s, false)
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_stings.append(p)
	# The settings screen and Sfx move the Music bus themselves; without them this node reads `volume_music`.
	var settings := get_node_or_null("/root/Settings")
	if settings and not settings.has_method("bus_db") and not get_parent().has_method("_read_volumes"):
		_volume(settings.get_value(&"volume_music"))
		settings.changed.connect(func(n: StringName, v: Variant) -> void:
			if n == &"volume_music":
				_volume(v))

func _volume(v: Variant) -> void:
	if v == null:
		return
	var i := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(float(v), 1.6), 0.0001)))
	AudioServer.set_bus_mute(i, float(v) <= 0.001)

func _stream(file: StringName, looped: bool) -> AudioStream:
	if _streams.has(file):
		return _streams[file]
	var path := DIR + file + ".ogg"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s == null:
		push_warning("music: %s is missing" % path)
	elif s is AudioStreamOggVorbis:
		s.loop = looped
		s.loop_offset = 0.0
	_streams[file] = s
	return s

# ---------------------------------------------------------------- moods

func set_mood(new_mood: StringName) -> void:
	if new_mood == mood:
		return
	var known := MOODS.has(new_mood) or new_mood in ONCE or new_mood == &"off"
	if not known:
		push_warning("music: no mood called %s" % new_mood)
		return
	mood = new_mood
	_rest = 0.0
	var now := _current()
	if new_mood == &"off":
		_leave_all(1.6)
		return
	if new_mood in ONCE:                    # an ending lands on the next half beat and cuts the music there
		var e := _make(new_mood)
		e.level = 1.0
		e.player.volume_db = 0.0
		var wait := _land(e.player, BEAT * 0.5)
		for o in _voices:
			if o != e:
				_leave(o, wait + 0.1)
		return
	var hard: bool = new_mood in [&"fight", &"boss"]
	if now == null:
		_leave_all(0.4 if hard else 2.5)
		var first := _make(new_mood)
		first.speed = 1.0 / (0.05 if hard else 1.5)
		first.player.play()
		return
	# The bar line is shared: read where the old piece is and start the new one at the same place in its last bar.
	var v := _make(new_mood)
	AudioServer.lock()
	var left := BAR - fmod(now.player.get_playback_position(), BAR)
	if left < BAR * (0.45 if hard else 0.25):
		left += BAR
	v.player.play(v.length - left)
	AudioServer.unlock()
	v.lands_in = left
	v.speed = 1.0 / maxf(left * (0.5 if hard else 1.0), 0.05)
	now.leaving = true
	now.lands_in = left
	now.want = minf(now.level, 0.55)
	now.speed = 0.45 / left
	now.out_fade = 0.25 if hard else BAR * 1.5
	while _voices.size() > 4:               # somebody cannot make up their mind
		_drop(_voices[0])

## Starts a short piece so that its first hit falls on the next line of the grid, or at once when nothing plays.
## Gives back how long that is.
func _land(p: AudioStreamPlayer, grid: float) -> float:
	var now := _current()
	AudioServer.lock()
	var wait := grid - fmod(now.player.get_playback_position(), grid) if now else 0.0
	p.play(LEAD - wait)
	AudioServer.unlock()
	return wait

func _current() -> Voice:
	for i in range(_voices.size() - 1, -1, -1):
		var v := _voices[i]
		if not v.leaving and v.player.playing and MOODS.has(v.mood):
			return v
	return null

func _length(m: StringName) -> float:
	var s := _stream(MOODS[m][0][0], true)
	return s.get_length() if s else BAR * 32.0

func _make(m: StringName) -> Voice:
	var v := Voice.new()
	v.mood = m
	v.player = AudioStreamPlayer.new()
	v.player.bus = BUS
	add_child(v.player)
	if MOODS.has(m):
		v.layers = MOODS[m]
		v.length = _length(m)
		var sync := AudioStreamSynchronized.new()
		sync.stream_count = v.layers.size()
		for i in v.layers.size():
			sync.set_sync_stream(i, _stream(v.layers[i][0], true))
			var w := _layer_level(v.layers[i], _goal(m, 0.0))
			v.warmth.append(w)
			sync.set_sync_stream_volume(i, linear_to_db(maxf(w, 0.0001)))
		v.sync = sync
		v.player.stream = sync
	else:
		v.player.stream = _stream(m, false)
		v.player.finished.connect(_over.bind(v))
	v.player.volume_db = SILENT
	_voices.append(v)
	return v

func _over(v: Voice) -> void:
	_drop(v)
	ended.emit(v.mood)
	if mood == v.mood:                      # nobody chose what comes next: let the evening come back in softly
		mood = &"calm"
		_come_back()

func _come_back() -> void:
	var c := _make(mood)
	c.speed = 0.2
	c.player.play()

func _leave_all(seconds: float) -> void:
	for v in _voices:
		_leave(v, seconds)

func _leave(v: Voice, seconds: float) -> void:
	v.leaving = true
	v.lands_in = 0.0
	v.want = 0.0
	v.speed = 1.0 / seconds

func _drop(v: Voice) -> void:
	_voices.erase(v)
	v.player.stop()
	v.player.queue_free()

# ---------------------------------------------------------------- layers

func _goal(m: StringName, bars: float) -> float:
	if not OWN_HEAT.has(m):
		return heat
	var plan: Array = OWN_HEAT[m]
	var own: float = plan[int(bars / 8.0) % plan.size()]
	if m == &"calm":                        # exploring: the walk comes and goes by itself, heat only pushes it up
		return maxf(own, heat)
	return heat if _told else own

func _layer_level(layer: Array, h: float) -> float:
	if layer[1] == layer[2] and layer[3] == 0.0:
		return 1.0
	var low := db_to_linear(layer[3]) if layer[3] > SILENT else 0.0
	return lerpf(low, 1.0, smoothstep(layer[1], layer[2], h))

func _process(dt: float) -> void:
	var ticks := Time.get_ticks_usec()
	# Slow motion slows the game but not the music, so count real time.
	dt = dt / Engine.time_scale if Engine.time_scale > 0.001 else (ticks - _ticks) * 1e-6
	_ticks = ticks
	_room(dt)
	_through_the_wall(dt)
	_breathe(dt)
	var i := 0
	while i < _voices.size():
		var v := _voices[i]
		if v.lands_in > 0.0:
			v.lands_in -= dt
			if v.lands_in <= 0.0 and v.leaving:
				v.want = 0.0
				v.speed = 1.0 / v.out_fade
		v.level = move_toward(v.level, v.want, v.speed * dt)
		if v.leaving and v.level <= 0.0 and v.want <= 0.0:
			_drop(v)
			continue
		v.player.volume_db = maxf(linear_to_db(maxf(v.level, 0.0001) ** 1.4) - _dip, SILENT * 1.5)
		v.bars += dt / BAR
		if v.sync:
			var g := _goal(v.mood, v.bars)
			for k in v.layers.size():
				var w := _layer_level(v.layers[k], g)
				# up within a bar, down over two: a layer never flickers
				v.warmth[k] = move_toward(v.warmth[k], w, dt / (BAR * (0.9 if w > v.warmth[k] else 2.0)))
				v.sync.set_sync_stream_volume(k, linear_to_db(maxf(v.warmth[k], 0.0001)))
		i += 1

func _breathe(dt: float) -> void:
	if mood != &"calm":
		return
	if _rest > 0.0:
		_rest -= dt
		if _rest <= 0.0 or (_told and heat > 0.4):
			_rest = 0.0
			_come_back()
		return
	var now := _current()
	if now and now.bars > CALM_BARS and not (_told and heat > 0.4):
		_leave_all(BAR * 4.0)
		_rest = CALM_REST

func _through_the_wall(dt: float) -> void:
	var want := maxf(clampf(muffled, 0.0, 1.0), 1.0 if get_tree().paused else 0.0)
	if is_equal_approx(want, _wall_now):
		return
	_wall_now = move_toward(_wall_now, want, dt * 3.0)
	_wall.cutoff_hz = 20000.0 * pow(650.0 / 20000.0, _wall_now)
	var bus := AudioServer.get_bus_index(BUS)
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == _wall:
			AudioServer.set_bus_effect_enabled(bus, i, _wall_now > 0.001)

# ---------------------------------------------------------------- short signals, and making room

func sting(which: StringName) -> void:
	if not which in STINGS or _ticks - _stung.get(which, -1000000) < 300000:      # twice at once is once
		return
	_stung[which] = _ticks
	var s := _stream(which, false)
	if s == null:
		return
	var p := _stings[0]
	for q in _stings:
		if not q.playing:
			p = q
			break
	p.stream = s
	p.volume_db = 0.0
	_land(p, BEAT * 0.25)                   # on the next sixteenth: at most 0.14 s
	dip(12.0 if which == &"boss_start" else 6.0, (s.get_length() - LEAD) * 0.75)

func dip(amount_db: float, seconds: float) -> void:
	if amount_db >= _dip:
		_dip = amount_db
		_dip_back = amount_db / maxf(seconds, 0.05)

func _room(dt: float) -> void:
	_dip = move_toward(_dip, 0.0, _dip_back * dt)
	if room_for_blasts <= 0.0:
		return
	if _world < 0 or _world >= AudioServer.bus_count or AudioServer.get_bus_name(_world) != "World":
		_world = AudioServer.get_bus_index(&"World")
		if _world < 0:
			return
	var loud := maxf(AudioServer.get_bus_peak_volume_left_db(_world, 0), AudioServer.get_bus_peak_volume_right_db(_world, 0))
	var push := clampf((loud + 14.0) / 12.0, 0.0, 1.0) * room_for_blasts
	if push > _dip:
		_dip = push
		_dip_back = maxf(push / 0.9, 1.0)
