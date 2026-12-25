extends TestCase
## The display in the exo: it shows what the exo says about itself, and survives everything else.

class Suit extends "res://core/standins/dummy_exo.gd":
	var s := {hull = 1.0, thrust = 3.0, thrust_max = 3, jumps = 2, plate = {up = false, charge = 0.0},
		driver = {ready = 1.0, charge = 0.0, spikes = 0}, gadgets = [{id = &"tether", ready = 1.0, left = 3, on = false}]}
	func hud_state() -> Dictionary:
		return s

func run() -> void:
	yard(false)
	var suit := Suit.new()
	add_child(suit)
	Hud.say("Nobody is there yet")
	Hud.hurt(Vector3.ZERO)
	Hud.finish()
	check(not Hud.on(), "Without an exo the display stays away, whatever is called")
	Hud.begin(suit, suit.cam)
	await ticks(4)
	check(Hud.on(), "It comes with the exo")
	suit.s.hull = 0.35
	Hud.hurt(Vector3(5, 0, 5), 0.6)
	await ticks(30)
	check(Hud.on(), "Damage is shown")
	suit.s = {}
	await ticks(3)
	suit.s = {hull = 0.5, gadgets = [{id = &"something_new"}], grapple = {}, plate = {}, driver = {}}
	await ticks(3)
	check(Hud.on(), "An exo that says little or something unknown does not break it")
	var bot := Game.spawn(&"no_such_robot", Vector3(0, 0, -20))
	Hud.boss(bot)
	Hud.mark(bot, &"goal", "Here")
	Hud.task("Clear the street", bot)
	Hud.prompt(&"grapple", "Hook a car")
	await ticks(20)
	bot.free()
	await ticks(20)
	check(Hud.on(), "A robot that is gone takes its marks along")
	Hud.prompt_done()
	Hud.shout("Dropped a building on it", "1 of 33 ways", 0.5)
	Hud.shout("Dropped a building on it", "1 of 33 ways", 0.5)
	Hud.meet("BULWARK", "Front is armor. Trip it or crush it.", 0.5)
	await ticks(4)
	check(Hud.loud._text == "Dropped a building on it" and Hud.loud._next.size() == 1, "Big lines come one after the other, and none of them twice")
	await ticks(100)
	check(Hud.loud._text == "Bulwark", "The next one follows when the first has fallen, in small letters like every other word")
	await ticks(100)
	check(Hud.loud._text == "" and not Hud.loud.visible, "And then the picture is free again")
	Hud.tally("0:12.4", "3 of 16")
	Hud.tally_note("+2.0")
	Hud.tally_medal(3)
	Hud.wake(0.2)
	await ticks(30)
	suit.free()
	await ticks(5)
	check(Hud.on(), "Nor does an exo that is gone")
	Hud.finish()
	await ticks(3)
	check(Hud.get_child_count() == 0, "And a display that was put away leaves nothing behind")
