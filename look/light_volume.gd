class_name LightVolume
extends Node
## Light that goes round corners and notices when a wall goes.
##
## The whole block is one grid of air, a metre a cell. Every cell knows how bright it is looking six
## ways: the sky it can see, the sun that falls on what stands round it, and the lamps nearby. Rooms
## are dark until a wall breaks, a street in the shade takes the color of the sunlit front across.
## Materials read it with one line (look/light.gdshaderinc). It takes the place of the flat light
## Godot puts on everything that the sun does not reach.
##
## Where it learns the block from: the boxes of the buildings' plans, and `Wreck.changed`. After a
## hit the walls there are put in again, and the air round them is asked anew over the next few
## frames, near the camera first. When nothing breaks it does nothing at all.
## The card does all of the work (look/light/light.glsl). Without a card, or on the lowest quality,
## the materials fall back to Godot's own light.
##
##   LightVolume.add_lamp(at, size, light)      a lamp that belongs to no building part
##   LightVolume.now.settled                    the first light has been worked out

const CELLS := Vector3i(240, 80, 240)
const CORNER := Vector3(-120.0, 0.0, -120.0)
const BLOCK := 8                                ## Light is worked out in blocks of 8 x 8 x 8 cells.
const BLOCKS := Vector3i(30, 10, 30)
const ALL_BLOCKS := 9000
const BRICKS := Vector3i(120, 40, 120)
const RAYS := 48
const MOST_BOXES := 65535
const LAMPS_EACH := 16
const WALLS_AT_ONCE := 6                        ## Blocks whose walls are put in again in one frame.
const RINGS := 40                               ## Places in the queue: nearness to the camera and rounds done.
## How much of what a round finds counts, round after round, and how much a cell leans on the ones
## beside it. The first round is believed at once: light comes in the moment the wall is gone.
const TRUST: Array[float] = [1.0, 0.55, 0.45, 0.36, 0.30, 0.25, 0.20, 0.17, 0.15, 0.13, 0.11, 0.10]
const LEAN: Array[float] = [0.0, 0.35, 0.5, 0.6, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7]
## The colors the surfaces have on average (city/textures, linear), by number.
const SURFACE: Array[Color] = [
	Color(0.34, 0.34, 0.33), Color(0.28, 0.29, 0.30), Color(0.63, 0.61, 0.55), Color(0.21, 0.09, 0.06), Color(0.46, 0.38, 0.27),
	Color(0.59, 0.59, 0.58), Color(0.32, 0.33, 0.34), Color(0.16, 0.05, 0.02), Color(0.47, 0.45, 0.43), Color(0.04, 0.04, 0.04),
	Color(0.23, 0.23, 0.22), Color(0.18, 0.17, 0.16), Color(0.40, 0.36, 0.30), Color(0.26, 0.13, 0.06), Color(0.28, 0.27, 0.28),
	Color(0.29, 0.28, 0.25), Color(0.15, 0.10, 0.05), Color(0.07, 0.07, 0.07), Color(0.38, 0.34, 0.15), Color(0.15, 0.15, 0.16),
	Color(0.22, 0.10, 0.07), Color(0.22, 0.22, 0.21), Color(0.31, 0.30, 0.27), Color(0.05, 0.05, 0.05), Color(0.33, 0.28, 0.23),
	Color(0.09, 0.10, 0.03), Color(0.19, 0.18, 0.17), Color(0.25, 0.23, 0.20), Color(0.3, 0.3, 0.3), Color(0.3, 0.3, 0.3),
	Color(0.3, 0.3, 0.3), Color(0.3, 0.3, 0.3)]

static var now: LightVolume
static var _more_lamps: Array[Array] = []

var settled := false
var quiet := true                       ## Nothing left to do.
var budget := 1.2                       ## Milliseconds of the card's time a frame during play.
var on := true: set = _switch

# what makes the light
var sky := Color(1.0, 1.0, 1.0)         ## Tints and turns up the light of the sky.
var bounce := 1.0                       ## How much light a surface throws back (1 = what its color says).
var lamps := 1.0
var ground := Color(0.10, 0.10, 0.10)   ## What the streets look like from afar.

