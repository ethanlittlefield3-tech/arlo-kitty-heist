# The rooms: what stands in the five buildings, and what to call

About 4,600 pieces of furniture and fittings of 142 kinds in the tower, the Exchange, Halden Court, the garage and Lot 9. City owns the buildings themselves; everything here is `city/inside/`, put in by `City` by itself.

## For a robot, a gadget or an effect
A thing in a room is an `InsideThing` (a `RigidBody3D` on `LOOSE`, group `loose`): push, hit, hook, palm, puck, tether and spike work on it as on any loose thing, `Phys.mass`, `Phys.push` and `Hit.deal` too. What hangs on a wall or from a ceiling is frozen until it is pulled at or hit; then it falls.

- **It only has a body near the exo** (12.5 m, or in the way of what flies fast). Elsewhere a robot walks through a picture. To give a place bodies for a moment: `CityInside.me.hot(where, radius, seconds)`.
- Bodies come from a pool: a thing that broke leaves the tree and may be another chair half a second later. Ask `is_inside_tree()` before you use one you kept.
- Thrown at a robot (meta `by`, faster than 9 m/s) a stool costs it about 9 points, a full fridge about 38.
- Some do something when they break (`acts.gd`): gas bottles, paint heaters and fuel burn or blow a moment later; server racks and chargers shock whoever is near; coolers, tanks and aquariums make robots wet; an extinguisher flies about; a piano is heard.

## For whoever builds rooms
```gdscript
var q := InsideRooms.new(who, &"tower", 7)      # who = CityInside, a building of CityPlans, a seed
q.storey(3)                                     # from here on heights count from this floor
q.put(&"desk", x, z, turn, tint)                # stands on the floor; answers its number
q.on(desk, &"screen", 0.0, -0.2)                # on top of another thing
q.wall(&"tv_wall", x, y, z, turn); q.hang(&"pendant", x, z)
q.line(&"locker", x, z, 5, 1.2); q.heap(&"tyre", x, z, 6, 1.0); q.pod(x, z); q.lounge(x, z)
```
Places are in the building's own space, y up from the floor. A new kind is one block in a `kit_*.gd`:
```gdscript
m = InsideMaker.new()
m.mat(&"wood", T.OAK).lump(Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.5))        # seen near and far, and solid
m.mat(&"plaster", T.WARM_LAMP, 3.0).box(Vector3(0, 0.9, 0), Vector3(0.2, 0.2, 0.2))   # glows: lights the room too
m.done(&"sideboard", &"wood", 40.0, 25.0, 9.0, {top = 0.8, bits = [[&"bit_board", _t(0, 0.4, 0)]]})    # weight, points, m/s that break it
```
`far(...)` are the plain boxes it is from afar, and its shadow: one to five are enough. Keep free: 3 m round every stair, door and well edge, a way 3 m wide through every room.

## How it is drawn
Nothing here is a node of its own. Near (24 m, or 15 m in another house): one MultiMesh a kind. Farther (to 62 m): plain boxes, all in one call. Farther still: nothing. Shadows: plain boxes in one call. Rows are filled a few cells a tick. Limits are the constants at the top of `inside.gd`.

`-- --rooms=0` leaves the rooms empty, to see what they cost: about 0.3 ms a picture and 5 to 55 draw calls a view.

## Tests
`bash scripts/test.sh inside`: every thing stands on something, in nothing, and stays where it is; and the exo runs, hooks, throws and blasts its way through. `tests/inside/look.tscn` shows every kind in rows. `bash tests/exo/drive.sh ../../inside/live /tmp/out --part=office,jab` films a room being wrecked.
