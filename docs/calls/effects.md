# BREACH: what to call for effects, sound, display and settings

Four autoloads: `Fx` (pictures and shaking, `fx/`), `Sfx` (`audio/`), `Hud` and `Settings` (`ui/`). Every call to `Fx` makes the sound too, so never call both.
An unknown name never breaks anything. **Need a cue that is not listed? Call it by the name you want and tell the effects thread.**

**See it before you push:** `bash tests/fx/look.sh /tmp/x blast,hit_brick --power=1.5` draws an effect alone in 15 seconds, `bash tests/fx/film.sh ram,land,car` draws
the real game through the player's eye (`--stay` keeps it open: each change to `fx/` is then seen in ten seconds). `-- --fx-tell` prints every call with its place and power.

**Call as often as things happen.** A falling tower makes 5,000 calls in 11 seconds. Two of a kind in one place at one moment are drawn once, small things leave room for big
ones, and far away or behind the back there is less of everything. So power should say how big a thing really is; do not turn it up to be seen.

## 1. One call for a thing that happens: picture + sound + camera shake

```gdscript
Fx.play(&"driver_hit", at, power, dir)      # power 1.0 = ordinary, 0.3 small, 3.0 huge; dir = surface normal or the way it flies
Fx.hit(at, normal, power, surface)          # something struck a surface: dust, sparks, chips or glass by surface
Fx.thud(at, kg, speed, surface)             # a loose thing landed or hit something. Call it as often as you like: it limits itself
```
`surface` is a StringName: concrete, brick, metal, glass, asphalt, dirt, wood, water, robot, field. You may pass the collider instead:
it is read from `collider.get_meta("surface")`, else it guesses from the groups. So please `set_meta("surface", &"glass")` on what you build.
`Fx.hit` also leaves a mark: a chip, from power 0.75 a crater, from 1.8 long cracks round it. Marks ride along on what moves. `collapse` tells the dust that shade is gone.
`Fx.clear()` takes everything out of the air and off the walls (a new start).

**Big clouds.** `collapse`, `crush_ring`, `building_down`, `blast`, `rocket_blast`, `landlord_step`, `landlord_slam` and `landlord_fall` also leave a true volume of dust
in the air: one can see into it, walk into it and stand in it. It goes by power, so a wall is not a `collapse`. It costs one pass over the part of the view it is in.
To give a scene its own: `Fx.banks.add(foot, wide, tall, thick, seconds, way_it_runs)`, 0.2 is thick. `Fx.banks` is null without a screen.
**What stays:** where something big fell the street, the cars and the rubble turn pale (`Fx.coat.fall(at, metres, 0..1)`), until the next `Fx.clear()`. Every material
that ends with `LOOK_LIGHT` gets it by itself.

## 2. One call for a thing that goes on: picture + looping sound that follows a node

```gdscript
var burn := Fx.loop(&"thrust", nozzle, Vector3.ZERO)   # follows the node; frees itself with it
burn.level = 0.7      # 0..1 every frame if you like: size, loudness and pitch follow
burn.stop()           # fades out by itself
```

## 3. Camera shake (exo thread)

`Fx.shake_transform()` gives a small Transform3D every frame: `camera.transform = your_transform * Fx.shake_transform()`.
Every cue adds its own shake by distance. Extra: `Fx.shake(amount_0_to_1, at)`.
The cockpit frame and the display are children of the camera I put there: call `Hud.begin(player, camera)` once.

## 4. Sound alone, and music

`Sfx.play(name, at)`, `Sfx.ui(name)`, `Sfx.music(&"title" | &"calm" | &"fight" | &"boss" | &"win" | &"off")`, `Sfx.heat = 0..1` (how fierce the fight is).
Buses: Master > World, Exo, Robots, Ambience, Music, UI. `Sfx.inside = 0..1` makes it sound like the inside of a building.

## 5. The display

```gdscript
Hud.begin(player, camera)      Hud.finish()
Hud.task("Drop the crane on the Bulwark", node_or_position)      # the objective, marked in the world
Hud.say("Its back is open", 4.0)                                 # one short line
Hud.prompt(&"grapple", "Hook the crane")   Hud.prompt_done()     # shows the right key or pad button by itself
Hud.hurt(from_position, amount_0_to_1)                           # where the hit came from; cracks and glitches
Hud.boss(node)                                                   # big bar; node needs hud_name and hull01()
Hud.mark(node, &"weak" | &"prop" | &"danger", "optional word")   Hud.unmark(node)
```
**What I read every frame from the player** (`player.hud_state() -> Dictionary`; leave out what you do not have):
`hull` 0..1, `speed` m/s, `thrust` charges left, with parts (2.4), `thrust_max`, `jumps` left ·
`grapple` {state: &"ready" &"flying" &"hooked" &"hauling" &"wait", can: bool (something in range under the crosshair), at: Vector3, kg: float, pull: 0..1} ·
`plate` {up: bool, charge: 0..1}, `driver` {ready: 0..1, charge: 0..1, spikes: int} ·
`gadgets` [{id: &"tether" &"puck" &"resonator" &"magnet", ready: 0..1, left: int, on: bool}], `gadget` index of the one in hand, or -1 if each has its own key.
**Robots:** in group `robots`: `hud_name: String`, `hull01() -> float`, optional `weak_points() -> Array[Vector3]` (open ones only) and `alert: bool`.

