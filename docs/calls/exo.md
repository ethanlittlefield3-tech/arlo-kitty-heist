# The exo: what it gives and what it needs

Folder `res://exo/`, scene `res://exo/exo.tscn`, class `Exo` (CharacterBody3D, group `player`, also `Game.exo`). It is 2.4 m tall, eye at 2.12 m, capsule radius 0.55, 450 kg, its own gravity. The root never turns: the view is `exo.eye.yaw` and `.pitch` (a turned transform put on the root is taken over by the eye). All numbers are in `exo/exo_tune.gd`.

## What it can do
Runs 9.5 m/s. A held jump is 2.6 m, a double jump 5.6 m, and the arms reach another 2.7 m over an edge, so one storey (4.6 m) is always in reach. Steps over 0.62 m without a button. Loose things under 110 kg never stop it: the feet plow through them. The hook reaches 70 m and pulls at up to 33 m/s.

Dashes: three quick ones, 25 m/s for 0.15 s any way, leaves at 16.5; held, that one dash goes on for 0.4 s. A press costs one whole dash. After that each comes back by itself: one every 1.25 s on the ground, 1.6 s on the cable or sliding down a wall, none in free flight. A wall kick, a bounce and going through a wall give one back at once.

A press that comes a little early still counts as soon as it can be done: a jump up to 0.15 s, a dash, the hook, the pile and the gadgets up to 0.24 s.

## What others can read or call
| Name | What it is |
| --- | --- |
| `velocity`, `global_position` | as on any body (the feet are the origin) |
| `cam: Camera3D`, `eye.forward()`, `eye.eye_now()` | the eye |
| `hand_l`, `hand_r`, `palm_l: Marker3D` | where the cable leaves, the tip of the pile, the left palm |
| `aim(range, mask) -> Dictionary` | the ray hit under the crosshair, with `distance`; empty when nothing |
| `add_impulse(j)` / `kick(dv)` | N s over 450 kg / m/s straight. `Phys.mass(exo)` is INF on purpose (it stands on its own feet, and a robot that runs into it feels a wall): a push that you scale by weight takes `exo.tune.mass`, or it comes out at the most you allow |
| `take_hit(h) -> float` | what got through: 0 when the plate ate it |
| `respawn(to: Transform3D)`, `input_on`, `no_harm`, `alive`, `hull` (0 to 100) | |
| `put(to: Transform3D)` | puts the suit somewhere else in one piece. Never set `global_position` alone: the eye would glide there |
| `on_foot`, `mantling`, `scrape`, `skidding()`, `stride()` | what the body is doing; the stride runs 0 to 2, foot 0 (left) comes down at 0, foot 1 at 1 |
| `bounce(up)` | off a robot's head: up again, with its jumps and one dash back |
| `give_dash()`, `next_dash()`, `cut_thrust()` | one dash back at once; seconds until the next comes back by itself (-1: none is coming); ends the dash under way |
| `bursting`, `burning`, `burst_dir` | a dash is under way, the button is held on, which way |
| `body.ramming`, `through` | the ram still carries on in the body; seconds in which the pieces of a broken wall do not stop it |
| `raw`, `inp`, `hands` | what is pressed, what the suit does with it, and who decides (`docs/calls/controls.md`) |
| `hands_full()`, `moves` | both hands hold something; tearing and finishing (`docs/calls/finish.md`) |
| `claim_l(who) -> bool`, `free_l(who)`, `busy_l` | the left arm: `&"grapple"`, `&"plate"`, `&"gadget"` |
| `grapple.holding()`, `.hauling()`, `.holds(thing)`, `.anchor()` | on the cable; pulling something; is this thing on the hook; where the hook sits |
| `plate.covers()`, `.level()`, `.spend()`, `.fold()` | is it up in front; how full, 0 to 1; takes what it kept out of it; folds it at once |
| `pile.gift` | seconds in which the next click is a full ram |
| `pile.now()`, `beat_in`, `beat_left`, `combo`, `timed` | the rhythm: is this the moment for the heavy third, how far off it is (INF: none due), how long it stays, which punch this is (1 to 3), was the third in time |
| `has_hold_of(body)` | the suit itself, what hangs on its hook, on its cable or on its hand: its own blasts leave that alone. Never ask `get_collision_exceptions()`: it prints an error for every partner that is gone |
| `grapple.hangs() -> Node3D` | the thing the hook sits in, or null |
| `suit` | the suit's own body, see below |
| `pose_l(name)` | `&"throw"` (a flick), `&"palm"`, `&"haul"`, `&""` |
| `blast(at, radius, push, damage, kind, cone, half_angle)` | a shockwave from the exo |
| `hud_state()` | for the display |
| `brain: Callable` | tests and demos: `brain.call(input: ExoInput, dt)` every tick instead of the buttons |