var _rd: RenderingDevice
var _pipe := {}                         # step -> [shader, pipeline, uniform set]
var _buf := {}
var _tex := {}
var _seen := Texture3DRD.new()
var _live := false                      # the card's side stands
var _rows := PackedFloat32Array()       # boxes on their way to the card, 16 numbers each
var _count := 0                         # boxes the card has
var _lamp_rows := PackedFloat32Array()  # lamps, 12 numbers each
var _houses: Array[Breakable] = []
var _first: Array[PackedInt32Array] = []    # per house: the first box of each part
var _cuts: Array[Dictionary] = []           # per house: part -> first box of its chunks
var _lamps_in: Array[Dictionary] = []       # per house: part -> its lamps
var _in: Array[PackedInt32Array] = []       # per block: the parts in it, house * 65536 + part
var _walls := PackedByteArray()             # per block: 1 = there are walls in it or beside it

var _torn := {}                         # blocks whose walls have to be put in again
var _queue: Array[PackedInt32Array] = []    # blocks that wait for light, by place in the queue
var _waits := PackedByteArray()         # per block: its place in the queue + 1, 0 = its light is right
var _rounds := PackedByteArray()        # per block: rounds done
var _sweep := 0                         # where the first rounds over everything stand
var _sweep_round := 0
var _round := 0
var _batch := 200                       # blocks a frame while nobody plays yet
var _per_frame := 12                    # blocks a frame during play, by what they cost here
var _asked := {}                        # frame -> blocks, until the card has said how long they took

static func add_lamp(at: Vector3, size: Vector3, light: Color) -> void:
	_more_lamps.append([at, size, light])

func _init() -> void:
	name = &"LightVolume"
	_in.resize(ALL_BLOCKS)
	_queue.resize(RINGS)
	_waits.resize(ALL_BLOCKS)
	_rounds.resize(ALL_BLOCKS)
	_walls.resize(ALL_BLOCKS)

func _enter_tree() -> void:
	now = self

func _exit_tree() -> void:
	if now == self:
		now = null
	_more_lamps.clear()
	RenderingServer.global_shader_parameter_set(&"light_on", 0.0)
	RenderingServer.global_shader_parameter_set(&"light_box", null)
	_seen = null                        # lets go of the texture before the texture itself goes
	RenderingServer.call_on_render_thread(_free_all)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Wreck.changed.connect(_on_changed)
	Quality.changed.connect(func(_l: int) -> void: _switch(on))
	_start.call_deferred()              # the buildings go up in this same frame

func _switch(yes: bool) -> void:
	on = yes
	if _live:
		RenderingServer.global_shader_parameter_set(&"light_on", 1.0 if on and Quality.level != Quality.LOW else 0.0)

# ================================================================ what the block is made of

func _start() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		settled = true
		set_process(false)
		return
	var t0 := Time.get_ticks_usec()
	if Wreck.houses.is_empty():
		for plan: CityPlan in CityPlans.all():
			_take_plan(plan)
	else:
		for h in Wreck.houses:
			_take_house(h)
	for l in _more_lamps:
		_add_lamp(l[0], l[1], l[2])
	_look_round()
	var boxes := _rows.to_byte_array()
	_rows.clear()
	var lamp_bytes := _lamp_rows.to_byte_array()
	var of := _share_lamps()
	RenderingServer.call_on_render_thread(_build.bind(boxes, _count, lamp_bytes, of))
	print("Light: %d boxes, %d lamps, %.1f ms" % [_count, _lamp_rows.size() / 12, (Time.get_ticks_usec() - t0) / 1000.0])

## Glass lets light through, and thin rods, rails and wires do not keep any out.
static func _blocks(p: CityPiece, size: Vector3) -> bool:
	if p != null and (p.stuff == &"glass" or p.shadow == &"none"):
		return false
	var a := [size.x, size.y, size.z]
	a.sort()
	return a[1] > 0.5

