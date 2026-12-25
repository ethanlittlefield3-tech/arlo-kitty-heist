# Tearing pieces off, throwing them, finishing moves

Folder `res://robots/finish/`. The exo makes one node of `hands.tscn` (`class RipMoves`, `exo.moves`). It reads no button: `exo.hands` (core/hands.gd) asks it what a press would do and gives it the press.

## What the player does
| Press | On what | What happens |
| --- | --- | --- |
| guard | a part that can come off, up to 4.6 m away, under the crosshair | the suit steps in, the hand closes, bolts go one after the other, the piece is in the left fist after 0.45 s. Works in the air. Nobody can hurt him meanwhile |
| guard held on | with a piece in the fist | it is a shield: it stops 120 points from the front, then it breaks. Let go: it flies |
| left click | with a piece in the fist | it flies where he looks, 40 to 58 m/s by weight, and gives one blow (35 points and more by its energy, 260 at most) to the first thing it meets |
| left click | a robot at its end, up to 5 m away | a finishing move, 0.6 to 0.8 s. From the front the pile goes through it, from behind he pulls its heart out and has it in his hand, from above he drives the pile down through its neck. Nobody can hurt him meanwhile. It pays 30 hull, one thrust charge and the jumps |

| left click | the Landlord on its knees, its heart open, from its deck | its own end, 1.4 s: the pile breaks the glass, the left hand pulls out what burns in there, cable by cable, and he leaps clear before the house comes down |

What is low (a wheel) he takes on one knee, what stands higher than he does (a chimney) at the height of his chest. A plate with a window (a car's door) he looks through, one without (a hood) he holds so that he looks over it. Something long and thick (half its length over 1.4 m, half its width over 0.28 m) he carries under his arm like a ram, guard swings it across in front of him, and it flies like a spear.
A throw goes where he looks also in a run, and leads what runs. A robot faster than 16 m/s and a loose thing faster than 7 m/s are not offered to the hand that tears.

## What comes off a robot
Any `RobotPart` that is not the core and has `breaks`, up to 1,000 kg with what hangs on it, when the robot reels (`stun_left > 0`), or the part has half its hp left or less, or the hull is under a third. What hangs on the part stays on it: an arm comes with its fist, as one body.

| You set on the part | It means |
| --- | --- |
| meta `rip` = `&"never"` | hands off: legs, a tray |
| meta `rip` = `&"always"` | comes off at any time: a wing, a hanging bomb, a rotor arm (also when `breaks` is false) |
| a Marker3D `grip` under the part | where the hand takes hold; its -Z is the way the part comes out. Without it the near side is used |

The robot is told by what it knows already: `stun(0.75)` when the hand closes, `part_broken`, then a `Hit.TEAR` of 40 points on what held the part.

## A robot at its end
Under a fifth of its hull a robot reels once, glowing, for 3.5 s: that is when it can be finished. This is done for every `Robot` heavier than 330 kg; you need no code.

| On the robot | It means |
| --- | --- |
| `can_finish(player: Node3D) -> bool` | your own rule instead: it does not reel by itself, and can be finished while this says yes |
| meta `no_finish` | never |
| a `weak` part that is not the core | from behind, the hand goes in there and takes that part out as the heart |

**An end of its own.** A robot can have a finishing move made for it: a script in `robots/finish/moves/` that extends `FinishMove`, named in `RipMoves.OWN` by the robot's class. Its static `at_hand(robot, exo) -> Vector3` answers where he takes hold, or `Vector3.INF` when he can not from where he is. The Landlord's (`evict.gd`) is the pattern. Tell me when your robot has something that asks for one.

It ends with your own `die(hit)`: `hit.kind` PILE, `hit.by` the exo, metas `way` = `&"finish"` and `by` on the robot. While a move lasts the robot is bent by its parts' `rest` and gets them back before `die`.

## What comes off anything else
Two calls on the body that the player looks at:
- `rip_spots() -> Array[Dictionary]`: `{id, at, out, kg}`, both vectors in its own space, only what is still on. Asked often: answer quickly.
- `rip_off(id, by) -> RigidBody3D`: the piece as a loose body in its place in the world, taken in with `Wreck.adopt`. Called when the hand closes; the hand does the bending. Meta `rip_way` on the piece is its way to win (`cardoor`, else `torn`).

## Calls
| Call | What it does |
| --- | --- |
| `exo.moves.holding() -> RigidBody3D` | what is in the left fist, or null |
| `exo.moves.take(body, on_it, way)` | puts a loose body into the fist. `on_it`: how the palm lies on it, in its own space (-Z where the fingers point, +Y the back of the hand); `Seen.hand(place, ahead)` makes one in the world |
| `exo.moves.throw_it()`, `.reset()` | throws it; drops it |
| `exo.moves.busy()` | both hands are in it: about half a second |

Signals: `took_hold(spot)`, `tore_off(piece, from)`, `threw(piece, speed)`, `used_up(at)`, `at_its_end(robot)`, `finishing(robot, how)`, `finished(robot, how)` (`through`, `heart_out`, `drive_down`, `evict`).
Its helpers, free to use: `RipCords` (cables that go taut and snap), `BrokenBall` (knocks a real hole into a robot's glowing glass ball), `HeartCore` (the thing that burns in there).
Metas on any loose body: `rip_blast` (points) makes it burst where it lands when he throws it, `rip_wide` how far that reaches (5 m).
Everything these moves draw is in `RipMoves.warm_list()` for the loading picture (core/warm.gd).
A thrown piece has the metas `by` (the exo) and `way` (`arm`, `cardoor`, `hood`, `wheel`, `heart`, `torn`), and a `PieceFlight` under it with the signal `struck(on, hit)`.
