class_name Scenes
extends Node
## The scenes between the play: the picture behind the title, the opening, the Landlord's
## entrance and fall, and the ending. flow/main.gd and flow/story.gd call the five methods at the
## bottom and wait for them.
##
## The rules: any key or button ends a scene at once and leaves everything as if it had played
## through; nothing plays without a window or with --noscenes (a test sets `forced`).

const HINT_FROM := 0.9
const HINT_TO := 3.6

## Tests set this to play scenes without a window.
static var forced := false
## The whole opening was seen since the game was started: a restart gets the short one.
static var opened := false

var cam: Camera3D                    ## the scenes' own camera
var main: Node                       ## flow/main.gd sets it
var glass := SceneGlass.new()
var cradle: SuitCradle               ## the exo's place on the building site; stays there after the opening
var now: SceneShot                   ## the scene that runs, or null
var skipped := false                 ## the last scene was ended by a key
var wreck := Vector3.INF             ## where the Landlord lies

var _skip := false
var _t := 0.0
var _back: Camera3D                  ## who had the view before

func _init() -> void:
	name = &"Scenes"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = -50           # a scene that moves the exo speaks before the exo does

func _ready() -> void:
	add_child(glass)
	cam = Camera3D.new()
	cam.name = &"SceneCam"
	cam.near = 0.05
	cam.far = 1500.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)

func on() -> bool:
	return (forced or not Game.headless) and not Game.args.has("noscenes")

# ---------------------------------------------------------------- playing one

func play(shot: SceneShot) -> void:
	if now:                                    # one at a time: the older one ends first
		_skip = true
		while now:
			await get_tree().process_frame
	shot.scenes = self
	now = shot
	_skip = false
	skipped = false
	_t = 0.0
	glass.clear()
	glass.visible = true
	shot.begin()
	shot.run_cues(0.0)
	shot.frame(0.0, 0.0)
	while _t < shot.length and not _skip:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		if shot.waits():
			shot.frame(_t, 0.0)
			continue
		# Real seconds: slow motion slows the world, not the camera. A hitch does not jump.
		var dt := minf(get_process_delta_time() / maxf(Engine.time_scale, 0.001), 0.1)
		_t += dt
		shot.run_cues(_t)
		shot.frame(minf(_t, shot.length), dt)
		glass.tick(_t)
		glass.hint(SceneShot.part(_t, HINT_FROM, HINT_FROM + 0.4) * (1.0 - SceneShot.part(_t, HINT_TO, HINT_TO + 0.6)))
	skipped = _skip
	shot.finish()
	glass.visible = false
	now = null

func _physics_process(dt: float) -> void:
	if now:
		now.tick(dt)

func _input(e: InputEvent) -> void:
	if now == null or _t < now.hold or not is_skip(e, now.in_play):
		return
	_skip = true
	get_viewport().set_input_as_handled()
	Controls.take(e)                     # it is not a jump or a blow a moment later

## True for a key or button somebody pressed on purpose.
static func is_skip(e: InputEvent, in_play: bool) -> bool:
	if e.is_echo():
		return false
	if in_play:
		for a: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
			if e.is_action(a):
				return false
	if e is InputEventKey:
		var k := e as InputEventKey
		if not k.pressed or k.physical_keycode in [KEY_META, KEY_ALT, KEY_PRINT, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]:
			return false
		return not (k.physical_keycode >= KEY_F1 and k.physical_keycode <= KEY_F35) and not k.alt_pressed \
				and not (k.physical_keycode >= KEY_VOLUMEDOWN and k.physical_keycode <= KEY_LAUNCHF)
	if e is InputEventMouseButton:
		return e.pressed and e.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
	if e is InputEventJoypadButton:
		return e.pressed
	return false

# ---------------------------------------------------------------- the view

## The menu's concrete wall still stands before the picture: a scene begins when it breaks.
static func walled() -> bool:
	var w: Variant = Menu.get(&"wall")
	return w is Node and w.get(&"up") == true and (w.call(&"standing") if w.has_method(&"standing") else float(w.get(&"_burst")) < 0.0)

