# Calls: sound

Autoload `Sfx`. `Fx.play`, `Fx.hit`, `Fx.thud` and `Fx.loop` already call it, so whoever uses `Fx` is heard.

```gdscript
Sfx.play(&"clamp_off", at, -3.0, 0.95)   # at = null: in the suit. A place, or a node to follow. dB, pitch
Sfx.cue(&"wall_break", at, 2.0)          # power 1 is ordinary, 0.3 small, 3 huge: picks other files, louder, lower
Sfx.strike(at, power, surface)           # struck; surface = a word or the collider
Sfx.thud(at, kg, speed, surface)         # landed; call it for every contact if you like
var l := Sfx.loop(&"wall_saw", node)     # l.level 0..1 any time, l.pitch, l.stop(). No node: in the suit
Sfx.ui(&"pick")                          # menus and signals; the signals come on the music's beat
Sfx.music(&"title")                      # title, calm, fight, boss, win, lose, off
Sfx.duck(0.7, 1.5)                       # dull ears for a moment
Sfx.hush()                               # all of the world silent at once
Sfx.inside = 1.0                         # in a closed place (the opening); 0 again after
```

- A name nobody made is silent and is printed once. `tests/audio` fails when the game calls a name that has no sound.
- One name can both happen and go on: `Sfx.loop(&"robot_open")` plays the row `robot_open_on` if there is one, and
  `Sfx.cue(&"robot_open")` the row `robot_open`.
- A robot's opening: `robot_open` (its armour springs open; power = its size), the loop of the same name while it stands
  open, `robot_open_hit` for the one heavy blow into it. `thud_soft`: something heavy falls into canvas or a mattress.
- What a name sounds like is a row in `audio/cues/*.gd`; the fields are explained at `Layer` and `Cue` in `audio/sfx.gd`.
- Rooms: an `Area3D` in group `inside` with box shapes makes the inside of a building sound like one.
- Sounds stop with the tree when it is paused; menus and music go on.
- Many at once: each name has a limit (`most` in its row). At the limit the oldest one gives way to the new one, and
  everything together is never more than 38 single sounds, so call it as often as things happen.
- Costs: a call is 0.05 to 0.15 ms, a whole house coming down about 0.25 ms a picture (headless, in the cloud).

## Hearing it without a sound card

`bash tests/audio/hear.sh pile /tmp/pile.wav` plays one moment of the real game and records what the player hears, exactly in
time (needs `xvfb-run` and `ffmpeg`; 40 to 60 s). The moments are functions in `tests/audio/moments.gd`: moves, hook, pile,
spike, plate, break, collapse, paver, hornet, landlord, kites, fight. `--music` leaves the music on.
`cd audio/studio && python3 look.py /tmp/out.png /tmp/pile.wav` draws it with its loudness.

## Making a sound

`audio/studio/` holds the recipes: a Python function with `@sound("group/name", n=takes, lufs=loudness)` above it.
`python3 audio/studio/build.py` makes what changed (needs numpy, scipy, numba, soundfile and Godot in `tools/godot/`),
`python3 audio/studio/look.py out.png group/name` draws it. The game's files are `audio/sounds/**.res`: Godot's own
wave form in QOA, because an Ogg file costs half a millisecond at every start and these cost nothing.
