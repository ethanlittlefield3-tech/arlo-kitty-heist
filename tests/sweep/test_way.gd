extends TestCase
## The crane's load and the water tower keep their own line in the list of ways.

func _name(via: Node, ways: Ways) -> StringName:
	# The blow as BigBody._crash makes it: a CRUSH with itself as `via`.
	return ways.name_of(null, Hit.make(Hit.CRUSH, 120.0, Vector3.ZERO, Vector3.DOWN, null, via))

func run() -> void:
	var y := yard()
	await ticks(10)
	var ways := Ways.new()
	var crane := BigThings.make(CityPlans.get_plan(&"crane"), y) as BigCrane
	var tower := BigThings.make(CityPlans.get_plan(&"water_tower"), y) as BigTower
	await ticks(20)
	var load := crane.hung
	var tank := tower.body
	# gadgets/haul.gd:231 does this every tick while the hook holds something:
	GadgetKit.way(load, &"swing", 0.1)
	# gadgets/tether.gd:295 does this while a line on it is reeled in:
	GadgetKit.way(tank, &"winch", 1.5)
	for i in 120:
		await ticks(1)
		GadgetKit.forget_ways()          # gadgets/belt.gd:75, every step
	check(_name(load, ways) == &"crane", "The crane's load still counts as the crane after the hook has held it once (it counts as '%s')" % _name(load, ways))
	check(_name(tank, ways) == &"water", "The water tower still counts as the water tower after a line on it was reeled in once (it counts as '%s')" % _name(tank, ways))
	ways.free()
