class_name Hands
extends Node
## Two hands, two buttons, never a mode. This gives every press of `guard` (left hand) and `pile`
## (right hand) to one job, by what the player looks at and what he holds. Nobody else reads the
## two buttons, so one press never does two things, and a new move needs no new button.
##
##   left    TEAR    a part that can come off is under the crosshair: it comes off, into the hand
##                   (a full hand keeps what it has)
##           GUARD   else: the plate goes up and the palm opens; let go, and all of it goes back
##   right   FINISH  a robot at its end stands close under the crosshair
##           THROW   something is on the hook or in the left hand: a tap throws it, holding winds
##                   it up (or throws piece after piece), letting go sends it
##           HIT     else: the pile driver, a tap or a ram
##
## A press belongs to its job until it is let go. The exo makes one of these (`exo.hands`) and calls
## `tick` right after it has read the buttons; the plate and the pile driver then find in `exo.inp`
## only the presses that are theirs. Belt and finishing moves read `guard`, `wind` and `left` here.

signal took(hand: StringName, job: StringName)     ## &"left" or &"right", and which job got it

const TEAR := &"tear"
const GUARD := &"guard"
const THROW := &"throw"
const FINISH := &"finish"
const HIT := &"hit"

const TAP := 0.18              ## seconds: a shorter press is a tap
const GRACE := 0.15            ## a press this early still counts for what comes under the crosshair
const EARLY := 0.25            ## and this early for a hand that is busy
const AGAIN := 0.2             ## seconds between two pieces while the button stays down
const SCRAPS := 400.0          ## kilograms: less than this in the palm falls when an arm can be had

var exo: Node3D
## The finishing moves (robots/finish/) put themselves here. Asked every tick, so quick answers:
##   offer(hand: StringName) -> Dictionary   what a press of that hand would do now, or {}:
##                                           {what = TEAR, FINISH or THROW, body, at, name}; with
##                                           held = true it also comes while guard is already held
##   go(offer: Dictionary)                   the press is yours
##   busy() -> bool                          both hands are yours until this is false
var moves: Object

var left: StringName = &""     ## the left hand's job now
var right: StringName = &""    ## the right hand's job now
var guard := false             ## the plate is up and the palm is open
var wind := false              ## what hangs on the hook is wound up

## What a press would do right now, for the mark at the crosshair (the display draws it by its
## shape, without a word). Each is a job, or &"" for nothing special; with it the place in the world.
##   hook   &"go" it pulls you there, &"bring" it comes to you
##   left   TEAR, or &"take" something loose comes into the hand
##   right  THROW, FINISH, HIT in reach, &"ram" a charged one gets there
##   into   THROW, and it goes down the open mouth of a robot, at right_at (controls/drop_in.gd)
##   who    the robot that a blow would meet now, or null
## hook_size and left_size are metres from the middle of the thing to its edge.
var mark := {
	hook = &"", left = &"", right = &"", hook_at = Vector3.ZERO, left_at = Vector3.ZERO, right_at = Vector3.ZERO,
	hook_size = 0.0, left_size = 0.0, into = false, who = null,
}

var _l_down := false
var _r_down := false
var _l_t := 9.0                ## seconds since the press
var _r_t := 9.0
var _l_wait := false           ## pressed while the hand was busy: it still counts
var _r_wait := false
var _next := 0.0
var _tapped := false           ## let go before the thing on the hook had arrived: throw it then
var _theirs := false           ## the finishing moves have the right hand's press
var _brief := 0                ## ticks a press that came early and is over already still lasts
var _look := 0


## Something is on the hook or in the left hand: the right hand throws that.
func full() -> bool:
	return on_hook() or in_hand()


func on_hook() -> bool:
	var haul: Object = _of_belt(&"haul")
	return haul != null and haul.call(&"is_active")


func in_hand() -> bool:
	var palm: Object = _of_belt(&"palm")
	return palm != null and not (palm.get(&"held") as Array).is_empty()


func busy() -> bool:
	return is_instance_valid(moves) and moves.has_method(&"busy") and moves.call(&"busy")


## Forgets every press: the exo is down, or somewhere else.
func reset() -> void:
	exo.raw.clear()
	_set_left(&"")
	_set_right(&"")
	_l_down = false
	_r_down = false
	_l_wait = false
	_r_wait = false
	_tapped = false
	guard = false
	wind = false


