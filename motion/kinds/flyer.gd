class_name FlyerMotion
extends RobotMotion
## Everything that flies by its own code: it leans and stays behind for real, so what is laid on top
## is only that it never hangs quite still, that blows throw its parts about, and that the wind of its
## fall takes hold of whatever hangs loose on it.

func _setup() -> void:
	lean = 0.0
	slack = 0.0006
	idle = 1.8


func _more(_dt: float) -> void:
	wind = Vector3.ZERO
	if robot.dead or _rag > 0.0 or robot.stun_left > 0.0:
		var core := robot.core
		wind = (-core.linear_velocity * core.global_basis.orthonormalized() * 1.1).limit_length(28.0)
