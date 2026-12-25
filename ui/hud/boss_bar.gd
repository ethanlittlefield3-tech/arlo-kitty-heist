class_name HudBoss
extends HudPart
## The big bar at the top for the Landlord (`Hud.boss(node)`): its name, its hull, and behind the
## hull what the last blows took, which runs after it.

const WIDE := 760.0
const HIGH := 20.0
const TOP := 74.0

var who: Node
var level := 1.0
var late := 1.0
var _in := 0.0
var _hit := 9.0
var _wait := 0.0
var _name := ""

func show_boss(node: Node) -> void:
	who = node
	if node:
		_name = nice(str(node.get(&"hud_name")))
		level = 0.0
		late = 0.0

## "THE LANDLORD" is "The Landlord": the display does not shout.
static func nice(text: String) -> String:
	return text.capitalize() if text == text.to_upper() else text

func tick(dt: float, _s: Dictionary) -> void:
	var there: bool = is_instance_valid(who) and not (who.get(&"dead") == true)
	if not there and _in <= 0.0:
		return
	_in = clampf(_in + (dt / 0.7 if there else -dt / 0.5), 0.0, 1.0)
	_hit += dt
	if there:
		var now := clampf(float(who.call(&"hull01")) if who.has_method(&"hull01") else 1.0, 0.0, 1.0)
		if now < level - 0.001:
			_hit = 0.0
			_wait = 0.5
		level = now if _in >= 1.0 else maxf(level, now * _in)
	else:
		level = 0.0
	_wait -= dt
	if late < level:
		late = level
	elif _wait <= 0.0:
		late = move_toward(late, level, dt * 0.45)
	queue_redraw()

func _draw() -> void:
	if _in <= 0.0:
		return
	ink.clear()
	var a := smoothstep(0.0, 0.5, _in)
	var c := Vector2(size.x * 0.5, TOP - (1.0 - a) * 60.0)
	var jolt := maxf(0.0, 1.0 - _hit / 0.18) * 5.0
	c += Vector2(sin(_hit * 90.0), cos(_hit * 77.0)) * jolt
	var wide := clampf(size.x - 2.0 * (hud.words.task_end() + 28.0), 340.0, WIDE)      # beside the task, never under it
	var r := Rect2(c.x - wide * 0.5, c.y, wide, HIGH)
	ink.box(r.grow(3.0), 8.0, Color(Look.SOOT, 0.62 * a), 0.0, 0.0)
	if late > level + 0.002:
		ink.box(Rect2(r.position, Vector2(maxf(wide * late, 12.0), HIGH)), 6.0, Color(Look.HURT, 0.9 * a))
	if level > 0.002:
		ink.box(Rect2(r.position, Vector2(maxf(wide * level, 12.0), HIGH)), 6.0, Color(Look.INK.lerp(Look.WEAK, jolt * 0.12), a))
	ink.put(self)
	Look.write(self, _name, Vector2(size.x * 0.5, r.position.y - 14.0), 30, Color(Look.INK, a), 0.5, true)
