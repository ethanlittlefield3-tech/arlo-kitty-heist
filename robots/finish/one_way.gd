class_name OneWay
extends RefCounted
## Something that turns from one attitude into another while both of them move. With half a turn
## between them there are two ways round, as long as each other, and the plain blend jumps from one to
## the other as soon as they move a hair. This one goes on round the way it began.

var _gap := Quaternion.IDENTITY
var _begun := false


func between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var from := a.basis.get_rotation_quaternion()
	var gap := from.inverse() * b.basis.get_rotation_quaternion()
	if gap.dot(_gap) < 0.0 if _begun else gap.w < 0.0:
		gap = -gap
	_gap = gap
	_begun = true
	return Transform3D(Basis((from * Quaternion.IDENTITY.slerpni(gap, k)).normalized()), a.origin.lerp(b.origin, k))


## With about half a turn between them the shorter way is a matter of luck: this says which one it takes.
## `half` answers how good a way is by where it is half way, more is better.
func choose(a: Transform3D, b: Transform3D, half: Callable) -> void:
	_begun = false
	var best := _gap
	var most := -INF
	for s: float in [1.0, -1.0]:
		_gap = Quaternion(a.basis.get_rotation_quaternion().inverse() * b.basis.get_rotation_quaternion()) * s
		if _gap.w < -0.25:
			continue
		_begun = true
		var good: float = half.call(between(a, b, 0.5))
		if good > most:
			most = good
			best = _gap
	_gap = best
	_begun = true
