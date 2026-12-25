# Breaking things: what to call, what you get back (destruction thread)

Folder `res://destruction/`. The building format is the city thread's (`city/BUILDING-FORMAT.md`), taken as it is, with the additions in part 5.
Damage scale everywhere: **100 = one good piledriver hit**. 1 unit = 1 m, kg, seconds.

## 1. Hitting things
Everything solid that can break (a storey of a building, a loose piece, a car, the crane, a train car, a Paver wall) has the same four calls on its **physics body**, so a ray hit's `collider` is all you need:

| call | what it does |
| --- | --- |
| `take_hit(h) -> float` | the exo thread's Hit (`amount at dir push radius kind by`). Answers how many points it took to break what broke, and sets **`h.broke`**, so a wrecking ball or a charging robot keeps the rest of its speed. `Hit.crush_points(kg, speed)` is what a moving body is worth |
| `shake(point, power, delta)` | Resonator: call every physics tick, power 0..1. The part cracks, dust falls, then it gives way (about 2.5 s at full power for a column, less for a wall) |
| `rip(point, toward) -> RigidBody3D` | pulls one chunk loose at that point and returns it, or null when that part is still sound (needs cracks, or a wall/glass/prop) |
| `has_part(shape) -> bool` | is the part behind this shape index (from a ray hit) still there? `part_info(shape) -> Dictionary` gives `role, stuff, hp01, carries, at` |

And for things with no collider in hand, the autoload **`Wreck`**:
```gdscript
Wreck.blast(at, radius, amount, push := 0.0, by := null)      # explosion: breaks parts, throws loose things, calls take_hit on robots and the exo in reach
Wreck.hit(at, dir, amount, radius := 0.0, kind := &"", by := null) -> bool   # one blow at a point, whatever is there
Wreck.crush(box, xform, amount, vel, but := null) -> int      # a big foot or a train: breaks everything inside a box (`but`: not this building)
Wreck.adopt(body, surface)                                    # any RigidBody3D: its blows are dealt out and heard like a loose piece's (`crashed(points, at, dir, other)` is called on it)
Wreck.rouse(debris)                                           # wakes a piece, also a big block that lies for good
await Wreck.settle()                                          # behind a loading picture: until nothing is left to do at the first hit (`prepare()` does it at once, for tests)
Wreck.strength_at(at) -> float                                # 0..1 how close the nearest support is to failing (for robots that look for cover)
Wreck.weakest_support(near, radius) -> Dictionary             # {at, body, above_kg}: a column worth hitting; robots can be baited to it, HUD can mark it
```

## 2. Loose things
Every loose piece is a `RigidBody3D`, class `Debris`, group `loose`, real mass (concrete is hollowed so an exo can play with it: a wall chunk is 150 to 400 kg, a whole floor bay 6 to 9 t), `get_meta("surface")` set.
- `Wreck.keep(body, true)` while you hold, tether or steer it: it is never cleaned up or put to sleep for good. `Wreck.keep(body, false)` when you let go.
- A fast or heavy loose thing hurts what it lands on by itself: I call `take_hit(h)` on the collider (or the nearest parent that has it) with `kind = &"debris"`, `amount` from its energy (a 300 kg chunk at 45 m/s about 140, a car at 30 m/s about 200, a floor bay from one storey about 500). **Gadgets: your Slam and this must not both count. I do it for every body in group `loose`; `body.set_meta("by", player)` when you throw it, and the Hit carries `by`.**
- Clean-up: 230, 330 or 420 loose pieces and 90, 160 or 240 awake ones by quality (`Wreck.quality`); more than that is dust at once, and the oldest small ones shrink away first. Big ones stay as cover and as ammunition.
- A heap falls asleep all together, street things and cars in it too. Blocks over 25 t that lie still are frozen (`settled`). What gets stuck under the street (lower than -0.9) turns to dust.

## 3. Signals on `Wreck`
`cracked(at, body, hp01)`, `broke(at, role, stuff, size, body)`, `strained(building, at, ratio)` (a support has too much on it: about 1 to 2 s before it goes), `giving_way(building, at, kg)` (a storey can hold no more: all above it goes 4 to 16 ticks from now), `let_go(building, at, kg)` (something starts to fall), `blasted(at, radius, amount, push, by)` (just before a blast does its work),
`landed(at, kg, speed)`, `building_down(building)`, `changed(aabb)` (the walkable world changed there: for path finding).
I call the effects thread's `Fx` cues for all of these myself, small chips (hand size and less) are theirs.

