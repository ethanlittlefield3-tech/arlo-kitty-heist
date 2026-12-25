class_name CityFoliage extends RefCounted
## Leaves for trees and hedges: cards with a drawn twig on them, set round a clump at random.

static var _m: ShaderMaterial

static func mat() -> ShaderMaterial:
	if _m == null:
		_m = ShaderMaterial.new(); _m.shader = preload("res://city/street/foliage.gdshader"); _m.set_shader_parameter(&"leaves", preload("res://city/street/leaves.png")); _m.resource_name = &"foliage"; CityWind.join(_m)
	return _m

## One card, `size` wide, looking towards `face`. `n`: the normal all of it is lit by. `cell`: 0 to 2 twigs, 3 fallen leaves.
static func card(m: CityMesher, at: Vector3, face: Vector3, size: float, spin: float, n: Vector3, tint: Color, cell: int) -> void:
	var z := face.normalized(); var x := (Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).cross(z).normalized().rotated(z, spin); var y := z.cross(x)
	var o := Vector2(cell % 2, cell / 2) * 0.5; m.use(&"foliage"); m._col = tint; m._layer = 0.0; m._glow = 0.0; var q := -1
	for c in [[-1, 1, 0, 0], [1, 1, 1, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]:
		var v := m.vert(at + (x * c[0] + y * c[1]) * size * 0.5, n, o + Vector2(c[2], c[3]) * 0.5)
		if q < 0: q = v
	m.b.i.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

## A round clump of `count` cards about `at`; `heart` is the middle of the whole crown.
static func clump(m: CityMesher, at: Vector3, r: Vector3, count: int, size: float, heart: Vector3, r_: RandomNumberGenerator) -> void:
	for i in count:
		var y := 1.0 - 1.75 * (i + 0.5) / count; var a := i * 2.39996 + r_.randf_range(-0.4, 0.4)          # evenly over the ball, few below
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)); var k := r_.randf_range(0.60, 0.95); var p := at + d * r * k
		var face := (d + Vector3(r_.randfn(0.0, 0.45), r_.randfn(0.0, 0.45), r_.randfn(0.0, 0.45))).normalized()
		var lit := clampf(0.62 + 0.45 * d.y, 0.0, 1.0) * lerpf(0.55, 1.0, (k - 0.6) / 0.35); var t := r_.randf_range(0.86, 1.10)
		card(m, p, face, size * r_.randf_range(0.85, 1.2), r_.randf() * TAU, ((p - heart).normalized() * 0.7 + d * 0.5).normalized(), Color(t, t, t * r_.randf_range(0.92, 1.0), lit), r_.randi() % 3)

## Leaves over a box, thick on its top and sides (a hedge).
static func hedge(m: CityMesher, c: Vector3, s: Vector3, tint: Color, r_: RandomNumberGenerator, size := 0.5) -> void:
	for f in [[Vector3.UP, s.x, s.z], [Vector3.BACK, s.x, s.y], [Vector3.FORWARD, s.x, s.y], [Vector3.RIGHT, s.z, s.y], [Vector3.LEFT, s.z, s.y]]:
		var n: Vector3 = f[0]; var u := Vector3.RIGHT if absf(n.x) < 0.5 else Vector3.BACK; var v := n.cross(u); var nu := maxi(1, ceili(f[1] / (size * 0.62))); var nv := maxi(1, ceili(f[2] / (size * 0.62)))
		for i in nu:
			for j in nv:
				var at: Vector3 = c + n * absf(n.dot(s)) * 0.5 + u * f[1] * ((i + r_.randf_range(0.2, 0.8)) / nu - 0.5) + v * f[2] * ((j + r_.randf_range(0.2, 0.8)) / nv - 0.5)
				var face := (n + Vector3(r_.randfn(0.0, 0.4), r_.randfn(0.1, 0.35), r_.randfn(0.0, 0.4))).normalized(); var t := r_.randf_range(0.8, 1.12)
				var low := clampf((at.y - c.y) / s.y + 0.6, 0.35, 1.0); card(m, at, face, size * r_.randf_range(0.8, 1.2), r_.randf() * TAU, (n + face).normalized(), Color(tint.r * t, tint.g * t, tint.b * t, low), r_.randi() % 3)
