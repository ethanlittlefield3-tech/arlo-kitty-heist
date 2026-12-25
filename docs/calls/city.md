# The city: what to call, and how a building is put together

City writes the plans (data only), destruction makes them live.

## Calls
- `city/city.tscn` (`class_name City`): sets `Game.city`; `spawn_point(name) -> Transform3D`, `street_points() -> PackedVector3Array`, `buildings` (plan id -> node). `still = true` stands everything up without destruction, for looking.
- `city.field` / `Game.city.field` (`CityField`, group `field`, body on layer `FIELD`, surface `field`): `touch(at: Vector3, power := 1.0)` a ring of light runs out from there (last 8 are kept), `open(k)` 0 whole, 1 gone, it goes from the top down; `CityField.nearest(p)`, `CityField.inward(p)`. It touches itself and plays `field_touch` when the exo runs into it. The train goes through.
- `city.train` (`BigTrain`), `city.buildings[&"crane"]`, `[&"water_tower"]`: the big things (docs of destruction).
- `CityPlans.cars() -> Array[Dictionary]` `{kind, xf, tint}`: where cars stand. `CityThings.put(kind, xf, parent) -> CityThing`: one heavy loose thing (`CityThings.kinds()`: barrel fuel_barrel brick_block bricks pipe generator barrier skip beams iron_ball drum crate plank gas); `CityThings.place(parent)` puts out the block's own.
- `CityWords.write(mesher, text, at, height, thick, deep, wide)`: raised letters on anything built with `CityMesher`.
- `CityPlans.all() -> Array[CityPlan]`, `CityPlans.get_plan(id)`: `tower exchange halden garage lot9 rail crane water_tower street shops fuel`. `CityPlans.rail() -> Curve3D` (top of the rail, west to east, out past the field at both ends).
- `CityKit.piece(id) -> CityPiece`, `CityMesher` (boxes, tubes, plates, lathes with the city's materials), `CityMats.solid()`, `CityMats.glass()`.
- `city/plan/layout.gd` (`CityLayout`): where everything stands. x east, z south.
- **Ways up** (`tests/city/test_air.gd` holds the rules).
  - `CityDraft.add(plan, at, radius, high, on, level)`: a vent with a fan, and over it air that carries whoever jumps in, `high` metres up. `CityDraft.make(radius, high)` is the air alone, a node. Feet on the ground feel nothing. `CityDraft.all`: those that blow.
  - `CityNet.make(size)`: a node, flat in its own x and z, that throws the exo back up when it comes down on it (12 to 20 m/s, by the fall). Hang it on a part (`plan.nodes`) and it goes with the part. `CityNet.dent(at, deep)`: pushes cloth and netting down for the look. `CityNet.all`.
  - `CityCloths`: the pieces for it: `add_awning`, `add_stall`, `add_fan` (a safety net at the edge of a floor), `add_over` (across a gap).
- **What moves in the wind of a bang**: `CityWind.blow(at, reach)` runs a wave out from there (`CityLife.loud` does, for everything that breaks or lands hard). A shader joins with `#include "res://city/life/wind.gdshaderinc"`, `shaken(world_place)` in `vertex()` and `CityWind.join(material)` once.
- `CityGrass.grow(lawns, parent)`: tufts on a lawn, 12 m tiles, drawn up to 44 m. `CityLitter`: leaves and paper round the camera, one draw call. `CityFoliage`: trees and hedges.
- `CityScreen.piece(width, out)`, `CityScreen.stand(width)`: big light screens; the pictures are `city/life/screens.png`, drawn by `make_screens.py`.
- `CityRoofs.dress(frame)`: what stands on roofs and hangs on walls. `CityFrame.made[plan_id]` is a building's frame after it was planned: pillars, floors and walls by bay (`col`, `slab`, `wall`), for whoever puts things in or on it.
- Group `inside`: areas that say where indoors is (meta `size`, `plan`).
- Beyond the field: `city/far/` (`CityFar`: skyline, water, the line; `CityCordon`: police cars at the ends of the streets).
- Things that move by themselves and wear `CityMats.solid()`: `set_instance_shader_parameter(&"own_space", 1.0)` so textures stick to the mesh, `&"scorch"` 0..1 for burnt.

## A piece of the kit (`res://city/kit/piece.gd`, `class_name CityPiece extends Resource`)
One per kind of piece, shared by every building, so the same mesh is drawn many times (good for MultiMesh).

| field | meaning |
| --- | --- |
| `id: StringName` | `&"col_600"`, `&"slab_7x7"`, `&"wall_window_7"` ... |
| `mesh: Mesh` | finished look, bevels and small details in it, materials on the surfaces, origin at the bottom centre (columns, walls, props) or top centre (floors) |
| `box_xf: Array[Transform3D]`, `box_size: PackedVector3Array` | collision boxes in the piece's space (1 to 6): centre and turn, and size. Walls with a window or door have the hole left open; ramps and stairs are tilted boxes |
| `stuff: StringName` | `concrete brick glass steel wood plaster dirt` : decides sound, dust, debris look |
| `mass: float` kg, `hp: float` | hp 100 = one good piledriver hit. glass 1, partition 40, wall 100, column 300, core 900 |
| `cut: Vector3i` | how many chunks along x, y, z when it breaks, about 0.7 to 1.5 m each |
| `seen: float` | how far away it is worth drawing, in metres (0 = always). Small inside things have 60 to 90 |
| `shadow: StringName`, `shade`, `panes` | what the sun sees: `box` = the blocks in `shade` (`CityShade` draws all shadows of a house in one call, from cubes), `own` = the mesh itself, `none`. `panes` are windows and railings: one sheet each with the bars cut out |
| `paint`, `lamps` | its color from afar and what glows on it, for the light volume (docs/calls/look.md) |
| `loose: bool` | true = a free thing from the start (desk, car, barrel): asleep RigidBody3D, not part of the structure |

## A part of a building (`class_name CityPart extends RefCounted`)
| field | meaning |
| --- | --- |
| `piece: StringName` | which piece |
| `xf: Transform3D` | place in the building's space |
| `role: int` | `COLUMN BEAM SLAB WALL GLASS CORE STAIR TRIM PROP` |
| `level: int` | storey, 0 = ground |
| `on: PackedInt32Array` | the parts that carry it (indices in the same building). Empty = stands on the ground |
| `need: int` | how many of `on` have to stand. Fewer: it lets go and falls |
| `tint: Color` | white unless the same piece comes in several colors (cars, awnings). MultiMesh instance color, or the material's instance parameter `tint` |

## A building (`class_name CityPlan extends RefCounted`)
`id`, `title`, `xf` (place in the world), `parts: Array[CityPart]`, `bounds: AABB`, `storey_h`, `bay: Vector2`, `insides: Array[AABB]` (rooms).
`nodes: Array[Dictionary]` `{part, node: Callable, xf}`: a node of any kind that hangs on a part (a banner, a clock, the air over a vent). It is freed when the part goes.
`CityPlans.all() -> Array[CityPlan]` gives the five buildings, plus the viaduct, crane, water tower, cars and train as plans of their own.

## The one rule
A part stands while at least `need` of the parts in `on` stand. When it lets go, everything that rested on it is asked again next tick, so a bay comes down floor by floor.
- column: on the column (or the slab) under it, need 1
- slab, one per bay: on its 4 columns, need 3
- wall, partition, stair, prop: on the slab under it, need 1
- glass: on the wall or slab it sits in, need 1
- things hung from a ceiling: on the slab above, need 1

What a falling part does (whole piece as RigidBody3D first, chunks where it lands or is hit) is destruction's call.

## Sizes
Bays 6 to 7 m, storeys 4.6 m (exo is 2.4 m), doorways at least 3 m wide and 3.4 m high, slabs 0.45 m, columns 0.8 m. About 600 to 1,200 parts a building, about 5,000 in all.

## Who does what
City: meshes, materials, plans, placing. Destruction: `Breakable.build(plan)` turns a plan into drawing, collision, breaking, falling, debris. Until that exists city uses its own still preview (`CityPreview.build(plan)`), and the lead's scene calls whichever is there.
Crane, water tower, cars, train: city makes the look, the boxes and the masses and puts them in place; destruction makes them move and fall.

Materials and light (`city/shaders/`, `city/textures/`, `city/sky/`, `city/kit/mats.gd`, `city/make/`) belong to the materials thread. Plans, pieces, streets, field (`city/field/`), the city outside (`city/far/`) and tests to city.

## Drawing notes
- `CityMesher`: `box`, `block` (seen and solid), `tube`, `lathe`, `plate`, `quad` (corners clockwise as you look at it), `bar`. What the sun sees comes by itself from the boxes; for other shapes give it with `sun(middle, size, turn)`, `sun_bar`, `sun_solid()`, and `sun_bars(middle, w, h, nx, ny, wide)` for a window or a railing. `tests/city/test_pieces.gd` fails when a piece is inside out.
- `CityMesher` makes every shape three times from the same corners: in full, without cut edges and with half the sides (`FAR`, from about 25 m), and without thin short bars (`FARTHER`, from about 60 m). The engine picks by itself, for all pieces of one kind in one house together. The whole block: 597,000 triangles in full, 253,000 from afar. `tests/city/test_pieces.gd` holds that a shape keeps its size and its outside. `tests/city/count.tscn` lists the dearest pieces; `look.tscn -- --without` leaves each part of the city out in turn and says what it cost, `--lod=0` draws everything in full.
- `tests/city/look.tscn` takes pictures: `-- "--cams=x,y,z:tx,ty,tz:fov;..." --live --frames=2 --out=/tmp/a` (`--live` = the real, breakable block; `--bang=x,y,z,reach,age` shakes the leaves). It prints draw calls and triangles.
- Nearly every piece has ONE surface with ONE shared material (`CityMats.solid()`, a texture array picks concrete, brick, steel by vertex data), so a whole building is few draw calls. Glass is a second material (`CityMats.glass()`).
- The material varies each part by its world position. Something that moves must keep one look: on its MeshInstance3D call `set_instance_shader_parameter(&"seed", randf())`.
- For the inside of broken pieces: `CityMats.solid()` too, with `CityMesher` layer `&"rubble"` (raw concrete with stones) or `&"rubble_brick"`. `CityMesher.box(...)` makes a beveled box with the right UVs and vertex data in one call, so your chunks match the building they come from.
