class_name ExoTune
extends Resource
## Every number that decides how the exo feels, in one place. Speeds in m/s, times in seconds.

@export_group("Body")
@export var mass := 450.0
@export var height := 2.4
@export var radius := 0.55
@export var eye := 2.12
@export var hull := 100.0
@export var repair_wait := 5.0
@export var repair_rate := 9.0

@export_group("On foot")
@export var run := 9.5
@export var accel := 54.0
@export var brake := 42.0
## Over running speed the feet skid: this is how fast that speed bleeds off.
@export var skid_brake := 9.0
@export var skid_turn := 3.4
@export var step := 0.62

@export_group("In the air")
@export var gravity := 25.0
@export var rise_held := 0.74
@export var fall := 1.16
@export var terminal := 58.0
## Nothing, no blast and no falling house, throws the suit faster than this.
@export var top := 80.0
## What it stands on, climbs or hangs on takes it along up to this speed. What spins or shoots off
## faster leaves it behind.
@export var carry := 32.0
@export var air_accel := 26.0
@export var jump := 9.8
@export var double_jump := 11.2
@export var double_turn := 0.62
@export var double_push := 4.5
@export var air_jumps := 1
@export var coyote := 0.13
## A press this long before it can happen still counts: jump, and everything else.
@export var buffer := 0.15
@export var early := 0.24

@export_group("Walls")
@export var kick_out := 9.5
@export var kick_up := 10.2
@export var wall_reach := 0.62
@export var wall_memory := 0.17
@export var scrape_fall := 5.5
@export var mantle_low := 0.62
@export var mantle_high := 2.75
@export var mantle_time := 0.34

@export_group("Thrust")
@export var burst := 25.0
@export var burst_time := 0.15
@export var burst_exit := 16.5
@export var burst_add := 7.0
## Three quick dashes. Each comes back by itself, one after the other: this long on the ground, a
## little longer on the cable or sliding down a wall, and not at all in free flight.
@export var charges := 3
@export var refill := 1.25
@export var refill_hanging := 1.6
@export var burst_gap := 0.12
## Held down, that one dash goes on: after `burn_wait`, at `burn` m/s, for `burn_time`. It costs
## nothing more, and nothing starts again until the next press.
@export var burn_wait := 0.12
@export var burn := 17.0
@export var burn_up := 0.6
@export var burn_push := 62.0
@export var burn_time := 0.40

@export_group("Grapple")
@export var hook_range := 70.0
@export var hook_speed := 190.0
@export var pull := 46.0
@export var pull_cap := 33.0
@export var swing_push := 15.0
@export var tug := 7.5
@export var leap := 9.0
@export var hang := 2.3

@export_group("Pile")
@export var tap := 0.17
@export var charge_time := 0.85
@export var reach := 3.7
@export var lunge := 9.5
@export var jab_damage := 20.0
## Two quick punches that land, and `beat` seconds after the second the moment for the heavy third
## opens, for `beat_window` seconds. A press up to `beat_early` too soon still counts. A tap before
## that is mashing: weak punches until the button rests for `mash_rest`.
@export var beat := 0.32
@export var beat_window := 0.34
@export var beat_early := 0.12
@export var mash_rest := 0.5
@export var mash_damage := 12.0          ## into a wall or a thing
@export var mash_robot := 4.0            ## into a robot
@export var row_keep := 0.9
@export var third := 70.0
@export var third_leap := 4.0
## Seconds a robot stands open after the third.
@export var stagger := 1.8
@export var ram_low := 45.0
@export var ram_high := 140.0
@export var spike_drive := 260.0
## A lunge counts as this much speed of its own; what the pilot brings along counts when it is more.
@export var lunge_speed := 16.0
## Out of the far side of a wall it broke, at least this fast.
@export var through := 15.0

@export_group("Plate")
@export var plate_arc := 72.0
@export var plate_full := 100.0
## Points a full plate adds to a blow of the pile.
@export var fist_back := 130.0
@export var perfect := 0.2
## A blow caught in the very moment loads the pile for this long: the next click is a full ram.
@export var gift := 1.4
