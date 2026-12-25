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
## It outlives a restart: the block that goes up again is the same one, so only the places that broke
## in the last play are asked again.
## The card does all of the work (look/light/light.glsl). Without a card the materials fall back to
## Godot's own light. The lowest quality gets it the cheap way: a third of the time after a hit, and no
## houses in the mirrors; and it is the first thing to go when even that is too much (`wanted`).
##
##   LightVolume.begin(), LightVolume.rest()    the block goes up, and goes away (city/sky/sky.gd)
##   LightVolume.add_lamp(at, size, light)      a lamp that belongs to no building part (before it starts);
##                                              it answers with the lamp's number
##   LightVolume.lamp_out(number)               it was smashed, or is no longer there
##   await LightVolume.wait()                   until the first light has been worked out (behind a cover)
##   ... -- --light                             use it although no card is there (pictures in software)
##   ... -- --volume=0                          do without it (to see what it costs)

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
## beside it. The first two are believed as they are: every round carries the light one wall further,
## and a room is lit by light that has met three or four. After a hit it begins at NEW.
const TRUST: Array[float] = [1.0, 1.0, 0.6, 0.5, 0.4, 0.32, 0.26, 0.21, 0.17, 0.14, 0.12, 0.10]
const NEW := 2
const LEAN: Array[float] = [0.0, 0.2, 0.35, 0.5, 0.6, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7]
const FIRST := 3                                ## Rounds over everything before the cover lifts,
const FIRST_MOST := 6                           ## and so many when the card has them done within
const FIRST_MS := 1000                          ## a second.
const SHARE: Array[float] = [0.35, 0.8, 1.0]    ## How much of `budget` a quality level gives it.
## The colors the surfaces have on average (city/textures, linear), by number.
const SURFACE: Array[Color] = [
	Color(0.34, 0.34, 0.33), Color(0.28, 0.29, 0.30), Color(0.63, 0.61, 0.55), Color(0.20, 0.09, 0.07), Color(0.46, 0.38, 0.27),
	Color(0.59, 0.59, 0.58), Color(0.32, 0.33, 0.34), Color(0.16, 0.05, 0.02), Color(0.47, 0.45, 0.43), Color(0.04, 0.04, 0.04),
	Color(0.23, 0.23, 0.22), Color(0.18, 0.17, 0.16), Color(0.40, 0.36, 0.30), Color(0.22, 0.14, 0.10), Color(0.28, 0.27, 0.28),
	Color(0.29, 0.28, 0.25), Color(0.15, 0.10, 0.05), Color(0.07, 0.07, 0.07), Color(0.38, 0.34, 0.15), Color(0.15, 0.15, 0.16),
	Color(0.21, 0.10, 0.08), Color(0.22, 0.22, 0.21), Color(0.31, 0.30, 0.27), Color(0.05, 0.05, 0.05), Color(0.33, 0.28, 0.23),
	Color(0.09, 0.10, 0.03), Color(0.19, 0.18, 0.17), Color(0.25, 0.23, 0.20), Color(0.80, 0.80, 0.80), Color(0.3, 0.3, 0.3),
	Color(0.3, 0.3, 0.3), Color(0.3, 0.3, 0.3)]

static var now: LightVolume
static var _lasting: LightVolume        # the one that outlives restarts
static var _more_lamps: Array[Array] = []
## On the lowest quality it waits until a real card has said what it costs there: `--volume=low` has it.
static var on_low := false
static var _too_much := false           # the lowest quality could not carry it: not again in this run of the game

var settled := false
var quiet := true                       ## Nothing left to do.
var budget := 1.2                       ## Milliseconds of the card's time a frame during play.
var on := true
var shown := 0.0                        ## How much of it is seen: it fades in once it is worked out.

# what makes the light
var sky := Color(1.0, 1.0, 1.0)         ## Tints and turns up the light of the sky.
var bounce := 1.0                       ## How much light a surface throws back (1 = what its color says).
var lamps := 9.0                        ## Lamps do more in a room than their own brightness lets on.
var ground := Color(0.10, 0.10, 0.10)   ## What the streets look like from afar.
var least := Color(0.050, 0.054, 0.066) ## So much light there is in the darkest corner.

