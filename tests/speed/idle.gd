extends SceneTree
## How fast the processor runs while nobody touches the machine: the same sum again and again, a
## line a second. scripts\idle.ps1 starts it twice, once with Windows told not to slow it down.

var _sum := 0
var _spent := 0
var _done := 0
var _line := 0
var _from := 0

func _initialize() -> void:
	_from = Time.get_ticks_msec()

func _process(_dt: float) -> bool:
	var t := Time.get_ticks_usec()
	for i in 60000:
		_sum = (_sum + i * 7) & 0xffff
	_spent += Time.get_ticks_usec() - t
	_done += 1
	var second := (Time.get_ticks_msec() - _from) / 1000
	if second > _line:
		_line = second
		print("IDLE %2d s: %.2f ms" % [second, _spent / 1000.0 / _done])
		_spent = 0
		_done = 0
	return second >= 20
