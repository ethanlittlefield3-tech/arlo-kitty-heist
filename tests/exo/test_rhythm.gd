extends ExoCase
## Two quick punches, then the heavy third in the right moment. Mashing stays weak, a robot that the
## third staggers stands open, and one big blow into an opening is enormous.

class Box extends Robot:
	var took: Array[Hit] = []
	func _init() -> void:
		super()
		max_hull = 50000.0
	func _build() -> void:
		var s := BoxShape3D.new()
		s.size = Vector3(2, 3, 2)
		add_part(&"core", 6000.0, null, Transform3D.IDENTITY, null, [s]).armor = 0.3
	func _ready_robot() -> void:
		hurt_taken.connect(func(h: Hit) -> void: took.append(h))
	func _move(_dt: float) -> void:
		core.linear_velocity.y = maxf(core.linear_velocity.y, 0.0)

var r: Box
var beats: Array[int] = []

func run() -> void:
	await _in_the_rhythm()
	await _mashed()
	await _at_an_even_pace()
	await _a_little_early_and_too_late()
	await _into_thin_air()
	await _it_opens_a_robot()
	await _time_enough()
	await _mashed_on_a_soft_spot()
	await _what_pays()
	await _it_closes_the_gap()
	await _through_a_wall()
	await _held_is_a_ram()
	await _what_the_others_read()

func _with_target() -> Dummy:
	await start()
	beats.clear()
	exo.pile_beat.connect(func(n: int) -> void: beats.append(n))
	var d := target(Vector3(0, 1.5, -3.6))
	await ticks(2)
	return d

func _with_robot(at := Vector3(0, 1.55, -3.6)) -> void:
	await start()
	r = Box.new()
	r.position = at
	place.add_child(r)
	r.motion.on = false
	await ticks(10)

## A press of the button, and then until `every` ticks have gone since it began.
func _click(every: int, down := 4) -> void:
	want.pile = true
	await ticks(down)
	want.pile = false
	await ticks(every - down)

## Waits for the moment the suit shows.
func _on_the_beat(most := 60) -> bool:
	for i in most:
		if exo.pile.now():
			return true
		await ticks(1)
	return false

func _quick_two() -> void:
	await _click(15)
	await _click(12)

func _in_the_rhythm() -> void:
	var d: Dummy = await _with_target()
	var clacks := [0]
	exo.pile_stage.connect(func(s: int) -> void: clacks[0] += int(s == 3))
	await _quick_two()
	check(d.hits.size() == 2 and beats == [1, 2], "each of two quick punches that land is counted (%s)" % str(beats))
	check(not exo.pile.now(), "then the arm draws back")
	check(await _on_the_beat(), "and the moment comes")
	check(beats == [1, 2, 3] and clacks[0] == 1, "it is told once, with the click of a loaded pile (%s, %d)" % [str(beats), clacks[0]])
	await ticks(9)
	want.pile = true
	await ticks(1)
	want.pile = false
	await ticks(8)
	check(d.hits.size() == 3, "a press in that moment strikes at once, without letting go or holding")
	if d.hits.size() == 3:
		near(d.hits[2].amount, 70.0, 1.0, "and the third is the heavy one")
		check(d.hits[2].heavy and not d.hits[0].heavy and not d.hits[1].heavy, "only that one is heavy")
		check(d.hits[2].stun >= 0.8 and d.hits[2].push > d.hits[0].push * 3.0, "it staggers and pushes")
	await ticks(40)
	await _click(15)
	check(d.hits.size() == 4 and d.hits[3].amount < 21.0 and beats.back() == 1, "after it the rhythm begins again")
	check(exo.pile.spikes.is_empty(), "the third leaves no spike: that is for the ram")

func _mashed() -> void:
	for every: int in [7, 9, 12, 16]:
		var d: Dummy = await _with_target()
		for i in 160 / every:
			await _click(every, 3)
		await ticks(10)
		var heavy := d.hits.filter(func(h: Hit) -> bool: return h.heavy).size()
		var most := 0.0
		for h in d.hits:
			most = maxf(most, h.amount)
		check(heavy == 0 and most < 21.0, "clicking %.1f times a second brings no heavy punch (%d of %d, the best %.0f points)" % [60.0 / every, heavy, d.hits.size(), most])
		check(d.hits.size() > 4 and d.hits.back().amount <= 12.1, "and the punches get weaker (%.0f points)" % (d.hits.back().amount if not d.hits.is_empty() else -1.0))
	# The way out of it is to stop for a moment.
	await ticks(36)
	beats.clear()
	await _quick_two()
	check(await _on_the_beat(), "a moment's rest, and two punches count again")