## `raw` is what the player presses, `inp` what the suit does with it.
func tick(raw: ExoInput, inp: ExoInput, dt: float) -> void:
	inp.take(raw)
	_l_t += dt
	_r_t += dt
	var hands_taken := busy()
	_left_hand(raw.plate, hands_taken)
	_right_hand(raw.pile, hands_taken or busy(), dt)
	guard = left == GUARD
	inp.plate = guard
	_brief -= 1
	inp.pile = right == HIT and (raw.pile or _brief > 0)
	_l_down = raw.plate
	_r_down = raw.pile
	_look -= 1
	if _look <= 0:
		_look = 3
		_look_ahead()


# ------------------------------------------------------------ the left hand

func _left_hand(down: bool, taken: bool) -> void:
	if down and not _l_down:
		_l_t = 0.0
		_l_wait = true
	if taken:
		return                                   # it is tearing: the press waits
	if not down:
		_set_left(&"")
		_l_wait = false
		return
	var fresh := _l_wait or _l_t < GRACE
	_l_wait = false
	if left == TEAR:
		_set_left(GUARD)                         # it has come off, and the button is still down
		return
	# A blow that was just caught makes a robot reel: its arm comes with the button still held.
	var o := _tearable()
	if not o.is_empty() and (fresh or o.get("held") == true):
		_fold_plate()
		if in_hand():
			_of_belt(&"palm").call(&"drop")
		_set_left(TEAR)
		moves.call(&"go", o)
	elif left != GUARD:
		_set_left(GUARD)


## What the left hand could tear off now. What it has caught it keeps, a car or a live rocket: only
## scraps fall for the arm of a robot that reels.
func _tearable() -> Dictionary:
	var o := _offer(&"left")
	if o.is_empty() or not in_hand():
		return o
	return o if o.get("held") == true and _only_scraps() else {}


func _only_scraps() -> bool:
	var kg := 0.0
	for h: Object in _of_belt(&"palm").get(&"held"):
		if h.get(&"shot") == true or h.get(&"robot") == true:
			return false
		kg += float(h.get(&"kg"))
	return kg < SCRAPS


## The plate goes down without giving back what it has stored: that waits for the next time.
func _fold_plate() -> void:
	var plate: Object = exo.get(&"plate")
	if plate != null and plate.has_method(&"fold"):
		plate.call(&"fold")


# ------------------------------------------------------------ the right hand

func _right_hand(down: bool, taken: bool, dt: float) -> void:
	if down and not _r_down:
		_r_t = 0.0
		_r_wait = true
	if taken:
		wind = false
		return
	if _r_wait and (down or _r_t < EARLY):
		_r_wait = false
		_press_right(down)
	elif not down:
		_r_wait = false
	if right == THROW and not _theirs:
		_throwing(down, dt)
	elif not down and _brief <= 0:
		_set_right(&"")


func _press_right(down: bool) -> void:
	_next = 0.0
	_tapped = false
	var o := _offer(&"right")
	_theirs = not o.is_empty()
	if _theirs:
		_set_right(o.get("what", FINISH))
		moves.call(&"go", o)
	elif full() or _coming():
		_set_right(THROW)
	else:
		_brief = 0 if down else 3
		_set_right(HIT)


## The hook is on its way to something that will hang on it: the press is meant for that.
func _coming() -> bool:
	var g: Object = exo.get(&"grapple")
	if g == null or g.get(&"state") != ExoGrapple.State.FLYING or not exo.get(&"inp").grapple:
		return false
	var grip: Object = g.get(&"grip")
	return grip != null and grip.has_method(&"is_haulable") and grip.call(&"alive") and _will_come(grip)


## Pulled at, it comes: it is loose, or cracked and the suit stands on its feet.
func _will_come(grip: Grip) -> bool:
	return grip.is_haulable() or (exo.get(&"on_foot") == true and grip.comes_out())


func _throwing(down: bool, dt: float) -> void:
	if _coming():
		_tapped = _tapped or not down
		return
	if on_hook():
		_tapped = _tapped or not down
		var arrived: bool = _of_belt(&"haul").get(&"state") != Haul.Is.YANK
		wind = down and _r_t > TAP and arrived
		if _tapped and arrived:
			wind = false
			exo.get(&"grapple").call(&"let_go", &"throw")
			_set_right(&"")
		return
	wind = false
	if in_hand():
		_next -= dt
		if _next <= 0.0:
			_next = AGAIN if _r_t > TAP else TAP + AGAIN
			_of_belt(&"palm").call(&"throw_one")
	if not down:
		_set_right(&"")


