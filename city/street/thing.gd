class_name CityThing extends RigidBody3D
## A heavy loose thing on the street: to hook, swing, throw, hide behind. Asleep until touched.
## Some break into smaller pieces, some blow up.

var kind: StringName
var hp := 100.0
var bits: Array = []                  ## what it breaks into: [kind, Transform3D in its own space]
var bang := 0.0                       ## reach of the blast when it goes, m; 0 = does not blow up
var stuff: StringName = &"concrete"
var _gone := false
var _by: Node = null

func take_hit(hit: Hit) -> float:
	if _gone: return 0.0
	if hit.push > 0.0 and hit.dir != Vector3.ZERO: Phys.push(self, hit.dir * hit.push, hit.at)
	sleeping = false
	if hit.amount < 4.0: return hit.amount
	hp -= hit.amount
	if hp > 0.0: return hit.amount
	if is_instance_valid(hit.by): _by = hit.by
	if bang > 0.0:
		_gone = true; hit.broke = true
		get_tree().create_timer(randf_range(0.12, 0.4), false).timeout.connect(_blow)
	elif not bits.is_empty():
		_gone = true; hit.broke = true
		_fall_apart(hit)
	else: hp = 60.0                    # steel only gets knocked about
	return hit.amount

func _blow() -> void:
	var at := global_position + Vector3.UP * 0.4
	Fx.play(&"blast", at, bang / 6.0, Vector3.UP)
	queue_free()
	Wreck.blast(at, bang, 150.0, 5200.0, _by if is_instance_valid(_by) else null)

func _fall_apart(hit: Hit) -> void:
	Fx.play(&"wall_break" if stuff != &"wood" else &"debris_break", global_position, 0.6, hit.dir)
	Wreck.broke.emit(global_position, CityPart.PROP, stuff, 1.0, self)
	for b in bits:
		var t := CityThings.put(b[0], global_transform * (b[1] as Transform3D), get_parent())
		t.linear_velocity = linear_velocity + hit.dir * randf_range(1.0, 4.0) + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1))
		t.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)); t.sleeping = false
	queue_free()

func shake(at: Vector3, power: float, delta: float) -> void:
	take_hit(Hit.make(Hit.SHAKE, 70.0 * power * delta + 4.0 * float(bang > 0.0), at))
