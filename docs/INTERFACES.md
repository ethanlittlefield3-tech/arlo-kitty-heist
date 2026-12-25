# BREACH: how the parts fit together

The rules every part of the game follows. The code in `core/` is the truth; this page explains it. Each area's own calls are in `docs/calls/` (its owner keeps that file current).

## Who owns which folder
| Folder | What | Calls |
| --- | --- | --- |
| `core/`, `flow/`, `scripts/`, `project.godot` | shared rules, the story, tools (lead) | this page |
| `exo/` | the first-person body, movement, grapple travel, piledriver, Rebound Plate | `docs/calls/exo.md` |
| `gadgets/` | tether, gravity puck, resonator, magnet palm, the grapple as a wrecking ball | `docs/calls/gadgets.md` |
| `destruction/` | breaking, falling, loose things; crane, water tower, cars and train as physics | `docs/calls/destruction.md` |
| `city/` | the block: buildings, rail, light, sky, force field, meshes and materials | `docs/calls/city.md` |
| `robots/common/`, `robots/ground/`, `robots/landlord/` | Bulwark, Paver, Hive Truck, crawlers, the Landlord | `docs/calls/robots.md` |
| `robots/air/` | Kites, Balloonist, Hornet, Magpie | `docs/calls/robots-air.md` |
| `fx/`, `audio/`, `ui/` | effects, sound, HUD, menus, settings | `docs/calls/effects.md` |
| `tests/<area>/` | each area's tests | |

Write only in your own folders. Need something in `core/` or `project.godot`? Ask the lead and go on with a stand-in.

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

## Pushing: `Phys` (core/phys.gd)
`Phys.push(body, impulse, at)`, `Phys.pull(body, force, at, dt)`, `Phys.mass(body)`, `Phys.movable(body)`, `Phys.velocity_at(body, at)`, `Phys.surface(body)`, `Phys.ray(...)`, `Phys.around(...)`. They work on a wall, a car, a robot and the exo alike. A body that is not a plain RigidBody3D answers with its own `push(impulse, at)`, `push_mass()`, `velocity_at(at)`.
**Robots are RigidBody3D that drive themselves with forces**, so a tether, a puck and a swung car act on them as on anything else.

## Buildings
The city writes plans (`CityPlan`, data only), destruction makes them live (`Breakable.build(plan)`). The rule: a part stands while enough of what carries it stands.

## The autoloads
`Settings`, `Controls`, `Game`, `Fx`, `Sfx`, `Wreck`, `Hud`, `Menu`. All calls are safe from the first day (stand-ins do nothing).
- `Fx.play(cue, at, power, dir)` is picture, sound and shake in one. `Fx.loop(cue, node)` for what goes on. `Fx.hit`, `Fx.thud` pick by surface.
- `Game.spawn(&"bulwark", at)` puts any robot in. `Game.robots()`, `Game.exo`, `Game.city`, `Game.stage` and signals `robot_spawned`, `robot_died`, `stage_changed`.
- `Game.hitstop(seconds)`, `Game.slowmo(scale, seconds)`: **the only way to touch `Engine.time_scale`**.
- `Controls.key(&"tether")` is the button's name for the device in hand.

## Buttons
| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| `move_*`, `look_*` | WASD, mouse | sticks |
| `jump` | Space | A |
| `thrust` | Shift, V, front side button | LB, L3 |
| `grapple` (hold) | right mouse | LT |
| `pile` (tap or hold) | left mouse | RT |
| `plate` (hold) | Ctrl, C, back side button | RB |
| `palm` (hold) | F, middle mouse | B |
| `tether` | Q | X |
| `puck` | E | Y |
| `resonator` | R | R3, D-pad up |
| `reel_in`, `reel_out` | wheel | D-pad right, left |
| `cut` | X | D-pad down |
| `sandbox` | Tab | View |
| `menu` | Esc | Menu |

Every gadget has its own button (no weapon wheel), so they chain.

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
- `Performance.PHYSICS_3D_ACTIVE_OBJECTS` stays 0 with Jolt: count awake bodies yourself.
- Physics interpolation is on: call `reset_physics_interpolation()` after placing anything by hand.

## Working together
- Branch from `main`, push to your own branch, merge `origin/main` into it often. Only the lead merges to `main`: say when a branch is ready and what to look at. Small and often beats big and late.
- `bash setup/setup.sh` once, then `bash scripts/test.sh <area>` and `bash scripts/shot.sh res://<scene> out.png --at=x,y,z --look=x,y,z`.
- Tests: `tests/<area>/test_<what>.gd` extends `TestCase` (see `tests/core/`). `yard()` gives flat ground and a stand-in player.
- `.uid` and `.import` files belong in the commit; `.godot/` does not.
- Assets: made by us or CC0, each named in your folder's `CREDITS.md` in the same commit. No personal information in files or commits: this repository is public.
