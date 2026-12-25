# The city: what to call, and how a building is put together

City writes the plans (data only), destruction makes them live.

## Calls
- `city/city.tscn` (`class_name City`): sets `Game.city`; `spawn_point(name) -> Transform3D`, `street_points() -> PackedVector3Array`, `buildings` (plan id -> node). `still = true` stands everything up without destruction, for looking.
- `city.field` / `Game.city.field` (`CityField`, group `field`, body on layer `FIELD`, surface `field`): `touch(at: Vector3, power := 1.0)` a ring of light runs out from there (last 8 are kept), `open(k)` 0 whole, 1 gone, it goes from the top down; `CityField.nearest(p)`, `CityField.inward(p)`. It touches itself and plays `field_touch` when the exo runs into it. The train goes through.
- `city.train` (`BigTrain`), `city.buildings[&"crane"]`, `[&"water_tower"]`: the big things (docs of destruction).
- `CityPlans.cars() -> Array[Dictionary]` `{kind, xf, tint}`: where cars stand. `CityThings.put(kind, xf, parent) -> CityThing`: one heavy loose thing (`CityThings.kinds()`: barrel fuel_barrel brick_block bricks pipe generator barrier skip beams iron_ball drum crate plank gas); `CityThings.place(parent)` puts out the block's own.
- `CityWords.write(mesher, text, at, height, thick, deep, wide)`: raised letters on anything built with `CityMesher`.
- `CityPlans.all() -> Array[CityPlan]`, `CityPlans.get_plan(id)`: `tower exchange halden garage lot9 viaduct crane water_tower street`. `CityPlans.rail() -> Curve3D` (top of the rail, west to east, out past the field at both ends).
- `CityKit.piece(id) -> CityPiece`, `CityMesher` (boxes, tubes, plates, lathes with the city's materials), `CityMats.solid()`, `CityMats.glass()`.
- `city/plan/layout.gd` (`CityLayout`): where everything stands. x east, z south.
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
`id`, `title`, `xf` (place in the world), `parts: Array[CityPart]`, `bounds: AABB`, `storey_h`, `bay: Vector2`.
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
- Nearly every piece has ONE surface with ONE shared material (`CityMats.solid()`, a texture array picks concrete, brick, steel by vertex data), so a whole building is few draw calls. Glass is a second material (`CityMats.glass()`).
- The material varies each part by its world position. Something that moves must keep one look: on its MeshInstance3D call `set_instance_shader_parameter(&"seed", randf())`.
- For the inside of broken pieces: `CityMats.solid()` too, with `CityMesher` layer `&"rubble"` (raw concrete with stones) or `&"rubble_brick"`. `CityMesher.box(...)` makes a beveled box with the right UVs and vertex data in one call, so your chunks match the building they come from.