# ------------------------------------------------------------ what a press would do

func _look_ahead() -> void:
	var g: Object = exo.get(&"grapple")
	mark.hook = &""
	if g != null and g.get(&"can") == true:
		var hit: Dictionary = g.get(&"can_hit")
		if not hit.is_empty() and is_instance_valid(hit.collider):
			var grip := Grip.from_hit(hit)
			mark.hook = &"bring" if grip != null and _will_come(grip) else &"go"
			mark.hook_at = hit.position
			mark.hook_size = 0.0
			if mark.hook == &"bring":
				mark.hook_size = 0.8                     # a piece of a wall
				if grip.is_haulable():
					mark.hook_at = GadgetKit.middle(hit.collider)
					mark.hook_size = GadgetKit.radius(hit.collider)
	mark.left = &""
	var l := _tearable()
	if not l.is_empty():
		mark.left = TEAR
		mark.left_at = l.get("at", Vector3.ZERO)
		mark.left_size = 0.4
	else:
		var palm: Object = _of_belt(&"palm")
		# (With a torn-off piece in the fist that press only holds it up.)
		var fist := is_instance_valid(moves) and moves.has_method(&"holding") and moves.call(&"holding") != null
		if palm != null and not fist and palm.has_method(&"would_take"):
			var body: Variant = palm.call(&"would_take")
			if is_instance_valid(body):
				mark.left = &"take"
				mark.left_at = GadgetKit.middle(body)
				mark.left_size = GadgetKit.radius(body)
	mark.right = &""
	mark.into = false
	mark.who = null
	var r := _offer(&"right")
	if not r.is_empty():
		mark.right = r.get("what", FINISH)
		mark.right_at = r.get("at", Vector3.ZERO)
		mark.who = GadgetKit.robot_of(r.get("body"))
		if mark.right == THROW:
			_look_for_a_hole()
		return
	if full():
		mark.right = THROW
		_look_for_a_hole()
		return
	var pile: Object = exo.get(&"pile")
	if pile == null or not pile.has_method(&"find"):
		return
	var near: float = exo.get(&"tune").reach + 1.6
	var a: Dictionary = pile.call(&"find", near + exo.get(&"tune").lunge)
	if not a.is_empty() and pile.call(&"_worth", a):
		# A ram gets nearly everywhere: only say so where it matters, at a robot.
		mark.who = GadgetKit.robot_of(a.collider)
		if a.distance <= near:
			mark.right = HIT
		elif mark.who != null:
			mark.right = &"ram"
		mark.right_at = a.position


## With something to throw: is it an open mouth that he looks at, and does the thing go in there?
func _look_for_a_hole() -> void:
	var things: Array[Node3D] = []
	if is_instance_valid(moves) and moves.has_method(&"holding") and is_instance_valid(moves.call(&"holding")):
		things.append(moves.call(&"holding"))
	elif on_hook():
		var grip: Object = _of_belt(&"haul").get(&"grip")
		if grip != null and is_instance_valid(grip.get(&"body")):
			things.append(grip.get(&"body"))
	else:
		for h: Object in _of_belt(&"palm").get(&"held"):
			if is_instance_valid(h.get(&"body")):
				things.append(h.get(&"body"))
	if things.is_empty():
		return
	var first := things[0]                           # the heaviest goes first
	var out: Array[RID] = []
	for t in things:
		if Phys.mass(t) > Phys.mass(first):
			first = t
		for b in GadgetKit.bodies(t):
			out.append(b.get_rid())
	var m := DropIn.hole(exo, GadgetKit.pick(exo, DropIn.FARTHEST, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS, 1.3, out), first)
	if not m.is_empty():
		mark.into = true
		mark.right_at = m.at


# ------------------------------------------------------------ small

func _offer(hand: StringName) -> Dictionary:
	if not is_instance_valid(moves) or not moves.has_method(&"offer"):
		return {}
	return moves.call(&"offer", hand)


func _of_belt(what: StringName) -> Object:
	var belt: Object = exo.get(&"belt")
	return belt.get(what) if is_instance_valid(belt) else null


func _set_left(job: StringName) -> void:
	if job != left:
		left = job
		if job != &"":
			took.emit(&"left", job)


func _set_right(job: StringName) -> void:
	if job != right:
		right = job
		wind = false
		if job != &"":
			took.emit(&"right", job)