## Signals
`stepped(foot, speed, at)`, `jumped(kind)` (`jump double wall leap mantle pile`), `landed(speed)`, `thrusted(dir, left)`, `thrust_changed(charges)`, `thrust_refused`, `scraping(on, at, normal)`, `hurt(h)`, `repaired`, `died`, `respawned`,
`grapple_fired`, `grapple_bit(at, normal, thing)`, `grapple_let_go(kind)`, `grapple_missed`,
`pile_charge(level)`, `pile_stage(1 to 3)`, `pile_fired(level)`, `pile_hit(h)`, `spike_set(spike)`, `spike_driven(spike)`, `slammed(at, level)`,
`plate_up`, `plate_down`, `plate_ate(amount, at, perfect)`, `plate_stored(0 to 1)`, `plate_let_go(at, dir, power)`.

## How it fights
| Blow | How | `Hit` |
| --- | --- | --- |
| Jab | tap the pile | `pile` 20, push 1,100. Faster than about 3.5 a second it is mashing: 4 on a robot, 12 on a wall, no push, no more for speed, until he rests for half a second |
| Heavy third | tap, tap, wait for the click, tap | after two jabs that landed: `pile` 70, `heavy`, a leap of up to 4 m, `open_up(1.8, &"stagger")` on a closed robot. The moment comes 0.32 s after the second and stays 0.34 s; 0.12 s too early still counts |
| Ram | hold, let go: the suit throws itself at what is under the crosshair, up to 13 m | `pile` 45 to 140, push 3,500 to 11,000, stun 0.4 to 1.4, radius 0.5 to 1.5 |
| Spike | a ram from 45% leaves it in the target: 5 points a second in a robot | `pile`, small |
| Driven spike | strike the spike again | `spike` 170 to 260, push 6,000 to 14,000, radius 2.2, stun 1.6 |
| Slam | charged, in the air, looking down | `slam` 45 to 95 around it, 90 to 180 straight under it |
| Street punch | a ram into the ground throws the suit up | |
| Rebound Plate | hold; let go to let out what it kept | `rebound` 45 to 200 in a cone, 7 to 17 m; sends `catchable` shots back |
| Plate ram | plate up, over 13 m/s | `slam` 1.6 a m/s |

Openings: a full ram, a driven spike and the timed third are `heavy`. A ram into an open robot (`robot.is_open()`) counts 2.6 times and uses the opening up (let go while it is open and it counts, even if it lands a moment later); `_enormous` in the pile shows it. A driven spike opens nothing, and the fall a big blow brings is no new opening for 1.5 s, so no button works by itself: ten seconds on closed armour (0.3) are worth about 20 points by mashing, 330 by rhythm, 940 by holding, and one ram into an opening 360 to 500. Running into a closed robot counts half. `pile_beat(n)` tells 1 and 2 as they land, 3 at the moment, 0 when it is over.
Speed counts: from 8 to 30 m/s every blow of the pile grows to twice its harm and push.

## What carries it
What the suit stands on, climbs or hangs on takes it along, up to `tune.carry` (32 m/s). What spins or shoots off faster leaves it behind: the hook slips out, the climb ends without it. Whoever moves the suit with a thing's speed himself must keep to that too. A light thing under its feet (a kite, a crate) takes it along only after 0.1 s; a car or a train (900 kg or an `AnimatableBody3D`) at once.
Pushes on the suit: `Phys.mass(exo)` is INF on purpose (nothing swings it about), so scale a push by `exo.tune.mass` and give it to `exo.kick` or `add_impulse`.

## Over kerbs
The feet go up and down at once, the eye and the body come after them (`eye.over`, a spring; `_hop` and `_soften` in `exo/exo.gd`). The picture goes from `feet_was` to `feet_now`, plus `eye.over.x`: whoever draws something at the suit's place between two ticks takes all three.

## Its own body
`exo.suit` (`ExoSuit`, `exo/exo_suit.gd`) is made by the exo itself and only follows it: legs that walk on whatever ground there is, and a shadow that is the whole suit. The pilot sees the legs and the waist when looking down; hips, chest, head and upper arms are only a shadow for that eye.
- The parts are the scenes' painted suit (`SuitModel`); the waist the pilot sees is `exo/model/exo_lap.glb` (`exo/model/src/lap.py`), because the real one is a flat plate that hides the legs.
- With another camera current the body is hidden, so a scene can show a suit of its own. A scene that wants the living one sets `exo.suit.outside = true`: then all of it is there, in its true place, and the arms are drawn without the trick that keeps them out of walls.
- `sole(foot)`, `down(foot)`: where the ball of a foot is drawn, and whether it stands there. `stand()` puts both feet under the suit at once.
- What is only a shadow hangs up to 2.2 m further along the sun's rays (`aside`): on the ground that is the same shadow, and the pilot's own arms never stand in it.
- Pictures: `bash tests/exo/body_look.sh /tmp/out run`, outside on the left, the pilot's eye on the right.

## Grapple, agreed with the gadgets thread
The exo owns the button, the hook's flight and everything where the exo moves. On the bite: `Grip.from_hit(hit)`; when `is_haulable()` and `exo.grapple.haul` is set, `haul.begin(grip)` takes over until the button is let go (`haul.release()`), and `haul.pull_on_exo` (N) moves the exo. A collider with meta `no_hook` cannot be hooked.
