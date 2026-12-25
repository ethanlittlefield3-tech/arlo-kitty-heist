class_name Debris
extends RigidBody3D
## A loose piece: one chunk, a whole wall, a floor with everything on it, or half a building. It
## is made of elements of the building it came from (whole parts and single chunks) and can break
## further. `Wreck` keeps a pool of these: never free one yourself, never keep one after `gone`.

signal gone            ## It crumbled or was cleaned up. Let go of it.

var house: Breakable
var slot := 0                         ## Its row in the table of moving bodies on the graphics card.
var rest_inv := Transform3D.IDENTITY  ## From the building as built to this body: at = global_transform * rest_inv.
var parts := PackedInt32Array()       ## Whole parts in it.
var bits := PackedInt32Array()        ## Single chunks in it: part * 64 + chunk.
var el := PackedInt32Array()          ## Per shape, as in BreakBody.
var shape_no := {}                    ## Element to its first shape.
var reach := 1.0                      ## Rough radius.
var far := 1.0                        ## From its middle to the furthest corner of it.
var kg := 0.0                         ## What it really weighs (`mass` has a ceiling, for the physics).
var born := 0.0
var last_v := Vector3.ZERO
var last_w := Vector3.ZERO
var quiet := 0.0                      ## Seconds without a blow given or taken.
var looked := 0                       ## The tick of `last_v`: slow ones are looked at in every second one.
var pushed := -1                      ## The tick in which Phys.push last changed its speed.
var place := Vector3.INF              ## Where it was when somebody looked whether it gets anywhere,
var placed := 0.0                     ## and when to look again.
var fading := false
var in_moving := false
var torn := 0.0                       ## When to look whether it still hangs together (0 = no need).
var sure := false                     ## It did hang together before it lost what is in `lost`.
var lost := PackedInt32Array()        ## Elements that left it since somebody looked. Below 0: part
                                      ## -e / 64 - 1 is still here, but lost what it lay against.
var hang: Hang                        ## The search for what no longer hangs on to it, while it goes on.
var topple: Topple                    ## Set while it goes over (topple.gd moves it).
var settled := false                  ## Lies for good: a slope of floors that is not simulated.
var rests_at := 0.0                   ## The height it came to lie at.
var on_what: Array[Array] = []        ## What carries it while it is bedded: [body, element, slot, place].
var boomed := 0.0
var snapped := 0.0
var struck := 0.0                     ## No new blow dealt before this moment.
var broken := 0.0                     ## 0 to 1: how much its fall has cracked it, for the eye.
var waits := false                    ## A blow it took has not been dealt with yet (Wreck._hits).

func _init() -> void:
	sleeping_state_changed.connect(_woke)

func _woke() -> void:
	if not sleeping and house and not in_moving:
		in_moving = true
		last_v = linear_velocity
		last_w = angular_velocity
		looked = Engine.get_physics_frames()
		Wreck.moving.append(self)

func _exit_tree() -> void:
	if house and not fading:
		Wreck.lost(self)

func at_rest() -> Transform3D:
	return global_transform * rest_inv

## How far it leans, in radians.
func lean() -> float:
	return acos(clampf((global_basis * rest_inv.basis).y.normalized().y, -1.0, 1.0))

## It was dropped or fell on something: more cracks run over it.
func batter(much: float) -> void:
	broken = minf(broken + much, 0.95)
	Wreck.look(slot, broken, 1.0)

func count() -> int:
	return parts.size() + bits.size()

## What has left it and was not gone round to the end, for whoever takes over from the search.
func take_lost() -> PackedInt32Array:
	var l := lost
	if hang:
		l = hang.lost + lost
		sure = hang.knew
		hang = null
	lost = PackedInt32Array()
	return l

func take_hit(h: Hit) -> float:
	return house.take_hit(h, self) if house else 0.0

func shake(at: Vector3, power: float, delta: float) -> void:
	if house:
		house.shake_at(at, power, delta, self)

## A loose piece that is already in one chunk just comes along whole.
func rip(at: Vector3, toward: Vector3) -> RigidBody3D:
	if house == null or count() == 1:
		return self
	return house.rip_at(at, toward, self)

func has_part(shape: int) -> bool:
	return house != null and shape >= 0 and shape < el.size() and house.still_there(el[shape], self)

func part_info(shape: int) -> Dictionary:
	return house.info(el[shape]) if house and shape >= 0 and shape < el.size() else {}

## Out of the physics while its shapes change, back in at the end of the tick: see BreakBody.
var _space := RID()
var _deep := 0

func open() -> void:
	_deep += 1
	if not _space.is_valid() and is_inside_tree():
		_space = get_world_3d().space
		PhysicsServer3D.body_set_space(get_rid(), RID())

func close() -> void:
	_deep -= 1
	if _deep == 0 and _space.is_valid():
		Wreck.reenter(self)

## Back in the physics now: before somebody pushes it.
func back() -> void:
	if _space.is_valid() and _deep == 0:
		if is_inside_tree():
			PhysicsServer3D.body_set_space(get_rid(), _space)
		_space = RID()
		sleeping = false
		Wreck.rouse(self)

func add(rid: RID, xf: Transform3D, element: int) -> int:
	PhysicsServer3D.body_add_shape(get_rid(), rid, xf)
	el.append(element)
	if not shape_no.has(element):
		shape_no[element] = el.size() - 1
	return el.size() - 1

func off(shape: int) -> void:
	PhysicsServer3D.body_set_shape_disabled(get_rid(), shape, true)

## Takes an element's shapes out (its first shape and the ones right behind it).
func drop(element: int) -> void:
	if sure:
		lost.append(element)
	var s: int = shape_no.get(element, -1)
	while s >= 0 and s < el.size() and el[s] == element:
		off(s)
		s += 1
	shape_no.erase(element)

## Roughly where it is, as a box in the world.
func where() -> AABB:
	return AABB(global_position - Vector3.ONE * reach * 0.7, Vector3.ONE * reach * 1.4)
