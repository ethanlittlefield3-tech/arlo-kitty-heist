extends TestCase
## The picture's levels and the automatic choice, with a made-up graphics card.

var card := 5.0                  # milliseconds the made-up card takes at full size

func run() -> void:
	var was: int = Quality.level
	var y := yard()
	var env := Environment.new()
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.glow_enabled = true
	env.volumetric_fog_enabled = true
	var we: WorldEnvironment = y.find_children("*", "WorldEnvironment", true, false)[0]
	we.environment = env
	var sun := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 200.0
	Quality._look_again()

	_use(Quality.LOW)
	check(not env.ssao_enabled and not env.ssil_enabled and not env.volumetric_fog_enabled, "Low takes ambient shadows, bounced light and light shafts away")
	check(env.glow_enabled, "Low leaves the glow, which shows the weak spots")
	near(sun.directional_shadow_max_distance, 100.0, 0.1, "Low draws the sun's shadows half as far")
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Low splits the sun's shadows in two instead of four")
	near(get_tree().root.scaling_3d_scale, 0.77, 0.001, "Low draws the 3D picture at 77 percent")
	_use(Quality.HIGH)
	check(env.ssao_enabled and env.ssil_enabled and env.volumetric_fog_enabled, "High gives back everything the light was made with")
	near(sun.directional_shadow_max_distance, 200.0, 0.1, "High gives the sun's shadows their distance back")
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "High gives the sun's four splits back")

	env.ssil_enabled = false
	var plain := Environment.new()
	we.environment = plain
	Quality._look_again()
	_use(Quality.LOW)
	_use(Quality.HIGH)
	check(not plain.ssao_enabled and not plain.ssil_enabled, "High never adds something the light was made without")

	var lamp := MeshInstance3D.new()
	y.add_child(lamp)
	Quality.show_to(lamp, 50.0)
	near(lamp.visibility_range_end, 50.0, 0.1, "On high a small thing is drawn as far as it asked for")
	_use(Quality.LOW)
	near(lamp.visibility_range_end, 30.0, 0.1, "On low a small thing is drawn less far")
	check(Quality.debris < 1.0 and Quality.fx < 1.0, "Low asks for fewer loose pieces and fewer particles")

	_use(Quality.HIGH)
	Quality.clock = func() -> float: return card * Quality.scale * Quality.scale
	card = 12.0
	_play(5.0)
	near(Quality.scale, 1.0, 0.001, "A card that keeps up draws the full picture")
	card = 21.0
	_play(1.0)
	near(Quality.scale, 1.0, 0.001, "One slow second is no reason to draw coarser")
	_play(8.0)
	check(Quality.scale < 0.9 and Quality.gpu_ms < Quality.TOO_MUCH, "A card with too much to do draws coarser until it keeps up (%.2f, %.1f ms)" % [Quality.scale, Quality.gpu_ms])
	var turns := 0
	var last: float = Quality.scale
	for i in 60:
		_play(0.5)
		if absf(Quality.scale - last) > 0.001:
			turns += 1
			last = Quality.scale
	check(turns == 0, "It stays there: the picture does not go back and forth (%d changes in half a minute)" % turns)
	card = 6.0
	var coarse: float = Quality.scale
	_play(30.0)
	near(Quality.scale, coarse, 0.001, "It never changes back in the middle of play, which would be a hitch of its own")
	await Quality.settle()
	near(Quality.scale, 1.0, 0.001, "The next loading starts from the full picture again")

	Quality.clock = Callable()
	Quality._step = 0
	_use(was)

func _use(level: int) -> void:
	Quality.level = level
	Quality.apply()

func _play(seconds: float) -> void:
	for i in int(seconds * 60.0):
		Quality.gpu_ms = lerpf(Quality.gpu_ms, Quality._card(), 0.13) if Quality.gpu_ms > 0.0 else Quality._card()
		Quality._adapt(1.0 / 60.0)
