extends TestCase
## The sound: every name the game calls can be heard, nothing it calls can break it, and it keeps its measure.

const WHERE := ["core", "flow", "exo", "gadgets", "robots", "city", "destruction", "fx", "ui", "training", "finish", "react", "motion", "vehicles", "look", "controls"]

func run() -> void:
	check(Sfx.silent, "Without a window nothing is loaded and nothing is played")
	_names()
	_files()
	await _playing()


func _wait(seconds: float) -> void:
	var t := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < t:
		await get_tree().process_frame


## Every name written in a call to Fx or Sfx, anywhere in the game's own scripts.
func _names() -> void:
	var called := {}
	var call := RegEx.create_from_string("(?:Fx|Sfx)\\.(?:play|loop|cue|ui)\\(\\s*&?\"([a-z_0-9]+)\"")
	for top in DirAccess.get_directories_at("res://"):
		if top in ["tests", "audio", "addons", "tools", ".godot"]:
			continue
		for f in _scripts("res://" + top):
			for m in call.search_all(FileAccess.get_file_as_string(f)):
				called[m.get_string(1)] = f
	var missing: Array[String] = []
	for id: String in called:
		if not Sfx.knows(StringName(id)):
			missing.append("%s (%s)" % [id, called[id].get_file()])
	check(called.size() > 80, "The search finds the calls (%d names)" % called.size())
	check(missing.is_empty(), "Every sound the game calls by name exists%s" % ("" if missing.is_empty() else ": missing " + ", ".join(missing)))
	check((Sfx._cues[&"car_alarm"].layers as Array).is_empty(), "A car that is hit only blinks: there are no sirens in this game")


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	return out


func _files() -> void:
	var gone: Array[String] = []
	for file in Sfx.wanted():
		var info: Array = SfxBank.FILES.get(StringName(file), [])
		if info.is_empty():
			gone.append(file)
			continue
		for i in int(info[0]):
			var path := "res://audio/sounds/%s%s.res" % [file, "_%d" % (i + 1) if int(info[0]) > 1 else ""]
			if not ResourceLoader.exists(path):
				gone.append(path)
	check(gone.is_empty(), "Every sound file a table names is there%s" % ("" if gone.is_empty() else ": missing " + ", ".join(gone)))


func _playing() -> void:
	await yard()
	var s: Node = (load("res://audio/sfx.gd") as GDScript).new()
	s.listen = true
	var t0 := Time.get_ticks_msec()
	add_child(s)
	print("  %d sounds loaded in %d ms" % [s._files.size(), Time.get_ticks_msec() - t0])
	await ticks(3)
	var here := Vector3(0, 1, -6)
	for id: StringName in s._cues:
		for power: float in [0.1, 1.0, 9.0]:
			s.cue(id, here, power)
		s.play(id)
		s.play(id, here, -3.0, 0.9)
	for i in 5:
		await get_tree().process_frame
	check(s._told.is_empty(), "Every sound can be played small, ordinary and huge%s" % ("" if s._told.is_empty() else ": silent " + ", ".join(s._told.keys())))
	s.cue(&"nobody_made_this", here)
	s.play(&"nobody_made_this")
	var none: Object = s.loop(&"nobody_made_this", self)
	none.call(&"stop")
	check(s._told.size() == 1, "A name that has no sound is silent, says so once, and breaks nothing")

	for of: Variant in [&"concrete", &"brick", &"metal", &"glass", &"asphalt", &"dirt", &"wood", &"plaster", &"water", &"robot", &"field", &"car", &"cheese", null, 5, self]:
		s.strike(here, 1.0, of)
		s.thud(here, 500.0, 8.0, of)
	await get_tree().process_frame
	check(s._told.size() == 1, "Every surface has its sound, and what is no surface at all sounds like concrete")

	# Far more than there is room for.
	for i in 400:
		s.cue(&"wall_break", here + Vector3(i % 20, 0, 0), 0.3 + (i % 7) * 0.4)
		s.thud(here + Vector3(i % 20, 0, 0), 40.0 + i * 20.0, 7.0)
	for i in 3:
		await get_tree().process_frame
	var sounding := 0
	for v: Object in s._world + s._ear:
		sounding += 1 if v.node.playing else 0
	check(sounding <= 40, "However much breaks, no more than 40 single sounds are heard at once (%d)" % sounding)
	check(s._roar > 1.0, "When very much breaks at once it becomes one roar")
	s.hush()
	await get_tree().process_frame

	# A loud thing is heard also when every voice is taken by small ones.
	for i in 60:
		s.cue(&"dust_fall", here + Vector3(i, 0, 30), 0.6)
		s.cue(&"trim_break", here + Vector3(i, 0, 30), 0.5)
	s.cue(&"blast", here, 2.0)
	var loudest: Object = null
	for v: Object in s._world:
		if v.node.playing and (loudest == null or v.loud > loudest.loud):
			loudest = v
	check(loudest != null and str(loudest.node.stream.resource_path).contains("blast"), "A blast is heard through any amount of small noise")

	# Blow after blow, four a second.
	s.hush()
	await _wait(1.5)
	var heard := 0
	for i in 9:
		s.cue(&"plate_catch", null, 1.0)
		for v: Object in s._ear:
			if v.node.playing and v.id == &"plate_catch" and v.began == s._now and not v.leaving:
				heard += 1
				break
		await _wait(0.25)
	check(heard == 9, "However fast one blow follows the other, each is heard (%d of 9)" % heard)

	var n := Node3D.new()
	add_child(n)
	var l: Object = s.loop(&"robot_burn", n)
	for i in 10:
		await get_tree().process_frame
	check(l.call(&"playing"), "Something that goes on is heard as long as its thing is there")
	n.queue_free()
	for i in 240:
		await get_tree().process_frame
	check(not l.call(&"playing"), "And it ends by itself when the thing is gone")
	s.queue_free()
	await get_tree().process_frame
