class_name Training
extends Mode
## The training from the title: the warm-up of the story, and then the yard to play in. What is
## broken is put up again a while after the player has moved on.
##
## The story asks for the lessons alone: `await Training.warm_up(story)`.

const AGAIN := 9.0                    ## Seconds a broken station lies there.
const CLEAR := 11.0                   ## It comes back only when the player is this far from it.

var began := 0
var lessons: Lessons
var skip := false
var learned := 0

var _gone := {}                       ## station -> seconds since it broke

## The warm-up as the story plays it. Ends when all is learned, when the player skips it (Tab) or
## when he leaves.
static func warm_up(story: Node) -> void:
	var l := Lessons.new()
	l.go_on = func() -> bool: return is_instance_valid(story) and story.get(&"alive") == true and not (story.get(&"skip") == true)
	story.add_child(l)
	Hud.say("%s: skip" % Controls.key(&"sandbox"), 5.0)
	await l.run()
	if is_instance_valid(l):
		l.queue_free()

func start(_arg: StringName) -> void:
	began = Time.get_ticks_msec()
	Game.stage = &"warmup"
	Sfx.music(&"calm")
	lessons = Lessons.new()
	lessons.go_on = func() -> bool: return alive and not skip
	lessons.learned.connect(func(_id: StringName) -> void: learned += 1)
	add_child(lessons)
	Hud.say("%s: skip" % Controls.key(&"sandbox"), 5.0)
	await lessons.run()
	if is_instance_valid(lessons):
		lessons.queue_free()
	if alive:
		Game.stage = &"freeplay"
		Hud.say("The yard is yours", 4.0)

## Skips what is left of the lessons; after them it puts the whole yard up again.
func panel() -> void:
	if not skip and is_instance_valid(lessons):
		skip = true
	elif is_instance_valid(Yard.here):
		for s: StringName in _stations():
			Yard.here.renew(s)
		_gone.clear()

func _physics_process(dt: float) -> void:
	if is_instance_valid(lessons) or not is_instance_valid(Yard.here) or not is_instance_valid(exo):
		return
	for s: StringName in _stations():
		if not _stations()[s].call():
			_gone.erase(s)
			continue
		_gone[s] = float(_gone.get(s, 0.0)) + dt
		if _gone[s] > AGAIN and exo.global_position.distance_to(Yard.here.place(s)) > CLEAR:
			_gone.erase(s)
			Yard.here.renew(s)

## Every station and how to see that it is used up.
func _stations() -> Dictionary:
	var y := Yard.here
	return {
		&"wall": func() -> bool: return not is_instance_valid(y.wall) or Lessons.broken(y.wall),
		&"crane": func() -> bool: return not is_instance_valid(y.crane) or y.crane.fallen or not y.crane.has_car(),
		&"thrower": func() -> bool: return not is_instance_valid(y.thrower) or y.thrower.hp <= 0.0,
		&"cars": func() -> bool: return y.moved(y.left, Yard.LEFT) or y.moved(y.right, Yard.RIGHT),
		&"pins": func() -> bool: return y.fallen(y.pins),
		&"heap": func() -> bool: return y.fallen(y.heap),
		&"office": func() -> bool: return not is_instance_valid(y.office) or Lessons.broken(y.office),
	}

func numbers() -> Dictionary:
	return {"seconds": (Time.get_ticks_msec() - began) / 1000.0, "robots": 0, "deaths": deaths, "lines": [["Moves learned", str(learned)]]}
