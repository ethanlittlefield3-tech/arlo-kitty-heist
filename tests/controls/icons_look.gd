extends Control
## A sheet with every icon, for a picture: bash scripts/shot.sh res://tests/controls/icons_look.tscn out.png

const ROW: Array[StringName] = [&"move", &"look", &"jump", &"thrust", &"grapple", &"pile", &"guard", &"tether", &"puck", &"resonator", &"reel_in", &"cut", &"sandbox", &"menu"]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.42, 0.45, 0.47))
	draw_rect(Rect2(0, size.y * 0.5, size.x, size.y * 0.5), Color(0.86, 0.72, 0.55))
	var had := Controls.pad
	for pass_ in 2:
		Controls.pad = pass_ == 1
		for line in 4:
			var x := 40.0
			var y := 60.0 + pass_ * 340.0 + line * 76.0
			for a in ROW:
				var w := KeyIcon.width(a, 48.0)
				KeyIcon.paint(self, Vector2(x + w * 0.5, y), 48.0, a, line, [0.0, 0.1, 0.7, 1.1][line])
				x += w + 20.0
	Controls.pad = had