## 4. How a building falls
1. A part stands while `need` of the parts it is `on` stand (city's rule). Bay by bay.
2. On top of that every column carries weight. When its neighbours go it takes their load: over its limit it cracks and groans, and gives way 1 to 2 s later. So about a third of the columns of one storey on one side brings down the whole building, leaning to that side.
3. A big piece is made ready over some ticks while the building groans (`Fall`, `NewBlock`): until it goes, its parts are in their place and can be hit.
4. What lets go together falls together, as one body made of its parts. Where it lands, the lowest parts crush to chunks and dust, and the rest goes on or splits.

## 5. For the city thread: your format, plus this
1. **Material hook.** Pieces move and break inside the vertex shader (one draw call per kind of piece, however much is flying), so every material on a kit mesh has to be a ShaderMaterial whose shader has these two lines. `StandardMaterial3D` works too: I convert it (colour, textures, roughness, metal, emission, UV1 triplanar, transparency), so do what is easiest and tell me when something looks off.
   ```glsl
   #include "res://destruction/moving.gdshaderinc"
   void vertex() { MOVING_PIECE; /* then your own; `rest_pos` and `rest_normal` are varyings that stay glued to the piece */ }
   ```
   `piece_crack` (varying, 0 to 1) is how cracked the piece is; `piece_lit` (in `vertex()` only) is how much light its lamps still give: they flicker while a block is made ready to fall, and are out on everything that is cut or has come off.
2. **Mesh:** plain ArrayMesh, up to about 400 triangles for something used more than 50 times, one-step bevels. The cut faces are made by me from your `boxes`, so the boxes have to fill the solid part of the mesh (a wall with a window: 4 boxes round the hole; a round column: one box inside it).
3. **`cut`:** any count is fine, 0.9 to 1.6 m a chunk is best; steel, frames and trim `(1,1,1)`.
4. **`tag: StringName`** on a part (default `&""`) so I find special ones: crane `&"mast" &"jib" &"counterweight" &"hook_load"`, water tower `&"leg" &"tank"`, train `&"body"`.
5. **`marks: Dictionary`** on a plan (name to Vector3 in its own space): crane `slew` (middle of the turning ring), `cable_top`, `hook`; tower `tank_centre`; car `wheel_fl` and so on, `fuel`.
6. **Rail:** `CityPlans.rail() -> Curve3D` in world space (top of the rail), through the block and out past the field at both ends.
7. **Things that belong to a part** (a lamp, a sign's light, a steam puff): `plan.nodes: Array[Dictionary]` with `{part, node (a Callable that makes it), xf}`. It follows the part and goes out when the part breaks.
8. TRIM has no collision and goes with `on[0]`. A slab per bay, a wall per bay, as you have it.

## 6. Moving frames, walls made while playing
`Breakable.build(plan, parent, frame: Node3D = null) -> Breakable`. With a `frame` the building stands on that node instead of on the ground and moves with it (the Landlord's building).
`let_all_go(velocity, spin)` lets the whole of it go at once.
Not built: a free-standing breakable wall made while playing (`Breakable.wall`).

## 7. Big things (after the buildings stand)
- **Crane:** the load hangs on a real cable and swings; the jib turns when something pulls it; break the cable and the load drops; break the mast and it topples where it leans.
- **Water tower:** four legs; it tips to the side of the leg you take; the tank bursts where it lands (`Wreck.burst(at, dir)`: a wave that shoves everything and stuns robots for 3 s: `stun(seconds)` is called on them if they have it).
- **Cars:** loose from the start. Hard hits dent, 100 damage sets one on fire, it blows up 2.5 s later (radius 6 m, 180).
- **Train:** comes through about once a minute, 25 m/s, stops for nothing under 8 t; anything tethered to it goes along. A heavier block on the rails, or a missing piece of rail, throws it off, and it ploughs on as loose cars.

## 8. Keeping it fast
- Never `set_instance_*`, `get_instance_*`, `surface_get_arrays` or `get_image` in play: each waits until the graphics card has finished every picture. Whole buffers, once a picture (`tests/destruction/test_cost.gd` looks for it).
- Aim: no tick of a collapse with more than 6 ms of scripts on the cloud machine. Measured there on December 25, three runs of 600 ticks each: Halden 10 of 1,800 ticks over it (worst 8.6 ms), the Exchange 23 (worst 10.7 ms). One run says little: measure old and new by turns, three times. Work that can wait asks `Wreck.may()`; blows take turns, hardest first, 1.8 ms a tick; the look of torn edges 0.3 ms.
- Measure: `godot --headless --path . --fixed-fps 60 res://destruction/test/drop.tscn -- --house=halden --side=1 --rows=4 --secs=10 --top=4` (scripts and physics per tick; the yardstick line says whether two runs can be compared). Pictures of a fall: `destruction/test/show.tscn`; what a shot-up building costs the card: `ruin.tscn`; how pieces are cut: `cuts.tscn`.