func _at_an_even_pace() -> void:
	var d: Dummy = await _with_target()
	for i in 9:
		await _click(27)
	var heavy := d.hits.filter(func(h: Hit) -> bool: return h.heavy).size()
	check(heavy == 3, "somebody who strikes calmly, twice a second, gets every third one heavy (%d of %d)" % [heavy, d.hits.size()])

func _a_little_early_and_too_late() -> void:
	var d: Dummy = await _with_target()
	await _click(15)
	want.pile = true
	await ticks(4)
	want.pile = false
	while d.hits.size() < 2:
		await ticks(1)
	await ticks(int((exo.tune.beat - 0.05) * 60.0))
	await _click(14, 2)
	check(d.hits.size() == 3 and d.hits[2].heavy, "a press a moment too early still counts")
	d = await _with_target()
	await _quick_two()
	await _on_the_beat()
	await ticks(int(exo.tune.beat_window * 60.0) + 6)
	check(not exo.pile.now() and beats.back() == 0, "the moment passes, and that is told too")
	await _click(15)
	check(d.hits.size() == 3 and not d.hits[2].heavy and beats.back() == 1, "a press after it is the first of the next three")

func _into_thin_air() -> void:
	await start()
	await _quick_two()
	check(not await _on_the_beat(40), "punches that hit nothing do not count")

func _it_opens_a_robot() -> void:
	await _with_robot()
	await _quick_two()
	await _on_the_beat()
	check(not r.is_open(), "two quick punches leave a robot closed")
	want.pile = true
	await ticks(8)
	check(r.took.size() == 3 and r.took[2].heavy and r.is_open() and r.open_why == &"stagger", "the third staggers it: it stands open")
	# The button stays down: the pile charges on by itself.
	var full := 0
	for i in 90:
		await ticks(1)
		full += 1
		if exo.pile.level >= 0.99:
			break
	check(full < 66, "held down after the third, the pile is full again in about a second (%.2f s)" % (full / 60.0))
	check(r.is_open(), "while the robot still stands open")
	var hull := r.hull
	want.pile = false
	await ticks(24)
	var last := r.took.back() as Hit
	check(last.in_opening and hull - r.hull > 300.0, "and the full ram goes through the armour (%.0f points)" % (hull - r.hull))
	check(not r.is_open(), "one opening, one big blow (%s, %.2f s, down %s)" % [r.open_why, r.open_left, r.is_down()])
	check(r.core.linear_velocity.length() > 1.0 or r.global_position.z < -4.6, "it reels back from it (%.1f m/s)" % r.core.linear_velocity.length())
	# A third into an opening uses it, and does not make the next one.
	await _with_robot()
	await _quick_two()
	await _on_the_beat()
	r.open_up(2.0, &"jam")
	want.pile = true
	await ticks(8)
	want.pile = false
	check(r.took.size() == 3 and r.took[2].in_opening and not r.is_open(), "a third into an opening uses it up")

## Ten seconds of each on the same closed robot.
## The pile needs a second to be full again, a person a moment to see it, the leap a moment to land.
func _time_enough() -> void:
	await _with_robot()
	var how := [0.0]
	r.opened.connect(func(why: StringName, seconds: float) -> void: how[0] = seconds if why == &"stagger" else how[0])
	await _quick_two()
	await _on_the_beat()
	await _click(6)
	var needs := exo.tune.charge_time + 0.26 + 0.6
	check(how[0] >= needs, "it stands open long enough to fill the pile and ram it (%.2f s, that takes %.2f)" % [how[0], needs])
	await _with_robot(Vector3(0, 1.55, -9.0))
	want.pile = true
	await ticks(64)
	r.open_up(0.1, &"trip")
	await ticks(2)
	want.pile = false
	var flew := 0
	while r.took.is_empty() and flew < 60:
		await ticks(1)
		flew += 1
	check(flew > 7 and r.took.size() > 0 and r.took[0].in_opening, "let go while it stands open, the ram still counts when it lands (%d ticks later)" % flew)

