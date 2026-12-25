class_name SfxMusic
extends Node
## The music: the owner's pick. A piece is made of parts that run side by side (audio/make_music/music.py writes them): the fiercer
## the fight, the more parts are let in, always on a bar line; when it calms down they leave one by one.
##
## Calm and the fight have the same tempo and key: one gives way to the other on a bar line, and the new one
## starts with one of its own sections, another each time. Whether it sounds like a fight is decided here.
## The game only names the mood; how fierce it is comes from the parent's `fierce` (0..1).

const FOLDER := "res://audio/music/"
const LEAD := 0.07                ## A part is faded in this long before its bar line, so its first note is whole.
const IN: Array[float] = [0.20, 0.42, 0.66]    ## How fierce it must be for drums, strings, brass to come in ...
const OUT: Array[float] = [0.10, 0.28, 0.48]   ## ... and how calm for them to go again.
const BOSS_IN: Array[float] = [0.10, 0.34, 0.58]
const BOSS_OUT: Array[float] = [0.04, 0.20, 0.40]
const STAY: Array[float] = [4.0, 4.0, 2.0]   ## Bars a part takes to fade away.
const QUIET := 20.0               ## Seconds without danger until a fight sounds like calm.
const TROUBLE := 0.30             ## So fierce, and calm turns into a fight although nobody said so.
const BOSS_COMES := 6.0           ## The figure for the Landlord is two bars long; then its piece begins.
const BEFORE := 2.0               ## A piece that is faded in starts so long before its first note at most.
const WIN_COMES := 2.4            ## Let it fall first.

## starts: the bars (from 0) a piece may begin with, taken in turn.
const PIECES := {
	&"title": {"parts": ["title"], "bar": 4.0},
	&"calm": {"parts": ["calm"], "bar": 2.25, "starts": [0, 16, 8]},
	&"battle": {"parts": ["fight_1", "fight_2", "fight_3", "fight_4"], "bar": 2.25, "starts": [0, 8, 24]},
	&"boss": {"parts": ["boss_1", "boss_2", "boss_3", "boss_4"], "bar": 3.0},
	&"win": {"parts": ["win"], "bar": 3.0, "once": true},
}
## file, dB, how far the music steps back (dB) and for how long; hit: where its first blow is, so it falls on the beat.
const STINGS := {
	&"wave": {"file": "sting_wave", "db": 0.0, "duck": -9.0, "hold": 2.3, "hit": 1.155},
	&"task": {"file": "sting_task", "db": 0.0, "duck": -5.0, "hold": 1.2, "hit": 0.03},
	&"boss": {"file": "sting_boss", "db": 0.0, "duck": -30.0, "hold": 5.5, "hit": -1.0},
	&"lose": {"file": "lose", "db": 0.0, "duck": -16.0, "hold": 4.5, "hit": -1.0},
}

## What the game asked for last.
var asked := &"off"
## 0..1; read from the parent when it has it.
var fierce := 0.0
## True while it sounds, or is about to sound, like a fight.
var fighting := false
## Tests move the clock themselves and hear nothing.
var by_hand := false

var _pieces := {}
var _stings := {}
var _next := &""
var _wait := 0.0
var _next_in := 0.05
var _quiet := 0.0
var _low := 0.0                   # the least danger since it became calm
var _duck := 0.0                  # dB now
var _duck_to := 0.0
var _duck_t := 0.0
var _late := {}                   # sting -> seconds until it starts
var _since := {}                  # sting -> seconds since it started
var _dull := 0.0
var _after := 0.0
var _filter: AudioEffectLowPassFilter
var _bus := -1


class Part:
	var name := ""
	var player: AudioStreamPlayer
	var now := 0.0
	var aim := 0.0
	var pace := 1.0
	var since := 99.0


