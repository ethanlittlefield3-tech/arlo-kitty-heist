extends TestCase
## A laptop on a weak charger holds its processor back for seconds at a time. The automatic
## picture has to notice it by itself, get out of it, and come back when the good charger does.

const FREE := 60.0               # microseconds of the little sum at full speed
const FILE := "user://test_quality.cfg"

var took := FREE

func run() -> void:
	var was: int = Quality.level
	var had: String = Quality.file
	Quality.file = FILE
	Quality.sum = func() -> float: return took
	_fresh(Quality.MEDIUM)

	_go(FREE, 5.0)
	near(Quality.cpu, 1.0, 0.01, "A free processor runs at full speed")
	_go(FREE * 2.0, 10.0)
	check(Quality.held == 0, "A slow core that does half as much is not held back")
	_go(FREE * 12.0, 0.4)
	_go(FREE, 5.0)
	check(Quality.held == 0, "A hiccup is not held back")

	_go(FREE * 12.0, 5.0)
	check(Quality.held == 1 and Quality.level == Quality.MEDIUM, "Held back once is no reason to change the picture")
	_go(FREE, 1.0)
	_go(FREE * 12.0, 3.0)
	check(Quality.held == 1, "Free for one second in between, it is still the same time")
	_go(FREE, 6.0)
	_go(FREE * 12.0, 1.0)
	check(Quality.held == 2 and Quality.level == Quality.LOW, "Held back twice, the picture goes a level down (%s)" % Quality.NAMES[Quality.level])
	_go(FREE, 6.0)
	_go(FREE * 12.0, 1.0)
	check(Quality.level == Quality.LOW, "There is nothing below low")

	Quality._played = 300.0
	_again()
	check(Quality.level == Quality.LOW and not Quality._must_measure(), "The next play starts on the lower level, without measuring")
	Quality._played = 30.0
	_again()
	check(not Quality._must_measure(), "Half a minute without it is not a good play")
	Quality._played = 300.0
	_again()
	check(Quality._must_measure(), "After one good play the full picture is tried again")

	_measured(Quality.MEDIUM)
	_go(FREE, 6.0)
	_go(FREE * 12.0, 1.0)
	check(Quality.level == Quality.LOW, "On a try, held back once is enough to go down again")
	Quality._played = 300.0
	_again()
	Quality._played = 300.0
	_again()
	check(not Quality._must_measure(), "After a try that failed, one good play is not enough")
	Quality._played = 300.0
	_again()
	check(Quality._must_measure(), "Two are")
	_measured(Quality.HIGH)
	Quality._played = 300.0
	_again()
	check(Quality.level == Quality.HIGH and not Quality._must_measure() and Quality._wait == 1, "With the good charger the full picture comes back and stays")

	_go(FREE, 3.0)
	Quality.hold = true
	for i in 3:
		_go(FREE * 12.0, 1.0)
		_go(FREE, 6.0)
	check(Quality.level == Quality.HIGH, "In a measuring run nothing changes by itself")
	Quality.hold = false

	_go(FREE * 12.0, 1.0)
	check(Quality.level < Quality.HIGH and FileAccess.file_exists(FILE), "What it learned is kept for the next play")
	Quality.forget()
	check(Quality._must_measure() and not FileAccess.file_exists(FILE), "Choosing Automatic in the menu forgets it and measures again")

	Quality.file = had
	Quality.sum = Callable()
	Quality._sum_best = INF
	Quality._learned_nothing()
	Quality._play_over()
	Quality.level = was
	Quality.apply()

## As if this were the first play, with this level measured.
func _fresh(level: int) -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	Quality.hold = false
	Quality._sum_best = INF
	Quality._learned_nothing()
	Quality.held = 0
	_measured(level)

func _measured(level: int) -> void:
	Quality.level = level
	Quality._auto_level = level
	Quality._ask_again = false
	Quality.apply()
	Quality.remember()

## The game ends and is started again.
func _again() -> void:
	Quality._play_over()
	Quality.recall()
	Quality.level = Quality._wanted()

func _go(us: float, seconds: float) -> void:
	took = us
	for i in int(seconds * 4.0):
		Quality._feel(0.25)
