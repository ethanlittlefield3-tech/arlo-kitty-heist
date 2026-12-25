# The gadgets: tether, gravity puck, resonator, magnet palm, wrecking ball

Folder `res://gadgets/`. One scene, `res://gadgets/belt.tscn` (`class GadgetBelt`, group `gadget_belt`), goes under the exo and finds the rest by itself: `cam`, `hand_l`, `palm_l`, `velocity`, `input_on`, `plate`, `pose_l()`, `kick()`. It reads its own buttons. Everything works on anything loose, on robots and on buildings, and on what the other gadgets hold: that is the point.

## One button each
| Button | What it does |
| --- | --- |
| `tether` | Press on one thing, press on another (as fast as you like, both ends fly at once): a cable pulls them together. Between two fixed things it is a tight line to trip over. Pressed at nothing: the end in the hand is let go |
| `puck` | Throws it: it sticks to anything and pulls all that is loose for 14 m round into one lump. Again: while it flies, it stays hanging there; while it pulls, it flips and everything flies apart (the exo too, when close). By itself it stops after 5.5 s |
| `resonator` | Shoots a fork that shakes what it hits until it breaks. On a robot it takes off the part it sits on, or, when that cannot come off, the nearest one that can |
| `palm` (the guard button) | Held: catches rockets and bombs, takes what is loose where you look, small robots too (up to 150 kg; up to 330 kg when it stands open), or pulls a piece out of the wall in front. Six pieces or 1,900 kg. `pile` throws one, letting go throws all, the plate's charge makes them faster |
| `grapple` on something loose | Hangs on the cable. `pile` held: winds it up. Let go of the grapple: it flies where you look. A robot of 200 kg or more that is in step holds out: the hook only holds on to it |
| `reel_in`, `reel_out`, `cut` | extras, never needed: cables shorter or longer, all cables off |

**Charges.** Tether, puck and fork share three (`GadgetBelt.CHARGES`), for what is fired: a tether is one, both ends; hanging the puck in the air and flipping it are free. Each comes back by itself in 3 s (`REFILL`), one after the other, as the dashes do. A robot brought down gives one back at once, and so does an end that is let go again. The hook, the hand and the plate cost nothing here.

**Openings.** Each gadget throws a robot out of step (`Robot.open_up`, INTERFACES "Openings"), any robot, the same way every time, and one press does it once:

| Word | What does it | Open for |
| --- | --- | --- |
| `tied` | a tether pulled hard for 0.2 s against something that holds: a wall, another robot, or at least 0.3 of its own weight | 2.2 s |
| `dazed` | the puck lets go of it (run out, flipped, or blown on by the plate) after it had it for 0.6 s: sat on it, or had it in the lump | 2 s |
| `jam` | the fork's burst, right on it 2.4 s, near it down to 1.4 s; or the part the fork sat on comes off | 1.4 to 2.4 s |
| `jam` | a rocket, bomb or shell that the hand threw back strikes it | 2.4 s |

A hook that swings it or slams it down opens it as `down`, a line across its way or from leg to leg as `trip`. From 20 m off there is time to see it, run there and land a full ram (`tests/gadgets/test_real_openings.gd` plays it). Everything else a gadget does to a robot stuns it for 0.3 s at most, so it opens nothing by accident.

**Robots that hold out.** `Robot.swings_for()` says for how many seconds the hook can swing a robot: `INF` a light one or a wreck, `0` one of 200 kg or more that is in step, a few seconds one that stands open or is nearly beaten. At 0 `grip.is_haulable()` is false, so the exo hangs on the robot instead: it is told `hooked(part, exo, &"grapple")` and feels the pull, at most 0.4 of its weight and 3.5 kN. As soon as it opens it comes to him. The seconds count from when it hangs in front of him; the cable shakes for the last 0.7, then it tears itself loose. Let go before that, it is thrown like anything else.

