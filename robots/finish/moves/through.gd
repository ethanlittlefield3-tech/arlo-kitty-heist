extends FinishMove
## From the front: the left hand has it by the collar and drags it down, the pile goes in twice,
## the second time all the way. A shield in front of it is torn aside first.

const GRAB := 0.13
const FIRST := 0.34
const SECOND := 0.57
const OFF := 0.7

## With a shield in the way: seconds from his hand on its edge until it flies, and until he is behind it.
const HEAVE := 0.09
const PAST := 0.30
const FLUNG := 16.0                  ## metres a second it goes off with
const LARGE := 1.2                   ## metres, half its longer side: less is no shield

var _to := Vector3.BACK
var _axis := Vector3.RIGHT           ## to his right
var _chest := Vector3.ZERO
var _collar := Vector3.ZERO
var _grab_at := GRAB
var _strike_at := SECOND             ## the blow that goes all the way
var _gate: RobotPart                 ## the shield,
var _gate_at := 0.0                  ## when he has it,
var _edge := Transform3D.IDENTITY    ## and his hand on its edge, in its own space


func _write() -> void:
	title = &"through"
	var c := robot.core
	_to = towards()
	_axis = Vector3.UP.cross(_to)
	var weak := weak_spot(_to)
	_chest = c.global_transform.affine_inverse() * (weak.global_transform * weak.center_of_mass) if weak != null \
		else skin(c, (_to + Vector3.UP * 0.15).normalized())
	_collar = _above_the_chest(c)
	key(&"eye", 0.0, exo.eye.eye_now())
	key(&"grip", 0.0, 0.0)
	_gate = _shield()
	if _gate != null:
		_gate_keys()
	else:
		key(&"look", 0.0, on(c, _chest))
		key(&"left", 0.0, func() -> Transform3D: return Seen.hand(Seen.at(c) * _collar + _to * 0.5, -_to))
	beat(0.01, throw_in.bind(func() -> Vector3: return Seen.at(_gate) * _gate.center_of_mass if is_instance_valid(_gate) else Seen.at(c) * _chest))
	_blow_keys()


## Half a metre up and to the left of the chest, on the side that faces him: where he sees his hand
## take it, however tall it is.
func _above_the_chest(c: RobotPart) -> Vector3:
	var back := c.global_basis.inverse()
	var box := HeldPiece.box_round(c)
	var at := (_chest + back * (Vector3.UP * 0.55 - _axis * 0.45)).clamp(box.position, box.end)
	var way := back * _to
	var k := way.abs().max_axis_index()
	at[k] = box.end[k] if way[k] > 0.0 else box.position[k]
	return at


func _blow_keys() -> void:
	var c := robot.core
	var floor_eye := exo.eye.eye_now().y
	var eye := func(near: float) -> Vector3:
		var at := Seen.at(c) * _chest + _to * near
		at.y = clampf(at.y + 0.3, floor_eye - 0.3, floor_eye + 1.5)
		return at
	key(&"eye", _grab_at, eye.bind(1.25))
	key(&"eye", _strike_at, eye.bind(1.1))
	key(&"left", _grab_at, func() -> Transform3D: return Seen.hand(Seen.at(c) * _collar + _to * 0.06, (-_to + Vector3.DOWN * 0.6).normalized()))
	key(&"grip", _grab_at, 1.0)
	var pile := func(back: float) -> Transform3D:
		return Seen.hand(Seen.at(c) * _chest + _to * back + _axis * 0.05, -_to)
	key(&"right", _grab_at, pile.bind(0.75))
	if _gate == null:
		key(&"right", FIRST - 0.06, pile.bind(0.12))
		key(&"right", FIRST + 0.05, pile.bind(0.2))
		beat(FIRST, func() -> void: stroke(Seen.at(c) * _chest, -_to, 0.45))
	key(&"right", _strike_at - 0.1, pile.bind(0.55))
	key(&"right", _strike_at, pile.bind(0.0))
	var off := _strike_at + OFF - SECOND
	key(&"left", off, null)
	key(&"right", off + 0.03, null)
	beat(_grab_at, _grab)
	beat(_strike_at, func() -> void:
		stroke(Seen.at(c) * _chest, -_to, 1.0)
		glow(3.0)
		Game.slowmo(0.4, 0.14))
	beat(off, _throw_off)
	long = off + 0.1