func _add_box(t: Transform3D, size: Vector3, paint: Color) -> void:
	var b := t.basis.orthonormalized()
	var o := t.origin - CORNER
	var c := roundi(sqrt(clampf(paint.r, 0.0, 1.0)) * 255.0) + 256 * roundi(sqrt(clampf(paint.g, 0.0, 1.0)) * 255.0) + 65536 * roundi(sqrt(clampf(paint.b, 0.0, 1.0)) * 255.0)
	_rows.append_array([o.x, o.y, o.z, float(c), b.x.x, b.x.y, b.x.z, size.x * 0.5, b.y.x, b.y.y, b.y.z, size.y * 0.5, b.z.x, b.z.y, b.z.z, size.z * 0.5])
	_count += 1

func _add_lamp(at: Vector3, size: Vector3, light: Color) -> int:
	var area := size.x * size.y + size.y * size.z + size.z * size.x
	var strong := maxf(light.r, maxf(light.g, light.b)) * area * lamps
	var reach := clampf(sqrt(strong / (PI * 0.004)), 2.0, 16.0)
	var o := at - CORNER
	_lamp_rows.append_array([o.x, o.y, o.z, 1.0, size.x * 0.5, size.y * 0.5, size.z * 0.5, reach, light.r, light.g, light.b, 0.0])
	return _lamp_rows.size() / 12 - 1

## The lamps on one part. Small ones close together count as one.
func _take_lamps(p: CityPiece, t: Transform3D, tint: Color) -> PackedInt32Array:
	var out := PackedInt32Array()
	for l: Array in p.lamps:
		var s := SURFACE[l[3]]
		var c: Color = l[2]
		var k: float = l[4] * 2.2
		var size: Vector3 = l[1]
		var b := t.basis
		out.append(_add_lamp(t * (l[0] as Vector3), (b.x * size.x).abs() + (b.y * size.y).abs() + (b.z * size.z).abs(),
			Color(s.r * c.r * tint.r * k, s.g * c.g * tint.g * k, s.b * c.b * tint.b * k)))
	return out

func _take_plan(plan: CityPlan) -> void:
	for part: CityPart in plan.parts:
		var p := CityKit.piece(part.piece)
		var t := plan.xf * part.xf
		for i in p.box_size.size():
			if _blocks(p, p.box_size[i]):
				_add_box(t * p.box_xf[i], p.box_size[i], p.paint * part.tint)
		if not p.lamps.is_empty():
			_take_lamps(p, t, part.tint)

func _take_house(h: Breakable) -> void:
	if h.frame != null:                 # a train, a crane's arm: it moves
		return
	var me := _houses.size()
	var first := PackedInt32Array()
	first.resize(h.count + 1)
	var with := {}
	for i in h.count:
		first[i] = _count
		var k := h.kind[i]
		var p: CityPiece = CityKit.piece(k.id) if CityKit.has(k.id) else null
		var paint := (p.paint if p else SURFACE[0]) * h.tint[i]
		for q in k.box_size.size():
			if _blocks(p, k.box_size[q]):
				_add_box(h.rest[i] * k.box_xf[q], k.box_size[q], paint)
		if p and not p.lamps.is_empty():
			with[i] = _take_lamps(p, h.rest[i], h.tint[i])
		if first[i] < _count or with.has(i):
			for b in _blocks_in(h.box[i].grow(0.6)):
				_in[b].append(me * 65536 + i)
	first[h.count] = _count
	_houses.append(h)
	_first.append(first)
	_cuts.append({})
	_lamps_in.append(with)

static func _blocks_in(area: AABB) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := Vector3i(((area.position - CORNER) / BLOCK).floor()).clamp(Vector3i.ZERO, BLOCKS)
	var e := Vector3i(((area.end - CORNER) / BLOCK).floor()).clamp(-Vector3i.ONE, BLOCKS - Vector3i.ONE)
	for z in range(a.z, e.z + 1):
		for y in range(a.y, e.y + 1):
			for x in range(a.x, e.x + 1):
				out.append(x + BLOCKS.x * (y + BLOCKS.y * z))
	return out

## Which blocks have something in them or beside them. The open sky needs hardly any work.
func _look_round() -> void:
	for b in ALL_BLOCKS:
		if _in[b].is_empty() and b / BLOCKS.x % BLOCKS.y > 0:
			continue
		var c := Vector3(b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y)) * BLOCK + CORNER
		for q in _blocks_in(AABB(c - Vector3.ONE, Vector3.ONE * (BLOCK + 2.0))):
			_walls[q] = 1