class Piece:
	var id: StringName
	var parts: Array[Part] = []
	var bar := 2.0
	var long := 0.0
	var once := false
	var on := false
	var now := 0.0
	var aim := 0.0
	var pace := 1.0
	var t := 0.0
	var count := 0                ## Bar lines since it began.
	var line := false             ## A bar line comes within LEAD seconds: the moment to change something.
	var starts: Array = [0]
	var turn := 0
	var _k := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: StringName in PIECES:
		var row: Dictionary = PIECES[id]
		var p := Piece.new()
		p.id = id
		p.bar = row.bar
		p.once = row.get("once", false)
		p.starts = row.get("starts", [0])
		for file: String in row.parts:
			var part := Part.new()
			part.name = file
			part.player = _player(file, not p.once)
			if part.player.stream:
				p.long = maxf(p.long, part.player.stream.get_length())
			p.parts.append(part)
		if p.long == 0.0:
			p.long = p.bar * 8.0
		_pieces[id] = p
	for id: StringName in STINGS:
		_stings[id] = _player(STINGS[id].file, false)
	_bus = AudioServer.get_bus_index(&"Music")
	if _bus >= 0:
		_filter = AudioEffectLowPassFilter.new()
		_filter.cutoff_hz = 20000.0
		_filter.resonance = 0.3
		AudioServer.add_bus_effect(_bus, _filter, 0)
		AudioServer.set_bus_effect_enabled(_bus, 0, false)
	if asked != &"off":
		var early := asked
		asked = &"off"
		mood(early)


func _player(file: String, round_and_round: bool) -> AudioStreamPlayer:
	var n := AudioStreamPlayer.new()
	n.name = file
	n.bus = &"Music"
	n.volume_db = -80.0
	var path := FOLDER + file + ".ogg"
	if ResourceLoader.exists(path):
		var s := load(path) as AudioStreamOggVorbis
		if s:
			s.loop = round_and_round
			n.stream = s
	add_child(n)
	return n


# ---------------------------------------------------------------- what to call

## &"title", &"calm", &"fight", &"boss", &"win", &"lose", &"off".
func mood(m: StringName) -> void:
	if m == asked and m != &"lose" and (m != &"fight" or fighting):
		return                        # The next wave wakes a fight that had fallen quiet.
	asked = m
	if _pieces.is_empty():
		return                        # Asked before it is ready: _ready begins it.
	_after = 0.0
	match m:
		&"title":
			_change(&"title", 0.3, 2.0, 2.0)
		&"calm", &"fight":
			_quiet = 0.0
			_low = fierce
			fighting = m == &"fight"
			var here := _running()
			if here and (here.id == &"calm" or here.id == &"battle"):
				_next = &""              # The next bar line decides (_fight_or_not).
				_wait = -9.0
			else:
				_change(&"battle" if fighting else &"calm", 0.0 if fighting else 0.5, 1.6, 0.05 if fighting else 2.0)
		&"boss":
			sting(&"boss")
			_change(&"boss", BOSS_COMES, 0.35, 0.02)
		&"win":
			_change(&"win", WIN_COMES, 0.9, 0.02)
		&"lose":
			_change(&"", 0.0, 1.2, 1.0)
			sting(&"lose")
		_:
			_change(&"", 0.0, 1.2, 1.0)


## A short figure over the music: &"wave", &"task", &"boss", &"win", &"lose".
func sting(s: StringName) -> void:
	if s == &"win":
		mood(&"win")
		return
	if not STINGS.has(s) or _late.has(s) or _since.get(s, 99.0) < 3.0:
		return
	var hit: float = STINGS[s].hit
	var wait := 0.0
	var p := _running()
	if hit >= 0.0 and p:
		var beat := p.bar / 4.0
		wait = fposmod(-(p.t + hit), beat)
	_late[s] = wait


## The parts that can be heard now, by name: for tests and for the F3 page.
func heard() -> Array[String]:
	var out: Array[String] = []
	for p: Piece in _pieces.values():
		for part in p.parts:
			if p.on and p.now * part.now > 0.02:
				out.append(part.name)
	return out


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if not by_hand:
		run(dt / maxf(Engine.time_scale, 0.02))


## One step of `dt` real seconds.
func run(dt: float) -> void:
	var up := get_parent()
	if up and &"fierce" in up:
		fierce = clampf(float(up.get(&"fierce")), 0.0, 1.0)
	_clocks(dt)
	if _wait > -1.0:
		_wait -= dt
		if _wait <= 0.0:
			_wait = -9.0
			if _next != &"":
				_begin(_pieces[_next], _next_in)
				_next = &""
	_fight_or_not(_pieces[&"calm"], _pieces[&"battle"], dt)
	var l: Piece = _pieces[&"boss"]
	if l.on and l.aim > 0.0:
		_boss(l)
	_run_stings(dt)
	_run_levels(dt)
	_run_pause(dt)
	if asked == &"win" and _next == &"" and not (_pieces[&"win"] as Piece).on and _wait < -1.0:
		_after += dt                  # The block is quiet, then it is evening again.
		if _after > 1.0 and not (_pieces[&"title"] as Piece).on:
			_begin(_pieces[&"title"], 3.0)


