extends TestCase
## Free play with the real robots in the real block: each comes in alive, holds still while it is
## asleep, and there are never too many. A second Landlord does not land on the wreck of the first.

var exo: Exo
var f: FreePlay

func run() -> void:
	var city: Node3D = (load("res://city/city.tscn") as PackedScene).instantiate()
	Game.arena = self
	add_child(city)
	await ticks(4)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	add_child(exo)
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(44, 0.1, 62)))
	exo.no_harm = true
	await ticks(20)
	FreePlay.bent = {}
	f = FreePlay.new()
	f.exo = exo
	add_child(f)
	f.start(&"")
	for kind: StringName in FreePlay.NAMES:
		if kind != &"landlord" and ResourceLoader.exists(Game.ROBOTS[kind]):
			await _one(kind)
	await _landlords()
	await _many()
	FreePlay.bent = {}

func _one(kind: StringName) -> void:
	var called: String = FreePlay.NAMES[kind]
	var r := f.call_in(kind) as Robot
	await ticks(3)
	check(is_instance_valid(r) and r.global_position.distance_to(exo.global_position) > 8.0, "%s comes in at a distance" % called)
	await ticks(180)
	check(is_instance_valid(r) and not r.dead and r.hull01() > 0.6, "%s is well three seconds later" % called)
	if not is_instance_valid(r) or r.dead:
		return
	f._on_pick(&"asleep", true)
	await ticks(300)                    # until it has come to rest: a truck rolls out
	var at := r.global_position
	var hull := r.hull
	await ticks(180)
	check(not r.dead and at.distance_to(r.global_position) < 3.0 and is_equal_approx(hull, r.hull), "Asleep it stays where it is (%.1f m in three seconds)" % at.distance_to(r.global_position))
	f._on_pick(&"asleep", false)
	f.clear()
	await ticks(60)

func _landlords() -> void:
	var first := f.call_in(&"landlord") as Robot
	check(first != null, "The Landlord finds room where you look")
	if first == null:
		return
	await ticks(60)
	check(f.call_in(&"landlord") == first, "There is one at a time")
	first.die(Hit.make(Hit.CRUSH, 9999.0, first.center(), Vector3.DOWN, exo))
	await ticks(200)
	var second := f.call_in(&"landlord") as Robot
	check(second != null and second != first, "The next one can come as soon as the first is beaten")
	if second == null:
		return
	await ticks(240)
	check(is_instance_valid(second) and not second.dead and second.hull01() > 0.75, "And the wreck of the first does nothing to it (%.0f%% left)" % (second.hull01() * 100.0 if is_instance_valid(second) else 0.0))
	f.clear()
	await ticks(30)

func _many() -> void:
	for i in FreePlay.MOST_ROBOTS + 3:
		f.call_in(&"hornet")
		await ticks(2)
	check(Game.robots().size() == FreePlay.MOST_ROBOTS, "At %d there are enough" % FreePlay.MOST_ROBOTS)
	f.clear()
	await ticks(3)
	check(Game.robots().is_empty(), "And they can be cleared all at once")
