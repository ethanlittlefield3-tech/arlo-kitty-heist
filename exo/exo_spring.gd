class_name ExoSpring
extends RefCounted
## A weight on a spring, worked out exactly, so it behaves the same at any frame rate.
## `x` runs after `goal`; `v` is its speed, and a knock is simply added to `v`.

var x := Vector3.ZERO
var v := Vector3.ZERO
var goal := Vector3.ZERO
var hz := 3.0
var damp := 0.6

func _init(frequency := 3.0, damping := 0.6) -> void:
	hz = frequency
	damp = damping

func step(dt: float) -> Vector3:
	var w := TAU * hz
	var z := clampf(damp, 0.0, 0.999)
	var wd := w * sqrt(1.0 - z * z)
	var d := x - goal
	var e := exp(-z * w * dt)
	var c := cos(wd * dt)
	var s := sin(wd * dt)
	var a := z * w / wd
	var nx := goal + (d * (c + a * s) + v * (s / wd)) * e
	v = (v * (c - a * s) - d * (w * w / wd * s)) * e
	x = nx
	return x

func rest(at := Vector3.ZERO) -> void:
	x = at
	goal = at
	v = Vector3.ZERO
