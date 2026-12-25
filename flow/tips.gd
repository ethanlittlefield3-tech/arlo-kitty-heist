class_name Tips
## The words of the story: short, plain, one thing at a time.

## What to know the first time a robot shows up: its name and more than one way to beat it.
const ROBOTS := {
	&"bulwark": ["BULWARK", "Its front can't be hurt. Get behind it, trip its legs or drop something on it."],
	&"kites": ["KITES", "They are tied together. Hook one and drag the rest."],
	&"hive_truck": ["HIVE TRUCK", "It keeps letting crawlers out. Block its door and it bursts."],
	&"balloonist": ["BALLOONIST", "Knock a bomb loose, or pull the whole thing down."],
	&"paver": ["PAVER", "It walls you in. Break its walls, or use them."],
	&"hornet": ["HORNET", "Catch its shots on the Rebound Plate and let them go."],
	&"magpie": ["MAGPIE", "It steals rubble to drop on you. Tie its load to something heavy."],
	&"landlord": ["THE LANDLORD", "Climb it and pull out its supports."],
}

const FIGHTS := {
	&"fight1": {
		"title": "Clear the street",
		"waves": [
			[[&"bulwark", "ground"]],
			[[&"kites", "air"]],
			[[&"hive_truck", "ground"], [&"balloonist", "air"]],
		],
	},
	&"fight2": {
		"title": "They brought more",
		"waves": [
			[[&"paver", "ground"], [&"hornet", "air"]],
			[[&"magpie", "air"], [&"bulwark", "ground"]],
			[[&"hornet", "air"], [&"hive_truck", "ground"], [&"kites", "air"]],
		],
	},
}
