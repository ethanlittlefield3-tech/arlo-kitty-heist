extends StaticBody3D
## A wall for the gadget tests with the calls of the real ones: many parts in one body, each
## can crack, break, be shaken loose and torn out.

const SIZE := Vector3(2.0, 2.0, 0.4)
const HP := 100.0

var hp := {}
var parts := {}          ## shape index -> CollisionShape3D
var hits: Array[Hit] = []


func build(cols: int, rows: int) -> void:
	add_to_group(&"breakable")
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"concrete")
	var i := 0
	for yy in rows:
		for x in cols:
			var c := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = SIZE
			c.shape = b
			c.position = Vector3((x - (cols - 1) * 0.5) * SIZE.x, (yy + 0.5) * SIZE.y, 0.0)
			add_child(c)
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = SIZE * 0.985
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.66, 0.62, 0.56) * (0.88 + 0.12 * float((i * 7) % 5) / 4.0)
			mat.roughness = 0.9
			bm.material = mat
			m.mesh = bm
			c.add_child(m)
			parts[i] = c
			hp[i] = HP
			i += 1


func has_part(shape: int) -> bool:
	return parts.has(shape)


func _nearest(at: Vector3) -> int:
	var best := -1
	var near := INF
	for i: int in parts:
		var d: float = (to_local(at) - (parts[i] as Node3D).position).length()
		if d < near:
			near = d
			best = i
	return best if near < 2.6 else -1


func take_hit(h: Hit) -> float:
	hits.append(h)
	var i := h.shape if h.shape >= 0 and parts.has(h.shape) else _nearest(h.at)
	if i < 0:
		return 0.0
	hp[i] -= h.amount
	if hp[i] <= 0.0:
		_loosen(i, h.dir * clampf(h.push / 400.0, 1.0, 14.0))
		h.broke = true
	return h.amount


func shake(at: Vector3, power: float, delta: float) -> void:
	var i := _nearest(at)
	if i < 0:
		return
	hp[i] -= power * delta * HP / 1.5
	if hp[i] <= 0.0:
		_loosen(i, Vector3.ZERO)


func rip(at: Vector3, toward: Vector3) -> RigidBody3D:
	var i := _nearest(at)
	if i < 0 or hp[i] > HP * 0.7:
		return null
	return _loosen(i, (toward - at).normalized() * 3.0)


func _loosen(i: int, v: Vector3) -> RigidBody3D:
	var c: CollisionShape3D = parts[i]
	var rb := RigidBody3D.new()
	rb.mass = 420.0
	var xf := c.global_transform
	var shape := CollisionShape3D.new()
	shape.shape = c.shape
	rb.add_child(shape)
	var mesh := c.get_child(0)
	c.remove_child(mesh)
	rb.add_child(mesh)
	get_parent().add_child(rb)
	rb.global_transform = xf
	rb.linear_velocity = v
	rb.reset_physics_interpolation()
	Wreck.adopt(rb, &"concrete")
	c.disabled = true
	parts.erase(i)
	return rb
