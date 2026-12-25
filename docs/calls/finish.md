# Tearing pieces off, throwing them, finishing moves

Folder `res://robots/finish/`. The exo makes one node of `hands.tscn` (`class RipMoves`, `exo.moves`). It reads no button: `exo.hands` (core/hands.gd) asks it what a press would do and gives it the press.

## What the player does
| Press | On what | What happens |
| --- | --- | --- |
| guard | a part that can come off, up to 4.6 m away, under the crosshair | the suit steps in, the hand closes, bolts go one after the other, the piece is in the left fist after 0.45 s. Works in the air. Nobody can hurt him meanwhile |
| guard held on | with a piece in the fist | it is a shield: it stops 120 points from the front, then it breaks. Let go: it flies |
| left click | with a piece in the fist | it flies where he looks, 40 to 58 m/s by weight, and gives one blow (35 points and more by its energy, 260 at most) to the first thing it meets |

## What comes off a robot
Any `RobotPart` that is not the core and has `breaks`, up to 1,000 kg with what hangs on it, when the robot reels (`stun_left > 0`), or the part has half its hp left or less, or the hull is under a third. What hangs on the part stays on it: an arm comes with its fist, as one body.

| You set on the part | It means |
| --- | --- |
| meta `rip` = `&"never"` | hands off: legs, a tray |
| meta `rip` = `&"always"` | comes off at any time: a wing, a hanging bomb, a rotor arm (also when `breaks` is false) |
| a Marker3D `grip` under the part | where the hand takes hold; its -Z is the way the part comes out. Without it the near side is used |

The robot is told by what it knows already: `stun(0.75)` when the hand closes, `part_broken`, then a `Hit.TEAR` of 40 points on what held the part.

## What comes off anything else
Two calls on the body that the player looks at:
- `rip_spots() -> Array[Dictionary]`: `{id, at, out, kg}`, both vectors in its own space, only what is still on. Asked often: answer quickly.
- `rip_off(id, by) -> RigidBody3D`: the piece as a loose body in its place in the world, taken in with `Wreck.adopt`. Called when the hand closes; the hand does the bending. Meta `rip_way` on the piece is its way to win (`cardoor`, else `torn`).

## Calls
| Call | What it does |
| --- | --- |
| `exo.moves.holding() -> RigidBody3D` | what is in the left fist, or null |
| `exo.moves.take(body, at, way)` | puts a loose body into the fist, held at `at` in its own space |
| `exo.moves.throw_it()`, `.reset()` | throws it; drops it |
| `exo.moves.busy()` | both hands are in it: about half a second |

Signals: `took_hold(spot)`, `tore_off(piece, from)`, `threw(piece, speed)`, `used_up(at)`.
A thrown piece has the metas `by` (the exo) and `way` (`arm`, `cardoor`, `torn`), and a `PieceFlight` under it with the signal `struck(on, hit)`.
