class_name LandlordMark
extends Decal
## A cracked place in the street: where a foot came down, where a shell burst. There are never more
## than MOST of them; the oldest goes when a new one is wanted.

const MOST := 14
const FADE := 3.0

static var _all: Array[LandlordMark] = []

var stay := 14.0
var _age := 0.0


## `burnt` 0 to 1 blackens it.
static func leave(home: Node, at: Vector3, wide: float, seconds := 14.0, burnt := 0.0) -> LandlordMark:
	_all = _all.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m.is_queued_for_deletion())
	if _all.size() >= MOST:
		_all.pop_front().queue_free()
	var m := LandlordMark.new()
	m.texture_albedo = load("res://robots/landlord/models/%s.png" % ("scorch" if burnt > 0.5 else "crack"))
	m.texture_normal = load("res://robots/landlord/models/crack_normal.png")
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


func _process(dt: float) -> void:
	_age += dt
	if _age > stay:
		modulate.a = clampf(1.0 - (_age - stay) / FADE, 0.0, 1.0)
		if _age > stay + FADE:
			queue_free()
