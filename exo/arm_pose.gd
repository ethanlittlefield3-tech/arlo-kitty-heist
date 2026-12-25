class_name ArmPose
extends RefCounted
## How one arm is held, as the pilot sees it: metres and radians in the camera's space, -Z ahead.
## Written for the right arm, with +X outward. The left arm is the mirror of the same numbers, so
## a pose for both arms is written once.

var at := Vector3(0.30, -0.30, -0.74)    ## the wrist
var turn := Vector3.ZERO                 ## the forearm: x points it up, y inward, z rolls the thumb up
var hand := Vector3.ZERO                 ## the hand on the wrist: x bends it back, y inward, z rolls it
var grip := 0.35                         ## 0 open and flat, 1 a fist
var spread := 0.0                        ## fingers apart
var thumb := 0.35                        ## 0 out, 1 over the fingers
var elbow := 0.0                         ## swings the elbow out from the body


static func make(where: Vector3, way := Vector3.ZERO, how := Vector3.ZERO, fist := 0.35, apart := 0.0, thumb_in := 0.35, out := 0.0) -> ArmPose:
	var p := ArmPose.new()
	p.at = where
	p.turn = way
	p.hand = how
	p.grip = fist
	p.spread = apart
	p.thumb = thumb_in
	p.elbow = out
	return p


func take(o: ArmPose) -> ArmPose:
	at = o.at
	turn = o.turn
	hand = o.hand
	grip = o.grip
	spread = o.spread
	thumb = o.thumb
	elbow = o.elbow
	return self


## Goes `w` of the way to another pose.
func mix(o: ArmPose, w: float) -> ArmPose:
	if w <= 0.0:
		return self
	if w >= 1.0:
		return take(o)
	at = at.lerp(o.at, w)
	turn = turn.lerp(o.turn, w)
	hand = hand.lerp(o.hand, w)
	grip = lerpf(grip, o.grip, w)
	spread = lerpf(spread, o.spread, w)
	thumb = lerpf(thumb, o.thumb, w)
	elbow = lerpf(elbow, o.elbow, w)
	return self


## Moves it by this much, whatever it is.
func shift(by: Vector3, way := Vector3.ZERO, how := Vector3.ZERO) -> ArmPose:
	at += by
	turn += way
	hand += how
	return self