## Its glowing spot takes a real punch, not a flurry of slaps, and speed does not make them one.
func _mashed_on_a_soft_spot() -> void:
	await _with_robot(Vector3(0, 1.55, -12.0))
	r.core.weak = true
	r.core.freeze = true
	want.move = Vector2(0, 1)
	for i in 97:
		want.thrust = i % 40 < 3
		await _click(9, 3)
		if i == 30:
			r.took.clear()
			r.hull = 50000.0
	want.move = Vector2.ZERO
	want.thrust = false
	var lost := 50000.0 - r.hull
	check(r.took.size() > 20 and lost < 220.0, "mashing at its glowing spot, dashes and all, stays weak (%.0f points in ten seconds)" % lost)

func _what_pays() -> void:
	var out := {}
	for way: StringName in [&"mash", &"hold", &"rhythm"]:
		await _with_robot()
		r.core.freeze = true
		var until := Engine.get_physics_frames() + 600
		while Engine.get_physics_frames() < until:
			match way:
				&"mash":
					await _click(9, 3)
				&"hold":
					want.pile = true
					while exo.pile.level < 0.99 and Engine.get_physics_frames() < until:
						await ticks(1)
					want.pile = false
					await ticks(6)
				&"rhythm":
					await _quick_two()
					await _on_the_beat()
					await _click(20)
		out[way] = 50000.0 - r.hull
	check(out.hold > out.mash * 1.5, "holding for a ram pays more than mashing (%.0f to %.0f points in ten seconds)" % [out.hold, out.mash])
	check(out.rhythm > out.mash * 1.5, "the rhythm pays more than mashing (%.0f)" % out.rhythm)

func _it_closes_the_gap() -> void:
	var d: Dummy = await _with_target()
	await _quick_two()
	d.position.z -= 3.0
	await _on_the_beat()
	await _click(26)
	check(d.hits.size() == 3 and d.hits[2].heavy, "the third leaps at a target that went back three metres (%d)" % d.hits.size())

## Two quick punches crack it, the third goes through: an ordinary wall, body and all.
func _through_a_wall() -> void:
	await start()
	var pl := ToyBuilding.Plan.new()
	pl.kit = ToyBuilding.kit()
	for x: float in [-5.7, 0.0, 5.7]:
		ToyBuilding._add(pl, &"wall", Vector3(x, 0, -3.4), 0.0, Breakable.WALL, 0, PackedInt32Array(), 0)
	Breakable.build(pl, place)
	await ticks(4)
	await _quick_two()
	want.move = Vector2(0, 1)
	await ticks(8)
	want.move = Vector2.ZERO
	check(exo.global_position.z > -3.0, "two quick punches leave a wall standing")
	await _on_the_beat()
	want.move = Vector2(0, 1)
	await _click(40)
	check(exo.global_position.z < -6.0, "the third breaks it, and the suit goes on through the hole (z %.1f)" % exo.global_position.z)

## A held button is a ram, whenever it was pressed.
func _held_is_a_ram() -> void:
	var d: Dummy = await _with_target()
	await _quick_two()
	want.pile = true
	await ticks(16)
	check(exo.pile.combo == 0 and exo.pile.beat_in == INF, "held on, it is a ram: no moment is due any more")
	await ticks(60)
	want.pile = false
	await ticks(14)
	check(d.hits.size() == 3 and d.hits[2].amount > 130.0, "and a full one, not a failed third (%.0f points)" % (d.hits[2].amount if d.hits.size() > 2 else 0.0))

## What the arm, the mark at the crosshair and the sound read.
func _what_the_others_read() -> void:
	await _with_target()
	var p := exo.pile
	check(p.combo == 0 and p.beat_in == INF and p.beat_left == 0.0, "at rest nothing is due")
	await _click(15)
	check(p.combo == 1 and p.beat_in == INF, "after the first punch: 1")
	await _click(12)
	check(p.combo == 2 and p.beat_in > 0.0 and p.beat_in < exo.tune.beat, "after the second the time to the moment runs (%.2f s)" % p.beat_in)
	await _on_the_beat()
	check(p.beat_in == 0.0 and p.beat_left > 0.3, "then the moment itself runs (%.2f s)" % p.beat_left)
	await ticks(6)
	want.pile = true
	await ticks(2)
	want.pile = false
	check(p.combo == 3 and p.timed and p.beat_left == 0.0, "the third in time says so")
	await ticks(50)
	check(p.combo == 0, "and then all is quiet")
	for i in 5:
		await _click(9, 3)
	check(p.combo == 3 and not p.timed, "a mashed one is a third that was not in time")
