extends RigidBody3D
## A loose thing that remembers what blows did to it.

var hurt := 0.0


func take_hit(h: Hit) -> float:
	hurt += h.amount
	return h.amount