var _rd: RenderingDevice
var _pipe := {}                         # step -> [shader, pipeline, uniform set]
var _buf := {}
var _tex := {}
var _seen := Texture3DRD.new()          # the light, for everything that is drawn
var _stands := Texture3DRD.new()        # the color of what stands in each metre, for mirrors
var _live := false                      # the card's side stands
var _resting := false                   # no block stands
var _rows := PackedFloat32Array()       # boxes on their way to the card, 16 numbers each
var _count := 0                         # boxes the card has
var _lamp_rows := PackedFloat32Array()  # lamps, 12 numbers each
var _lamp_count := 0
var _bunches := {}                      # piece -> its lamps, [middle, size, light]
var _houses: Array[Breakable] = []
var _first: Array[PackedInt32Array] = []    # per house: the first box of each part
var _cuts: Array[Dictionary] = []           # per house: part -> first box of its chunks
var _lamps_in: Array[Dictionary] = []       # per house: part -> its lamps
var _in: Array[PackedInt32Array] = []       # per block: the parts in it, house * 65536 + part
var _walls := PackedByteArray()             # per block: 1 = there are walls in it or beside it
var _whole := 0                             # boxes of the whole block, before anything was cut up
var _is := 0                                # which block this is: a sum over all of its parts

var _torn := {}                         # blocks whose walls have to be put in again
var _broken := {}                       # blocks whose walls are no longer those of the whole block
var _moved := {}                        # blocks whose light is no longer that of the whole block
var _dark := {}                         # lamps that went out: lamp -> [house, part], or [] when it hung on none
var _out := PackedInt32Array()          # lamps that hung on no part, on their way out
var _more_from := 0                     # the number of the first of those
var _queue: Array[PackedInt32Array] = []    # blocks that wait for light, by place in the queue
var _waits := PackedByteArray()         # per block: its place in the queue + 1, 0 = its light is right
var _rounds := PackedByteArray()        # per block: rounds done
var _sweep := 0                         # where the first rounds over everything stand
var _sweep_round := 0
var _round := 0
var _batch := 120                       # blocks a frame while nobody plays yet
var _per_frame := 10                    # blocks a frame during play
var _pace := 0.0                        # blocks the card does in a millisecond, as measured
var _measure := true
var _began := 0                         # when the first round began
var _sun_is := Color(4.2, 2.02, 0.68)
var _held_was := 0                      # how often the processor had been held back when this quality began

static func add_lamp(at: Vector3, size: Vector3, light: Color) -> int:
	_more_lamps.append([at, size, light])
	return _more_lamps.size() - 1

static func lamp_out(number: int) -> void:
	if is_instance_valid(now) and now._live and not now._resting and number >= 0 and number < _more_lamps.size():
		now._out.append(number)
		for b in _blocks_in(AABB(_more_lamps[number][0], Vector3.ZERO)):
			now._torn[b] = true

## The block goes up in this frame. The first time everything is worked out, after that only what
## was broken when the last one went away.
static func begin() -> void:
	if is_instance_valid(_lasting):
		now = _lasting
		now.settled = false
		now._again.call_deferred()      # the buildings go up in this same frame
	else:
		_lasting = LightVolume.new()
		now = _lasting
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(now)

## The block goes away: the title, another scene, or the same one again.
static func rest() -> void:
	if is_instance_valid(_lasting):
		_lasting._resting = true
		_lasting._show(0.0)
		_lasting._houses.clear()
	_more_lamps.clear()

## Waits until the first light is worked out. Comes back at once where there is none to wait for.
static func wait() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	while now != null and now.wanted() and not now.settled:
		await tree.process_frame
	if now != null and now.wanted() and now._live:
		now._show(1.0)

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
	_let_go()

func _let_go() -> void:
	RenderingServer.global_shader_parameter_set(&"light_on", 0.0)
	RenderingServer.global_shader_parameter_set(&"light_box", null)
	RenderingServer.global_shader_parameter_set(&"light_paint", null)
	_seen = null                        # lets go of the textures before the textures themselves go
	_stands = null
	RenderingServer.call_on_render_thread(_free_all)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	on = str(Game.args.get("volume", "1")) != "0"
	on_low = on_low or str(Game.args.get("volume", "1")) == "low"
	Wreck.changed.connect(_on_changed)
	Quality.changed.connect(_on_level)
	_start.call_deferred()              # the buildings go up in this same frame