## Every block knows the sixteen lamps that matter most to it.
func _share_lamps() -> PackedByteArray:
	var best := {}
	for id in _lamp_rows.size() / 12:
		var o := id * 12
		var at := Vector3(_lamp_rows[o], _lamp_rows[o + 1], _lamp_rows[o + 2])
		var r := _lamp_rows[o + 7]
		var power := maxf(_lamp_rows[o + 8], maxf(_lamp_rows[o + 9], _lamp_rows[o + 10])) * (_lamp_rows[o + 4] * _lamp_rows[o + 6] + _lamp_rows[o + 4] * _lamp_rows[o + 5] + _lamp_rows[o + 5] * _lamp_rows[o + 6])
		var a := Vector3i(((at - Vector3.ONE * r) / BLOCK).floor()).clamp(Vector3i.ZERO, BLOCKS - Vector3i.ONE)
		var b := Vector3i(((at + Vector3.ONE * r) / BLOCK).floor()).clamp(Vector3i.ZERO, BLOCKS - Vector3i.ONE)
		for z in range(a.z, b.z + 1):
			for y in range(a.y, b.y + 1):
				for x in range(a.x, b.x + 1):
					var mid := (Vector3(x, y, z) + Vector3.ONE * 0.5) * BLOCK
					var d := maxf(mid.distance_to(at) - BLOCK * 0.6, 1.0)
					var key := _block(Vector3i(x, y, z))
					if not best.has(key):
						best[key] = []
					(best[key] as Array).append([power / (d * d), id])
	var out := PackedInt32Array()
	out.resize(BLOCKS.x * BLOCKS.y * BLOCKS.z * LAMPS_EACH)
	out.fill(-1)
	for key: int in best:
		var l: Array = best[key]
		if l.size() > LAMPS_EACH:
			l.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
		for i in mini(l.size(), LAMPS_EACH):
			out[key * LAMPS_EACH + i] = l[i][1]
	return out.to_byte_array()

static func _block(b: Vector3i) -> int:
	return b.x + BLOCKS.x * (b.y + BLOCKS.y * b.z)

# ================================================================ the card's side (render thread)

