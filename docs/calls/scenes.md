# Calls: scenes

`flow/scenes/scenes.gd` (class `Scenes`), made by `flow/main.gd`. Wait for each one; it returns when the player has control again.

```gdscript
scenes.title(true)                     # the picture behind the title, and what flies past it; false: play begins
await scenes.opening()                 # 10 s; 5 s after a restart, 3.5 s when the menu's wall stands before it
await scenes.landlord_arrives(boss)    # 8 s, right after Game.spawn; the boss stands where spawn put it
await scenes.landlord_falls(boss)      # 7 s, when it dies; afterwards the exo stands clear of it
await scenes.ending(won, numbers)      # 7 s won, 5 s lost; the picture goes on behind the end card
```

- Any key or button skips, and everything is then as if the scene had played through. In play, walking keys do not skip.
- Nothing plays without a window or with `--noscenes`. A test sets `Scenes.forced = true`.
- A scene is a `SceneShot`: `frame(t)` draws the moment `t` and nothing else, `cue(t, what)` happens once, `tick(dt)` runs with
  the physics, `finish()` always runs, `waits()` holds the clock. Its camera is `scenes.cam`; `scenes.give_back()` returns the view to the exo.
- A scene that moves things in `_process` switches their physics interpolation off, and calls `reset_physics_interpolation()` afterwards.

See one without a graphics card, about a minute:

```bash
bash tests/scenes/film.sh opening /tmp/film --at=0.5,1.5,2.5,3.5 --size=640x360
bash tests/scenes/film.sh title /tmp/film --at=4,18 --bare                      # without the menu's wall
bash tests/scenes/film.sh landlord_falls /tmp/film --at=1,3,5 --place=deck      # or roof, under, near, street, far
```

The suit and its frame (`models/suit.glb`, `models/frame.glb`) are made by `models/src/make.py` with the exo's own workshop.
