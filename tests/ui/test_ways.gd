extends TestCase
## The ways to beat a robot, in the menus: the book that remembers them from game to game, the spikes on
## the end card, the medal of a challenge, and the page that lists every way there is.

const BOOK := "user://ways_test.txt"

func run() -> void:
	Settings.file = "user://settings_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOK))
	WaysBook.file = BOOK
	_book()
	await _card()
	await _medal()
	await _page()
	await _challenges()
	Menu.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOK))

func _book() -> void:
	check(WaysBook.count() == 0, "Nobody has done anything yet")
	check(WaysBook.add(&"car"), "The first car on a robot is a new way")
	check(not WaysBook.add(&"car"), "The second is not")
	check(not WaysBook.add(&"no_such_way") and WaysBook.count() == 1, "What is no way at all is not written down")
	check(WaysBook.fresh.has(&"car"), "It counts as new for the rest of this game")
	WaysBook.begin()
	check(not WaysBook.fresh.has(&"car") and WaysBook.has(&"car"), "In the next game it is known, and not new")
	WaysBook.file = "user://ways_other.txt"
	check(not WaysBook.has(&"car"), "Another player's book does not have it")
	WaysBook.file = BOOK
	check(WaysBook.has(&"car") and not WaysBook.add(&"car"), "And it is still known when the game was shut and opened again")
	var f := FileAccess.open(BOOK, FileAccess.WRITE)
	f.store_string("[ways]\nfound = 7\ncar = {\nspike")
	f.close()
	WaysBook.file = "user://ways_other.txt"
	WaysBook.count()
	WaysBook.file = BOOK
	check(WaysBook.count() == 1 and WaysBook.has(&"spike") and WaysBook.add(&"train"), "In a book that is broken, what can still be read counts")

func _card() -> void:
	WaysBook.begin()
	WaysBook.add(&"water")
	var ways: Array = [Ways.WAYS[&"train"], Ways.WAYS[&"water"], Ways.WAYS[&"spike"]]
	Menu.end_card(true, {seconds = 61.0, robots = 3, deaths = 0, ways = ways, ways_all = Ways.WAYS.size()})
	await _frames(5)
	var card := Menu.page as MenuEnd
	check(card.driven == 0, "The end card comes first, then the spikes")
	var steps: Array[int] = [0]
	for i in 240:
		await get_tree().process_frame
		if card.driven != steps[-1]:
			steps.append(card.driven)
	check(steps == ([0, 1, 2, 3] as Array[int]), "One spike for each way, driven in one after the other")
	check(card.is_new(1) and not card.is_new(0), "A way nobody had done before stands out")
	check(MenuEnd.beat(34) < 4.0, "Even all the ways there are take no more than four seconds")
	var some: Array = Ways.WAYS.values()
	Menu.end_card(true, {seconds = 61.0, robots = 40, deaths = 0, ways = some, ways_all = some.size()})
	await _frames(20)
	card = Menu.page as MenuEnd
	check(card.modulate.a > 0.9 and card.driven < some.size(), "Nobody has to wait for them")
	var heard := [0]
	var on := func() -> void: heard[0] += 1
	Menu.restart.connect(on)
	card.press()
	Menu.restart.disconnect(on)
	check(heard[0] == 1, "Again starts over while they are still going in")

func _medal() -> void:
	Menu.end_card(true, {challenge = &"swing", title = "Swing line", score = "0:58.4", medal = 2, new_best = true, best = "0:58.4", next = "Gold 0:52.0", lines = []})
	await _frames(60)
	var card := Menu.page as MenuEnd
	check(card.medal != null and card.medal.grade == 2, "A challenge's medal is nailed up beside its result")
	Menu.end_card(false, {challenge = &"swing", title = "Swing line", score = "", medal = 0, new_best = false, best = "", next = "Bronze 2:05.0", lines = []})
	await _frames(60)
	card = Menu.page as MenuEnd
	check(card.medal == null, "Without one, only the hole for it is there")

func _page() -> void:
	WaysBook.add(&"car")
	Menu.pause()
	await _frames(20)
	var at := -1
	for i in Menu.page.items.size():
		if Menu.page.items[i].text == "Ways to win":
			at = i
	check(at > 0, "The pause menu leads to the ways")
	Menu.page.items[at].press(Menu.page)
	await _frames(20)
	var p := Menu.page as MenuWays
	check(p != null and p.rows.size() == Ways.WAYS.size(), "Their page names every one there is")
	if p == null:
		return
	var done := 0
	var longest := ""
	for r: Dictionary in p.rows:
		done += int(r.done)
		if Look.width(r.text, MenuWays.SIZE) > Look.width(longest, MenuWays.SIZE):
			longest = r.text
	check(done == WaysBook.count() and done > 0, "And shows which were done, in any game")
	check(Look.width(longest, MenuWays.SIZE) < MenuWays.WIDE - 16.0, "The longest fits in its column (%s)" % longest)
	Menu.back()
	await _frames(20)
	check(Menu.page is MenuPause, "Back leads to the pause menu")

func _challenges() -> void:
	Menu.title()
	Menu.go(func() -> MenuPage: return MenuChallenges.new())
	await _frames(20)
	var p := Menu.page
	var r := ChallengeList.rows()[0]
	var row: Object = p.items[0]
	check(row.marks.size() == 3 and row.marks[2] == ChallengeList.text(ChallengeList.find(r.id), ChallengeList.find(r.id).marks[2]),
		"Every challenge says what earns bronze, silver and gold")
	var seen: Array[String] = []
	for i: MenuItem in p.items:
		seen.append(i.text)
	check(seen[-2] == "Ways to win" and seen[-1] == "Back", "Under them stands the longest challenge of all: every way to win")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
