# BREACH: how the parts fit together

The rules every part of the game follows. The code in `core/` is the truth; this page explains it. Each area's own calls are in `docs/calls/` (its owner keeps that file current).

## What counts (the owner, again and again)
Looks, speed, things that react, motion, and the core: moving, hitting, breaking, using the block. Simple controls and few words. Creative ways to fight. When two of these pull against each other, the feel of operating the machine wins.

## Who owns which folder
| Folder | What | Thread | Calls |
| --- | --- | --- | --- |
| `core/`, `flow/*.gd`, `scripts/`, `project.godot` | shared rules, the story, tools, merging | lead | this page |
| `core/controls.gd`, `core/hands.gd`, `controls/`, the scheme below | few buttons, each does the right thing; the mark in the middle, the buttons as drawings | make controls simple | `docs/calls/controls.md` |
| `core/bench.gd`, `core/quality.gd`, `flow/pace.gd`, `tests/speed/` | speed, quality levels, warming up | make it run fast | |
| `flow/training/`, `flow/challenges/` | the warm-up, free play, challenges | build training and challenges | `flow/mode.gd` |
| `flow/scenes/` | title, opening, the Landlord's entry and fall, ending | make opening and ending scenes | below |
| `exo/` | the body, movement, grapple, piledriver, Rebound Plate | build exo movement and melee | `docs/calls/exo.md` |
| `motion/`, `exo/exo_arms.gd`, `exo/exo_camera.gd`, `exo/exo_spring.gd` | how things move: springs, steps, flinch, arms, camera | make motion feel great | |
| `gadgets/` | tether, puck, resonator, magnet palm, wrecking ball | build gadgets and wrecking ball | `docs/calls/gadgets.md` |
| `robots/finish/` | finishing moves: tearing off arms, doors, and throwing them | make robot finishing moves | |
| `robots/react/` | what robots do to gadgets, to the block and to each other | make robots react to gadgets | |
| `destruction/` | breaking, falling, loose things | build breakable buildings | `docs/calls/destruction.md` |
| `destruction/big/` | crane, water tower, cars, train as physics | build crane, tower and train | |
| `city/plan/`, `city/kit/`, `city/street/`, `city/props/` | the block: buildings, streets, insides, force field, where things stand | build the city block | `docs/calls/city.md` |
| `city/shaders/`, `city/textures/`, `city/sky/`, `city/make/`, `look/` | materials, textures, sky, light; `look/`: what city, exo and robots share | make materials and lighting | `docs/calls/look.md` |
| `robots/common/`, Bulwark and crawlers in `robots/ground/` | the base of every robot, Bulwark, crawlers | build ground robots and boss | `docs/calls/robots.md` |
| Paver and Hive Truck in `robots/ground/` | those two | build Paver and Hive Truck | |
| `robots/landlord/` | the Landlord | build the Landlord boss | `docs/calls/landlord.md` |
| `robots/air/` | shared flying, Kites, Hornet | build air robots | `docs/calls/robots-air.md` |
| `robots/air/balloonist/`, `robots/air/magpie/` | those two | build Balloonist and Magpie | |
| `fx/` | sparks, dust, smoke, fire, light flashes | build effects, sound and HUD | `docs/calls/effects.md` |
| `ui/` | menu, HUD, settings, end card | build menu and HUD | `docs/calls/display.md` |
| `controls/` | the mark at the crosshair, button drawings, controller feel | make controls simple | |
| `audio/` | every sound, the music | make music and sound | |
| insides of the buildings | rooms, stairs, what stands in them (files agreed with the city thread) | build detailed building interiors | |
| `tests/play/` | the bot that plays the game | play-test and debug | |
| nothing: they read `main` and send findings to the owner | bugs, speed, looks | review for bugs, review for speed, review the visuals | |
| `tests/<area>/` | each area's tests | its owner | |
| `tests/sweep/` | what the last bug sweep found, one file each | the lead | |

Write only in your own folders. Need a change in someone else's? Send its thread the exact lines, or push a small one to your branch and tell that thread. Need something in `core/` or `project.godot`? Ask the lead and go on with a stand-in.