The tether does not smash such a robot against a wall either (`Grip.holds_out()`, `Tether.LEASH`). On something more than four times its weight it is got in at 7 m/s, stands open, and hangs on a short leash, 3 m past its own size; the first jerk at the end of it opens it too. Tied to something lighter, a car or a slab, that flies at the robot. A light robot, a wreck and one of more than 6,500 kg are pulled as before.

**One robot tied to itself.** Nothing is torn off and nothing is pulled over: what is tied stays where it is. The Hive Truck's door to its own box stays shut until the box bursts; a leg or a wheel to the body makes it stumble. A door or a roller (`Tether.OWN_WAY`) has its own answer to a cable from outside: the door comes off, the Paver's roller winds the cable up.

They work on each other without another button: a puck on the car you swing gathers rubble; a slab that hums (resonator) bursts on the first thing it meets when thrown or swung; shaking runs along tethers to the other end; a resonator's burst flips a puck near it; the plate's wave throws the whole heap a puck has gathered.

A puck on something that can move is pulled as hard as it pulls, and what it gathers hangs there with its weight: a robot in the air comes down, one on the ground is held but not carried off. What hangs on something and does not come (bombs on a rack) is pulled harder and harder until it does. What the player swings or has just thrown takes its lump along.

## For the exo
| Call | What it does |
| --- | --- |
| `belt.hand_full()` | **something hangs on the hook or in the left hand: the pile button throws that, so the exo must not strike** |
| `belt.haul.begin(grip)` | The hook has bitten something that can be swung (`Grip.from_hit(hit)`, `grip.is_haulable()`: loose or a robot that does not hold out, up to 6,500 kg). It is yanked in and hangs where you look |
| `belt.haul.release()`, `.drop()` | let go: thrown at the crosshair (from far away it only keeps its speed). `drop`: at once, no throw |
| `belt.haul.is_active()` | while true `pile` winds the thing up |
| `haul.pull_on_exo` | newtons, add to the exo every tick: `velocity += haul.pull_on_exo / 450 * dt` |
| `haul.tension` 0..1, `haul.swing_dir`, `haul.speed`, `haul.state` | for the camera's lean, the arm and the display |
| `belt.palm.take(body)` | puts a body into the left hand: a torn-off arm, a car door. Something long is held upright at the left like a club. It stays until `pile` throws it, or the guard button is pressed and let go |
| `belt.palm.would_take() -> Node3D` | what guard would bring into the hand now, also while it is not pressed; null for nothing. Cheap: asked every third tick |
| `GadgetKit.aim(exo, reach) -> Dictionary` | what tether, puck and resonator would get, like a ray hit. Steady: a robot 2.4 degrees beside the crosshair wins over the wall behind it, and stays picked up to 4 degrees |
| `belt.palm.held`, `.weight()`, `.has(body)` | what is in the hand |
| `Grip.from_hit(hit).strain(force, dt, exo)` | call it while a taut cable pulls on a wall or a robot: enough pull tears the part out of the wall, a robot leans |
| `grip.rip(toward) -> Grip` | a cracked part comes out at once; hand the new grip to `haul.begin()` |
| `GadgetKit.throw_at(exo, from, speed, skip) -> Vector3` | the speed to give a thing at `from` so that it comes down on what is under the crosshair, on a low arc |
| `belt.charges`, `belt.next_charge()`, `belt.give_charge()` | the charges (2.4: two there, the third nearly half way), seconds until there is one at all, one back at once |
| `belt.hud_state()`, `belt.aim_state()` | for `hud_state().gadgets` and `.aim`. The last of the gadgets is `charges`: `left`, `most`, and `ready` 0..1 for the next one on its way |

Signals of the belt: `hauling(body)`, `threw(body, speed)`, `tethered(a, b)`, `puck_thrown`, `resonator_stuck`, `palm_caught(body)`, `palm_threw(body)`, `charge_changed(charges)`, `refused(what)` (pressed, and it cannot go yet).

