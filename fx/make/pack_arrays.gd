extends SceneTree
## Packs the baked sheets as compressed pictures, so nobody has to import a 2048 px sheet and nothing is
## compressed while the game starts. fx.gd stacks them into two texture arrays (fx/make/README.md).
##   godot --headless --path . -s fx/make/pack_arrays.gd -- <folder with the baked PNGs>
const SHEETS := ["dust_burst", "smoke_loop", "fireball", "dust_wall", "splash", "flame_loop"]

func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	var jobs: Array = []
	for s: String in SHEETS:
		jobs.append([s, "a", 2048])
		jobs.append([s, "b", 1024])
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _pack(from, jobs[i]), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	quit()

func _pack(from: String, job: Array) -> void:
	var im := Image.load_from_file("%s/%s_%s.png" % [from, job[0], job[1]])
	im.convert(Image.FORMAT_RGBA8)
	if im.get_width() != job[2]:
		im.resize(job[2], job[2], Image.INTERPOLATE_LANCZOS)
	im.generate_mipmaps()
	im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)
	var to := "res://fx/tex/%s_%s.res" % [job[0], job[1]]
	print(to, " format ", im.get_format(), " saved ", ResourceSaver.save(im, to, ResourceSaver.FLAG_COMPRESS))