## On the lowest quality it goes when the picture is already as coarse as it gets, or when the laptop
## got too little power there twice: nothing else is left to take away.
func wanted() -> bool:
	_held_was = mini(_held_was, Quality.held)      # that count begins again with every loading
	if Quality.level == Quality.LOW and (Quality.held >= _held_was + 2 or Quality.scale < 0.55):
		_too_much = true
	return on and (Quality.level != Quality.LOW or (on_low and not _too_much))

func _on_level(_level: int) -> void:
	_held_was = Quality.held
	_tell()

func _show(much: float) -> void:
	if much != shown:
		shown = much
		RenderingServer.global_shader_parameter_set(&"light_on", smoothstep(0.0, 1.0, much))

# ================================================================ what the block is made of

func _start() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null or RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU and not Game.args.has("light"):
		settled = true
		set_process(false)
		return
	var t0 := Time.get_ticks_usec()
	_is = _sum()
	_gather()
	var boxes := _rows.to_byte_array()
	_rows.clear()
	RenderingServer.call_on_render_thread(_build.bind(boxes, _count, _lamp_rows.to_byte_array(), _lamp_count, _world()))
	print("Light: %d boxes, %d lamps, %.1f ms" % [_count, _lamp_count, (Time.get_ticks_usec() - t0) / 1000.0])

## Everything that keeps light out or gives some off.
func _gather() -> void:
	if Wreck.houses.is_empty():
		for plan: CityPlan in CityPlans.all():
			_take_plan(plan)
	else:
		for h in _standing():
			_take_house(h)
	_more_from = _lamp_rows.size() / 12
	for l in _more_lamps:
		_add_lamp(l[0], l[1], l[2])
	_lamp_count = _lamp_rows.size() / 12
	_whole = _count
	_look_round()

## The houses, without what moves (a train, a crane's arm).
static func _standing() -> Array[Breakable]:
	return Wreck.houses.filter(func(h: Breakable) -> bool: return h.frame == null)

static func _sum() -> int:
	var all := [_more_lamps]
	for h in _standing():
		all.append_array([h.count, h.rest, h.tint])
	return hash(all)

## The block stands again. If it is the same one, what broke in the last play is put right again and
## the rest of the light still holds.
func _again() -> void:
	_resting = false
	_began = 0
	if not _live:
		if _rd == null:
			settled = true
		return
	if _sum() != _is or Wreck.houses.is_empty():
		_let_go()
		_forget()
		_start()
		return
	_houses = _standing()
	_count = _whole
	_rows.clear()
	for c in _cuts:
		c.clear()
	for id: int in _dark:
		var where: Array = _dark[id]
		if where.is_empty():
			continue
		if not _lamps_in[where[0]].has(where[1]):
			_lamps_in[where[0]][where[1]] = PackedInt32Array()
		_lamps_in[where[0]][where[1]].append(id)
	RenderingServer.call_on_render_thread(_lamps_on.bind(_dark.keys()))
	_dark = {}
	_out.clear()
	_torn.merge(_broken)
	_broken = {}
	for i in RINGS:
		_queue[i] = PackedInt32Array()
	_waits.fill(0)
	var moved := _moved
	_moved = {}
	for b: int in moved:
		_rounds[b] = 0 if _walls[b] == 1 else TRUST.size() - 3
		_line_up(b, 0)

func _forget() -> void:
	_rows.clear(); _lamp_rows.clear()
	_count = 0; _lamp_count = 0
	_bunches.clear(); _houses.clear(); _first.clear(); _cuts.clear(); _lamps_in.clear()
	_in.clear(); _in.resize(ALL_BLOCKS)
	_walls.fill(0); _waits.fill(0); _rounds.fill(0)
	_torn.clear(); _broken.clear(); _moved.clear(); _dark.clear(); _out.clear()
	_queue.clear(); _queue.resize(RINGS)
	_sweep = 0; _sweep_round = 0
	_seen = Texture3DRD.new()
	_stands = Texture3DRD.new()