## 6. Settings (kept in user://settings.cfg)

`Settings.get_value(&"fov")`, signal `Settings.changed(name, value)`. Names: fov, mouse_speed, pad_speed, invert_y, shake (0..1), plate_hold (hold or toggle),
quality (0 low, 1 medium, 2 high), scale_3d, vsync, window, fps_cap, volume_all/world/music/ui, hud_sway, hud_size, flashes, subtitles.
Menus: `Menu.title()`, `Menu.pause()`, `Menu.end_card(won, numbers)`; signals `Menu.start(mode)`, `Menu.resume`, `Menu.restart`, `Menu.quit_to_title`.

## Cue names

**Exo** step, step_heavy, land (power = how hard), jump, double_jump, wall_kick, thrust_burst, thrust_empty, slide_start, grapple_fire, grapple_hit, grapple_miss,
grapple_release, grapple_snap, driver_fire, driver_hit (by surface: also call Fx.hit), driver_reload, spike_set, spike_blast, plate_up, plate_down, plate_catch, plate_full,
plate_release, hurt, repair, death, respawn.
Loops: thrust, grapple_reel, grapple_strain, driver_charge, plate_hold, wind (level = speed), servo (level = how fast the body turns or moves), slide, hull_low.

**Gadgets** tether_fire, tether_link, tether_snap, puck_throw, puck_land, puck_pull, puck_push, puck_end, resonator_stick, resonator_pulse (power rises), resonator_break,
magnet_on, magnet_catch, magnet_throw, magnet_drop, gadget_switch, gadget_empty, gadget_ready. Loops: tether_strain, puck_field, resonator_hum, magnet_hold, haul (wrecking ball swing, level = speed).

**Breaking** crack, column_break, wall_break, floor_break, glass_break, collapse (power = size; big rolling dust), building_groan, building_down, metal_groan, metal_snap, crane_fall,
car_crush, car_blast, tank_burst, splash, blast (any explosion; power = size), dust_fall (from a ceiling). Loops: water_pour, fire, smoke, dust_haze, car_alarm, train_roll, train_brake, debris_slide,
skid (steel dragged over the street: sparks and scraping, level = how hard). In rooms: steam, strings (a piano gives up), loop extinguisher (the jet points against its flight, or along `aim`).

**City** train_horn, field_touch (dir = normal). Loops: city_air, field_hum, wires, birds.

**Robots, all** robot_hit, robot_weak_hit, robot_blocked, robot_stagger, robot_open (thrown out of step: power = its size) with the loop robot_open for as long as it stands
open (level = its size, 0.5 to 3), robot_open_hit (the one heavy blow into it: power = its size), robot_part_off, robot_die_small, robot_die, robot_die_big, robot_alert, robot_step (power: 0.5 small, 1 Bulwark, 4 Landlord),
bullet_shot, bullet_hit, bullet_pass, rocket_fire, rocket_blast, crash. Loops: robot_servo, rocket_fly, robot_burn (smoke and fire on a dying one).
**Each** bulwark_charge, bulwark_slam, bulwark_trip; paver_lay, paver_loop; truck_loop, truck_door, truck_jam, truck_burst, crawler_loop, crawler_bite, crawler_die;
landlord_step, landlord_call, landlord_support, landlord_stagger, landlord_slam, landlord_fall, landlord_loop; kite_loop, kite_dive, kite_zap, kite_snag; hornet_loop, hornet_spin, hornet_shot, hornet_crash;
balloon_loop, balloon_drop, balloon_cut, balloon_pop; magpie_loop, magpie_grab, magpie_drop, magpie_call.

Added on request: paver_wall_up, paver_jam, paver_burst, truck_ram, crawler_leap, bulwark_shell, bulwark_guard, landlord_support_off, landlord_tilt, landlord_mortar.
Surfaces also known: steel (= metal), plaster. The weak spot colour everywhere is #6FF3FF.

**Game** task_new, task_done, wave_start, boss_start, win, lose (all through Sfx.ui).