func _build(boxes: PackedByteArray, n: int, lamp_bytes: PackedByteArray, lamps_of: PackedByteArray) -> void:
	var file := load("res://look/light/light.glsl") as RDShaderFile
	if file == null or not file.base_error.is_empty():
		push_error("The light volume's shader does not load: %s" % (file.base_error if file else "no file"))
		return
	_buf[&"brick"] = _rd.storage_buffer_create(CELLS.x * CELLS.y * CELLS.z / 8 * 16, PackedByteArray())
	_buf[&"box"] = _rd.storage_buffer_create((MOST_BOXES + 1) * 64)
	if n > 0:
		_rd.buffer_update(_buf[&"box"], 0, boxes.size(), boxes)
	_buf[&"todo"] = _rd.storage_buffer_create((MOST_BOXES + 1) * 8)
	_buf[&"lamp"] = _rd.storage_buffer_create(maxi(lamp_bytes.size(), 48), lamp_bytes if lamp_bytes.size() > 0 else PackedByteArray())
	_buf[&"of"] = _rd.storage_buffer_create(lamps_of.size(), lamps_of)
	_buf[&"work"] = _rd.storage_buffer_create(BLOCKS.x * BLOCKS.y * BLOCKS.z * 16)
	_buf[&"world"] = _rd.uniform_buffer_create(80, _world())
	var f := RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = CELLS.x; f.height = CELLS.y; f.depth = CELLS.z * 7
	f.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_tex[&"light"] = _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(_tex[&"light"], Color(0, 0, 0, 0), 0, 1, 0, 1)
	f = RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = CELLS.x; f.height = CELLS.y; f.depth = CELLS.z
	f.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_tex[&"paint"] = _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(_tex[&"paint"], Color(0, 0, 0, 0), 0, 1, 0, 1)
	f.format = RenderingDevice.DATA_FORMAT_R8G8_UNORM
	f.mipmaps = 2
	f.usage_bits |= RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_tex[&"sun"] = _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(_tex[&"sun"], Color(0, 0, 0, 0), 0, 2, 0, 1)
	for m in 2:
		_tex[StringName("sun%d" % m)] = _rd.texture_create_shared_from_slice(RDTextureView.new(), _tex[&"sun"], 0, m, 1, RenderingDevice.TEXTURE_SLICE_3D)
	var st := RDSamplerState.new()
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_buf[&"clamp"] = _rd.sampler_create(st)
	st.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_buf[&"round"] = _rd.sampler_create(st)
	var sky_tex: RID = RenderingServer.texture_get_rd_texture((load("res://city/sky/evening.exr") as Texture2D).get_rid())
	var all: Array[RDUniform] = []
	for u: Array in [[0, &"brick"], [3, &"box"], [4, &"todo"], [5, &"lamp"], [6, &"of"], [7, &"work"]]:
		all.append(_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, u[0], [_buf[u[1]]]))
	all.append(_uniform(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 8, [_buf[&"world"]]))
	for u: Array in [[1, &"light"], [2, &"paint"], [11, &"sun0"], [12, &"sun1"]]:
		all.append(_uniform(RenderingDevice.UNIFORM_TYPE_IMAGE, u[0], [_tex[u[1]]]))
	all.append(_uniform(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 9, [_buf[&"round"], sky_tex]))
	all.append(_uniform(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 10, [_buf[&"clamp"], _tex[&"sun"]]))
	for step: StringName in [&"clear", &"splat", &"far", &"sun", &"blur", &"light"]:
		var spirv := file.get_spirv(step)
		if spirv.compile_error_compute != "":
			push_error("The light volume's step '%s': %s" % [step, spirv.compile_error_compute])
			return
		var shader := _rd.shader_create_from_spirv(spirv, "light volume: " + step)
		_pipe[step] = [shader, _rd.compute_pipeline_create(shader), _rd.uniform_set_create(all, shader, 0)]
	_run(&"clear", _push(1), BLOCKS)
	if n > 0:
		var list := PackedInt32Array()
		list.resize(n * 2)
		for i in n:
			list[i * 2] = i
			list[i * 2 + 1] = -1             # everywhere
		_rd.buffer_update(_buf[&"todo"], 0, n * 8, list.to_byte_array())
		_run(&"splat", _push(), Vector3i(n, 1, 1))
	for a in 3:
		_run(&"far", _push(a), Vector3i(BRICKS.x / 8, BRICKS.y / 5, BRICKS.z / 8))
	_seen.texture_rd_rid = _tex[&"light"]
	_live = true
	RenderingServer.global_shader_parameter_set(&"light_box", _seen)
	_switch(on)

func _uniform(type: RenderingDevice.UniformType, binding: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	for i: RID in ids:
		u.add_id(i)
	return u

func _world() -> PackedByteArray:
	var sun := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	var from := CityLayout.SUN_FROM.normalized()
	var c := Color(4.2, 3.0, 1.85)
	if sun:
		var l := sun.light_color.srgb_to_linear() * sun.light_energy
		c = Color(l.r, l.g, l.b)
	return PackedFloat32Array([from.x, from.y, from.z, 0.0, c.r, c.g, c.b, 0.0, sky.r, sky.g, sky.b, lamps,
		ground.r, ground.g, ground.b, bounce, 0.0, 0.0, 0.0, 0.0]).to_byte_array()

func _push(step := 0, rays := 0, turn := Quaternion.IDENTITY, seed_ := 0) -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(64)
	p.encode_s32(0, step)
	p.encode_float(32, turn.x); p.encode_float(36, turn.y); p.encode_float(40, turn.z); p.encode_float(44, turn.w)
	p.encode_u32(48, rays)
	p.encode_u32(52, seed_)
	return p

func _run(step: StringName, push: PackedByteArray, groups: Vector3i) -> void:
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe[step][1])
	_rd.compute_list_bind_uniform_set(l, _pipe[step][2], 0)
	_rd.compute_list_set_push_constant(l, push, push.size())
	_rd.compute_list_dispatch(l, groups.x, groups.y, groups.z)
	_rd.compute_list_end()

