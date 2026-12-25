class_name TestCase
extends Node3D
## One test file: `tests/<area>/test_<what>.gd` extends this. Write `func run() -> void:` and use
## `check(what is true, "the rule in plain words")` and `await ticks(n)`.
## `bash scripts/test.sh` runs them all, `bash scripts/test.sh exo` only tests/exo.

var passed := 0
var failed := 0

func run() -> void:
	pass

func check(ok: bool, rule: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print(("PASS  " if ok else "FAIL  ") + rule)

func near(a: float, b: float, slack: float, rule: String) -> void:
	check(absf(a - b) <= slack, "%s (%.3f, wanted %.3f)" % [rule, a, b])

## Waits for physics ticks: 60 are a second.
func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A yard with a stand-in player in it.
func yard(with_exo := true) -> Node3D:
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", with_exo)
	add_child(y)
	return y