## Where every piece is, and whether a bar line is about to come.
func _clocks(dt: float) -> void:
	for p: Piece in _pieces.values():
		p.line = false
		if not p.on:
			continue
		if by_hand or p.parts[0].player.stream == null:
			p.t += dt
			if p.once and p.t >= p.long:
				_end(p)
				continue
			p.t = fmod(p.t, p.long)
		else:
			if not p.parts[0].player.playing:
				_end(p)
				continue
			p.t = fmod(p.parts[0].player.get_playback_position() + AudioServer.get_time_since_last_mix(), p.long)
		var k := _bar_of(p)
		if k != p._k:
			p._k = k
			p.count += 1
			p.line = true


## The bar it is in, or will be in LEAD seconds from now.
func _bar_of(p: Piece) -> int:
	return int((p.t + LEAD) / p.bar) % maxi(1, roundi(p.long / p.bar))


## Calm or a fight, and which parts of the fight.
func _fight_or_not(calm: Piece, battle: Piece, dt: float) -> void:
	var p := battle if battle.on and battle.aim > 0.0 else calm
	if not p.on or p.aim <= 0.0:
		return
	if fighting:
		_quiet = _quiet + dt if fierce < 0.09 else 0.0
		if _quiet > (QUIET if asked == &"fight" else QUIET * 0.45):
			fighting = false
			_low = fierce
	else:
		_low = minf(_low, fierce)         # What is left of the last fight is no new one.
		if fierce > (IN[0] if asked == &"fight" else TROUBLE) and fierce > _low + 0.12:
			fighting = true
			_quiet = 0.0
	if not p.line:
		return
	if p == calm:
		if fighting:
			_hand_over(calm, battle, calm.bar, LEAD)
		return
	if not fighting:
		_hand_over(battle, calm, battle.bar * 2.0, battle.bar)
		return
	for i in 3:
		var part := battle.parts[1 + i]
		var lets_in := fierce > (OUT[i] if part.aim > 0.0 else IN[i])
		if part.aim > 0.0 and part.since < battle.bar * 3.5:
			lets_in = true            # Nothing comes for less than four bars.
		_let(part, lets_in, LEAD, battle.bar * STAY[i])


func _boss(p: Piece) -> void:
	if not p.line or p.count < 2:
		return                        # Its first two bars belong to its step, its voice and the drums.
	for i in 3:
		var part := p.parts[1 + i]
		var lets_in := fierce > (BOSS_OUT[i] if part.aim > 0.0 else BOSS_IN[i])
		if part.aim > 0.0 and part.since < p.bar * 3.5:
			lets_in = true
		_let(part, lets_in, LEAD, p.bar * STAY[i])


func _let(part: Part, on: bool, up: float, down: float) -> void:
	var aim := 1.0 if on else 0.0
	if part.aim != aim:
		part.aim = aim
		part.pace = 1.0 / maxf(up if on else down, 0.01)
		part.since = 0.0


# ---------------------------------------------------------------- one piece gives way to another

func _change(to: StringName, wait: float, out: float, fade_in: float) -> void:
	for p: Piece in _pieces.values():
		if p.on and p.id != to:
			p.aim = 0.0
			p.pace = 1.0 / maxf(out, 0.01)
	_next = to
	_next_in = fade_in
	_wait = maxf(wait, 0.0) if to != &"" else -9.0


## On the bar line of `from`, which is about to come, `to` begins with the first bar of one of its sections.
func _hand_over(from: Piece, to: Piece, out: float, fade_in: float) -> void:
	from.aim = 0.0
	from.pace = 1.0 / maxf(out, 0.01)
	_begin(to, fade_in, from)