## Glass lets light through, and thin rods, rails and wires do not keep any out.
static func _blocks(stuff: StringName, size: Vector3) -> bool:
	if stuff == &"glass":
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

## The lamps on one part.
func _take_lamps(p: CityPiece, t: Transform3D, tint: Color) -> PackedInt32Array:
	if not _bunches.has(p):
		_bunches[p] = _bunch(p.lamps)
	var out := PackedInt32Array()
	var b := t.basis
	for l: Array in _bunches[p]:
		var size: Vector3 = l[1]
		var c: Color = l[2]
		out.append(_add_lamp(t * (l[0] as Vector3), (b.x * size.x).abs() + (b.y * size.y).abs() + (b.z * size.z).abs(),
			Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)))
	return out

## Glowing things that sit close together (the letters of a sign, the panes of a shop) shine as one.
## In: [middle, size, color, surface, glow]. Out: [middle, size, light].
static func _bunch(lamps_: Array[Array]) -> Array[Array]:
	var by := {}
	for l in lamps_:
		var at: Vector3 = l[0]
		var size: Vector3 = l[1]
		var c: Color = l[2]
		var s := SURFACE[l[3]]
		var k: float = l[4] * 2.2
		var area := size.x * size.y + size.y * size.z + size.z * size.x
		var light := Color(s.r * c.r * k, s.g * c.g * k, s.b * c.b * k) * area
		var key := Vector3i((at / 2.6).round()) if maxf(size.x, maxf(size.y, size.z)) < 2.0 else Vector3i((at * 10.0).round()) * 1000
		if by.has(key):
			var e: Array = by[key]
			e[0] = (e[0] as AABB).merge(AABB(at - size * 0.5, size))
			e[1] += light
		else:
			by[key] = [AABB(at - size * 0.5, size), light]
	var out: Array[Array] = []
	for e: Array in by.values():
		var a: AABB = e[0]
		var s := a.size
		out.append([a.get_center(), s, (e[1] as Color) / maxf(s.x * s.y + s.y * s.z + s.z * s.x, 0.0001)])
	return out

func _take_plan(plan: CityPlan) -> void:
	for part: CityPart in plan.parts:
		var p := CityKit.piece(part.piece)
		var t := plan.xf * part.xf
		for i in p.box_size.size():
			if _blocks(p.stuff, p.box_size[i]):
				_add_box(t * p.box_xf[i], p.box_size[i], p.paint * part.tint)
		if not p.lamps.is_empty():
			_take_lamps(p, t, part.tint)

func _take_house(h: Breakable) -> void:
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
			if _blocks(k.stuff, k.box_size[q]):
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

# ================================================================ the card's side (render thread)

