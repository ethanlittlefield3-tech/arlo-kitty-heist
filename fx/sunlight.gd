extends Node
## Where the low sun reaches. A map of the block that says for every place how high the shade of the
## buildings goes there: a cloud of dust is blue below that height and gold above it (puff.gdshader).
##
## It is made from the bodies that stand still: one ray down into every cell, a few each tick, then one
## walk away from the sun that lets every roof throw its shade. When a building comes down, it is made again.

const CELLS := 64
const SIDE := 256.0                  ## metres; the force field stands at 118
const CELL := SIDE / CELLS
const TOP := 150.0
const EACH_TICK := 160

var shade := ImageTexture.new()
var box := Vector4(-SIDE * 0.5, -SIDE * 0.5, SIDE, SIDE)
var ready_once := false

var _high := PackedFloat32Array()    # the highest thing in each cell
var _low := PackedFloat32Array()     # up to where it is in the shade
var _ray := PhysicsRayQueryParameters3D.new()
var _next := -1                      # the cell whose turn it is; -1: nothing to do
var _line := -1                      # the same for the walk
var _again: Array[float] = []        # seconds until the map is made anew
var _to_sun := Vector3(-0.80, 0.37, 0.47)

func _ready() -> void:
	_high.resize(CELLS * CELLS)
	_low.resize(CELLS * CELLS)
	_low.fill(-100.0)
	_ray.collision_mask = Layers.WORLD
	shade.set_image(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _low.to_byte_array()))

## Look at the block again: now, and once more when what falls has come to rest.
func look(to_sun: Vector3) -> void:
	_to_sun = to_sun
	_again = [0.0]

func something_fell() -> void:
	if ready_once and _again.size() < 2:
		_again = [2.0, 5.0]

func _physics_process(dt: float) -> void:
	if _next < 0 and _line < 0:
		if _again.is_empty():
			return
		_again[0] -= dt
		if _again[0] > 0.0:
			return
		_again.pop_front()
		_next = 0
	if _next >= 0:
		_scan()
	else:
		_walk()

func _scan() -> void:
	var space := get_viewport().world_3d.direct_space_state
	for i in EACH_TICK:
		var at := Vector3(box.x + (_next % CELLS + 0.5) * CELL, TOP, box.y + (_next / CELLS + 0.5) * CELL)
		_ray.from = at
		_ray.to = Vector3(at.x, -20.0, at.z)
		var h := space.intersect_ray(_ray)
		_high[_next] = (h.position as Vector3).y if not h.is_empty() else -20.0
		_next += 1
		if _next >= CELLS * CELLS:
			_next = -1
			_line = 0
			return

## Eight lines of cells a tick, beginning on the side of the sun. Each takes over the shade of the line
## before it, a little lower, or the roof that stands there when that is higher.
func _walk() -> void:
	var along_x := absf(_to_sun.x) >= absf(_to_sun.z)
	var main := _to_sun.x if along_x else _to_sun.z
	var side := (_to_sun.z if along_x else _to_sun.x) / absf(main)
	var drop := _to_sun.y / absf(main) * CELL
	var first := 0 if main < 0.0 else CELLS - 1
	var step := 1 if main < 0.0 else -1
	for k in 8:
		var i := first + step * _line
		for j in CELLS:
			var s := -100.0
			if _line > 0:
				var f := clampf(j + side, 0.0, CELLS - 1.0)
				var a := int(f)
				var b := mini(a + 1, CELLS - 1)
				s = lerpf(_top(i - step, a, along_x), _top(i - step, b, along_x), f - a) - drop
			_low[(j * CELLS + i) if along_x else (i * CELLS + j)] = s
		_line += 1
		if _line >= CELLS:
			_line = -1
			ready_once = true
			shade.update(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _low.to_byte_array()))
			return

func _top(i: int, j: int, along_x: bool) -> float:
	var c := (j * CELLS + i) if along_x else (i * CELLS + j)
	return maxf(_high[c], _low[c])

## How much of the sun reaches a place, 0 to 1.
func at(place: Vector3) -> float:
	var x := clampi(int((place.x - box.x) / CELL), 0, CELLS - 1)
	var z := clampi(int((place.z - box.y) / CELL), 0, CELLS - 1)
	return smoothstep(-0.5, 2.0, place.y - _low[z * CELLS + x])
