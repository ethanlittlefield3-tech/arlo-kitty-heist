extends TestCase
## The shared look: surfaces, sky and light fit together, whatever is redrawn later.

func run() -> void:
	var arrays := {}
	for n: String in ["alb", "nrm", "orm"]:
		arrays[n] = load("res://city/textures/arch_%s.webp" % n) as TextureLayered
	var a: TextureLayered = arrays.alb
	check(a.get_layers() == (arrays.nrm as TextureLayered).get_layers() and a.get_layers() == (arrays.orm as TextureLayered).get_layers(),
			"color, bumps and shine have the same number of surfaces (%d)" % a.get_layers())
	var most := 0
	for n: StringName in CityMesher.LAYER:
		most = maxi(most, CityMesher.LAYER[n])
	var code := (load("res://city/shaders/solid.gdshader") as Shader).code
	check(most == a.get_layers() and most == CityMesher.LAYER[&"lacquer"] and code.contains("LACQUER = %d;" % most),
			"every surface a mesh can ask for has its picture, but smooth paint, which needs none")
	for n: String in ["TILE", "METAL", "DIRT", "WORN", "INSIDE", "PALE", "DRY"]:
		check(code.contains("%s[%d]" % [n, a.get_layers()]), "the surface shader knows how to lay all of them (%s)" % n)

	var ask := {}
	for n: String in ["look/light", "destruction/moving", "city/life/wind"]:
		for m in RegEx.create_from_string("global uniform \\w+ (\\w+)").search_all(FileAccess.get_file_as_string("res://%s.gdshaderinc" % n)):
			ask[m.get_string(1)] = true
	var known := true
	for n: String in ask:
		known = known and ProjectSettings.has_setting("shader_globals/" + n)
	check(known and ask.has("light_paint"), "what every shader asks for is written in the project (%d names)" % ask.size())

	var ground := (load("res://city/textures/ground_kind.png") as Texture2D).get_image()
	var wide := ground.get_width()
	var water := 0
	var roofs := 0
	var of := 0
	for y in range(0, wide, 4):
		for x in range(0, wide, 4):
			var c := ground.get_pixel(x, y)
			water += int(c.g > 0.5)
			roofs += int(c.a > 0.1)
			of += 1
	check(ground.detect_alpha() != Image.ALPHA_NONE and wide == 1024, "the map of the rain knows how high everything stands")
	check(water > of / 100 and water < of / 5, "puddles stand here and there, and nowhere everywhere (%.0f%%)" % (100.0 * water / of))
	check(roofs > of / 20 and roofs < of / 2, "and the houses are where they were when it was drawn (%.0f%% roofs)" % (100.0 * roofs / of))

	var sky := (load("res://city/sky/evening.exr") as Texture2D).get_image()
	if sky.is_compressed():
		sky.decompress()
	sky.convert(Image.FORMAT_RGBF)
	sky.resize(256, 64, Image.INTERPOLATE_BILINEAR)
	var top := 0.0
	var at := Vector2.ZERO
	for y in range(2, 62):
		for x in range(4, 252):
			var l := 0.0
			for dy in range(-2, 3):
				for dx in range(-4, 5):
					l += sky.get_pixel(x + dx, clampi(y + dy, 0, 63)).get_luminance()
			if l > top:
				top = l
				at = Vector2(x + 0.5, y + 0.5)
	var high := (1.0 - at.y / 64.0) * 90.0
	var sun := rad_to_deg(asin(CityLayout.SUN_FROM.normalized().y))
	check(absf(at.x / 256.0 - 0.5) < 0.05, "the sky's glow is in the middle of its picture, where the sun is put")
	check(absf(high - sun) < 7.0, "the sky's glow stands as high as the sun (%.0f, sun %.0f degrees)" % [high, sun])

	var s := CitySky.new()
	add_child(s)
	await ticks(1)
	check(s.sun.light_angular_distance == 0.0, "the sun keeps the shadows of far buildings (angular distance 0)")
	check(s.sun.global_basis.z.angle_to(CityLayout.SUN_FROM.normalized()) < 0.01, "the sun shines from where the city says")
	var air := s.get_node_or_null(^"DustyAir") as FogVolume
	check(air != null and air.shape == RenderingServer.FOG_VOLUME_SHAPE_WORLD and Quality.LEVELS[Quality.LOW].off.has(&"volumetric_fog_enabled"),
			"dust hangs in closed rooms, and goes with the haze where the card is weak")