func _build(boxes: PackedByteArray, n: int, lamp_bytes: PackedByteArray, lamp_n: int, world: PackedByteArray) -> void:
	var file := load("res://look/light/light.glsl") as RDShaderFile
	if file == null or not file.base_error.is_empty():
		push_error("The light volume's shader does not load: %s" % (file.base_error if file else "no file"))
		settled = true                       # The game goes on without it: nobody waits for this light.
		return
	_buf[&"brick"] = _rd.storage_buffer_create(CELLS.x * CELLS.y * CELLS.z / 8 * 16, PackedByteArray())
	_buf[&"box"] = _rd.storage_buffer_create((MOST_BOXES + 1) * 64)
	if n > 0:
		_rd.buffer_update(_buf[&"box"], 0, boxes.size(), boxes)
	_buf[&"todo"] = _rd.storage_buffer_create((MOST_BOXES + 1) * 8)
	_buf[&"lamp"] = _rd.storage_buffer_create(maxi(lamp_bytes.size(), 48), lamp_bytes if lamp_bytes.size() > 0 else PackedByteArray())
	_buf[&"of"] = _rd.storage_buffer_create(ALL_BLOCKS * LAMPS_EACH * 4)
	_buf[&"work"] = _rd.storage_buffer_create(BLOCKS.x * BLOCKS.y * BLOCKS.z * 16)
	_buf[&"world"] = _rd.uniform_buffer_create(80, world)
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
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_tex[&"paint"] = _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(_tex[&"paint"], Color(0, 0, 0, 0), 0, 1, 0, 1)
	f.format = RenderingDevice.DATA_FORMAT_R8G8_UNORM
	f.mipmaps = 2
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
	for step: StringName in [&"clear", &"splat", &"far", &"share", &"sun", &"blur", &"light"]:
		var spirv := file.get_spirv(step)
		if spirv.compile_error_compute != "":
			push_error("The light volume's step '%s': %s" % [step, spirv.compile_error_compute])
			settled = true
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
	_run(&"share", _push(0, lamp_n), Vector3i(BLOCKS.x / 6, BLOCKS.y / 5, BLOCKS.z / 6))
	_seen.texture_rd_rid = _tex[&"light"]
	_stands.texture_rd_rid = _tex[&"paint"]
	_live = true
	RenderingServer.global_shader_parameter_set(&"light_box", _seen)
	RenderingServer.global_shader_parameter_set(&"light_paint", _stands)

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
	_sun_is = c
	_tell()
	RenderingServer.global_shader_parameter_set(&"light_from_sun", Vector4(from.x, from.y, from.z, 0.0))
	return PackedFloat32Array([from.x, from.y, from.z, 0.0, c.r, c.g, c.b, 0.0, sky.r, sky.g, sky.b, lamps,
		ground.r, ground.g, ground.b, bounce, least.r, least.g, least.b, 0.0]).to_byte_array()

## What the materials have to know: the sun, and whether they may take the trouble with mirrors.
func _tell() -> void:
	RenderingServer.global_shader_parameter_set(&"light_sun", Vector4(_sun_is.r, _sun_is.g, _sun_is.b, 0.0 if Quality.level == Quality.LOW else 1.0))
	_share()

func _share() -> void:
	if _pace > 0.0:
		_per_frame = clampi(int(_pace * budget * SHARE[Quality.level]), 3, 64)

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

func _lamps_on(which: Array) -> void:
	if _rd == null:
		return
	for id: int in which:
		_rd.buffer_update(_buf[&"lamp"], id * 48 + 12, 4, PackedFloat32Array([1.0]).to_byte_array())

# ================================================================ what is asked anew, and when

func _on_changed(area: AABB) -> void:
	if _live and not _resting:
		for b in _blocks_in(area.grow(0.6)):
			_torn[b] = true

func _process(dt: float) -> void:
	if not _live or _resting:
		return
	_show(move_toward(shown, 1.0 if settled and wanted() else 0.0, minf(dt, 0.05) / 0.6))
	if wanted():
		var job := next_job()
		if not quiet:
			_round += 1
			var turn := Quaternion(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(), randf() * TAU)
			RenderingServer.call_on_render_thread(_send.bind(job[0], job[1], turn, _round))

## What there is to do in this frame: [the walls to put in again, the blocks to light].
func next_job() -> Array:
	var walls: Array = [] if _torn.is_empty() else _put_in_again()
	var work := PackedInt32Array()
	if _began == 0:
		_began = Time.get_ticks_msec()
	if settled or _torn.is_empty():             # behind the cover the walls go first
		if not _pick(work):
			_go_on(work)
		if not settled and _sweep_round >= FIRST:
			settled = _sweep_round >= FIRST_MOST or Time.get_ticks_msec() - _began > FIRST_MS
			for r in FIRST:
				settled = settled and _queue[r].is_empty()
			if settled:
				print("Light: right after %.1f s (%d rounds over everything, %.0f blocks a millisecond of the card)" % [(Time.get_ticks_msec() - _began) / 1000.0, _sweep_round, _pace])
	quiet = work.is_empty() and walls.is_empty()
	return [walls, work]