## The world
- Godot 4.8, Forward+, Jolt, 60 physics ticks, **physics interpolation on**: after putting a node somewhere new call `reset_physics_interpolation()`; a node you move in `_process` needs `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF`.
- 1 unit = 1 m, kilograms, -Z is forward, ground is y = 0. World gravity is 12 m/s2 (the exo has its own). The exo is 2.4 m tall and 450 kg.
- Typed GDScript, tabs, `##` comments that say why. Things made during play go under `Game.home()`.

## Layers (use the names in `Layers`, never numbers)
1 `WORLD`, 2 `LOOSE`, 3 `ROBOTS`, 4 `PLAYER`, 5 `SHOTS`, 6 `ZONES`, 7 `WEAK`, 8 `FIELD`, 9 `SCRAPS`. Ready masks: `PLAYER_MASK`, `ROBOT_MASK`, `LOOSE_MASK`, `SHOT_MASK`, `AIM`, `SIGHT`.

## Groups and metas
| Name | Who is in it |
| --- | --- |
| `player` | the exo (also `Game.exo`) |
| `robots` | every robot's main node: `hud_name`, `hull01()`, `weak_points()`, `dead`, `set_target(node)`, signal `died(hit)` |
| `loose` | every loose RigidBody3D with a real mass: rubble, cars, crates, bombs cut loose |
| `breakable` | building parts and walls |
| `catchable` | rockets and bombs in the air: `caught(by)`, `thrown(by, velocity)` |
| `sun` | the one DirectionalLight3D |
| meta `surface` | on every body: concrete, brick, metal, glass, plaster, wood, asphalt, dirt, water, robot, field |
| meta `by` | on a loose body: who threw it last (gets the credit) |

## Hurting and breaking: `Hit` (core/hit.gd)
`take_hit(hit: Hit) -> float` on everything that can be hurt or broken: robots, the exo, building parts, walls, cars. It answers what got through (0 = blocked) and sets `hit.broke` when something came off, fell or died. `Hit.deal(collider, hit)` finds who takes it, from the collider up through its parents.
`Hit.make(kind, amount, at, dir, by, via, push, stun)`; also `radius`, `speed`, `shape`. Kinds: `pile spike slam rebound crush blast shot shock shake tear fall`.
Scale: the exo has 100 points; a jab is 20, a full ram 140, a driven spike 260; 100 points break one ordinary wall.
Other calls on breakable bodies: `shake(at, power, delta)`, `rip(at, toward) -> RigidBody3D`, `has_part(shape)`, `part_info(shape)`.

**Loose things hurt what they hit by themselves**: `Wreck` does it for every body in group `loose`, kind `crush`, by energy, once. Nobody else counts it again. A robot that is thrown or swung is not `loose`: `robots/common` hurts it and what it hits.
`Wreck.is_held(body)`: somebody holds, tethers or steers it right now. `Wreck.is_kept(body)` also says yes to what is never cleaned up (cars): ask that one only before clearing something away.

## Pushing: `Phys` (core/phys.gd)
`Phys.push(body, impulse, at)`, `Phys.pull(body, force, at, dt)`, `Phys.mass(body)`, `Phys.movable(body)`, `Phys.velocity_at(body, at)`, `Phys.surface(body)`, `Phys.ray(...)`, `Phys.around(...)`. They work on a wall, a car, a robot and the exo alike. A body that is not a plain RigidBody3D answers with its own `push(impulse, at)`, `push_mass()`, `velocity_at(at)`.
**Robots are RigidBody3D that drive themselves with forces**, so a tether, a puck and a swung car act on them as on anything else.

