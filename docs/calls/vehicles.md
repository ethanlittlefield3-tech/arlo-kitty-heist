# The Paver and the Hive Truck

Folder `robots/ground/`, `Game.spawn(&"paver", at)` and `Game.spawn(&"hive_truck", at)`. Both are `Vehicle`s (`robots/ground/vehicle.gd`), and a `Vehicle` is a `Robot`: everything in `robots.md` holds. They stand on real springs and drive with a limited grip, so a cable, a swung car or a lost wheel changes how they go, and a hard blow from the side tips them over.

Sizes below: metres, x right, y up, -z forward, from the ground under the robot's middle. `on` is what holds the part.

## Paver: 10 m long, 4.9 m wide, 21 t
| Part | on | Its origin | About how big | kg | What it is |
| --- | --- | --- | --- | --- | --- |
| `hull` | (core) | 0, 1.9, 0 | 4.3 x 3.5 x 5.8 | 14,000 | body, deck, engine house at the back |
| `track_l`, `track_r` | hull | -1.72 / 1.72, 0.95, 0.25 | 1.05 x 1.8 x 5.9 | 1,500 | each side drives on its own: one gone and it only turns |
| `fork` | hull | 0, 1.55, -2.2 | 4.85 x 0.7 x 2.4 | 500 | lifts the drum (turns about x) |
| `drum` | fork | 0, 1.15, -4.2 | radius 1.15, 4.1 wide | 1,800 | the steel roller in front. Off, it is a thing to swing |
| `wing_l`, `wing_r` | hull | -0.95 / 0.95, 2.75, -1.15 | 0.24 x 1.35 x 2.7 | 250 | the hopper's two flaps (turn about z): shut they are a roof over the throat |
| `throat` | hull | 0, 2.65, -1.15 | 1.7 x 0.55 x 2.4 | 100 | the weak spot: bare while the flaps are open |
| `mould` | hull | 0, 2.1, 3.2 | 1.9 x 4.2 x 1.5 | 900 | casts the wall behind it. Off: no more walls |
| `head` | hull | 0, 4.45, 0.75 | 1.5 x 0.6 x 0.7 | 120 | two lamps that look at you |
| `stack_l`, `stack_r` | hull | -1.15 / 1.15, 4.35, 2.7 | radius 0.2, 1.5 high | 40 | exhausts |

## Hive Truck: 10 m long, 3.5 m wide, 10 t
| Part | on | Its origin | About how big | kg | What it is |
| --- | --- | --- | --- | --- | --- |
| `chassis` | (core) | 0, 1.3, 0 | 2.9 x 2.5 x 9.2 | 4,300 | frame and cab |
| `hive` | chassis | 0, 1.6, 1.35 | 3.3 x 2.75 x 6.2 | 2,400 | the nest's box, six-sided |
| `door` | hive | 0, 1.75, 4.47 | 2.5 x 2.4 x 0.26 | 480 | hinged at its foot, falls open to the back as a ramp (turns about x, 0 shut, 137 degrees open) |
| `nest` | hive | 0, 3.0, 3.65 | radius 0.85 | 150 | the weak spot, bare while the door is open or gone |
| `wheel_0` to `wheel_5` | chassis | x -1.45 / 1.45, 0.78, z -3.3, 1.5, 3.3 | radius 0.78, 0.62 wide | 180 | front left, front right, middle, back |
| `plow` | chassis | 0, 0.95, -4.9 | 3.5 x 1.35 x 0.9 | 700 | what it rams with |
| `grille` | chassis | 0, 2.25, -4.72 | 1.9 x 1.3 x 0.16 | 120 | covers the engine |
| `engine` | chassis | 0, 2.2, -4.0 | 1.2 x 1.0 x 1.0 | 420 | second weak spot once the grille is off. Out: it stands still |
| `jack_l`, `jack_r` | chassis | -1.25 / 1.25, 1.3, -1.2 | 0.3 x 1.5 x 0.35 | 140 | legs it stands on to let crawlers out, and rights itself with |
| `eye` | chassis | 0, 3.5, -3.0 | 0.9 x 0.5 x 0.6 | 110 | looks at you |

## What opens them (docs/INTERFACES.md, "Openings"), 1.2 to 2.5 s each
| Robot | What the player does | `why` |
| --- | --- | --- |
| Paver | 240 kg or more thrown into its open hopper | `jam` |
| Paver | a cable round its roller, until it has wound itself up | `tied` |
| both | their own blow caught on the plate | `guard` |
| Paver | a track gone: it digs itself in every few seconds | `trip` |
| Truck | something that keeps its door shut (a cable, a spike, a wall, 250 kg) | `jam` |
| Truck | a jack taken away while it stands on them | `trip` |
| both | run into a wall, a slab or the field; tipped over; stunned for 0.7 s or more | `stun`, `down` |

## Calls
- `begin_ram`, `begin_swing`, `begin_unload`, `begin_jam` (truck), `begin_lay`, `begin_wave`, `begin_charge`, `begin_jam` (Paver), `begin_crash`, `begin_nothing` (both): for tests and films. `idle` with `sent_to = place`: it only drives there.
- `shut_in(by, seconds)`: somebody slammed the truck's door. `choke(at, kg)`, `gape(seconds)`, `set_hard(seconds)`: the Paver's throat, its flaps, concrete round it.
- `skid(seconds)`, `block(part_id, seconds)`, `back_off(seconds)`, `feet_left()`.
- `strike(who, points, at, dir, push, via)`: every blow of theirs at the player goes through it. Two never come within 2.2 s, and one ram or charge hits once.
- `OutOfSight.is_there(node, at, reach)`: true when the player can't see that place. Wrecks older than the last two and slabs beyond 40 go there.

## What they do about things in the way
- What weighs less than `grinds` is pressed flat; sitting on something, they flatten anything up to 2 t but beams and the iron ball.
- One blast takes one part at most. What they knock over themselves takes no wheel off.
- `DriveMap` ends at 108 m: the force field stands at 118.
- The Paver lays no wall under a ceiling, and what its own work shakes loose does not choke it.
- Whoever stands on them is thrown off after 2.4 s.
- Current dazes them once, then they drive out of it. On fire they look for water for 3 s, then fight on.
- The truck turns round in several goes where a wall stands in its turning circle (`_turns_into_a_wall`).
