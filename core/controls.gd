extends Node
## Autoload `Controls`: every action, on keyboard and mouse and on an Xbox-style controller.
## Read them with Input.is_action_pressed(&"grapple") and so on; never read a key directly.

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

func _input(e: InputEvent) -> void:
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
