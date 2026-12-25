class_name TitlePicture
extends Node
## Behind the title: the exo hangs asleep in its frame on top of the building site, seen from the front
## with the low sun behind it. The menu's concrete wall (ui/menu/wall.gd) stands before it, so one sees
## this only through the letters of BREACH, and on the pages further down through a broken hole on the
## right. What counts is therefore the upper half: the sun behind the second letter, where the wall
## takes its beams from, the suit in the last three, and now and then something that flies past.

const FOV := 46.0
const LIGHT := 0.6               ## The sun is in the picture: with more light the sky behind the letters is only white.

var scenes: Scenes
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c := scenes._cradle()
	c.body.visible = true
	c.pose(0.0)
	scenes.take_view(view(c, 0.0), FOV)
	scenes.light(LIGHT)

func _process(dt: float) -> void:
	_t += minf(dt, 0.1)
	var c := scenes._cradle()
	scenes.cam.global_transform = view(c, _t)
	c.lamps(asleep(_t))

## It drifts from side to side as slowly as one shifts from foot to foot: what stands behind the
## letters moves past their edges, and that is what makes it deep.
static func view(c: SuitCradle, t: float) -> Transform3D:
	var at := Vector3(0.55 + sin(t * 0.13) * 0.50, 1.12 + sin(t * 0.19 + 1.0) * 0.10, -3.9 + sin(t * 0.09) * 0.22)
	var to := Vector3(2.2 + sin(t * 0.13 + 0.5) * 0.34, 2.6, 6.0)
	return c.global_transform * Transform3D(Basis.IDENTITY, at).looking_at(to, Vector3.UP)

## The suit's lamps while it sleeps: a slow breath.
static func asleep(t: float) -> float:
	return 0.16 + 0.55 * pow(0.5 + 0.5 * sin(t * 1.5 - 1.2), 3.0)