func _begin(p: Piece, fade_in: float, with: Piece = null) -> void:
	p.aim = 1.0
	p.pace = 1.0 / maxf(fade_in, 0.01)
	if p.on and p.now > 0.05 and not p.once:
		return
	p.on = true
	p.now = 0.0
	p.count = 0
	for i in p.parts.size():
		var first := i == 0
		if p.id == &"battle":
			first = first or fierce > IN[i - 1]
		elif p.id == &"boss":
			first = first or i == 3 or (i == 1 and fierce > BOSS_IN[0])
		p.parts[i].now = 1.0 if first else 0.0
		p.parts[i].aim = p.parts[i].now
		p.parts[i].since = 0.0
	var at: float = p.starts[p.turn % p.starts.size()] * p.bar
	p.turn += 1
	# Locked, so that no part starts one breath of the sound card after another: they must run as one.
	if not by_hand:
		AudioServer.lock()
	if with:
		var other := with.t
		if not by_hand and with.parts[0].player.playing:
			other = with.parts[0].player.get_playback_position()
		var past := fposmod(other + with.bar * 0.5, with.bar) - with.bar * 0.5
		at = fposmod(at + past, p.long)      # A little before the line, or after it when a frame came late.
	elif not p.once:
		at = fposmod(at - minf(fade_in, BEFORE), p.long)     # So that its first note is whole.
	p.t = at
	p._k = _bar_of(p)
	if by_hand:
		return
	for part in p.parts:
		if part.player.stream:
			part.player.volume_db = -80.0
			part.player.play(at)
	AudioServer.unlock()


func _end(p: Piece) -> void:
	p.on = false
	p.now = 0.0
	p.aim = 0.0
	for part in p.parts:
		part.now = 0.0
		part.aim = 0.0
		if part.player.playing:
			part.player.stop()


func _running() -> Piece:
	for p: Piece in _pieces.values():
		if p.on and p.aim > 0.0:
			return p
	return null


# ---------------------------------------------------------------- levels

func _run_levels(dt: float) -> void:
	for p: Piece in _pieces.values():
		if not p.on:
			continue
		p.now = move_toward(p.now, p.aim, p.pace * dt)
		if p.now <= 0.0 and p.aim <= 0.0:
			_end(p)
			continue
		var whole := _db(p.now) + _duck - 5.0 * _dull
		for part in p.parts:
			part.since += dt
			part.now = move_toward(part.now, part.aim, part.pace * dt)
			var v := maxf(whole + _db(part.now), -80.0)
			if absf(part.player.volume_db - v) > 0.02:
				part.player.volume_db = v


static func _db(x: float) -> float:
	return linear_to_db(maxf(sin(clampf(x, 0.0, 1.0) * PI * 0.5), 0.0001))


func _run_stings(dt: float) -> void:
	for s: StringName in _since:
		_since[s] += dt
	for s: StringName in _late.keys():
		_late[s] -= dt
		if _late[s] <= 0.0:
			_late.erase(s)
			_since[s] = 0.0
			var row: Dictionary = STINGS[s]
			_duck_to = minf(row.duck, _duck_to)
			_duck_t = maxf(_duck_t, row.hold)
			var n: AudioStreamPlayer = _stings[s]
			n.volume_db = row.db
			if n.stream and not by_hand:
				n.play()
	_duck_t -= dt
	if _duck_t <= 0.0:
		_duck_to = 0.0
	_duck = move_toward(_duck, _duck_to, dt * (90.0 if _duck_to < _duck else 14.0))


## In the pause menu the music goes on behind a door.
func _run_pause(dt: float) -> void:
	var to := 1.0 if get_tree().paused else 0.0
	if _dull == to:
		return
	_dull = move_toward(_dull, to, dt * 3.0)
	for i in (AudioServer.get_bus_effect_count(_bus) if _bus >= 0 else 0):
		if AudioServer.get_bus_effect(_bus, i) == _filter:
			AudioServer.set_bus_effect_enabled(_bus, i, _dull > 0.01)
	if _filter:
		_filter.cutoff_hz = 20000.0 * pow(0.035, _dull)


func _exit_tree() -> void:
	for i in (AudioServer.get_bus_effect_count(_bus) if _bus >= 0 else 0):
		if AudioServer.get_bus_effect(_bus, i) == _filter:
			AudioServer.remove_bus_effect(_bus, i)
			break
	_filter = null
