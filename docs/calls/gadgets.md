# The gadgets: tether, gravity puck, resonator, magnet palm, wrecking ball

Folder `res://gadgets/`. One scene, `res://gadgets/belt.tscn` (`class GadgetBelt`), goes under the exo and finds the rest by itself: `cam`, `hand_l`, `palm_l`, `velocity`, `input_on`, `busy_l`, `pose_l()`. It reads its own buttons. Everything works on anything loose, on robots and on buildings, and on what the other gadgets hold: that is the point.

## For the exo
| Call | What it does |
| --- | --- |
| `belt.haul.begin(grip)` | The hook has bitten something that can be swung (`Grip.from_hit(hit)`, `grip.is_haulable()`: loose or a robot, up to 6,500 kg). It is yanked in and hangs where you look |
| `belt.haul.release()` | The grapple button was let go: it is thrown at the crosshair. While it is still far away it is only dropped, and keeps its speed: so a car can be yanked into a robot's back |
| `belt.haul.is_active()` | While true the **pile button winds the thing up** into circles round the exo (the belt reads it), so the exo must not start the pile |
| `haul.pull_on_exo` | newtons, add to the exo every tick: `velocity += haul.pull_on_exo / 450 * dt` |
| `haul.tension` 0..1, `haul.swing_dir`, `haul.speed`, `haul.state` | for the camera's lean, the arm and the display |
| signals `took(grip)`, `threw(body, speed)`, `dropped` | |
| `Grip.from_hit(hit).strain(force, dt, exo)` | call it while a taut cable pulls on a wall: enough pull tears the part out |
| `grip.rip(toward) -> Grip` | a cracked part comes out at once; hand the new grip to `haul.begin()` |
| `belt.hud_state()`, `belt.aim_state()` | for `hud_state().gadgets` and `.aim` |

## Cables for everybody
```gdscript
var c := Cable.new()
add_child(c)
c.link(Grip.on(kite_a, kite_a.global_position), Grip.on(kite_b, kite_b.global_position), 6.0)   # 6 m; leave it out: as long as the gap
c.rest = 4.0                       # shorter: it pulls
c.reel_to = 1.0; c.reel_speed = 8.0; c.pull_max = 40000.0    # a winch
c.tension, c.taut, c.gap()         # newtons, bool, metres
c.queue_free()                     # cut
c.show_between(a, b, slack)        # only the drawing, no force
```
All cables in the world are worked out together after everything else has moved in a tick (`Cables`), with real masses, so a chain or a net behaves like one. It draws itself (one draw call, thickness `thickness`, `shake` for a twang). An end on a wall feels the pull as `Hit.TEAR`, and when that part breaks, `grip.again(node)` finds the piece that came loose.

## What a robot can answer (all optional, called when the method is there)
| Method | When |
| --- | --- |
| `hauled(on: bool)` | the grapple swings it: go limp |
| `tethered(count: int)` | how many cables are on it now |
| `trip(at, dir, power 0..1)` | it walked into a tight cable. Without it, it just gets the push |
| `shake(at, power, delta)` | a Resonator is stuck to it |
| `caught_by_puck(on: bool)` | a gravity puck has it |

`meta "by"` is set on everything the player pulls, swings or throws, so `Wreck` and `robots/common` give the player the credit.

## Buttons
`tether` first press: one end, second press: the other. Hold the second press: it reels in at full power. `reel_in` / `reel_out`: every tether 3 m shorter or longer, or the length of the swung thing. `cut`: all cables go. `pile` while something hangs on the grapple: wind it up.
