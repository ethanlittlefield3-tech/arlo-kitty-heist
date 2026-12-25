class_name Tips
## The words of the story: short, plain, one thing at a time.

## What to know the first time a robot shows up: its name, and in 8 words at most why the piledriver
## alone won't do and what does.
const ROBOTS := {
	&"bulwark": ["BULWARK", "Front is armor. Trip it or crush it."],
	&"kites": ["KITES", "They fly tied together. Hook one, drag all."],
	&"hive_truck": ["HIVE TRUCK", "It lets crawlers out. Block its door."],
	&"balloonist": ["BALLOONIST", "Punch its bag, or shake a bomb loose."],
	&"paver": ["PAVER", "It walls you in. Use its walls."],
	&"hornet": ["HORNET", "Guard its shots, then give them back."],
	&"magpie": ["MAGPIE", "It steals rubble. Tie its load down."],
	&"landlord": ["THE LANDLORD", "Climb it. Pull out its supports."],
}

## Who comes, wave by wave: only robots that are really built (a check holds that), the newest ones
## first, so whoever starts a new version meets them at once.
const FIGHTS := {
	&"fight1": {
		"title": "Clear the street",
		"waves": [
			[[&"paver", "ground"]],
			[[&"hornet", "air"]],
			[[&"bulwark", "ground"], [&"kites", "air"]],
		],
	},
	&"fight2": {
		"title": "They brought more",
		"waves": [
			[[&"hive_truck", "ground"], [&"balloonist", "air"]],
			[[&"magpie", "air"], [&"paver", "ground"]],
			[[&"bulwark", "ground"], [&"hornet", "air"], [&"kites", "air"]],
		],
	},
}