## Openings and how hard it is (the owner's words: medium, and not spammy)
Mashing must not win. A robot in step is closed: a quick punch on its armour counts half of the little that armour lets through, a full ram its share. Something has to throw it out of step first; then it is **open** for a moment, and one heavy blow counts 2.6 times, wherever it lands, armour or not. One heavy blow for one opening, and nothing opens it again for two seconds after that. A quick punch in an opening finds no armour, and does a third more on the glowing spot, no more.
- `Robot.open_up(seconds, why)`: whoever throws it out of step calls this (`trip`, `stun` over 0.35 s and lying on the ground do it by themselves; a blow of its own caught on the plate at the last moment does too). `why` is one word: trip, down, stun, guard, jam, tied, blind.
- `Robot.is_open()`, signals `opened(why, seconds)` and `closed_up(used)`: for the mark at the crosshair, the light, the sound. A person has to see an opening at a glance, without a word.
- `Hit.heavy = true` marks a blow somebody took time for (a full ram, a driven spike, the timed third punch). `hit.in_opening` comes back true when it landed in an opening: then it may look and sound enormous.
- Every robot has at least two openings of its own, each from something the player does to it (Bulwark: its shield pulled aside, its slam caught; Paver: throat plugged, roller tied; Hive Truck: door held shut; Hornet: rotor jammed, its rocket sent back; Balloonist: shaken; Magpie: its load tied down; Kites: line tangled). An opening lasts 1.2 to 2.5 s.
- Things thrown at a robot, falling buildings and the train do what they always did, opening or not.

What a robot does to the exo (100 points, repairs after 5 s, back in the fight 1.7 s after going down): a light hit 8 to 12, an ordinary blow 15 to 22, a big one 35 to 45 and seen coming at least 0.7 s ahead, never two big ones within 1.5 s from one robot. At most two robots attack at the same moment. Somebody who stands still in front of one robot goes down in 25 to 40 s.

## Buildings
The city writes plans (`CityPlan`, data only), destruction makes them live (`Breakable.build(plan)`). The rule: a part stands while enough of what carries it stands.

## The autoloads
`Settings`, `Controls`, `Game`, `Fx`, `Sfx`, `Wreck`, `Hud`, `Menu`. All calls are safe from the first day (stand-ins do nothing).
- `Fx.play(cue, at, power, dir)` is picture, sound and shake in one. `Fx.loop(cue, node)` for what goes on. `Fx.hit`, `Fx.thud` pick by surface.
- `Game.spawn(&"bulwark", at)` puts any robot in. `Game.robots()`, `Game.exo`, `Game.city`, `Game.stage` and signals `robot_spawned`, `robot_died`, `stage_changed`.
- `Game.hitstop(seconds)`, `Game.slowmo(scale, seconds)`: **the only way to touch `Engine.time_scale`**.
- `Controls.key(&"tether")` is the button's name for the device in hand. The game reads buttons with `Controls.down(a)` and `Controls.tapped(a)`, not from `Input`: a press made in a menu is not the game's.

## Buttons: two hands and three gadgets
| Press | Keyboard and mouse | Controller | What it does |
| --- | --- | --- | --- |
| move, look | WASD, mouse | sticks | |
| `jump` | Space | A | again in the air; off a wall |
| `thrust` | Shift | LB | a dash the way you move, three quick ones |
| `pile` | left mouse | RT | right hand: hit, hold for a ram. Something in the left hand or on the hook: throw it |
| `grapple` (hold) | right mouse | LT | a wall pulls you to it, a loose thing comes to you and swings |
| `guard` (hold) | F, side button | RB | left hand: the plate goes up; what flies at you is caught; what is loose or torn (a barrel, a car door, the arm of a reeling robot) comes into the hand. Let go: it gives everything back |
| `tether`, `puck`, `resonator` | Q, E, R | X, Y, B | the three gadgets, one press each |
| `sandbox`, `menu` | Tab, Esc | View, Menu | |

- What you look at decides, never a second button and never a mode. Nothing else needs to be taught. The names on screen are verbs: hit, hook, guard, tie, pull in, shake.
- In code the left hand is one action, `guard`, and `exo.hands` gives every press of it and of `pile` to one job: read `exo.hands`, not the buttons. `reel_in`, `reel_out` and `cut` still work but nothing may need them.
- Words on screen: one prompt at a time, 6 words at most; a robot's tip is one line of 8 words at most.

