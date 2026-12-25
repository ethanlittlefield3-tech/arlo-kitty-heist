# Light and surfaces: what to call

## Light that goes round corners (`look/light_volume.gd`, `class_name LightVolume`)
The block is one grid of air, a metre a cell. Every cell knows how bright it is looking six ways: the sky it sees, the sun on what stands round it, the lamps nearby. Rooms are dark until a wall breaks; then daylight falls in. It takes the place of Godot's flat light (and of SSIL). `CitySky` puts it in; nobody has to call it.

- **A shader of your own takes part with two lines.** Without them a thing keeps the flat evening light and looks pasted into a dark room.
  ```glsl
  #include "res://look/light.gdshaderinc"
  void fragment() { ...; LOOK_LIGHT; }      // the last line, once NORMAL and ROUGHNESS are set
  ```
  `LOOK_LIGHT_N(n)` when NORMAL was bent by hand (n = the plain one). `LOOK_MIRROR_N(n)` for glass and still water: the sky is mirrored only where nothing stands in its way.
- Smoke, dust, sparks and other things with no surface: `vec3 look_air(vec3 world_place)` is the light there, the sun's with it. Multiply the color by it, `unshaded`.
- `LightVolume.add_lamp(at, size, light)`: a lamp that is no building part (furniture, signs), before the block's first picture. What glows in a `CityMesher` piece (`surf(..., glow)`) counts by itself, and goes out when it breaks.
- `await LightVolume.wait()`: until the first light is worked out. `flow/main.gd` does it behind the cover.
- A house (`Breakable`) that stands on the ground when the block goes up keeps light out. What moves (train, crane's arm, robots, rubble) does not.
- It costs the card `budget` ms a picture (1.2) while something has to be worked out, nothing when nothing breaks. LOW does without it. So does a machine with no card, unless started with `-- --light`: then the first light takes about a minute.

## Surfaces
- `CityMats.solid()` for everything a `CityMesher` builds: which surface, wear and glow sit in the corners. The names are in `CityMesher.LAYER`; their numbers never change, new ones come at the end (see `city/make/textures.py`).
- `CityMats.glass()`: windows.
- A new surface also needs its average color in `LightVolume.SURFACE`: that is what it throws back.

## Pictures
`res://tests/look/views.tscn` draws many places and settings in one start (its first lines say how): `-- --light --views=lobby,street --near=40 --out=/tmp/a`. `--break=x,y,z:radius:points --live` takes one before and one after a blast.
