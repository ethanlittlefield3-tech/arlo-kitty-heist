# Light and surfaces: what to call

## Light that goes round corners (`look/light_volume.gd`, `class_name LightVolume`)
The block is one grid of air, a metre a cell. Every cell knows how bright it is looking six ways: the sky it sees, the sun on what stands round it, the lamps nearby. Rooms are dark until a wall breaks; then daylight falls in. It takes the place of Godot's flat light (and of SSIL). `CitySky` puts it in; nobody has to call it.

- **A shader of your own takes part with two lines.** Without them a thing keeps the flat evening light and looks pasted into a dark room.
  ```glsl
  #include "res://look/light.gdshaderinc"
  void fragment() { ...; LOOK_LIGHT; }      // the last line, once NORMAL and ROUGHNESS are set
  ```
  `LOOK_LIGHT_N(n)` when NORMAL was bent by hand (n = the plain one). `LOOK_MIRROR_N(n)` for glass and `LOOK_WATER_N(n)` for still water on the ground: they mirror the houses across the street as they stand, holes and all, and the sky where nothing is in its way. No screen-space reflections are needed for that, and what is behind the player is mirrored too.
- Smoke, dust, sparks and other things with no surface: `vec3 look_air(vec3 world_place)` is the light there, the sun's with it. Multiply the color by it, `unshaded`.
- `LightVolume.add_lamp(at, size, light) -> int`: a lamp that is no building part (furniture, signs), before the block's first picture. `LightVolume.lamp_out(number)` when it is smashed or carried off. What glows in a `CityMesher` piece (`surf(..., glow)`) counts by itself, and goes out when it breaks.
- `await LightVolume.wait()`: until the first light is worked out. `flow/main.gd` does it behind the cover.
- A house (`Breakable`) that stands on the ground when the block goes up keeps light out. What moves (train, crane's arm, robots, rubble) does not.
- It costs the card `budget` ms a picture (1.2) while something has to be worked out, nothing when nothing breaks. LOW gets a third of that and no houses in the mirrors, and goes without the light altogether when even that is too much (`wanted()`): the laptop got too little power twice, or the picture is as coarse as it gets. `-- --volume=0` starts the game without it, to see what it costs.
- A machine with no card does without it, unless started with `-- --light`: then the first light takes about a minute.
- It outlives a restart: the block that goes up again is the same one, so only what broke is worked out again. Lamps are added anew each time, in the same order.

## After the rain
`CityMats.solid()` and the road know where water still stands, where the ground is damp and where the trucks left their mud: `city/textures/ground_kind.png`, one map of the block, drawn by `city/make/wet.py` from the houses as they stand (it takes 20 seconds; its first lines say how). Only the topmost thing at each place got wet, and only while it lies where it was built. **When a house, a kerb or a roof moves in the plan, draw it again**, or tell the materials thread. A shader of your own can include `city/shaders/wet.gdshaderinc`.

## Dust in the air
Closed rooms have a little dust in them, and the sun draws its shafts there (`look/dusty_air.gdshader`, one fog volume over the whole block, put in by `CitySky`). It reads the light volume: when a wall goes, light falls through the hole at once and the dust clears where the wind gets in. LOW has neither haze nor dust.

## Things that are not made by a `CityMesher`
A `StandardMaterial3D` cannot take part. `LookPaint.like(m)` (`look/look_paint.gd`) gives back one that looks the same and does; `LookPaint.near(m)` is for what the pilot holds before the eye (it never goes into a wall); `LookPaint.glow(m, tint, energy)` changes how one glows. The exo, the gadgets and the robots' plain parts have it already.

## The eye
`CitySky` gets the eye used to the dark: a dark room is up to 2.4 times as bright after a second or so, the street and lit rooms are always the same. A camera with `attributes` of its own switches that off.

## Surfaces
- `CityMats.solid()` for everything a `CityMesher` builds: which surface, wear and glow sit in the corners. The names are in `CityMesher.LAYER`; their numbers never change, new ones come at the end (see `city/make/textures.py`).
- `CityMats.glass()`: windows.
- `&"lacquer"`: smooth paint for doors, furniture and machines: only its tint, slightly glossy. It has no picture.
- A part that is about to go shows cracks by itself (`piece_crack`, `textures/cracks.png`).
- A new surface also needs its average color in `LightVolume.SURFACE`: that is what it throws back.

## Pictures
`res://tests/look/views.tscn` draws many places and settings in one start (its first lines say how): `-- --light --views=lobby,street --near=40 --out=/tmp/a`. `--break=x,y,z:radius:points --live` takes one before and one after a blast.
