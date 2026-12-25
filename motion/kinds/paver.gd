class_name PaverMotion
extends VehicleMotion
## The Paver: twenty tonnes on tracks. The fork and the roller lie on the street and stay stiff;
## the hopper's flaps clap about their hinges, the stacks whip with the engine, the head nods on
## its thin neck.


func _parts_of_it() -> void:
	for id: StringName in [&"fork", &"drum"]:
		joint(id).still = true
	for id: StringName in [&"wing_l", &"wing_r"]:
		var flap := joint(id).tune(3.4, 0.16)
		flap.hinge = Vector3.BACK
		flap.gives = 1.3
		flap.swings = 1.2
		flap.most = 0.30
		flap.hangs = 0.0
	for id: StringName in [&"stack_l", &"stack_r"]:
		var pipe := joint(id).tune(5.2, 0.12)
		pipe.gives = 1.5
		pipe.swings = 1.5
		pipe.most = 0.22
		pipe.hangs = 0.0
	var head := joint(&"head").tune(2.7, 0.2)
	head.gives = 1.5
	head.swings = 1.2
	head.most = 0.35
	head.hangs = 0.7
	var mould := joint(&"mould").tune(4.2, 0.3)
	mould.gives = 0.35
	mould.swings = 0.25
	mould.most = 0.06
	mould.hangs = 0.0
	var throat := joint(&"throat").tune(4.0, 0.3)
	throat.swings = 0.0
	throat.most = 0.08
	throat.hangs = 0.0


## Out of step its flaps stand up and clap, and its head hangs back on its thin neck.
func _more(dt: float) -> void:
	super(dt)
	for id: StringName in [&"wing_l", &"wing_r"]:
		joint(id).aims = Vector3.BACK * (-0.30 if id == &"wing_l" else 0.30) * open * (0.7 + 0.3 * sin(_round * 3.0))
	joint(&"head").aims = Vector3(0.30, 0.22 * sin(_round), 0.0) * _wild


func _stroke(power: float) -> void:
	for id: StringName in [&"stack_l", &"stack_r"]:
		var pipe := joint(id)
		pipe.rv += Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * 2.2 * power