## Ways to play and scenes
- `flow/mode.gd`: the story, free play, the training and each challenge are a `Mode`: `start(arg)`, `stop()`, `numbers()`, `died()`, `panel()`, signal `over(won)`. The menu starts one by its word: `Menu.start.emit(&"challenge/swing")`. main.gd's `MODES` says which script.
- `flow/scenes/scenes.gd` (`Scenes`): main awaits `opening()`, `landlord_arrives(boss)`, `landlord_falls(boss)`, `ending(won, numbers)` and calls `title(on)`. Without a window or with `--noscenes` none of them plays.
- `Story` asks `Training.warm_up(story)` for the warm-up when it is there.

## The city's names
`city/city.tscn` sets `Game.city` and answers `spawn_point(name) -> Transform3D` for: `start`, `warmup_1` to `warmup_4`, `ground_1` to `ground_6`, `air_1` to `air_6`, `boss`, and `street_points() -> PackedVector3Array`. The block is flat, about 240 x 240 m round the origin, streets at least 20 m wide, one square of 60 x 60 m or more for the Landlord.

## Speed (an RTX 3050 6 GB laptop, 1080p, 60 frames a second)
Measured there on Dec 24 (a block of 4,500 parts, 1.5 million triangles, 4096 sun shadows: 3.5 ms of card time):
- Aim for 11 ms of card time in the worst view. SSAO costs 0.3 ms, SSIL 1.3, SSR 0.9, glow 0.7, sun shadows at 8192 0.7, SMAA and light shafts almost nothing. SDFGI costs 10 ms and 630 MB: never.
- The processor is the tight side. 4,500 single nodes cost 4 times what the same parts cost in MultiMeshes: group everything that repeats. At most 300 loose bodies awake, under 2,000 draw calls.
- One sun with shadows; other lights small, without shadows, at most 16 seen at once. Under 1.5 GB of textures in all.
- Nothing loads or compiles during play: `preload`, or warm it up behind the loading picture.
- `scripts/bench.ps1 --scene=res://... --sweep` measures on the laptop: ask the lead to run it.

## Traps
- A freed object cannot be handed to anything that names its type: not to a typed lambda, not to a typed argument, not to a typed `for` variable ("Cannot convert argument 1 from Object to Object"), and the function ends right there. Where a body or robot may be gone, take it as `Variant` and ask `is_instance_valid` first.
- `intersect_shape(query, most)` counts shapes, not bodies: one house of 140 walls fills the answer, and the robot beside it is missing. Use `Phys.around`, which asks again without those who have answered.
- `Performance.PHYSICS_3D_ACTIVE_OBJECTS` stays 0 with Jolt: count awake bodies yourself.
- Physics interpolation is on: call `reset_physics_interpolation()` after placing anything by hand.
- Moving something solid far in one tick (a respawn, a train that starts) makes Jolt shove whatever it touches at up to 500 m/s. Give it its place before `add_child`, or take its layers off for the two ticks round the move. The exo has `exo.put(transform)`.
- What a tick may cost: 60 ticks a second are 16.7 ms each on the laptop, for everything together. A blow that needs more is spread over ticks (a few rows, shapes or meshes a tick). A tick that takes longer turns into slow motion (`max_physics_steps_per_frame` is 2), and the player feels it.
- A mesh, material or effect that is seen for the first time in the middle of a fight makes the graphics card build a program for it: a stop of 50 to 500 ms. Whatever can turn up in play is drawn once behind the loading picture (`Fx.warm_up()`), and pieces made in play use the same few materials and mesh formats as those.

## Working together
- Branch from `main`, push to your own branch, merge `origin/main` into it often. Only the lead merges to `main`: say when a branch is ready and what to look at. Small and often beats big and late.
- `bash setup/setup.sh` once, then `bash scripts/test.sh <area>` and `bash scripts/shot.sh res://<scene> out.png --at=x,y,z --look=x,y,z`.
- Tests: `tests/<area>/test_<what>.gd` extends `TestCase` (see `tests/core/`). `yard()` gives flat ground and a stand-in player.
- `.uid` and `.import` files belong in the commit; `.godot/` does not.
- Assets: made by us or CC0, each named in your folder's `CREDITS.md` in the same commit. No personal information in files or commits: this repository is public.
