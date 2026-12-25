# Robots: what they answer to (ground robots thread)

`robots/common/robot.gd` (class `Robot`) and `robot_part.gd` (class `RobotPart`) are the base of every robot, ground and air. `Game.spawn(&"bulwark", at)` puts one in.

## How a robot is made
A robot is a set of `RobotPart`s: RigidBody3D with real masses. The first is the core, the rest are held in their places by a servo with a limited force. So **whatever pushes or pulls a rigid body works on a robot without special code**: a rope on a leg drags the whole robot, a slab on its head weighs it down, and a part pulled harder than it can hold tears off and is a loose thing (`Wreck.adopt`).

- The collider of a ray hit is a `RobotPart`; `part.robot` is the robot, the robot's node (group `robots`) follows its core.
- `Phys.mass(part)` is the whole robot's weight while the part is on, and its own once it is off.

## What you can call on a part or on the robot
| Call | What it does |
| --- | --- |
| `take_hit(hit) -> float` | what the hull lost. Armour lets `part.armor` of it through, the glowing spot takes `weak_scale` times as much |
| `push(impulse, at)`, `push_mass()`, `velocity_at(at)` | as in `Phys` |
| `shake(at, power, delta)` | Resonator: eats the part's own hp, armour or not, until it falls off |
| `trip(at, dir, power 0..1)` | a taut cable caught its legs |
| `stun(seconds)` | it stands still. `stun_left` is what is left |
| `hauled(on)` | the grapple swings it: it goes limp, and crashes hurt it and what it hits |
| `tethered(count)`, `caught_by_puck(on)` | for robots that fight back |
| `set_target(node)`, `hud_name`, `hull01()`, `weak_points()`, `alert`, `dead`, `center()`, `velocity()` | |

Signals: `died(hit)`, `hurt_taken(hit)`, `stunned(seconds)`, `part_broken(part)` (just before it lets go).

## For whoever builds one
Extend `Robot`; make parts in `_build()` with `add_part(id, kg, holder, rest, look, shapes)`; think in `_brain(dt)` (not called while stunned); steer the core in `_move(dt)` by changing `core.linear_velocity` and `core.angular_velocity`, or with forces; put the `goal` of parts that animate in `_pose(dt)`, holders first. `_part_hit(part, other, impulse, at, speed)` is every contact, `_part_hurt(part, hit)` every hit, `_part_torn(part)` a part pulled off, `_shaken(...)` the Resonator, `_die(hit)` the end. Set `flung = true` while the robot is not steering itself.
Override `_least_hull(hit)` when a blow may take the hull no lower than a certain number (the Bulwark: at most a third of it at once, and what it brings down on itself leaves it a quarter).

Limits in the base, for every robot: a part flies off at 26 m/s at most (`RobotPart.FASTEST_OFF`), a blow gives a part 14 m/s at most and the robot behind it the rest (`Robot.BLOWN_AT`), and after a heavy blow in an opening the same thing does not open it again for two seconds (`Robot.SHUT_AGAIN`; in a test wait 125 ticks, or set `_spent = 0.0`); something else does.

## The Bulwark (`robots/ground/bulwark.gd`, 900 points)
- `act_name()` says what it does: walk, wind, charge, brake, slam, bash, shell. `begin_charge()`, `begin_slam()`, `begin_bash()`, `begin_shell()`, `begin_nothing()` make it do one now (films, tests); `calm = true` only lets it walk.
- What opens it: its shield dragged aside with the palm, a blow of its own caught at the last moment, legs tripped by a cable in the middle of a run, a pull of the tether, a run into something that holds. `guard_off(from, seconds)` turns the shield away; `vent(seconds)` opens the lids over the reactor, the glowing spot.
- `hisses`: somebody has hammered at its back for 1.3 s; 0.75 s later its steam throws him off (12 points) and the lids stay shut for a while. Not while it is open or stunned.
- Things that fall on it or are thrown at it count twice, on the shield not at all. Under 500 kg, or right after a heavy blow in an opening, they count once.
- What each gadget does to it is in `robots/react/kinds/bulwark.gd`; how it falls is in `bulwark_fall.gd`.

## Crawlers (`robots/ground/crawler.gd`, group `crawlers`)
One body, `core`, 90 kg, 8 points: a cable, the grapple, the puck and the palm take a whole one. Signals `winds` (0.5 s before it leaps), `leaps(at)`, `bites(got)`, `thrown`. `prey()` is where it thinks he is.
They run on anything that holds, walls and ceilings too. If he is on a roof they look for an outer wall that leads up to him, a direction a tick, leap over shop windows and climb round ledges. A part of the roof without a wall under it is out of their reach.