func _free_all() -> void:
	_live = false
	if _rd == null:
		return
	for q: Array in _pipe.values():
		_rd.free_rid(q[0])                  # takes its pipeline and its set along
	for key: StringName in [&"sun0", &"sun1", &"light", &"paint", &"sun"]:
		if _tex.has(key):
			_rd.free_rid(_tex[key])
	for r: RID in _buf.values():
		_rd.free_rid(r)
	_pipe.clear(); _tex.clear(); _buf.clear()

# ================================================================ what is asked anew, and when

func _on_changed(area: AABB) -> void:
	if _live:
		for b in _blocks_in(area.grow(0.6)):
			_torn[b] = true

func _process(_dt: float) -> void:
	if not _live or not on or Quality.level == Quality.LOW:
		return
	var walls: Array = [] if _torn.is_empty() else _put_in_again()
	var work := PackedInt32Array()
	if not _pick(work):
		_go_on(work)
	var n := work.size() / 4
	quiet = n == 0 and walls.is_empty()
	if quiet:
		return
	_round += 1
	var turn := Quaternion(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(), randf() * TAU)
	RenderingServer.call_on_render_thread(_send.bind(walls, work.to_byte_array(), n, turn, _round))

## Puts the walls that still stand into the blocks where something broke. What it answers with goes
## to the card: [blocks, boxes for them, new boxes, where those go, lamps that went out].
func _put_in_again() -> Array:
	var now_ := PackedInt32Array()
	for b: int in _torn:
		now_.append(b)
		if now_.size() >= WALLS_AT_ONCE:
			break
	var blocks := PackedInt32Array()
	var list := PackedInt32Array()
	var from := _count
	var out := PackedInt32Array()
	for b in now_:
		_torn.erase(b)
		blocks.append_array([b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y), 0])
		for key in _in[b]:
			var at := key >> 16
			var h := _houses[at]
			var p := key & 65535
			if not is_instance_valid(h):
				continue
			var lost := true
			if h.state[p] == Breakable.WHOLE:
				lost = false
				for i in range(_first[at][p], _first[at][p + 1]):
					list.append(i)
					list.append(b)
			elif h.state[p] == Breakable.CUT and h.bits.has(p):
				var bits: Breakable.Bits = h.bits[p]
				lost = bits.held * 2 < bits.where.size()
				if _first[at][p] < _first[at][p + 1]:
					if not _cuts[at].has(p):
						_cuts[at][p] = _cut_boxes(h, p)
					var o: int = _cuts[at][p]
					if o >= 0:
						for c in bits.where.size():
							if bits.where[c] == h.home_slot:
								list.append(o + c)
								list.append(b)
			if lost and _lamps_in[at].has(p):
				out.append_array(_lamps_in[at][p])
				_lamps_in[at].erase(p)
		_light_again(b)
	if list.size() / 2 > MOST_BOXES:
		list.resize(MOST_BOXES * 2)
	var fresh := _rows.to_byte_array()
	_rows.clear()
	return [blocks.to_byte_array(), list.to_byte_array(), fresh, from, out]

## The boxes of a part that has been cut up, one a chunk. -1: there is no room left for them.
func _cut_boxes(h: Breakable, p: int) -> int:
	var k := h.kind[p]
	if _count + k.n > MOST_BOXES:
		return -1
	var o := _count
	var piece: CityPiece = CityKit.piece(k.id) if CityKit.has(k.id) else null
	var paint := (piece.paint if piece else SURFACE[0]) * h.tint[p]
	for c in k.n:
		_add_box(h.rest[p] * Transform3D(Basis.IDENTITY, k.mid[c]), k.half[c] * 1.7, paint)
	return o

## Something broke in this block: the air round it, and wherever the sun now falls through it.
func _light_again(b: int) -> void:
	var at := Vector3i(b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y))
	for z in range(maxi(at.z - 2, 0), mini(at.z + 3, BLOCKS.z)):
		for y in range(maxi(at.y - 2, 0), mini(at.y + 3, BLOCKS.y)):
			for x in range(maxi(at.x - 2, 0), mini(at.x + 3, BLOCKS.x)):
				var far := maxi(absi(x - at.x), maxi(absi(y - at.y), absi(z - at.z)))
				_ask(x + BLOCKS.x * (y + BLOCKS.y * z), 1 if far < 2 else 4)
	var down := -CityLayout.SUN_FROM.normalized() * BLOCK
	var box := AABB(Vector3(at) * BLOCK + CORNER + Vector3.ONE, Vector3.ONE * (BLOCK - 2.0))
	while box.end.y > 0.0:
		box.position += down
		for q in _blocks_in(box):
			_ask(q, 2)

