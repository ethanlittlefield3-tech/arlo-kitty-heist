# Air robots: Hornet, Kites, Balloonist, Magpie

Folder `res://robots/air/`. `Game.spawn(&"hornet" | &"kites" | &"balloonist" | &"magpie", at)`. All four are a `Flyer` (flyer.gd), which is a `Robot`. Everything in docs/calls/robots.md holds for them too. How they are drawn and why: robots/air/DESIGN.md.

## What every flyer has (`Flyer`)
| Call | What it does |
| --- | --- |
| `fly_to(point, speed, slack) -> bool` | flies there, round the houses; true when it is within `slack` metres |
| `fly_at(velocity)`, `brake()`, `face(dir)` | straight on; stop; where its front should point |
| `aim_point()`, `target_velocity()`, `lead(from, speed)` | the middle of the player, how fast that goes, where to aim |
| `clear(a, b)` | a ray: nothing solid between two points. **A ray goes in at a window, a body does not** |
| `fits(at, free)`, `room_to(from, way, far, thick)` | no house within `free` metres; how far a ball as thick as you gets |
| `ground_at(p)` | the height of what lies under a place |
| `may_attack()`, `attack_over()` | in `Robot`: two attack at once at most, ground and air together. Ask right before, give back after |
| `hurt_target(amount, kind, at, dir, push)` | hits the player, answers what got through |

Knobs a kind sets in `_init`: `lift agility climb sags gain reach middle lowest turn_rate`. A kind that is not one body on springs of thrust overrides `_thrust(accel, dt)` and `_turn(dt)`: the Hornet makes four rotor pushes of it, the Kites one push for each kite.
Stunned, a flyer sinks to about 3 m over the street and staggers there. Out of step (`open_up`) it falters: half its grip, down into reach at `sags` m/s.
`swings_for()` (in `Robot`) is what the hook asks: INF for anything under 200 kg, else 0 while it is in step (the hook only holds, and it takes him along), 2 to 4 s while it stands open or has a third of its hull or less. After a swing it says 0 for 7 s.
`chain_most` (0..1): one opening and all that comes of it costs at most this share of the hull, until it was in step for a second. 1 is no limit. The Hornet has 0.42, so it takes three.
`DangerRing.show_at(at, radius, seconds)` is the red ring on the ground: 0.7 s ahead of anything over 15 points.

## Hornet (700 kg, hull 260)
Parts: `Body` (core), `Battery` (weak while its hatch is open), `PodFL PodFR PodBL PodBR` (the rotors, 75 hp each, always weak), `Turret`.
`calm` (hovers, never attacks), `doing` (`Do.CIRCLE AIM BURST ROCKETS COOL HIDE DODGE SHAKE TOW`), `since`, `shots_fired`, `rockets_fired`, `rotors_left()`, `rotors_running()`, `limping()`, `falling()`, `tied()`, `muzzle()`, `gun_dir()`.
- Red laser 0.9 s, then 6 rounds of 4.2 points, every third time two rockets of 22. After that the hatch is open for 2.5 s.
- Opens (`open_up`): a rotor jams or goes, its rocket struck back, brought up short by a cable, the puck, a stun (not a bash with the plate), a round caught on the plate at the last moment. One heavy blow then takes 40 % of its hull at most, a spike into the open battery 42 %. The crash after a swing opens nothing.
- Three rotors: it limps low and spins. Two: it falls. After it lost one the others hold for 6 s. One crash costs 78 points at most, one swing with the throw and the fall 110.
- With him on its hook, in step (`TOW`): 2.4 s up and away with him, then it rolls over and is rid of him. An attack it has begun it finishes first.
- It brushes past a house without harm, unless the player has just hit it, holds it or rides it.
- By hand: rotors and turret come off while it is open. At its end the battery is the heart.

`AirShots.fire(from, velocity, amount, by)` is any robot's gun: rounds are numbers, not nodes, drawn in one call. `AirShots.here()` has `fired`, `hit_player`, `count()`.
`AirRocket.launch(from, dir, target, by)`: `caught(by)`, `thrown(by, velocity)`, `take_hit`, `explode()`. The pile and the plate send it back.
`AirBeam.aim(from, to, level)`, `off()`: the laser.

