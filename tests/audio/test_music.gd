extends TestCase
## The music: moods, bar lines, parts that come and go, and parts that stay together.

class Ear:
	extends Node
	var fierce := 0.0


func _make() -> Array:
	var ear := Ear.new()
	add_child(ear)
	var m := SfxMusic.new()
	m.by_hand = true
	ear.add_child(m)
	return [ear, m]


## Moves the music's clock by hand.
func _go(m: SfxMusic, seconds: float) -> void:
	for i in int(seconds * 60.0):
		m.run(1.0 / 60.0)


func run() -> void:
	var made := _make()
	var ear: Ear = made[0]
	var m: SfxMusic = made[1]
	check(m.heard().is_empty(), "without a mood there is no music")

	m.mood(&"title")
	_go(m, 4.0)
	check(m.heard() == ["title"], "the title has its own piece")

	m.mood(&"calm")
	_go(m, 5.0)
	check(m.heard() == ["calm"], "calm takes over from the title")

	ear.fierce = 0.02
	m.mood(&"fight")
	_go(m, 7.0)
	check(m.heard() == ["fight_1"], "a fight begins with the bass alone (%s)" % str(m.heard()))

	ear.fierce = 0.3
	_go(m, 2.5)
	check(m.heard() == ["fight_1", "fight_2"], "danger lets the drums in within a bar")
	ear.fierce = 0.5
	_go(m, 2.5)
	check(m.heard() == ["fight_1", "fight_2", "fight_3"], "more danger lets the strings in")
	ear.fierce = 0.9
	_go(m, 2.5)
	check(m.heard() == ["fight_1", "fight_2", "fight_3", "fight_4"], "the fiercest fight has everything")

	# Parts come in on a bar line only.
	var again := _make()
	var ear2: Ear = again[0]
	var m2: SfxMusic = again[1]
	m2.mood(&"fight")
	_go(m2, 0.6)
	ear2.fierce = 1.0
	var p: SfxMusic.Piece = m2._pieces[&"battle"]
	var at := -1.0
	for i in 400:
		m2.run(1.0 / 60.0)
		if m2.heard().has("fight_2"):
			at = p.t
			break
	var off := fposmod(at + p.bar * 0.5, p.bar) - p.bar * 0.5
	check(at >= 0.0 and off > -0.08 and off < 0.03, "a part comes in on a bar line (%.0f ms from it)" % (off * 1000.0))

	# It does not flicker.
	var flips := 0
	var had := m2.heard().size()
	for i in 60 * 40:
		ear2.fierce = 0.66 + 0.17 * sin(i * 0.05)
		m2.run(1.0 / 60.0)
		if m2.heard().size() != had:
			had = m2.heard().size()
			flips += 1
	check(flips <= 3, "danger that goes up and down does not switch the parts on and off all the time (%d changes in 40 s)" % flips)

	ear.fierce = 0.0
	_go(m, 16.0)
	check(m.heard().has("fight_1") and not m.heard().has("fight_4"), "when it calms down the brass leaves first (%s)" % str(m.heard()))
	_go(m, 20.0)
	check(m.heard() == ["calm"], "a fight without danger sounds like calm after a while (%s)" % str(m.heard()))
	m.mood(&"fight")
	_go(m, 5.0)
	check(m.heard() == ["fight_1"], "the next wave wakes it again before anyone has struck (%s)" % str(m.heard()))
	_go(m, 26.0)
	check(m.heard() == ["calm"], "and it falls quiet again when nobody comes (%s)" % str(m.heard()))
	ear.fierce = 0.5
	_go(m, 4.0)
	check(m.heard().has("fight_1") and m.heard().has("fight_3") and not m.heard().has("calm"), "and like a fight again when the danger is back")

	m.sting(&"wave")
	_go(m, 1.0)
	check(m._duck < -3.0, "a short figure pushes the music back")
	_go(m, 5.0)
	check(m._duck > -0.1, "and the music comes back after it")

	# One gives way to the other in time, and each comes back with another of its sections.
	var seen: Array[int] = []
	var worst := 0.0
	for turn in 3:
		var q := _make()
		var e3: Ear = q[0]
		var m3: SfxMusic = q[1]
		m3.mood(&"calm")
		_go(m3, 5.0 + turn * 0.7)
		(m3._pieces[&"battle"] as SfxMusic.Piece).turn = turn
		e3.fierce = 1.0
		for i in 400:
			m3.run(1.0 / 60.0)
			if (m3._pieces[&"battle"] as SfxMusic.Piece).on:
				break
		var c: SfxMusic.Piece = m3._pieces[&"calm"]
		var f: SfxMusic.Piece = m3._pieces[&"battle"]
		worst = maxf(worst, absf(fposmod(f.t - c.t + 0.5 * f.bar, f.bar) - 0.5 * f.bar))
		seen.append(m3._bar_of(f))
	check(worst < 0.001, "calm hands over to the fight in time (%.1f ms off at most)" % (worst * 1000.0))
	check(seen == [0, 8, 24], "each fight begins with another section of the piece (bars %s)" % str(seen))

	var old := _make()
	var ear4: Ear = old[0]
	var m4: SfxMusic = old[1]
	ear4.fierce = 0.9
	m4.mood(&"fight")
	_go(m4, 12.0)
	m4.mood(&"calm")
	for i in 60 * 6:
		ear4.fierce *= 0.9976                      # As it fades in the game: a seventh a second.
		m4.run(1.0 / 60.0)
	check(m4._pieces[&"calm"].on and m4._pieces[&"battle"].aim == 0.0, "when the game says calm, the end of the last fight does not start a new one")
	ear4.fierce = 0.7
	_go(m4, 3.0)
	check(m4.heard().has("fight_1") and m4.heard().has("fight_4"), "but new danger does")

	m.mood(&"boss")
	_go(m, 5.0)
	check(m.heard().is_empty(), "before the Landlord's piece the fight falls silent")
	_go(m, 2.0)
	check(m.heard() == ["boss_1", "boss_2", "boss_4"], "the Landlord enters with its step, its voice and the drums (%s)" % str(m.heard()))
	ear.fierce = 0.4
	_go(m, 20.0)
	check(m.heard() == ["boss_1", "boss_2", "boss_3"], "then its parts follow the fight too (%s)" % str(m.heard()))

	m.mood(&"win")
	_go(m, 2.0)
	check(m.heard().is_empty(), "when it falls the music waits a moment")
	_go(m, 2.0)
	check(m.heard() == ["win"], "then the block is won")
	_go(m, 40.0)
	check(m.heard() == ["title"], "and the evening comes back by itself")

	m.mood(&"off")
	_go(m, 2.0)
	check(m.heard().is_empty(), "off is silence")
	m.mood(&"nonsense")
	m.sting(&"nonsense")
	_go(m, 0.2)
	check(true, "a mood or a figure nobody wrote is no error")

	await _for_real()


