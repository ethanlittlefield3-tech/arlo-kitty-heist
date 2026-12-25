# The exo: what it gives and what it needs

Folder `res://exo/`, scene `res://exo/exo.tscn`, class `Exo` (CharacterBody3D, group `player`, also `Game.exo`). It is 2.4 m tall, eye at 2.12 m, capsule radius 0.55, 450 kg, its own gravity. The root never turns: the view is `exo.eye.yaw` and `.pitch` (a turned transform put on the root is taken over by the eye). All numbers are in `exo/exo_tune.gd`.

## What it can do
Runs 9.5 m/s. A held jump is 2.6 m, a double jump 5.6 m, and the arms reach another 2.7 m over an edge, so one storey (4.6 m) is always in reach. Thrust: 3 charges, 25 m/s for 0.15 s any way, leaves at 16.5. Steps over 0.62 m without a button. Loose things under 110 kg never stop it: the feet plow through them. The hook reaches 70 m and pulls at up to 33 m/s.

## What others can read or call
| Name | What it is |
| --- | --- |
| `velocity`, `global_position` | as on any body (the feet are the origin) |
| `cam: Camera3D`, `eye.forward()`, `eye.eye_now()` | the eye |
| `hand_l`, `hand_r`, `palm_l: Marker3D` | where the cable leaves, the tip of the pile, the left palm |
| `aim(range, mask) -> Dictionary` | the ray hit under the crosshair, with `distance`; empty when nothing |
| `add_impulse(j)` / `kick(dv)` | N s over 450 kg / m/s straight |
| `take_hit(h) -> float` | what got through: 0 when the plate ate it |
| `respawn(to: Transform3D)`, `input_on`, `no_harm`, `alive`, `hull` (0 to 100) | |
| `on_foot`, `mantling`, `scrape`, `skidding()` | what the body is doing |
| `claim_l(who) -> bool`, `free_l(who)`, `busy_l` | the left arm: `&"grapple"`, `&"plate"`, `&"gadget"` |
| `pose_l(name)` | `&"throw"` (a flick), `&"palm"`, `&"haul"`, `&""` |
| `blast(at, radius, push, damage, kind, cone, half_angle)` | a shockwave from the exo |
| `hud_state()` | for the display |
| `brain: Callable` | tests and demos: `brain.call(input: ExoInput, dt)` every tick instead of the buttons |

## Signals
`stepped(foot, speed, at)`, `jumped(kind)` (`jump double wall leap mantle pile`), `landed(speed)`, `thrusted(dir, left)`, `thrust_changed(charges)`, `scraping(on, at, normal)`, `hurt(h)`, `repaired`, `died`, `respawned`,
`grapple_fired`, `grapple_bit(at, normal, thing)`, `grapple_let_go(kind)`, `grapple_missed`,
`pile_charge(level)`, `pile_stage(1 to 3)`, `pile_fired(level)`, `pile_hit(h)`, `spike_set(spike)`, `spike_driven(spike)`, `slammed(at, level)`,
`plate_up`, `plate_down`, `plate_ate(amount, at, perfect)`, `plate_stored(0 to 1)`, `plate_let_go(at, dir, power)`.

## How it fights
| Blow | How | `Hit` |
| --- | --- | --- |
| Jab | tap the pile | `pile` 20, push 1,100 |
| Ram | hold, let go: the suit throws itself at what is under the crosshair, up to 13 m | `pile` 45 to 140, push 3,500 to 11,000, stun 0.4 to 1.4, radius 0.5 to 1.5 |
| Spike | a ram from 45% leaves it in the target: 5 points a second in a robot | `pile`, small |
| Driven spike | strike the spike again | `spike` 170 to 260, push 6,000 to 14,000, radius 2.2, stun 1.6 |
| Slam | charged, in the air, looking down | `slam` 45 to 95 around it, 90 to 180 straight under it |
| Street punch | a ram into the ground throws the suit up | |
| Rebound Plate | hold; let go to let out what it kept | `rebound` 45 to 200 in a cone, 7 to 17 m; sends `catchable` shots back |
| Plate ram | plate up, over 13 m/s | `slam` 1.6 a m/s |

Speed counts: from 8 to 30 m/s every blow of the pile grows to twice its harm and push.

## Grapple, agreed with the gadgets thread
The exo owns the button, the hook's flight and everything where the exo moves. On the bite: `Grip.from_hit(hit)`; when `is_haulable()` and `exo.grapple.haul` is set, `haul.begin(grip)` takes over until the button is let go (`haul.release()`), and `haul.pull_on_exo` (N) moves the exo. A collider with meta `no_hook` cannot be hooked.
