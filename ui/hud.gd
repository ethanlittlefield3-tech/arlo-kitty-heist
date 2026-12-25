extends CanvasLayer
## Autoload `Hud`: the display inside the exo's helmet. Everybody calls it, nobody else draws on it.
##
##   Hud.begin(player, camera)      Hud.finish()          Hud.wake(1.2)      the display starts up
##   Hud.task("Clear the street", node_or_place)          what to do, marked in the world
##   Hud.say("Its back is open", 4.0)                     one short line
##   Hud.prompt(&"grapple", "Hook the crane")             a button and at most six words
##   Hud.prompt_done()
##   Hud.hurt(from_place, 0..1)                           where a hit came from
##   Hud.boss(node)                                       the big bar; null takes it away
##   Hud.mark(node, &"weak" | &"prop" | &"danger", "")    Hud.unmark(node)
##   Hud.tally("0:42.1", "3 of 12")                       a challenge's readout; ("", "") hides it
##
## What it shows by itself: the player's `hud_state()`, and every robot in group `robots`.
## The parts are in ui/hud/, each a Control that draws itself. `visible` belongs to the scenes.

const PARTS := {
	&"marks": "res://ui/hud/marks.gd",      # stands in the world: robots, weak spots, the task
	&"harm": "res://ui/hud/harm.gd",        # where it hurts, cracks in the glass
	&"core": "res://ui/hud/core.gd",        # hull, thrust, gadgets
	&"boss": "res://ui/hud/boss_bar.gd",
	&"words": "res://ui/hud/words.gd",      # task, line, prompt, tally
	&"sight": "res://ui/hud/sight.gd",      # the middle: aim point, both hands, hits
}
const STUCK: Array[StringName] = [&"marks", &"sight", &"harm"]     ## These do not sway with the glass.

var player: Node3D
var camera: Camera3D
var marks: HudMarks
var harm: HudHarm
var core: HudCore
var bar: HudBoss
var words: HudWords
var sight: HudSight
var rim: HudRim
var loud: HudShout

var _root: Control
var _glass: Control
var _woke := 1.0            ## 0 to 1 while the display starts
var _wake_for := 1.2
var _dim := 1.0
var _look := Vector2.INF
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _roll := 0.0

func _init() -> void:
	layer = 10
	process_priority = 1000          # after the camera has moved, or every mark lags a frame behind

func begin(who: Node, cam: Camera3D = null) -> void:
	finish()
	player = who as Node3D
	camera = cam
	_root = _full(self)
	_glass = _full(_root)
	marks = HudMarks.new()
	harm = HudHarm.new()
	core = HudCore.new()
	bar = HudBoss.new()
	words = HudWords.new()
	sight = HudSight.new()
	rim = HudRim.new()
	loud = HudShout.new()
	for p: HudPart in [marks, harm, rim]:
		_place(p, _root)
	for p: HudPart in [core, bar, words, loud]:
		_place(p, _glass)
	_place(sight, _root)
	_root.move_child(_glass, 3)
	_look = Vector2.INF
	_dim = 1.0

func _full(on: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(c)
	return c

func _place(p: HudPart, on: Control) -> void:
	p.hud = self
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(p)

func finish() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
	player = null
	camera = null

func on() -> bool:
	return is_instance_valid(_root)

## The display starts: its parts come in one after the other.
func wake(seconds := 1.2) -> void:
	_woke = 0.0
	_wake_for = maxf(seconds, 0.05)

## 0 to 1: how far a part has come in; `turn` 0 comes first, 1 last.
func woke(turn: float) -> float:
	return clampf((_woke * 1.6 - turn * 0.6) / 1.0, 0.0, 1.0)

func _process(dt: float) -> void:
	if not on():
		return
	# Real time: the display does not slow down with the world.
	var real := minf(dt / maxf(Engine.time_scale, 0.001), 0.1)
	if _woke < 1.0:
		_woke = minf(_woke + real / _wake_for, 1.0)
	if not is_instance_valid(player):
		return
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_3d()
	var s: Dictionary = player.call(&"hud_state") if player.has_method(&"hud_state") else {}
	_swing(real)
	for p: HudPart in [marks, harm, rim, core, bar, words, loud, sight]:
		p.tick(real, s)

## The display hangs in the helmet: it comes a little late when the head turns.
func _swing(dt: float) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var f := -camera.global_basis.z
	var now := Vector2(atan2(-f.x, -f.z), asin(clampf(f.y, -1.0, 1.0)))
	if _look == Vector2.INF:
		_look = now
	var d := Vector2(wrapf(now.x - _look.x, -PI, PI), now.y - _look.y)
	_look = now
	if d.length() > 0.6:
		d = Vector2.ZERO                 # put somewhere else, not turned
	var feel := clampf(float(Settings.get_value(&"hud_sway")), 0.0, 1.0)
	var want := (Vector2(d.x, -d.y) / maxf(dt, 0.001) * 9.0).limit_length(34.0)
	_sway_v += ((want - _sway) * 190.0 - _sway_v * 21.0) * dt
	_sway += _sway_v * dt
	_roll = Look.ease_to(_roll, asin(clampf(camera.global_basis.x.y, -1.0, 1.0)), 14.0, dt)
	_glass.pivot_offset = _glass.size * 0.5
	_glass.position = _sway * feel
	_glass.rotation = _roll * 0.35 * feel

# ---------------------------------------------------------------- calls

func task(text: String, where: Variant = null) -> void:
	if on():
		words.task(text)
		marks.goal(where)

func say(text: String, seconds := 4.0) -> void:
	if on():
		words.say(text, seconds)

## One big line for what is worth stopping for: a new way to beat a robot, a street that is clear.
func shout(text: String, small := "", seconds := 2.2) -> void:
	if on():
		loud.shout(text, small, seconds)

## Somebody new: its name, and in a line how to beat it.
func meet(who: String, line: String, seconds := 5.0) -> void:
	if on():
		loud.shout(HudBoss.nice(who), line, seconds, true)

func prompt(action: StringName, text := "") -> void:
	if on():
		words.prompt(action, text)

func prompt_done() -> void:
	if on():
		words.prompt_done()

func hurt(from: Vector3, amount := 0.2) -> void:
	if on():
		harm.hurt(from, amount)

func boss(node: Node) -> void:
	if on():
		bar.show_boss(node)

func mark(node: Node3D, kind := &"prop", word := "") -> void:
	if on():
		marks.mark(node, kind, word)

func unmark(node: Node3D) -> void:
	if on():
		marks.unmark(node)

func tally(big_line: String, small_line := "") -> void:
	if on():
		words.tally(big_line, small_line)

func tally_note(text: String, good := true) -> void:
	if on():
		words.tally_note(text, good)

func tally_medal(medal: int) -> void:
	if on():
		words.tally_medal(medal)

## The pause menu lies over the game: the display steps back. 1 is there, 0 is gone.
func dim(to: float) -> void:
	_dim = to
	if on():
		_root.modulate.a = to
