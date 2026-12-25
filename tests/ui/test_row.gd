extends TestCase
## The row on the helmet's console: hull, dashes, and what the gadgets can still fire.

class Suit extends "res://core/standins/dummy_exo.gd":
	var s := {hull = 1.0, thrust = 3.0, thrust_max = 3, gadgets = [{id = &"tether", ready = 1.0, left = 1, on = false}]}
	func hud_state() -> Dictionary:
		return s

class Belt extends Node:
	signal refused(what: StringName)
	func _ready() -> void:
		add_to_group(&"gadget_belt")

func run() -> void:
	yard(false)
	var suit := Suit.new()
	add_child(suit)
	Hud.begin(suit, suit.cam)
	await ticks(4)
	var row: HudCore = Hud.core
	check(row.shots_most == 0, "An exo that does not count its shots has no cells for them")
	var before: float = row.signs_x()
	suit.s.gadgets.append({id = &"charges", ready = 1.0, left = 3, most = 3, on = false})
	await ticks(4)
	check(row.shots_most == 3 and row.shots == 3.0, "The three shots that the gadgets share stand beside the hull")
	check(row.signs_x() >= before + 3 * HudCore.CELL.x, "And the gadgets make room for them")
	await ticks(40)
	suit.s.gadgets[1].left = 2
	suit.s.gadgets[1].ready = 0.0
	await ticks(2)
	check(row.shots == 2.0 and row.shot_age(2) < 0.1 and row.shot_age(1) > 0.4, "The last one goes when something is fired")
	suit.s.gadgets[1].ready = 0.5
	await ticks(2)
	near(row.shots, 2.5, 0.001, "And fills up again")
	suit.s.gadgets[1].left = 3
	suit.s.gadgets[1].ready = 1.0
	await ticks(2)
	check(row.shots == 3.0 and row.shot_age(2) < 0.1, "It jumps when it is there")
	await ticks(40)
	check(not row.shaking(), "Nothing shakes while there is something to fire")
	var belt := Belt.new()
	suit.add_child(belt)
	await ticks(3)
	belt.refused.emit(&"puck")
	await ticks(1)
	check(row.shaking(), "Pressed too early, the empty cells shake")
	belt.free()
	await ticks(30)
	check(not row.shaking() and Hud.on(), "And they come to rest, also when the belt is gone")
	Hud.finish()
	suit.queue_free()
