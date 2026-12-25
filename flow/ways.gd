class_name Ways
extends Node
## Counts the different ways the player has beaten robots: being creative is the point of the
## game, so a new way is named on the spot and listed at the end.

signal found(id: StringName, title: String)

const WAYS := {
	&"jab": "With bare iron: the piledriver",
	&"ram": "A full piledriver ram",
	&"spike": "Nailed it: a driven rail spike",
	&"rebound": "Gave its own hits back",
	&"palm": "Threw its own shot back",
	&"building": "Dropped a building on it",
	&"rubble": "Threw rubble at it",
	&"car": "Hit it with a car",
	&"swing": "Swung something into it",
	&"robot": "Hit it with another robot",
	&"thrown": "Threw it into something",
	&"fall": "Dropped it from high up",
	&"bomb": "Blew it up with a bomb",
	&"crane": "Dropped the crane's load on it",
	&"water": "Tipped the water tower on it",
	&"train": "Put it in front of the train",
	&"tether": "Tied it up until it tore",
	&"shake": "Shook it to pieces",
	&"door": "Blocked its door",
	&"throat": "Choked it",
	&"supports": "Pulled out its supports",
	&"shock": "Put it on the mains",
	&"wires": "Its own cables got it",
	&"fire": "Burned it down",
	&"puck": "Crushed it in a gravity well",
	&"winch": "Reeled it into something",
	&"hum": "Threw a humming slab at it",
	&"catch": "Caught something and threw it back",
	&"arm": "Beat it with its own arm",
	&"cardoor": "Threw a car door at it",
	&"hood": "Threw a hood at it",
	&"wheel": "Bowled it over with a wheel",
	&"torn": "Threw a piece of one robot at another",
	&"rotor": "Sawed it with a rotor",
	&"finish": "Finished it by hand",
	&"heart": "Tore its heart out",
}

var used := {}            # id -> how often
var beaten := 0

func _ready() -> void:
	Game.robot_died.connect(_on_died)

func _on_died(robot: Node3D, hit: Hit) -> void:
	beaten += 1
	add(name_of(robot, hit))

func add(id: StringName) -> void:
	if id == &"" or not WAYS.has(id):
		return
	used[id] = used.get(id, 0) + 1
	if used[id] == 1:
		found.emit(id, WAYS[id])

## Works out which way it was from the last blow. A robot can say it itself with a meta "way".
func name_of(robot: Node3D, hit: Hit) -> StringName:
	if is_instance_valid(robot) and robot.has_meta(&"way"):
		return robot.get_meta(&"way")
	if hit == null:
		return &""
	var via := hit.via
	if is_instance_valid(via) and via.has_meta(&"way"):
		return via.get_meta(&"way")
	match hit.kind:
		Hit.PILE: return &"ram" if hit.amount > 60.0 else &"jab"
		Hit.SPIKE: return &"spike"
		Hit.REBOUND: return &"rebound"
		Hit.SHAKE: return &"shake"
		Hit.TEAR: return &"tether"
		Hit.SHOCK: return &"shock"
		Hit.BURN: return &"fire"
		Hit.FALL: return &"fall"
		Hit.SHOT: return &"palm" if hit.by_player() else &""
		Hit.BLAST: return &"palm" if is_instance_valid(via) and via.is_in_group(&"catchable") else &"bomb"
		Hit.CRUSH:
			if not is_instance_valid(via):
				return &"building"
			if Phys.robot_of(via):
				return &"robot"
			if via.is_in_group(&"car"):
				return &"car"
			if via is StaticBody3D:
				return &"thrown"
			return &"rubble" if via.has_meta(&"by") else &"building"
	return &""