# --- a shield in the way -------------------------------------------------------------------

## The flat thing, larger than he is, that it holds between him and its chest; or null.
func _shield() -> RobotPart:
	var eye := exo.eye.eye_now()
	var chest := robot.core.global_transform * _chest
	for p in robot.parts:
		var h := HeldPiece.half_of(p)
		if p == robot.core or p.weak or p.loose or h[h.max_axis_index()] < LARGE or HeldPiece.kind_of(h) != HeldPiece.Kind.PLATE:
			continue
		var back := p.global_transform.affine_inverse()
		if HeldPiece.box_round(p).grow(0.1).intersects_segment(back * eye, back * chest) != null:
			return p
	return null


## Where he takes it, in its space: on its edge to his left, on the side that faces him, where that is
## in reach of his hand. It may stand upright, hang forward or swing between the two, and be thicker
## in its middle.
func _outline() -> Vector3:
	var hand := exo.eye.eye_now() - Vector3.UP * 0.4
	var best := Vector3.ZERO
	var most := -INF
	for id in _gate.get_shape_owners():
		var at := _gate.global_transform * _gate.shape_owner_get_transform(id)
		var across := (at.basis.inverse() * _axis).abs().max_axis_index()
		for i in _gate.shape_owner_get_shape_count(id):
			var box := HeldPiece.box_of(_gate.shape_owner_get_shape(id, i))
			var along := (across + 1) % 3
			var thin := (across + 2) % 3
			if box.size[thin] > box.size[along]:
				along = thin
				thin = (across + 1) % 3
			var l := box.get_center()
			l[across] = box.position[across] if at.basis[across].dot(_axis) > 0.0 else box.end[across]
			l[thin] = box.end[thin] if at.basis[thin].dot(_to - Vector3.UP * 0.3) > 0.0 else box.position[thin]
			# He can walk up to it, but he can not grow: the height counts for more.
			var off := hand - at * l
			var up := at.basis[along].y * 3.0
			var out := at.basis[along].dot(_to)
			var room := maxf(box.size[along] * 0.5 - 0.15, 0.0)
			l[along] += clampf((off.y * 3.0 * up + off.dot(_to) * out) / (up * up + out * out + 0.001), -room, room)
			var left := (at * l).dot(-_axis)
			if left > most:
				most = left
				best = _gate.global_transform.affine_inverse() * (at * l)
	return best