## For whoever fights back
| Call | What it does |
| --- | --- |
| `belt.tether.on_body(part) -> Array[Tether.Link]` | the tethers on a body; `link.a`, `link.b` are Grips, `link.cable.tension` newtons |
| `link.wear` 0..1 | gnawed or burnt: it frays, pulls less, and snaps at 1. `belt.tether.snap(link, at)` ends it at once |
| `belt.tether.ring(body, power 0..1)` | shakes whatever hangs on that body's cables, dying away slowly |
| `link.cable.flow` 0..1, `link.cable.flow_tint` | light running along a cable |
| `belt.resonator.drop_off(body) -> bool` | every fork on that robot falls off, no burst. It is told `hooked(part, resonator, &"resonator")` when one sticks |
| `belt.puck.taken(by) -> bool` | somebody snatched the puck. `belt.puck.at`, `.state`, `.held`, `.flip()` |

## Cables for everybody
```gdscript
var c := Cable.new()
add_child(c)
c.link(Grip.on(kite_a, kite_a.global_position), Grip.on(kite_b, kite_b.global_position), 6.0)   # 6 m; leave it out: as long as the gap
c.rest = 4.0                       # shorter: it pulls
c.reel_to = 1.0; c.reel_speed = 8.0; c.pull_max = 40000.0    # a winch
c.tension, c.taut, c.gap()         # newtons, bool, metres
c.cut()                            # gone, at once
c.show_between(a, b, slack)        # only the drawing, no force
```
All cables in the world are worked out together after everything else has moved in a tick (`Cables`), with real masses, so a chain or a net behaves like one. It draws itself (one draw call, thickness `thickness`, `shake` for a twang). An end on a wall feels the pull as `Hit.TEAR`, and when that part breaks, `grip.again(node)` finds the piece that came loose.

## What a robot can answer (all optional, called when the method is there)
| Method | When |
| --- | --- |
| `hauled(on: bool)` | the grapple swings it, or the palm holds it: go limp |
| `swings_for() -> float` | for how many seconds the grapple may swing it: 0 not now, `INF` as long as it likes |
| `tethered(count: int)` | how many cables are on this part now |
| `trip(at, dir, power 0..1)` | it walked into a tight cable. Without it, it just gets the push |
| `shake(at, power, delta)` | a Resonator is stuck to it, or to the other end of its cable |
| `caught_by_puck(on: bool)` | a gravity puck has it |
| `hooked(part, by, kind)`, `unhooked(part, by, kind)` | `kind` is grapple, tether, puck or palm |
| meta `no_palm` | the palm leaves it alone, however light it is. For what a robot holds on to: set it while it is in step, take it away in `opened`, set it again in `closed_up` |

A robot made of parts (`RobotPart`) is one thing: swinging, pulling and throwing it moves its core. A part with `own_grip` or `loose` is a thing of its own.

`meta "by"` is set on everything the player pulls, swings or throws, so `Wreck` and `robots/common` give the player the credit. `meta "way"` (swing, puck, hum, catch) says how, for flow/ways.gd, as long as it is true.

## Parts that were torn off
A part that came off a robot flies free of it for a moment (it starts inside its body), then `GadgetKit.harden_parts()` makes it solid for its old robot too: its own arm, thrown back, hits it. This happens for what the player's gadgets took (`GadgetKit.mine(body, exo)`).

## How a force looks
`GadgetField.make(parent, [&"lens", &"streaks", &"rings", &"light"], metres, tint)`, then `show_force(power, speed, delta)` every picture: bent air, dust that falls in, rings that run over the walls. `GadgetArcs` draws up to 40 lines of force in one call. Blue (`GadgetModels.PULL`) pulls, orange (`PUSH`) pushes. A new model or shader goes into `gadgets/warm.gd` too, or the first press stops the game while it is made.

To look at it: `OUT=/tmp/x bash tests/gadgets/film.sh ball tether puck` films a fight in the city, `MORE=--studio ... hook pull hum` close up (`tests/gadgets/film.gd` has the names).

## Pushing loose things
`GadgetKit.shove(body, dv)` changes the speed of a whole thing, a robot of many parts too, whatever it weighs. (`Phys.push` tells `Wreck` that a push is no crash. Who sets `linear_velocity` by hand calls `Wreck.pushed(body, dv)`.)
