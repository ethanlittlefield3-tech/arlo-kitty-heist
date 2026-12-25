extends TestCase
## The helmet one looks out of: it carries the display, hangs on the head, and shows what the exo went through.

class Suit extends "res://core/standins/dummy_exo.gd":
	signal thrust_refused
	var s := {hull = 1.0, thrust = 1.4, thrust_max = 3, thrust_wait = 0.8}
	func hud_state() -> Dictionary:
		return s

var suit: Suit
var h: HudHelmet

func run() -> void:
	Settings.file = "user://settings_test_helmet.cfg"
	yard(false)
	suit = Suit.new()
	add_child(suit)
	Hud.begin(suit, suit.cam)
	h = Hud.helmet
	await _frames(40)
	check(is_instance_valid(h.frame) and h.frame.get_parent() == suit.cam and h.frame.visible, "The helmet comes with the display, on the exo's own eye")
	check(h.lag.length() < 0.5 and Hud.core.position.length() < 1.0, "Standing still, it hangs still")
	var other := Camera3D.new()
	add_child(other)
	other.make_current()
	await _frames(3)
	check(not h.frame.visible, "Nobody else's camera ever sees it")
	suit.cam.make_current()
	Hud.visible = false
	await _frames(3)
	check(not h.frame.visible, "A scene without the display is a scene without the helmet")
	Hud.visible = true
	await _frames(3)

	for i in 12:
		suit.rotate_y(0.06)
		await _frames(1)
	check(h.lag.x > 6.0 and Hud._glass.position.x > 6.0, "The head turns left: helmet and display come after it")
	var half := h.size.y * 0.5
	var want := h.frame.seen(Vector2(0.25, -0.95))
	var drawn: Vector2 = Hud.core.get_transform() * Vector2(h.size.x * 0.5 + 0.25 * half, h.size.y * 0.5 + 0.95 * half)
	check(drawn.distance_to(h.size * 0.5 + Vector2(want.x, -want.y) * half) < 4.0, "And the row at the bottom stays on its console")
	await _frames(90)
	check(h.lag.length() < 1.0, "Then they are at rest again")
	suit.global_rotation.y += 2.0
	await _frames(2)
	check(h.lag.length() < 6.0, "Put somewhere else, the head has not turned")
	Settings.set_value(&"hud_sway", 0.0)
	for i in 12:
		suit.rotate_y(0.06)
		await _frames(1)
	check(h.lag == Vector2.ZERO and h.frame.rotation.is_zero_approx(), "Without sway nothing in the helmet moves")
	Settings.set_value(&"hud_sway", 1.0)

	Hud.hurt(suit.global_position + suit.cam.global_basis.x * 6.0, 0.15)
	await _frames(2)
	check(h._broken.is_empty(), "A light blow leaves the glass whole")
	suit.s.hull = 0.5
	Hud.hurt(suit.global_position + suit.cam.global_basis.x * 6.0, 0.6)
	await _frames(30)
	check(h._broken.size() == 1 and (h._broken[0].at as Vector2).x > 0.3, "A hard one breaks it on the side it came from")
	var was := h.broken()
	suit.s.hull = 0.12
	await _frames(40)
	check(h.broken() > was + 0.1, "The break runs on as the hull goes")
	for i in 20:
		h.crack(randf() * TAU, 1.0)
	check(h._broken.size() <= HudHelmet.PICTURES, "There is always glass left to see through")
	suit.s.hull = 0.9
	await _frames(240)
	check(h.broken() == 0.0, "Mended, the glass is whole again")

	Hud.dust(0.6)
	await _frames(10)
	check(h._glass.visible and h.dusty > 0.4, "What comes down close by leaves dust on the glass")
	await _frames(900)
	check(h.dusty == 0.0, "And it blows off by itself")

	check(not Hud.core.still, "On the ground the next dash is on its way")
	suit.s.thrust_wait = -1.0
	await _frames(2)
	check(Hud.core.still, "In free flight it waits")
	suit.thrust_refused.emit()
	await _frames(2)
	check(Hud.core._refused < 0.1, "A dash asked for in vain shakes the empty flames")

	suit.s.gadgets = [{id = &"charges", ready = 1.0, left = 3, most = 3, on = false}]
	for big: float in [0.7, 1.4]:
		Settings.set_value(&"hud_size", big)
		await _frames(4)
		var row: float = Hud.core.signs_x() + HudCore.GADGETS.size() * HudCore.APART
		# measured in the lowest window there is: 1080 units
		check(row * big < HelmetFrame.CONSOLE.x * h.frame._big * 540.0, "The console is wide enough for a display of %d %%" % roundi(big * 100.0))
	Settings.set_value(&"hud_size", 1.0)
	Settings.set_value(&"helmet", false)
	await _frames(4)
	check(not h.frame.visible and Hud.core._foot == HudCore.FOOT, "Who does not want to see the helmet does not, and the row stands by itself")
	Settings.reset()

	var old := h.frame
	Hud.finish()
	await _frames(4)
	check(not is_instance_valid(old), "It goes with the display")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