## Puts a block in the queue: near the camera first, and those with fewer rounds behind them.
func _ask(b: int, round_: int) -> void:
	if _waits[b] > 0 and _rounds[b] <= round_:
		return
	if _walls[b] == 0:
		round_ = maxi(round_, TRUST.size() - 3)
	_rounds[b] = round_
	_line_up(b, _nearness(b) + round_)

func _line_up(b: int, place: int) -> void:
	place = mini(place, RINGS - 1)
	_waits[b] = place + 1
	_queue[place].append(b)

func _nearness(b: int) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0
	var mid := (Vector3(b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y)) + Vector3.ONE * 0.5) * BLOCK + CORNER
	return int(cam.global_position.distance_to(mid) / 12.0)

## This frame's blocks from the queue.
func _pick(work: PackedInt32Array) -> bool:
	var again := PackedInt32Array()
	var many := 0
	for place in RINGS:
		var q := _queue[place]
		while many < _per_frame and not q.is_empty():
			var b := q[-1]
			q.resize(q.size() - 1)
			if _waits[b] != place + 1:          # it was asked for again and waits elsewhere
				continue
			var r := _rounds[b]
			work.append_array([b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y), _halves(TRUST[r], LEAN[r])])
			_waits[b] = 0
			if r + 1 < TRUST.size():
				_rounds[b] = r + 1
				again.append(b)
				again.append(place + 1)
			many += 1
		_queue[place] = q
		if many >= _per_frame:
			break
	for i in range(0, again.size(), 2):
		_line_up(again[i], again[i + 1])
	return many > 0

## The first rounds over the whole block: behind the loading picture, and then on in what play leaves.
func _go_on(work: PackedInt32Array) -> void:
	if _sweep_round >= TRUST.size():
		return
	var n := _per_frame if settled else _batch
	var how := _halves(TRUST[_sweep_round], LEAN[_sweep_round])
	while n > 0 and _sweep < ALL_BLOCKS:
		var b := _sweep
		_sweep += 1
		if _sweep_round > 0 and _walls[b] == 0:
			continue
		work.append_array([b % BLOCKS.x, b / BLOCKS.x % BLOCKS.y, b / (BLOCKS.x * BLOCKS.y), how])
		n -= 1
	if _sweep >= ALL_BLOCKS:
		_sweep = 0
		_sweep_round += 1
		settled = settled or _sweep_round >= 3

static func _halves(a: float, b: float) -> int:
	var p := PackedByteArray()
	p.resize(4)
	p.encode_half(0, a)
	p.encode_half(2, b)
	return p.decode_s32(0)

## On the render thread: the walls first, then the light.
func _send(walls: Array, work: PackedByteArray, n: int, turn: Quaternion, round_: int) -> void:
	if not _live:
		return
	if not walls.is_empty():
		var blocks: PackedByteArray = walls[0]
		var list: PackedByteArray = walls[1]
		var fresh: PackedByteArray = walls[2]
		if not fresh.is_empty():
			_rd.buffer_update(_buf[&"box"], walls[3] * 64, fresh.size(), fresh)
		for id: int in walls[4]:
			_rd.buffer_clear(_buf[&"lamp"], id * 48 + 12, 4)
		_rd.buffer_update(_buf[&"work"], 0, blocks.size(), blocks)
		_run(&"clear", _push(), Vector3i(blocks.size() / 16, 1, 1))
		if not list.is_empty():
			_rd.buffer_update(_buf[&"todo"], 0, list.size(), list)
			_run(&"splat", _push(), Vector3i(list.size() / 8, 1, 1))
	if n > 0:
		_rd.buffer_update(_buf[&"work"], 0, work.size(), work)
		var p := _push(0, RAYS, turn, round_)
		_run(&"sun", p, Vector3i(n, 8, 1))
		_run(&"blur", p, Vector3i(n, 1, 1))
		_run(&"light", p, Vector3i(n, 8, 1))
