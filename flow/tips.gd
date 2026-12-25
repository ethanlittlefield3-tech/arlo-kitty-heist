class_name Tips
## The words of the story: short, plain, one thing at a time.

## What to know the first time a robot shows up: its name, and in 8 words at most why the piledriver
## alone won't do and what does.
const ROBOTS := {
	&"bulwark": ["BULWARK", "Front is armor. Trip it or crush it."],
	&"kites": ["KITES", "They fly tied together. Hook one, drag all."],
	&"hive_truck": ["HIVE TRUCK", "It lets crawlers out. Block its door."],
	&"balloonist": ["BALLOONIST", "Shake a bomb loose, or pull it down."],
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
			[[&"hive_truck", "ground"], [&"kites", "air"]],
		],
	},
	&"fight2": {
		"title": "They brought more",
		"waves": [
			[[&"balloonist", "air"], [&"paver", "ground"]],
			[[&"magpie", "air"], [&"hornet", "air"]],
			[[&"hive_truck", "ground"], [&"kites", "air"], [&"hornet", "air"]],
		],
	},
}

## The whole plan, for when all eight are built. FIGHTS becomes this, robot by robot.
const PLAN := {
	&"fight1": [
		[[&"bulwark", "ground"]],
		[[&"kites", "air"]],
		[[&"hive_truck", "ground"], [&"balloonist", "air"]],
	],
	&"fight2": [
		[[&"paver", "ground"], [&"hornet", "air"]],
		[[&"magpie", "air"], [&"bulwark", "ground"]],
		[[&"hornet", "air"], [&"hive_truck", "ground"], [&"kites", "air"]],
	],
}
