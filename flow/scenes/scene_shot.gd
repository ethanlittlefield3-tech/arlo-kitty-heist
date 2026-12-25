class_name SceneShot
extends RefCounted
## One scene. The picture is worked out from the time alone (`frame`), and what happens once on
## the way is a cue. `finish` always runs, also when the scene is skipped or never shown: it
## leaves everything as if the scene had played through.

var scenes: Scenes
var length := 6.0
## Seconds in which no key skips it, and whether the move keys do: in the middle of play a hand is
## always on some key.
var hold := 0.35
var in_play := false

var _cues: Array[Array] = []      # [seconds, Callable]
var _next := 0

## Its name in film strips and tests.
func name() -> String:
	return "scene"

func begin() -> void:
	pass

## `t` seconds of the scene, `dt` real seconds since the last frame.
func frame(_t: float, _dt: float) -> void:
	pass

## One physics tick, before anything else moves.
func tick(_dt: float) -> void:
	pass

## True while something still hides the picture: the scene's clock stands still.
func waits() -> bool:
	return false

func finish() -> void:
	pass

func cue(at: float, what: Callable) -> void:
	_cues.append([at, what])

func run_cues(t: float) -> void:
	while _next < _cues.size() and t >= _cues[_next][0]:
		_next += 1
		(_cues[_next - 1][1] as Callable).call()

# ---------------------------------------------------------------- helpers

## 0 before `a`, 1 after `b`, smooth between.
static func ease_in_out(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)

## 0 before `a`, 1 after `b`, straight between.
static func part(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(b - a, 0.0001), 0.0, 1.0)

## Falls from 1 to 0 after `at`, half gone in `half` seconds; 0 before.
static func fade_from(t: float, at: float, half: float) -> float:
	return 0.0 if t < at else pow(0.5, (t - at) / half)

## A smooth way through [seconds, point] keys that rests at both ends.
static func along(keys: Array, t: float) -> Vector3:
	var n := keys.size()
	if t <= keys[0][0]:
		return keys[0][1]
	if t >= keys[n - 1][0]:
		return keys[n - 1][1]
	var i := 0
	while keys[i + 1][0] < t:
		i += 1
	var ta: float = keys[i][0]
	var tb: float = keys[i + 1][0]
	var a: Vector3 = keys[i][1]
	var b: Vector3 = keys[i + 1][1]
	# At an end the way is mirrored: that makes the speed there zero.
	var pre: Vector3 = keys[i - 1][1] if i > 0 else b
	var pre_t: float = keys[i - 1][0] if i > 0 else ta - (tb - ta)
	var post: Vector3 = keys[i + 2][1] if i + 2 < n else a
	var post_t: float = keys[i + 2][0] if i + 2 < n else tb + (tb - ta)
	return a.cubic_interpolate_in_time(b, pre, post, (t - ta) / (tb - ta), tb - ta, pre_t - ta, post_t - ta)

## A smooth way through some points, asked by the share of its length: an ease on the share is an
## ease on the speed, wherever the points lie.
class Way:
	var _c := Curve3D.new()

	func _init(points: Array[Vector3]) -> void:
		_c.bake_interval = 0.05
		var n := points.size()
		for i in n:
			var a := points[maxi(i - 1, 0)]
			var b := points[mini(i + 1, n - 1)]
			var way := (b - a).normalized()
			var before := points[i].distance_to(a) * 0.36
			var after := points[i].distance_to(b) * 0.36
			_c.add_point(points[i], -way * before, way * after)

	func long() -> float:
		return _c.get_baked_length()

	func at(share: float) -> Vector3:
		return _c.sample_baked(clampf(share, 0.0, 1.0) * _c.get_baked_length(), true)