## Kites (seven of 55 to 60 kg, 40 hp each, one cable)
Each kite is a `Kites.Kite`, a `RobotPart` with its own body: `alive hp place stuck pinned daze held()`. `kites` (all, dead ones too), `living()`, `cables` (`cables[i]` between `kites[i]` and `kites[i + 1]`, null once cut), `mode` (`Doing.SOAR RING TRAWL DART STRAIN TANGLED DOWN LOOSE`), `step`, `attack(Doing.RING | TRAWL | DART)`, `peaceful`.
- RING: circles the player and shuts (24). TRAWL: a red line down the street, turns round behind him and comes once more (14 a touch). DART: up to three dives (12 each), each with its ring; they stick in the ground for 2.6 s.
- A cable is an `AirCable`: `link(a, b, long, a_at, b_at)`, `cut()`, `snap_now()`, `bends`, `span()`, `tension`, `heat` (over 0.6 it burns), `wraps`, `closest(c, d)`. It lies round corners and pulls there. One that hangs on something for 2 s goes red and saws (`Hit.TEAR` 34, five times a second) or slips off.
- Opens: a dive that sticks, a tangle, a cable caught on something, one of them held and let go, the red line on the plate, flown into a strung cable, a stun. A heavy blow then runs down the cable: 30 points for the next, half for the one after.
- Four dead ones are too heavy to carry: the rest comes down. The last two cut themselves loose and dive alone, for 30 s.
- Metas: `no_finish`. A kite in the palm goes off after 2.8 s.

## Balloonist (890 kg with four bombs, hull 240)
Parts: `cab` (core), `bag` (cloth on a pin: most of a blow is lost in it), `fan_l fan_r` (45 hp). The bombs are bodies of their own (`AirBomb`): `bombs` (four places, null = gone), `bomb_count()`. `mode` (`DRIFT AIM AFTER`), `gas gas_cap holes runaway grounded`, signal `dropped(bomb, spot)`.
- Hangs 16 to 20 m over the player and drops a bomb every 4.5 s, 35 points in the middle of its ring, 0.95 s of the hand and about 1.7 s of falling ahead. On somebody as high as itself or far off it throws one.
- One hole in the bag: it sinks into reach, and after 6 s a hand has patched it. Two holes, or a knock against the force field: it comes down hard, its bombs go off, it lies open for 2.5 s, patches itself and goes up again. With under 45 % of its hull left it stays down, and that is its end.
- `chain_most` 0.42: it takes three openings, two good ones at the least. A blast on its rack ends it only under 60 % of its hull. Quick punches wear a hole into the cloth after 40 points, a heavy one makes it at once.
- Knocked about, the cab keeps two bombs on the rack; pulled at, by the palm or the puck, every bomb comes off. With none left it shoots up into the force field.
- A full rack that goes off beside the player is one big blow (about 41 points), not four.
- Opens: a bomb of its own caught or struck back (1.7 s), its rack going off (2.4 s), down in the street (2.4 s), and what opens any robot (docs/calls/react.md). A heavy blow then takes 40 % at most, a throw into a wall 30 %.
- He can land on the bag and stand there (a stamp under 16 m/s only dents it); it sinks under him.
- `AirBomb.put(at)`, `let_go(v, who)`, `set_off(seconds, who)`, `caught(who)`, `thrown(who, v)`; states `RACK AIR LYING HELD`. On the rack it carries the meta `no_palm` until the robot stands open.

## Magpie (250 kg, hull 240)
Parts: `body` (core), `wing_l wing_r`, claws. `mind` (`Magpie.Mind`), `go(mind)`, `cargo`, `call_out(seconds)`, `wings`.
- Steals what is loose (60 to 1,500 kg, a car too), drops it flat on its ring (up to 27 points, a car 42), then two dives with its claws (18), and a rest on a perch 12 to 38 m away.
- Opens: its load tied down (2.5 s), hit with its claws full (1.6 s), hit on its perch (1.3 s), the puck turned over under its beak (1.8 s). A heavy blow then takes 50 % at most, a throw into a wall 35 %. `chain_most` 0.5: two good openings, or three.
- The first hard blow or pull on a wing only cracks it. A later one, once it has flown in step again for a second, takes it off, and never both in one go. With one wing it comes down and hops. A fork shakes it for one opening's worth, 45 % with its burst, and cracks a wing at most.

## Drawing
`AirModel.pieces(id)` makes every piece of a model, `AirModel.one(id, piece)` a single one (rockets, bombs: use this for whatever is made in a fight), `AirModel.at(id, piece)` its place, `AirModel.material(id)` the one material of a kind. The models come out of `robots/air/models/src/*.py` (Blender).

## Watching one in the real city
```
tools/godot/godot --headless --path . --fixed-fps 60 res://tests/air/city.tscn -- --kind=hornet --seed=1 --secs=60 --rounds=3
```
One robot of any kind, ground robots too, against somebody who stands still. It prints what hit, how long until he was down, how often it was stuck or ran into something, and what its own hull lost by whom. `--log=5` says where it is every 5 s, `--nolift` keeps moving floors from throwing the exo.