## My camera takes over; `give_back` hands the view to the exo.
func take_view(from := Transform3D.IDENTITY, fov := 60.0) -> void:
	cam.global_transform = from
	cam.fov = fov
	cam.make_current()

func give_back() -> void:
	cam.attributes = null
	var e := exo()
	if e and e.get(&"cam") is Camera3D:
		(e.get(&"cam") as Camera3D).make_current()

func exo() -> Node3D:
	return Game.exo if is_instance_valid(Game.exo) and Game.exo.is_inside_tree() else null

func control(yes: bool) -> void:
	var e := exo()
	if e:
		e.set(&"input_on", yes)

## The display inside the helmet; when it comes back it wakes line by line.
func display(yes: bool) -> void:
	var was: Variant = Hud.get(&"visible")
	Hud.set(&"visible", yes)
	if yes and was == false and Hud.has_method(&"wake"):
		Hud.call(&"wake")

## How bright my camera sees the block: 1 is as the pilot sees it.
func light(share: float) -> void:
	if cam.attributes == null:
		cam.attributes = CameraAttributesPractical.new()
	cam.attributes.exposure_multiplier = share

## Where the exo starts, and how high the ground is there.
func start_spot() -> Transform3D:
	if is_instance_valid(Game.city) and Game.city.has_method(&"spawn_point"):
		return Game.city.call(&"spawn_point", &"start")
	return Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 40))

func ground_under(p: Vector3, node: Node3D) -> float:
	var skip: Array[RID] = []
	if exo() is CollisionObject3D:
		skip.append((exo() as CollisionObject3D).get_rid())
	if cradle and cradle.step:
		skip.append(cradle.step.get_rid())
	var r := Phys.ray(node, p + Vector3.UP * 1.5, p + Vector3.DOWN * 6.0, Layers.WORLD, skip)
	return r.position.y if r else p.y - 0.4

func _cradle() -> SuitCradle:
	if not is_instance_valid(cradle):
		cradle = SuitCradle.new()
		Game.home().add_child(cradle)
		var at := start_spot()
		cradle.place(at, ground_under(at.origin, cradle))
	return cradle

# ---------------------------------------------------------------- the scenes

var _title: TitlePicture
var life: TitleLife                  ## what flies past the title; the one in the air may outlast it

## The camera and the picture behind the title menu.
func title(yes: bool) -> void:
	if not on():
		return
	if yes and _title == null:
		_title = TitlePicture.new()
		_title.scenes = self
		add_child(_title)
		flyers()
	elif not yes and _title:
		_title.queue_free()
		_title = null
		flyers().leave()
		cradle.body.visible = false            # the player stands in it now, whatever is played
		_let_out.call_deferred()

func flyers() -> TitleLife:
	if not is_instance_valid(life):
		life = TitleLife.new()
		life.scenes = self
		add_child(life)
	return life

## Whatever begins without the opening begins with the clamps open.
func _let_out() -> void:
	var e := exo()
	if now == null and is_instance_valid(life):
		life.queue_free()                      # in play it would be a robot nobody can hit
	if now == null and is_instance_valid(cradle) and e:
		cradle.done(e, e.global_position.distance_to(cradle.global_position) < SuitCradle.FREE_AT)

## Into the suit, and the suit wakes. At the end the player stands beside its frame.
func opening() -> void:
	if not on() or exo() == null:
		return
	await play(OpeningShot.new(opened))
	opened = true

## The Landlord comes up through the square. Afterwards it stands where Game.spawn put it.
func landlord_arrives(boss: Node3D) -> void:
	if not on() or not boss is Landlord:
		return
	await play(LandlordRises.new(boss))

## It falls. Afterwards the exo stands clear of it and looks at what is left.
func landlord_falls(boss: Node3D) -> void:
	if not on() or not boss is Landlord or exo() == null:
		return
	await play(LandlordDown.new(boss))

## The force field goes out, and a last look over the block. The picture lives on behind the card
## with the numbers. Lost: only the look.
func ending(won: bool, _numbers: Dictionary) -> void:
	if not on() or exo() == null:
		return
	await play(EndingShot.new(won))
