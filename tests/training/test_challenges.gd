extends TestCase
## The list, the medals and the best results.

func run() -> void:
	Bests.file = "user://test_challenges.cfg"
	DirAccess.remove_absolute(Bests.file)
	check(ChallengeList.clock(72.36) == "1:12.3", "72.36 seconds read 1:12.3")
	check(ChallengeList.clock(9.0) == "0:09.0", "9 seconds read 0:09.0")
	var ids := {}
	for r in ChallengeList.ROWS:
		ids[r.id] = true
		check(ResourceLoader.exists(r.script), "%s has its script" % r.title)
		check(str(r.line).split(" ").size() <= 7, "%s is told in seven words or less" % r.title)
		var m: Array = r.marks
		check(ChallengeList.better(r, m[1], m[0]) and ChallengeList.better(r, m[2], m[1]), "%s: silver is harder than bronze, gold harder than silver" % r.title)
		check(ChallengeList.medal(r, m[0]) == 1 and ChallengeList.medal(r, m[1]) == 2 and ChallengeList.medal(r, m[2]) == 3, "%s: reaching a mark earns its medal" % r.title)
	check(ids.size() == ChallengeList.ROWS.size(), "No two challenges share a name")

	var row := ChallengeList.find(&"swing")
	check(is_nan(Bests.best(&"swing")) and ChallengeList.rows()[0].best == "", "Before the first run there is no best result")
	check(Bests.keep(row, 80.0, {"splits": PackedFloat32Array([1.0, 2.0])}), "The first result is a best result")
	check(not Bests.keep(row, 81.0), "A slower run is not")
	check(Bests.keep(row, 60.0), "A faster one is")
	Bests._cfg = null
	check(Bests.best(&"swing") == 60.0, "The best result is still there after the game was closed")
	check(Bests.numbers_of(&"swing", "splits").size() == 2, "So are the seconds at every ring")
	var shown := ChallengeList.rows()[0]
	check(shown.medal == 2 and shown.best == "1:00.0" and shown.next == "Gold 0:52.0", "The menu gets the medal, the best time and what the next medal takes")
	var f := FileAccess.open(Bests.file, FileAccess.WRITE)
	f.store_string("[swing]\nscore=\"very fast\"\nsplits=7\n")
	f.close()
	Bests._cfg = null
	check(is_nan(Bests.best(&"swing")) and Bests.numbers_of(&"swing", "splits").is_empty(), "A broken file counts as no result, not as an error")
	DirAccess.remove_absolute(Bests.file)