## Puts the walls that still stand into the blocks where something broke. What it answers with goes
## to the card: [blocks, boxes for them, new boxes, where those go, lamps that went out].
func _put_in_again() -> Array:
	var now_ := PackedInt32Array()
	for b: int in _torn:
		now_.append(b)
		if now_.size() >= (WALLS_AT_ONCE if settled else 64):
			break
	var blocks := PackedInt32Array()
	var list := PackedInt32Array()
	var from := _count
	var out := PackedInt32Array()
	for id in _out:
		if not _dark.has(_more_from + id):
			_dark[_more_from + id] = []
			out.append(_more_from + id)
	_out.clear()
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
				for id: int in _lamps_in[at][p]:
					_dark[id] = [at, p]
				_lamps_in[at].erase(p)
		if settled:
			_broken[b] = true
			_light_again(b)
	if list.size() / 2 > MOST_BOXES:
		list.resize(MOST_BOXES * 2)
	var fresh := _rows
	_rows = PackedFloat32Array()
	return [blocks, list, fresh, from, out]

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
				_ask(x + BLOCKS.x * (y + BLOCKS.y * z), NEW if far < 2 else NEW + 3)
	var down := -CityLayout.SUN_FROM.normalized() * BLOCK
	var box := AABB(Vector3(at) * BLOCK + CORNER + Vector3.ONE, Vector3.ONE * (BLOCK - 2.0))
	while box.end.y > 0.0:
		box.position += down
		for q in _blocks_in(box):
			_ask(q, NEW + 1)

## Puts a block in the queue: near the camera first, and those with fewer rounds behind them.
func _ask(b: int, round_: int) -> void:
	if _waits[b] > 0 and _rounds[b] <= round_:
		return
	if _walls[b] == 0:
		round_ = maxi(round_, TRUST.size() - 3)
	_moved[b] = true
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
	var most := _per_frame if settled else _batch
	for place in RINGS:
		var q := _queue[place]
		while many < most and not q.is_empty():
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
		if many >= most:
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

static func _halves(a: float, b: float) -> int:
	var p := PackedByteArray()
	p.resize(4)
	p.encode_half(0, a)
	p.encode_half(2, b)
	return p.decode_s32(0)

## On the render thread: the walls first, then the light.
func _send(walls: Array, work: PackedInt32Array, turn: Quaternion, round_: int) -> void:
	if not _live:
		return
	if not walls.is_empty():
		var blocks: PackedInt32Array = walls[0]
		var list: PackedInt32Array = walls[1]
		var fresh: PackedFloat32Array = walls[2]
		if not fresh.is_empty():
			_rd.buffer_update(_buf[&"box"], walls[3] * 64, fresh.size() * 4, fresh.to_byte_array())
		for id: int in walls[4]:
			_rd.buffer_clear(_buf[&"lamp"], id * 48 + 12, 4)
		_rd.buffer_update(_buf[&"work"], 0, blocks.size() * 4, blocks.to_byte_array())
		_run(&"clear", _push(), Vector3i(blocks.size() / 4, 1, 1))
		if not list.is_empty():
			_rd.buffer_update(_buf[&"todo"], 0, list.size() * 4, list.to_byte_array())
			_run(&"splat", _push(), Vector3i(list.size() / 2, 1, 1))
	var n := work.size() / 4
	if n > 0:
		if _measure:
			_look_at_clock()
			_rd.capture_timestamp("light volume 0")
		_rd.buffer_update(_buf[&"work"], 0, work.size() * 4, work.to_byte_array())
		var p := _push(0, RAYS, turn, round_)
		_run(&"sun", p, Vector3i(n, 8, 1))
		_run(&"blur", p, Vector3i(n, 1, 1))
		_run(&"light", p, Vector3i(n, 8, 1))
		if _measure:
			_rd.capture_timestamp("light volume %d" % n)

## How long did the blocks of a few frames ago take the card? That sets how many it gets.
func _look_at_clock() -> void:
	var from := -1
	for i in _rd.get_captured_timestamps_count():
		var what := _rd.get_captured_timestamp_name(i)
		if not what.begins_with("light volume "):
			continue
		var n := int(what.substr(13))
		if n == 0:
			from = i
		elif from >= 0:
			var ms := (_rd.get_captured_timestamp_gpu_time(i) - _rd.get_captured_timestamp_gpu_time(from)) / 1000000.0
			if ms > 0.01:
				_pace = n / ms if _pace == 0.0 else lerpf(_pace, n / ms, 0.2)
				_share()
				_batch = clampi(int(_pace * 14.0), 40, 1500)
			return
