extends FinishCase
## A thing that flies is not for the hand that tears: he is never dragged along.

var car: TestRipCar

func at_the_car() -> void:
	await start(Vector3(4.0, 0, 0))
	car = TestRipCar.new()
	car.position = Vector3(0, 0.55, 0)
	place.add_child(car)
	await ticks(10)
	look_at_point(car.global_position + Vector3(0.9, 0.1, 0.2))
	await ticks(4)

func run() -> void:
	await at_the_car()
	check(not moves.offer(&"left").is_empty(), "The door of a car that stands is on offer")
	car.linear_velocity = Vector3(0, 0, 20)
	await ticks(1)
	check(moves.offer(&"left").is_empty(), "The door of one that flies past is not")
	# It is hit while he pulls.
	await at_the_car()
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 30)
	want.plate = false
	car.linear_velocity = Vector3(6, 14, 34)
	car.angular_velocity = Vector3(3, 6, 1)
	var fast := 0.0
	var high := 0.0
	for i in 60:
		await ticks(1)
		fast = maxf(fast, exo.velocity.length())
		high = maxf(high, exo.global_position.y)
	check(fast < 9.0 and high < 1.0, "The car is knocked away while he pulls: he stays where he is (%.0f m/s, %.1f m up)" % [fast, high])
	check(moves.holding() != null, "with the door in his hand")
	# It is gone before the hand has closed.
	await at_the_car()
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.REACH, 30)
	want.plate = false
	car.linear_velocity = Vector3(-30, 5, 0)
	fast = 0.0
	for i in 40:
		await ticks(1)
		fast = maxf(fast, exo.velocity.length())
	check(car.doors.size() == 2 and moves.holding() == null, "Gone before the hand closed: it keeps its door")
	check(not moves.busy() and fast < 23.0 and exo.velocity.length() < 9.0, "and he does not go after it (%.0f m/s at the most, then %.0f)" % [fast, exo.velocity.length()])
	# He comes flying himself.
	await at_the_car()
	exo.global_position = Vector3(3.6, 1.6, 4.0)
	exo.velocity = Vector3(0, 1, -11)
	exo._leave_floor()
	await ticks(14)
	look_at_point(car.global_position + Vector3(0.9, 0.1, 0.2))
	await ticks(1)
	var came := exo.velocity.length()
	want.plate = true
	await until(func() -> bool: return moves.busy(), 6)
	want.plate = false
	await until(func() -> bool: return not moves.busy(), 60)
	check(exo.velocity.length() < came + 8.0, "He never leaves faster than he came and eight more (%.0f, %.0f)" % [came, exo.velocity.length()])