## He takes it by its edge on his left and flings it off to his right, like a gate; he comes in past
## that edge.
func _gate_keys() -> void:
	var place := _outline()
	var eye := exo.eye.eye_now()
	_edge = _gate.global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, -_axis, _to), _gate.global_transform * place)
	var before := func() -> Vector3:
		var at := Seen.at(_gate) * place - _axis * 0.3 + _to * 1.05
		return Vector3(at.x, eye.y, at.z)
	var stands: Vector3 = before.call()
	_gate_at = clampf(eye.distance_to(stands) / 20.0, GRAB, 0.24)
	_grab_at = _gate_at + PAST
	_strike_at = _grab_at + 0.24
	key(&"eye", _gate_at, before)
	key(&"eye", _gate_at + HEAVE, stands + _to * 0.2)
	# Wide round its fists, which still reach out for the shield.
	key(&"eye", _gate_at + HEAVE + 0.1, func() -> Vector3:
		var at := Seen.at(robot.core) * _chest + _to * 2.3 - _axis * 0.25
		return Vector3(at.x, eye.y, at.z))
	key(&"look", 0.0, func() -> Vector3: return Seen.at(_gate) * place + _axis * 0.3 if _on_him() else Seen.at(robot.core) * _chest)
	key(&"look", _gate_at + HEAVE, func() -> Vector3: return Seen.at(robot.core) * _chest)
	var hand := func(out: float) -> Transform3D: return (Seen.at(_gate) * _edge).translated(_to * out)
	key(&"left", 0.0, hand.bind(0.5))
	key(&"left", _gate_at, hand.bind(0.0))
	key(&"left", _gate_at + HEAVE, hand.bind(0.0))
	# Out with it, as far as his arm goes, and there he lets go.
	var flung: Transform3D = _gate.global_transform * _edge
	key(&"left", _gate_at + HEAVE + 0.07, flung.translated(_axis * 0.9 + _to * 0.1))
	key(&"grip", _gate_at, 1.0)
	key(&"grip", _gate_at + HEAVE, 1.0)
	key(&"grip", _gate_at + HEAVE + 0.07, 0.0)
	beat(_gate_at, func() -> void:
		Fx.hit(Seen.at(_gate) * place, _to, 1.4, &"metal")
		Fx.play(&"metal_groan", Seen.at(_gate) * place, 1.2, _to)
		Game.hitstop(0.03)
		exo.eye.push(Vector3(0.2, 0, -0.4), Vector3(-0.1, -0.25, -0.15)))
	beat(_gate_at + HEAVE, _fling)


func _on_him() -> bool:
	return is_instance_valid(_gate) and not _gate.loose


func _fling() -> void:
	if not _on_him():
		return
	var at := _gate.global_transform * _edge.origin
	_gate.break_off()
	_gate.linear_velocity = (_axis + Vector3.UP * 0.25) * FLUNG
	_gate.angular_velocity = Vector3.UP * -1.5 - _to * 0.8
	_gate.set_meta(&"struck", Wreck.now + 1.0)
	Fx.play(&"robot_part_off", at, 1.8, _axis)
	Fx.play(&"metal_snap", at + _axis * 1.5, 1.4, _axis)
	Game.hitstop(0.05)
	exo.eye.push(Vector3(0.5, 0.1, 0.3), Vector3(0.1, -0.7, -0.5))


# --- the end -------------------------------------------------------------------------------

func _grab() -> void:
	Fx.hit(Seen.at(robot.core) * _collar, _to, 1.3, &"metal")
	Fx.play(&"metal_groan", robot.center(), 0.7, _to)
	Game.hitstop(0.035)
	exo.eye.push(Vector3(0, -0.1, -0.6), Vector3(-0.25, 0.1, 0.2))


func _bend(_dt: float) -> void:
	var a := (robot.core.global_basis.inverse() * _axis).normalized()
	var down := rise(_grab_at, _grab_at + 0.17)
	var one := knock(FIRST) if _gate == null else 0.0
	var two := knock(_strike_at, 6.0)
	var back := puppet.core().basis.inverse() * _to
	var under := puppet.core().basis.inverse() * Vector3.UP
	sway(Transform3D(Basis(a, 0.40 * down - 0.2 * one - 0.35 * two),
		back * (0.3 * down - 0.16 * one - 0.4 * two) - under * 0.3 * down))
	rattle(_axis, 0.25 * down + 0.5 * one + 0.9 * two)
	if _on_him():
		# It gives a hand's width before it goes.
		puppet.bend(_gate, Transform3D(Basis.IDENTITY, (_gate.global_basis.inverse() * _axis).normalized() * 0.15 * rise(_gate_at, _gate_at + HEAVE)))


func _throw_off() -> void:
	kill(Seen.at(robot.core) * _chest, (-_to + Vector3.UP * 0.25).normalized(), 9000.0)
	leave(_to * 4.5 + Vector3.UP * 2.5)
	exo.eye.push(Vector3(0, 0.1, 1.2), Vector3(0.6, 0.0, 0.2))
