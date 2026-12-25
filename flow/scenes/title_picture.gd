class_name TitlePicture
extends Node
## Behind the title menu: the exo stands open in its cradle on the garage roof, and the block lies
## before it in the last sun. The menu is on the left, the suit on the right.

const FOV := 38.0

var scenes: Scenes
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c := scenes._cradle()
	c.body.visible = true
	c.pose(0.0)
	scenes.take_view(view(c, 0.0), FOV)

func _process(dt: float) -> void:
	_t += minf(dt, 0.1)
	scenes.cam.global_transform = view(scenes._cradle(), _t)

## A slow breath of a camera: it never stands quite still and never goes anywhere.
static func view(c: SuitCradle, t: float) -> Transform3D:
	var at := Vector3(-1.75 + sin(t * 0.11) * 0.55, 1.35 + sin(t * 0.17 + 1.0) * 0.10, 4.7 + cos(t * 0.09) * 0.25)
	var to := Vector3(-1.9 + sin(t * 0.07) * 0.2, 2.35, -6.0)
	return c.global_transform * Transform3D(Basis.IDENTITY, at).looking_at(to, Vector3.UP)