## With the engine's own clock (the sound card is a dummy, but it runs in real time).
func _for_real() -> void:
	var ear := Ear.new()
	add_child(ear)
	var t0 := Time.get_ticks_usec()
	var m := SfxMusic.new()
	ear.add_child(m)
	var took := (Time.get_ticks_usec() - t0) / 1000.0
	print("      loading all music took %.0f ms" % took)
	var there := 0
	for p: SfxMusic.Piece in m._pieces.values():
		for part in p.parts:
			there += 1 if part.player.stream else 0
	check(there == 11, "every part has its file (%d of 11)" % there)
	for id: StringName in [&"battle", &"boss"]:
		var p: SfxMusic.Piece = m._pieces[id]
		var same := true
		for part in p.parts:
			same = same and part.player.stream != null and absf(part.player.stream.get_length() - p.long) < 0.0001
		check(same, "the parts of %s are equally long" % id)
		var bars := p.long / p.bar
		near(bars, roundf(bars), 0.0001, "%s is a whole number of bars" % id)
	ear.fierce = 1.0
	m.mood(&"fight")
	var worst := 0.0
	for i in 60:
		OS.delay_msec(12)
		await get_tree().process_frame
		var b: SfxMusic.Piece = m._pieces[&"battle"]
		if b.on:
			AudioServer.lock()
			for part in b.parts:
				worst = maxf(worst, absf(part.player.get_playback_position() - b.parts[0].player.get_playback_position()))
			AudioServer.unlock()
	check((m._pieces[&"battle"] as SfxMusic.Piece).on and worst < 0.0001, "the parts of the fight run as one (%.2f ms apart at most)" % (worst * 1000.0))

	# From calm into a fight, on the sound card's own clock.
	ear.fierce = 0.0
	var n := SfxMusic.new()
	ear.add_child(n)
	n.mood(&"calm")
	var c: SfxMusic.Piece = n._pieces[&"calm"]
	var f: SfxMusic.Piece = n._pieces[&"battle"]
	var off := 9.0
	for i in 500:
		OS.delay_msec(12)
		await get_tree().process_frame
		if i == 60:
			ear.fierce = 1.0
		if f.on and c.on and f.now > 0.9:
			AudioServer.lock()
			var d := f.parts[0].player.get_playback_position() - c.parts[0].player.get_playback_position()
			AudioServer.unlock()
			off = absf(fposmod(d + 0.5 * f.bar, f.bar) - 0.5 * f.bar)
			break
	check(off < 0.006, "calm and the fight share the beat while one gives way to the other (%.1f ms apart)" % (off * 1000.0))
	m.free()
	n.free()
	for i in 25:                                   # The sound card lets go of them a little later.
		OS.delay_msec(12)
		await get_tree().process_frame
