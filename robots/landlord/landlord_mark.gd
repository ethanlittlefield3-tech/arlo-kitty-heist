class_name LandlordMark
extends Decal
## A cracked place in the street: where a foot came down, where a shell burst. There are never more
## than MOST of them; the oldest goes when a new one is wanted.

const MOST := 14
const FADE := 3.0
const CRACK := preload("res://robots/landlord/models/crack.png")
const SCORCH := preload("res://robots/landlord/models/scorch.png")
const DENTS := preload("res://robots/landlord/models/crack_normal.png")

static var _all: Array[LandlordMark] = []

var stay := 14.0
var _age := 0.0


## `burnt` 0 to 1 blackens it.
static func leave(home: Node, at: Vector3, wide: float, seconds := 14.0, burnt := 0.0) -> LandlordMark:
	_all = _all.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m.is_queued_for_deletion())
	if _all.size() >= MOST:
		_all.pop_front().queue_free()
	var m := LandlordMark.new()
	m.texture_albedo = SCORCH if burnt > 0.5 else CRACK
	m.texture_normal = DENTS
	m.size = Vector3(wide, 1.0, wide)
	m.position = at
	m.rotation.y = randf() * TAU
	m.upper_fade = 0.2
	m.distance_fade_enabled = true
	m.distance_fade_begin = 90.0
	m.stay = seconds
	home.add_child(m)
	_all.append(m)
	return m


## Both pictures, hidden. All decals share one big picture on the card, and it is put together again
## when one is new in it: as long as these two hang on the robot, none ever is.
static func ready_made() -> Array[Decal]:
	var out: Array[Decal] = []
	for t: Texture2D in [CRACK, SCORCH]:
		var d := Decal.new()
		d.texture_albedo = t
		d.texture_normal = DENTS
		d.visible = false
		out.append(d)
	return out


func _process(dt: float) -> void:
	_age += dt
	if _age > stay:
		modulate.a = clampf(1.0 - (_age - stay) / FADE, 0.0, 1.0)
		if _age > stay + FADE:
			queue_free()
