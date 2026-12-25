extends SceneTree
## Turns the finished recordings into the game's own files (build.py calls this).
##
## They are AudioStreamWAV in QOA: about five times smaller than plain numbers, and starting one costs nothing.
## An Ogg file costs half a millisecond at every start, because Godot sets up a new decoder each time: with a
## building coming down that was several milliseconds in one picture.
##
##   godot --headless --path . --script audio/studio/pack.gd -- --list=<file>     lines of: wav <tab> res <tab> loop <tab> plain

func _init() -> void:
	var list := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--list="):
			list = a.trim_prefix("--list=")
	var bad := 0
	for line in FileAccess.get_file_as_string(list).split("\n", false):
		var w := line.split("\t")
		var s := AudioStreamWAV.load_from_file(w[0], {"compress/mode": 0 if w[3] == "1" else 2, "edit/trim": false, "edit/normalize": false, "edit/loop_mode": 0, "force/8_bit": false, "force/mono": false, "force/max_rate": false})
		if s == null:
			print("BAD ", w[0])
			bad += 1
			continue
		if w[2] == "1":
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(w[4])
		DirAccess.make_dir_recursive_absolute(w[1].get_base_dir())
		if ResourceSaver.save(s, w[1]) != OK:
			print("BAD ", w[1])
			bad += 1
	quit(1 if bad else 0)
