class_name HudSight
extends HudPart
## The middle of the picture: the aim point, the two hands as two half rings (left: what the
## Rebound Plate has stored, right: how far the pile driver is charged), and what a blow did:
## four strokes that jump out when it got through, cyan on a weak spot, a shut bracket when blocked.

const R := 46.0
const HALF := 1.02                                ## how far a half ring reaches up and down, radians

var left := 0.0
var right := 0.0
var up := false
var _l_full := 9.0
var _r_full := 9.0
var gift := false                                 ## the caught blow sits in the fist: the mark is orange then
var _hits: Array[Dictionary] = []                 # {t, kind: 0 through, 1 weak, 2 blocked, 3 beaten, big}
var _mark := AimMark.new()                        ## the controls thread's: what a press would do now
var _last := ""

func _ready() -> void:
	add_child(_mark)
	Game.robot_spawned.connect(_meet)
	Game.robot_died.connect(func(_r: Variant, h: Variant) -> void:
		if h is Hit and (h as Hit).by_player():
			_hits.append({t = 0.0, kind = 3, big = 1.6}))
	for r in Game.robots():
		_meet(r)

func _meet(r: Node3D) -> void:
	if r.has_signal(&"hurt_taken") and not r.is_connected(&"hurt_taken", _on_hurt):
		r.connect(&"hurt_taken", _on_hurt)

func _on_hurt(h: Variant) -> void:
	if not (h is Hit) or not (h as Hit).by_player():
		return
	var hit := h as Hit
	if hit.amount < 2.0:
		return
	if not _hits.is_empty() and _hits.back().t < 0.05 and _hits.back().kind != 3:
		_hits.back().big = minf(_hits.back().big + 0.1, 1.8)
		return
	_hits.append({t = 0.0, kind = 0, big = clampf(0.7 + hit.amount / 120.0, 0.8, 1.7)})

func tick(dt: float, s: Dictionary) -> void:
	var plate: Dictionary = s.get("plate", {})
	var driver: Dictionary = s.get("driver", {})
	up = bool(plate.get("up", false))
	var l := clampf(float(plate.get("charge", 0.0)), 0.0, 1.0)
	var r := clampf(float(driver.get("charge", 0.0)), 0.0, 1.0)
	_l_full = 0.0 if l >= 0.99 and left < 0.99 else _l_full + dt
	_r_full = 0.0 if r >= 0.99 and right < 0.99 else _r_full + dt
	left = l
	right = r
	for h in _hits:
		h.t += dt
	_hits = _hits.filter(func(h: Dictionary) -> bool: return h.t < 0.45)
	_mark.modulate.a = hud.woke(0.2)
	_mark.quiet = hud.words.asks()
	gift = player_gift()
	var key := "%.3f %.3f %s %d %s %.2f" % [left, right, up, _hits.size(), size, k()]
	if key != _last or not _hits.is_empty() or _l_full < 0.4 or _r_full < 0.4 or hud.woke(0.2) < 1.0:
		_last = key
		queue_redraw()

func player_gift() -> bool:
	var pile: Variant = hud.player.get(&"pile") if is_instance_valid(hud.player) else null
	return is_instance_valid(pile) and pile is Object and (pile as Object).get(&"gift") is float and float((pile as Object).get(&"gift")) > 0.0

func _draw() -> void:
	ink.clear()
	draw_set_transform(mid(), 0.0, Vector2.ONE * k())
	var c := Vector2.ZERO
	var w: float = hud.woke(0.2)
	if up or left > 0.01:
		_half(c, PI, left, _l_full, up, w)
	if right > 0.01:
		_half(c, 0.0, right, _r_full, false, w, gift)
	for h in _hits:
		_answer(c, h)
	ink.put(self)

## One hand: a dark half ring that fills from the bottom up and jumps when it is full.
func _half(c: Vector2, way: float, level: float, since: float, wide_open: bool, w: float, calm := false) -> void:
	var jump := maxf(0.0, 1.0 - since / 0.3)
	var r := R + 7.0 * jump * jump
	var turn := 1.0 if way == 0.0 else -1.0
	ink.ring(c, r, 8.0, way - HALF, way + HALF, Color(Look.SOOT, 0.55 * w))
	if wide_open:
		ink.ring(c, r + 8.0, 2.5, way - HALF, way + HALF, Color(Look.INK, 0.75 * w))
	if level > 0.01:
		var from := way + HALF * turn
		var col := Look.INK if calm else Look.HOT.lerp(Look.INK, jump)
		ink.ring(c, r, 5.0 + 3.0 * jump, from, from - 2.0 * HALF * level * turn, Color(col, w))

func _answer(c: Vector2, h: Dictionary) -> void:
	var t: float = h.t / 0.45
	var out: float = 1.0 - pow(1.0 - minf(t * 2.6, 1.0), 3.0)
	var a := 1.0 - pow(t, 2.5)
	var col: Color = [Look.INK, Look.WEAK, Look.STONE, Look.HOT][h.kind]
	var far: float = 16.0 + 14.0 * out * h.big
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 + PI / 4.0)
		if h.kind == 2:                             # blocked: strokes across, a shut door
			var s: Vector2 = d.orthogonal() * 7.0 * float(h.big)
			ink.stroke(c + d * far - s, c + d * far + s, 4.0, Color(col, a), 2.0)
		else:
			ink.stroke(c + d * far, c + d * (far + 11.0 * h.big * (1.0 - t * 0.5)), 4.5 if h.kind != 3 else 6.0, Color(col, a), 2.0)
