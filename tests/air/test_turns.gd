extends TestCase
## Two robots at most attack at the same moment, on the ground and in the air together.

class Waits extends Robot:
	func _build() -> void:
		var s := BoxShape3D.new()
		add_part(&"core", 500.0, null, Transform3D.IDENTITY, null, [s])


func run() -> void:
	yard()
	var r: Array[Robot] = []
	for i in 4:
		var w := Waits.new()
		w.position = Vector3(i * 5.0, 1.0, -12.0)
		add_child(w)
		r.append(w)
	await ticks(5)
	check(r[0].may_attack() and r[1].may_attack(), "Two robots may attack at the same moment")
	check(not r[2].may_attack() and not r[3].may_attack(), "The third and the fourth wait")
	check(r[0].may_attack() and RobotTurns.busy() == 2, "Whoever has a turn keeps it")
	r[0].attack_over()
	await ticks(2)
	check(not r[0].may_attack(), "Done, it can not take the next turn while others wait")
	check(not r[3].may_attack(), "The next is the one that has waited longest")
	check(r[2].may_attack(), "That one gets it")
	r[1].die()
	await ticks(1)
	check(r[3].may_attack(), "A dead robot has no turn")
	r[2].open_up(1.0, &"jam")
	r[2].attack_over()
	check(not r[2].may_attack(), "One that stands open begins no attack")
	r[3].attack_over()
	await ticks(100)
	check(r[0].may_attack(), "One that no longer asks keeps nobody waiting")
	await ticks(RobotTurns.LONGEST + 2)
	check(RobotTurns.busy() == 0, "Who forgets to give a turn back loses it after nine seconds")
