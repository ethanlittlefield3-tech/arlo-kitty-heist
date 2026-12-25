class_name MenuManual
extends MenuPage
## The whole manual: eight buttons, each pressing itself the way it is meant, and what it does
## (`Controls.MANUAL`). Also stands beside the pause menu.

const ROW := 84.0

func build() -> void:
	heading = "Buttons"
	top = 340.0 + ROW * 4 + 24.0
	say("Back", Menu.back).size = 34

func shade() -> float:
	return 0.80

func _heading_y() -> float:
	return 266.0

func _over_words() -> void:
	paint(self, Vector2(X, 340.0), _t, 2)

## `cols` columns of buttons, the first with its left end at `at`. `t` is how long they are seen.
static func paint(on: CanvasItem, at: Vector2, t: float, cols := 1) -> void:
	var n := Controls.MANUAL.size()
	var rows := ceili(float(n) / cols)
	for i in n:
		var into := 1.0 - pow(1.0 - clampf((t - 0.05 - i * 0.03) / 0.22, 0.0, 1.0), 3.0)
		var p := at + Vector2(floori(float(i) / rows) * 520.0 + (1.0 - into) * 30.0, (i % rows) * ROW)
		var action: StringName = Controls.MANUAL[i][0]
		KeyIcon.paint(on, p + Vector2(46.0, 0.0), 54.0, action, KeyIcon.usual(action), t + i * 0.31, into)
		Look.write(on, str(Controls.MANUAL[i][1]), p + Vector2(116.0, 11.0), 32, Color(Look.INK, into))
