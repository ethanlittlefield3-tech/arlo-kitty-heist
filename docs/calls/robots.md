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
