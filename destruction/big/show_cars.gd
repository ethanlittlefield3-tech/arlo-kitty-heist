extends Node3D
## A look at every car, for scripts/shot.sh: new, dented, burnt.
func _ready() -> void:
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", false)
	add_child(y)
	var x := -9.0
	for i in CarLook.KINDS.size():
		var c := BigCar.park(CarLook.KINDS[i], Transform3D(Basis(Vector3.UP, 0.5), Vector3(x, 0, 0)), CarLook.COLORS[(i * 3 + 4) % CarLook.COLORS.size()])
		add_child(c)
		var d := BigCar.park(CarLook.KINDS[i], Transform3D(Basis(Vector3.UP, PI + 0.5), Vector3(x, 0, 9)), CarLook.COLORS[(i * 3 + 1) % CarLook.COLORS.size()])
		add_child(d)
		x += 3.0 + 0.55 * i
