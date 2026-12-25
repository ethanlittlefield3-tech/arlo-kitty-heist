extends Node3D
## What a blow leaves behind: craters, cracks, chipped corners, soot and the hole of a spike. Decals from
## fixed pools: each keeps its picture for good, so the card never has to arrange them anew in play. The
## oldest of its kind goes when a new one comes. A mark on something that moves goes along with it.

const TEX := "res://fx/tex/"
## name: how many, picture, normal map, how deep it reaches into things (metres for each metre of width)
const KINDS := {
	&"crater": [9, "crater_a", "crater_n", 0.30], &"crack": [11, "crack_a", "crack_n", 0.22], &"chip": [14, "chip_a", "chip_n", 0.35],
	&"hole": [6, "spike_hole_a", "", 0.4], &"soot": [6, "scorch_a", "", 0.35],
}
const FULL := 60.0                    ## metres: further away a mark is not drawn
const SUIT := 1 << 17                 ## The player's own arms are put on this layer: they take no marks.

var _all := {}                        # name -> Array[Decal]
var _turn := {}                       # name -> whose turn it is
var _riding: Array[Decal] = []        # those on something that moves
var _rng := RandomNumberGenerator.new()
var _spared := 0
var _spare_next := 0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k: StringName in KINDS:
		var d: Array = KINDS[k]
		var pool: Array[Decal] = []
		for i: int in d[0]:
			var m := Decal.new()
			m.texture_albedo = load(TEX + d[1] + ".png")
			if d[2] != "":
				m.texture_normal = load(TEX + d[2] + ".png")
			m.normal_fade = 0.55          # nothing on what stands square to it, or the picture smears
			m.cull_mask = 0xFFFFF & ~SUIT
			m.upper_fade = 0.6
			m.lower_fade = 0.6
			m.distance_fade_enabled = true
			m.distance_fade_begin = FULL * 0.7
			m.distance_fade_length = FULL * 0.3
			m.visible = false
			add_child(m)
			pool.append(m)
		_all[k] = pool
		_turn[k] = 0

## `size` is how wide the whole picture is; `tint` fits it to what it is on.
func put(kind: StringName, at: Vector3, normal: Vector3, size: float, on: Variant = null, tint := Color.WHITE, thick := 1.0) -> void:
	var pool: Array[Decal] = _all[kind]
	var i: int = _turn[kind]
	_turn[kind] = (i + 1) % pool.size()
	var m := pool[i]
	_riding.erase(m)
	var up := normal.normalized()
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized().rotated(up, _rng.randf() * TAU)
	m.global_transform = Transform3D(Basis(x, up, x.cross(up)), at)
	m.size = Vector3(size, clampf(size * float(KINDS[kind][3]), 0.25, 1.2), size)
	m.modulate = Color(tint, 1.0)
	m.albedo_mix = thick
	m.visible = true
	_spare_the_suit()
	if on is RigidBody3D and not (on as RigidBody3D).freeze or on is CharacterBody3D or on is AnimatableBody3D:
		m.set_meta(&"on", weakref(on))
		m.set_meta(&"at", (on as Node3D).global_transform.affine_inverse() * m.global_transform)
		_riding.append(m)

## The arms are nearer to what they strike than any wall, so a crater would be painted on them too.
func _spare_the_suit() -> void:
	if not is_instance_valid(Game.exo) or _spared == Game.exo.get_instance_id() and Time.get_ticks_msec() < _spare_next:
		return
	_spared = Game.exo.get_instance_id()
	_spare_next = Time.get_ticks_msec() + 2000
	for n: VisualInstance3D in Game.exo.find_children("*", "VisualInstance3D", true, false):
		if n.layers & 1:
			n.layers = n.layers & ~1 | SUIT

func clear() -> void:
	_riding.clear()
	for k: StringName in _all:
		for m: Decal in _all[k]:
			m.visible = false

func _process(_dt: float) -> void:
	for i in range(_riding.size() - 1, -1, -1):
		var m := _riding[i]
		var on: Node3D = (m.get_meta(&"on") as WeakRef).get_ref()
		if on == null or not on.is_inside_tree():
			m.visible = false
			_riding.remove_at(i)
			continue
		m.global_transform = on.get_global_transform_interpolated() * (m.get_meta(&"at") as Transform3D)
