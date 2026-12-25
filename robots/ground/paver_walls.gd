class_name PaverWalls
extends Node3D
## The concrete a Paver leaves behind. Every slab is a wall of its own, like any wall in the block:
## it stands, cracks and breaks into chunks that the gadgets can use. Only so many stand at once;
## the oldest crumbles. They stay when the Paver is gone.

const LONG := 2.6
const HIGH := 4.2
const THICK := 0.62
const HP := 100.0
const MOST := 24
const LOOKS := 3

## Whose they are: gets the credit for what they do. May be gone.
var maker: Node3D
var slabs: Array[Breakable] = []


## The kit piece of a slab. Its foot is y = 0, it is long along x.
static func piece(look := 0) -> StringName:
	var id := StringName("paver_slab_%d" % look)
	if CityKit.has(id):
		return id
	var m := CityMesher.new()
	var tone := Color(0.80, 0.78, 0.74) if look != 1 else Color(0.74, 0.73, 0.70)
	# Cast in one go behind the machine: the marks of the boards lie along it.
	m.mat(&"board", tone).block(Vector3(0, HIGH * 0.5, 0), Vector3(LONG, HIGH, THICK), 0.05)
	m.mat(&"concrete", CityKit.DIM)
	m.box(Vector3(0, 0.16, 0), Vector3(LONG, 0.32, THICK + 0.22), 0.05)
	m.box(Vector3(0, 2.1, 0), Vector3(LONG, 0.1, THICK + 0.06), 0.02)
	# The holes of the ties that held the mould together.
	m.mat(&"concrete", CityKit.DARK)
	for x: float in [-0.8, 0.8]:
		for y: float in [1.0, 3.1]:
			for z: float in [-1.0, 1.0]:
				m.box(Vector3(x, y, z * (THICK * 0.5 + 0.004)), Vector3(0.09, 0.09, 0.012), 0.0)
	# Steel sticks out of the top, bent by nobody in particular.
	m.mat(&"rust", Color(0.86, 0.66, 0.52))
	for i in 5:
		var x := -1.04 + i * 0.52
		var tall := 0.24 + 0.2 * fposmod(sin((i + 1) * 7.3 + look * 3.1) * 4.7, 1.0)
		var lean := 0.12 * sin((i + look * 5) * 2.9)
		m.bar(Vector3(x, HIGH - 0.05, 0.12), Vector3(x + lean, HIGH + tall, 0.12 - lean * 0.6), 0.035)
		m.bar(Vector3(x + 0.07, HIGH - 0.05, -0.13), Vector3(x + 0.07 - lean * 0.5, HIGH + tall * 0.8, -0.13 + lean), 0.035)
	if look == 2:
		m.mat(&"metal", CityKit.SAFETY)
		m.box(Vector3(0, 3.78, 0), Vector3(LONG, 0.3, THICK + 0.012), 0.0)
		m.mat(&"metal", CityKit.DARK)
		for i in 4:
			m.push(Transform3D(Basis(Vector3.BACK, 0.6), Vector3(-0.98 + i * 0.65, 3.78, 0)))
			m.box(Vector3.ZERO, Vector3(0.17, 0.33, THICK + 0.02), 0.0)
			m.pop()
	return CityKit.put(m.piece(id, &"concrete", 2900.0, HP, Vector3i(3, 3, 1)))


## Makes and cuts the pieces ahead of time, so that the first wall costs nothing.
static func warm() -> void:
	for i in LOOKS:
		Wreck.piece(piece(i))
	Wreck.fresh = true


## Puts a slab there at once, whole and breakable.
func place(at: Transform3D, look := -1) -> Breakable:
	var p := CityPlan.new()
	p.id = &"paver_wall"
	p.title = "Concrete"
	p.xf = at
	p.add(piece(look if look >= 0 else randi() % LOOKS), Transform3D.IDENTITY, CityPart.WALL)
	p.measure()
	var b := Breakable.build(p, self)
	slabs.append(b)
	_thin_out()
	DriveMap.of(self).changed(at * p.bounds)
	return b


## A slab comes up out of the street there, `wait` seconds from now, and throws up what is on it.
func rise(at: Transform3D, wait := 0.0, stays := true) -> PaverSlab:
	var s := PaverSlab.new()
	s.walls = self
	s.wait = wait
	s.stays = stays
	s.foot = at
	add_child(s)
	return s


## The slab that stands in a box, or null.
func in_box(box: AABB, xform: Transform3D) -> Breakable:
	var back := xform.affine_inverse()
	for b in slabs:
		if standing(b) and (back * b.span).intersects(box):
			return b
	return null


static func standing(b: Variant) -> bool:
	return is_instance_valid(b) and (b as Breakable).state[0] <= Breakable.CUT and (b as Breakable).stands[0] == 1


## Breaks one where it stands: into chunks, away along `dir`.
static func burst(b: Breakable, at: Vector3, dir: Vector3, speed := 8.0) -> void:
	if standing(b):
		Wreck.crush(b.span.grow(0.05), Transform3D.IDENTITY, HP * 4.0, dir * speed)
		Fx.play(&"wall_break", at, 1.6, dir)


func _thin_out() -> void:
	for i in range(slabs.size() - 1, -1, -1):
		if not is_instance_valid(slabs[i]):
			slabs.remove_at(i)
	var up := slabs.filter(standing)
	while up.size() > MOST:
		var old: Breakable = up.pop_front()
		old.crumble(0)
	# What is broken for good goes with its last chunk.
	for b in slabs.duplicate():
		if not standing(b) and slabs.size() > MOST * 2:
			slabs.erase(b)
			b.queue_free()
