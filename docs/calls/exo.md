# The exo: what it gives and what it needs (movement and melee thread)

Built against these names until the lead's interfaces are up; the lead's names win. Folder `res://exo/`, scene `res://exo/exo.tscn`, class `Exo` (CharacterBody3D, group `player`). 1 unit = 1 m, -Z is forward. The exo is 2.4 m tall, eye at 2.15 m, capsule radius 0.55, mass 450 kg.

## What others can read or call
| Name | What it is |
| --- | --- |
| `Exo.velocity`, `global_position` | as on any body (feet are the origin) |
| `cam: Camera3D` | the eye |
| `hand_l: Marker3D` | cable leaves here (follows the drawn arm) |
| `hand_r: Marker3D` | tip of the pile |
| `palm_l: Marker3D` | palm of the left hand, for the magnet palm and thrown gadgets |
| `aim(range, mask) -> Dictionary` | the ray hit under the crosshair (`position, normal, collider, distance`), empty when nothing |
| `add_impulse(j: Vector3)` | newton seconds, turned into speed by 450 kg |
| `kick(dv: Vector3)` | adds straight to the speed, m/s |
| `take_hit(h) -> bool` | hurts the exo; true when the Rebound Plate ate it |
| `shake(amount 0..1, from: Vector3)` | camera shake, fades with distance |
| `hitstop(seconds)` | the short freeze on a heavy hit |
| `busy_l: StringName` | who is using the left arm (`&""`, `&"grapple"`, `&"plate"`, `&"gadget"`). `claim_l(who) -> bool`, `free_l(who)` |
| `pose_l(name)` | left arm poses for gadgets: `&"throw"`, `&"palm"`, `&"point"`, `&""` |
| `input_on: bool` | false in menus and cutscenes |

## Signals (sound, effects, HUD)
`stepped(foot, speed, at)`, `jumped(kind)` (`&"jump" &"double" &"wall" &"mantle"`), `landed(speed)`, `thrusted(dir, left)`, `thrust_changed(charges)`, `scraping(on, at, normal)`,
`grapple_fired`, `grapple_bit(at, normal, thing)`, `grapple_let_go(kind)`, `grapple_missed`,
`pile_charge(level 0..1)`, `pile_stage(1..3)`, `pile_fired(level)`, `pile_hit(h)`, `spike_set(spike)`, `spike_driven(spike)`, `slammed(at, level)`,
`plate_up`, `plate_down`, `plate_ate(amount, at, perfect)`, `plate_stored(0..1)`, `plate_let_go(at, dir, power 0..1)`,
`hurt(h)`, `died`

## What I call on the things I hit
`take_hit(h: Hit)` on the collider or the nearest parent that has it. Loose rigid bodies without it just get the push.

`Hit`: `amount` (jab 20, full ram 140, driven spike 260, rebound up to 200), `at`, `dir`, `push` (N s), `radius` (0 = a point, else a blast), `kind` (`&"pile" &"spike" &"slam" &"rebound"`), `by`, `speed` (how fast the exo was going at it).

What hits the exo uses the same `Hit`: `from` or `dir` tells the plate which side it came from.

## Grapple, agreed with the gadgets thread
I own the button, the hook's flight, and everything where the exo moves. When the hook bites: `var g := Grip.from_hit(hit)`; `g.is_haulable()` hands over to `haul.begin(g)` / `haul.release()`, and `haul.pull_on_exo` (newtons) is added to the exo's speed. Cable drawing: the gadgets thread's `Cable`.

## Buttons I am building with (the lead decides)
| Action | Keys | Pad |
| --- | --- | --- |
| `jump` (again in the air: double; at a wall: wall kick) | Space | A |
| `thrust` | Shift | LB |
| `grapple` (hold) | right mouse | LT |
| `pile` (tap: jab, hold: charge) | left mouse | RT |
| `plate` (hold, let go to let it all out) | E | RB |
| `gadget` | Q | X |
| `gadget_1..4`, `gadget_next` | 1 to 4, wheel | d-pad |

## Layers I assume
1 world, 2 loose things, 3 robots, 4 player, 5 shots, 6 triggers.
