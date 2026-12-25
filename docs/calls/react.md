# What robots do about what is done to them: `robots/react/`

Every robot carries one `RobotReact`: `robot.react`. The base makes it at the end of `_ready`, from
`robots/react/kinds/<class name in snake_case>.gd` when that file exists, else the plain one. It sees
the cable, the Resonator, the spike, the puck and the rubble on its robot, and deals with them.

## For a robot's own code

| Call | What for |
| --- | --- |
| `can_act()` (on the robot) | Ask this in `_move` and before an attack, not `stun_left` alone: false while it is stunned or busy with something that holds it. `_brain` is not called meanwhile |
| `react.spoil(dir)` | The way it really aims. Run every shot, throw and beam through it: it is `dir` unless something rattles or drags it |
| `react.pace` | 0 to 1, how fast it can go. The base holds the speed down by itself; use it for the rhythm of steps |
| `react.looks_at` | Where it looks instead of at its target. `Vector3.INF`: nothing special. For the head and the eye |
| `react.pressed()` | Seconds it has pushed against something that does not break. Over 1.5: go round |
| `react.with` | What it is busy with: `&"cable"`, `&"fork"`, `&"spike"`, `&"puck"`, `&"rubble"`, or empty |

Signals, for sounds, looks and moves: `noticed(what)`, `heaved(what, at, dir, power)`, `got_free(what)`,
`ran_into(at, dir, through)`.

## The numbers of a kind

`walks`, `top_speed`, `patience`, `heaves`, `heave_every`, `heave_speed`, `carries`, `smash`, `arms`, `temper`.
What each means stands above it in `react.gd`. A kind that does something nobody else does fills in
`_notice(what)` (once, when it sees it), `_own_way(what, seconds, dt)` (every tick; true: it took care of
it) or `_more(dt)`.

## Fire, water, current, and each other (`feel.gd`, `elements.gd`)

| Call | What for |
| --- | --- |
| `react.burn(seconds, by)` | Sets it on fire: `scald` hull a second, bad aim, and it passes to robots and cars beside it. `fireproof` stops that. Any blast of 45 points or more does it, and a burning car within 2.6 m |
| `robot.douse()` | Water: out, and wet for 12 s: no fire, and current finds it |
| `Elements.shock(robot, points, by, from)` | Current: a hit of kind `Hit.SHOCK` with a stun, on along every cable tied to it and over to wet robots within 9 m, a bit less each time. Draws the flashes. Answers how many it went through |
| `react.fire`, `react.wet`, `react.grudge` | seconds left, seconds left, the robot it is angry with |
| `Arc.between(a, b)` | One flash of current. `Arc.look()` is its material, for warming up |

A robot hit by another robot for more than 20 points turns on it for 6 s: `target` may be a robot, so read
its speed with `Phys.velocity_at(target, target.global_position)`, not with `.velocity`. One that runs into a
fallen one falls over it. `startled(at, power)`: a building came down near by, a robot died, someone hit it.
`robot.touched(part, other, impulse, at, speed)` is every contact.

## What it does

- **Cable**: looks at it, leans against it, then heaves (`heave_every` apart). A car on the other end comes
  flying at the robot, or is thrown off when it is already there; a lighter robot is pulled off its feet; a wall
  gets a jerk. Each heave wears the cable, after `heaves` it snaps and the robot stumbles.
- **Resonator, rail spike**: in front it takes it off (after 1.1 s, after 5 s), on its back it can not reach it
  and turns after it.
- **Puck**: a heavy one braces, slowly, and aims badly.
- **Rubble**: more than `carries` times its own weight pins it. It heaves until it is out.
- **Walls**: `smash` is what it hits a building with at top speed (`Wreck.crush`, its own outline). 0: it goes round.
