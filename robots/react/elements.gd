class_name Elements
extends Object
## What passes from one thing to the next: current along cables and through wet robots, fire from
## a burning thing to whatever is close.

const MOST := 8                ## robots one bolt goes through
const JUMP := 9.0              ## metres it jumps between wet ones
const LOSS := 0.72             ## what is left of it after each


## Current gets into a robot and runs on: along every cable tied to it, and over to wet ones near
## by. How many it went through.
static func shock(first: Robot, points: float, by: Node = null, from := Vector3.INF) -> int:
	if not is_instance_valid(first) or first.dead:
		return 0
	var done: Array[Robot] = []
	var wave: Array[Dictionary] = [{r = first, from = from, points = points}]
	var tree := first.get_tree()
	var belt := tree.get_first_node_in_group(&"gadget_belt") as GadgetBelt
	while not wave.is_empty() and done.size() < MOST:
		var s: Dictionary = wave.pop_front()
		var r: Robot = s.r
		if not is_instance_valid(r) or r.dead or done.has(r) or r.react == null:
			continue
		done.append(r)
		var at := r.center()
		if (s.from as Vector3).is_finite():
			Arc.between(s.from, at)
		var on: float = s.points * LOSS
		if on >= 6.0:
			if belt and belt.tether:
				for l in belt.tether.links:
					var other: Grip = l.b if l.a and l.a.robot == r else (l.a if l.b and l.b.robot == r else null)
					if other and other.alive() and is_instance_valid(other.robot) and other.robot is Robot:
						wave.append({r = other.robot, from = at, points = on})
			for n in tree.get_nodes_in_group(&"robots"):
				var o := n as Robot
				if o and o != r and o.react and not o.dead and (o.react.wet > 0.0 or r.react.wet > 0.0):
					if o.center().distance_to(at) < JUMP + o.react.reach():
						wave.append({r = o, from = at, points = on})
		r.react.zap(s.points, by)
	return done.size()


## The player, or null while there is none (between two rounds he is gone for a moment).
static func player() -> Node3D:
	return Game.exo if is_instance_valid(Game.exo) else null


static func burns(what: Variant) -> bool:
	if not is_instance_valid(what):
		return false
	if what is BigCar:
		return (what as BigCar).state == BigCar.BURNING
	if what is Robot:
		return (what as Robot).react != null and (what as Robot).react.fire > 0.0
	return false


## A burning car within that many metres on the ground (and not a storey above or below), or null.
static func fire_near(tree: SceneTree, at: Vector3, within: float) -> Node3D:
	for c in tree.get_nodes_in_group(&"car"):
		if c is BigCar and (c as BigCar).state == BigCar.BURNING and beside(at, GadgetKit.middle(c), within):
			return c
	return null


static func beside(a: Vector3, b: Vector3, within: float) -> bool:
	return absf(a.y - b.y) < within + 1.0 and Vector2(a.x - b.x, a.z - b.z).length() < within
