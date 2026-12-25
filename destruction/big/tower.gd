class_name BigTower
extends Node3D
## The water tower. Take one leg and it leans over to that side, slowly at first; where the tank
## lands it bursts, and the water runs down the street. A good blow on the tank makes it leak.

const WATER := 45000.0        ## kg of the tank that is water

signal tipped(toward: Vector3)

var body: BigBody
var tank: BigPart
var fallen := false
var burst := false

var _mid := Vector3.ZERO      # of the tank, in the part's own space
var _leaks: Array = []


static func from(plan: CityPlan) -> BigTower:
	var t := BigTower.new()
	t.transform = plan.xf
	var parts := BigThings.parts_of(plan)
	for p in parts:
		if p.tag == &"tank":
			t.tank = p
			t._mid = p.xf.affine_inverse() * (plan.marks.get("tank_centre", p.xf * p.middle()) as Vector3)
	t.body = BigBody.make(parts, true, &"water")
	return t


func _ready() -> void:
	add_to_group(&"water_tower")
	body.crash_radius = 4.0
	body.cutter = _broken
	body.hurt.connect(func(p: BigPart, amount: float, hit: Hit) -> void:
		if p != tank or hit.kind == Hit.SHAKE:
			return
		if fallen and hit.kind == Hit.CRUSH and amount > 90.0:
			p.hp = 0.0               # it lands: that is the end of it
		elif amount > 25.0:
			leak(hit.at))
	add_child(body)
	Flood.warm(self)
	# The burst dents the tank: its points come back from the graphics card now, not then.
	for s in tank.mesh.get_surface_count():
		MeshCut.arrays(tank.mesh, s)


## A leg or the tank gives way.
func _broken(p: BigPart, hit: Hit) -> bool:
	if p == tank:
		_burst(hit)
		return true
	if fallen or p.tag != &"leg":
		return false
	fallen = true
	var side := p.xf.origin
	side.y = 0.0
	_tip.call_deferred((global_basis * side).normalized(), hit)
	return false


func _tip(toward: Vector3, hit: Hit) -> void:
	if burst or not is_instance_valid(body):
		return
	if hit.by:
		body.set_meta(&"by", hit.by)
	Fx.play(&"metal_groan", global_position + Vector3.UP * 14.0, 3.0, toward)
	# It turns over the line between the two legs beside the one that is gone.
	var axis := Vector3.UP.cross(toward).normalized()
	var w := axis * 0.24
	var com := body.global_transform * body.center_of_mass
	body.max_contacts_reported = 16
	body.let_go(w.cross(com - global_position), w)
	tipped.emit(toward)
	Wreck.let_go.emit(self, com, body.mass)


func _burst(hit: Hit) -> void:
	if burst:
		return
	burst = true
	for l: Object in _leaks:
		l.call(&"stop")
	var b := tank.body()
	var at := tank.world(_mid)
	var v := b.velocity_at(at) if b else Vector3.ZERO
	var dir := Vector3(v.x, 0, v.z)
	if dir.length() < 2.0:
		dir = Vector3(hit.dir.x, 0, hit.dir.z)
	Fx.play(&"tank_burst", at, 3.0, dir.normalized() if dir.length() > 0.1 else Vector3.UP)
	Flood.start(at, dir, 1.0, hit.by)
	# What is left is an empty tin: light enough to throw.
	tank.mass = maxf(tank.mass - WATER, 6000.0) * 0.5
	tank.hp = 500.0
	tank.max_hp = 500.0
	if b == null:
		return
	b._weigh()
	b._draw_parts()
	var look: MeshInstance3D = b._looks.get(tank)
	if look:
		var back := look.global_transform.affine_inverse()
		var down := (back.basis * hit.dir).normalized()
		var m := BigShape.dented(look.mesh, back * hit.at, down if down.length() > 0.5 else Vector3.UP, 1.6, 6.0)
		if m:
			look.mesh = m
			tank.mesh = m
	if not fallen:
		fallen = true
		_shed.call_deferred(hit)


## Burst while it stood: the empty tank comes off its legs.
func _shed(hit: Hit) -> void:
	if is_instance_valid(body) and body.parts.has(tank):
		body.cutter = Callable()
		body._cut(tank, hit)


## A hole in the tank: water pours out of it for the rest of its life. It costs the tank nothing.
func leak(at: Vector3) -> void:
	if burst or _leaks.size() >= 5:
		return
	var b := tank.body()
	if b:
		_leaks.append(Fx.loop(&"water_pour", b, b.global_transform.affine_inverse() * at))
