extends Node
## Autoload `Controls`: every action, on keyboard and mouse and on an Xbox-style controller.
## The game reads them with `Controls.down(&"grapple")` and `Controls.tapped(&"tether")`, never a key
## directly and not from `Input`: that one also has what was pressed in a menu.

const ACTIONS := {
	"move_left":    {"name": "Move", "keys": [KEY_A], "axis": [JOY_AXIS_LEFT_X, -1.0]},
	"move_right":   {"name": "Move", "keys": [KEY_D], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	"move_forward": {"name": "Move", "keys": [KEY_W], "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	"move_back":    {"name": "Move", "keys": [KEY_S], "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	"look_left":    {"name": "Look", "axis": [JOY_AXIS_RIGHT_X, -1.0]},
	"look_right":   {"name": "Look", "axis": [JOY_AXIS_RIGHT_X, 1.0]},
	"look_up":      {"name": "Look", "axis": [JOY_AXIS_RIGHT_Y, -1.0]},
	"look_down":    {"name": "Look", "axis": [JOY_AXIS_RIGHT_Y, 1.0]},
	"jump":         {"name": "Jump", "keys": [KEY_SPACE], "pad": [JOY_BUTTON_A]},
	"thrust":       {"name": "Dash", "keys": [KEY_SHIFT, KEY_V], "mouse": [MOUSE_BUTTON_XBUTTON2], "pad": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK]},
	"grapple":      {"name": "Grapple", "mouse": [MOUSE_BUTTON_RIGHT], "axis": [JOY_AXIS_TRIGGER_LEFT, 1.0]},
	"pile":         {"name": "Piledriver", "mouse": [MOUSE_BUTTON_LEFT], "axis": [JOY_AXIS_TRIGGER_RIGHT, 1.0]},
	# One button for the left hand: plate, palm and tearing things off. core/hands.gd decides which.
	"guard":        {"name": "Guard", "keys": [KEY_F, KEY_CTRL, KEY_C], "mouse": [MOUSE_BUTTON_XBUTTON1], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	# Its two old names, for prompts that still use them. Nothing reads them as buttons any more.
	"plate":        {"name": "Guard", "keys": [KEY_F, KEY_CTRL, KEY_C], "mouse": [MOUSE_BUTTON_XBUTTON1], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"palm":         {"name": "Guard", "keys": [KEY_F, KEY_CTRL, KEY_C], "mouse": [MOUSE_BUTTON_XBUTTON1], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"tether":       {"name": "Tether", "keys": [KEY_Q], "pad": [JOY_BUTTON_X]},
	"puck":         {"name": "Gravity Puck", "keys": [KEY_E], "pad": [JOY_BUTTON_Y]},
	"resonator":    {"name": "Resonator", "keys": [KEY_R], "pad": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK]},
	"reel_in":      {"name": "Reel in", "mouse": [MOUSE_BUTTON_WHEEL_UP], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	"reel_out":     {"name": "Reel out", "mouse": [MOUSE_BUTTON_WHEEL_DOWN], "pad": [JOY_BUTTON_DPAD_LEFT]},
	"cut":          {"name": "Cut all cables", "keys": [KEY_X], "pad": [JOY_BUTTON_DPAD_DOWN]},
	"sandbox":      {"name": "Free play menu", "keys": [KEY_TAB], "pad": [JOY_BUTTON_BACK]},
	"menu":         {"name": "Pause", "keys": [KEY_ESCAPE], "pad": [JOY_BUTTON_START]},
	"stats":        {"name": "Speed readout", "keys": [KEY_F3]},
}

## The whole manual: eight buttons and what each one does, for the pause screen. Nothing else has to
## be explained; the same words are used wherever the game speaks of a button.
const MANUAL: Array[Array] = [
	[&"jump", "Jump, twice"],
	[&"thrust", "Dash, three times"],
	[&"grapple", "Hold: hook"],
	[&"pile", "Hit, throw. Hold: ram"],
	[&"guard", "Hold: block, catch, grab"],
	[&"tether", "Tie two things"],
	[&"puck", "Pull it all in"],
	[&"resonator", "Shake it down"],
]

const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_START: "Menu", JOY_BUTTON_BACK: "View",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_XBUTTON1: "Side button", MOUSE_BUTTON_XBUTTON2: "Front side button", MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
}

## The player's last input came from a controller. Prompts read it.
var pad := false
signal device_changed(pad: bool)
var device := 0                ## which controller
var stick := PadFeel.new()     ## controls/pad_feel.gd: dead zones, curve, aim help
var rumble: Rumble             ## controls/rumble.gd: Controls.rumble.knock(0.6, 0.2, 0.15)

## Radians the right stick turns the eye this frame, x to the right, y up.
func look(exo: Node3D, dt: float) -> Vector2:
	return stick.look(exo, dt)

## A setting, or this when the settings do not know it yet.
func setting(name: StringName, otherwise: Variant) -> Variant:
	var v: Variant = Settings.get_value(name)
	return otherwise if v == null else v

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -200      # before everybody who asks `down` and `tapped`
	# The engine's own "pick this line" knows only keys.
	var pick := InputEventJoypadButton.new()
	pick.button_index = JOY_BUTTON_A
	InputMap.action_add_event(&"ui_accept", pick)
	# Not `_input`: a menu keeps the press it takes, and then the icons would not follow it.
	get_window().window_input.connect(_noticed)
	rumble = Rumble.new()
	rumble.name = "Rumble"
	add_child(rumble)
	for action: String in ACTIONS:
		var a: Dictionary = ACTIONS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k: Key in a.get("keys", []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for b: MouseButton in a.get("mouse", []):
			var e := InputEventMouseButton.new()
			e.button_index = b
			InputMap.action_add_event(action, e)
		for b: JoyButton in a.get("pad", []):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(action, e)
		if a.has("axis"):
			var e := InputEventJoypadMotion.new()
			e.axis = a.axis[0]
			e.axis_value = a.axis[1]
			InputMap.action_add_event(action, e)

## Is it held, for the game? A press shorter than a tick still counts as one tick of holding.
func down(action: StringName) -> bool:
	return (Input.is_action_pressed(action) or Input.is_action_just_pressed(action)) and not _menus.has(action)

## Was it pressed this tick, for the game?
func tapped(action: StringName) -> bool:
	return Input.is_action_just_pressed(action) and not _menus.has(action)

## This press is mine, not the game's, until it was let go: for a scene that is skipped with it.
func take(e: InputEvent) -> void:
	for name: String in ACTIONS:
		if e.is_action(name):
			_menus[StringName(name)] = true

var _menus := {}               # pressed in a menu: not the game's until it was let go
var _before := {}              # down since before the menu opened: still the game's
var _was_open := false

## The press that picks "Go on" is no jump and no blow, however long it is held.
func _physics_process(_dt: float) -> void:
	var open: bool = Menu.is_open()
	if not open and not _was_open and _menus.is_empty():
		return
	for name: String in ACTIONS:
		var a := StringName(name)
		if not Input.is_action_pressed(a) and not Input.is_action_just_pressed(a):
			_before.erase(a)
			_menus.erase(a)
		elif open and not _was_open:
			_before[a] = true
		elif (open or _was_open) and not _before.has(a):
			_menus[a] = true
	_was_open = open

func _noticed(e: InputEvent) -> void:
	var now := pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		now = true
		device = e.device
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		now = false
	if now != pad:
		pad = now
		device_changed.emit(pad)

## The button's name for the device in hand, for a prompt: `Controls.key(&"tether")` is "Q" or "X".
func key(action: StringName) -> String:
	var a: Dictionary = ACTIONS.get(String(action), {})
	if pad:
		for b: JoyButton in a.get("pad", []):
			return PAD_NAMES.get(b, "?")
		if a.has("axis"):
			match a.axis[0]:
				JOY_AXIS_TRIGGER_LEFT: return "LT"
				JOY_AXIS_TRIGGER_RIGHT: return "RT"
				JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: return "Left stick"
				_: return "Right stick"
		return "?"
	for k: Key in a.get("keys", []):
		return OS.get_keycode_string(k)
	for b: MouseButton in a.get("mouse", []):
		return MOUSE_NAMES.get(b, "?")
	return "?"
