extends RobotMotion
## The Landlord. People stand on its deck and in its house, and its feet and columns obey the rules
## of its own code, so all that stays where it is put. Only the chimneys whip.


func _setup() -> void:
	moves_body = false
	falls = false
	for j in joints:
		j.still = not String(j.part.id).begins_with("chimney")
		if not j.still:
			j.gives = 0.5
			j.swings = 1.6
			j.most = 0.14
			j.hangs = 0.0
			j.tune(1.7, 0.16)
