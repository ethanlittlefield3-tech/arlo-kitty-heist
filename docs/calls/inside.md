# The rooms: what stands in the five buildings, and what to call

About 5,250 pieces of furniture and fittings of 182 kinds in the tower, the Exchange, Halden Court, the garage and Lot 9. City owns the buildings themselves; everything here is `city/inside/`, put in by `City` by itself.

## For a robot, a gadget or an effect
A thing in a room is an `InsideThing` (a `RigidBody3D` on `LOOSE`, group `loose`): push, hit, hook, palm, puck, tether and spike work on it as on any loose thing, `Phys.mass`, `Phys.push` and `Hit.deal` too. What hangs on a wall or from a ceiling is frozen until it is pulled at or hit; then it falls.

- **It only has a body near the exo** (12.5 m, or in the way of what flies fast). Elsewhere a robot walks through a picture. To give a place bodies for a moment: `CityInside.me.hot(where, radius, seconds)`.
- Bodies come from a pool: a thing that broke leaves the tree and may be another chair half a second later. Ask `is_inside_tree()` before you use one you kept.
- Thrown at a robot (meta `by`, faster than 9 m/s) a stool costs it about 9 points, a full fridge about 38.
- To do away with one for good (the Paver's hopper): `t.inside.crumble(t, dir, power, by)`. One that is simply freed is noticed too.
- What hangs from a ceiling swings by itself, and lamps flicker, after a blast, a heavy fall, a step that shakes the picture (`Fx.shake`) and when the exo lands or rushes by (`sway.gd`; only drawn, at most 48 at once). For anything else that should set them going: `CityInside.me.jolt(where, reach, power)`.
- Some do something when they break (`acts.gd`): gas bottles, paint heaters and fuel burn or blow a moment later; server racks, chargers, arcade machines and fuse boxes shock whoever is near; coolers, tanks, aquariums and drums of soap make robots wet; a loudspeaker throws robots back and stuns them; a forklift weighs a ton and a half; an extinguisher flies about; a piano is heard.

## For whoever builds rooms
```gdscript
var q := InsideRooms.new(who, &"tower", 7)      # who = CityInside, a building of CityPlans, a seed
q.storey(3)                                     # from here on heights count from this floor
q.put(&"desk", x, z, turn, tint)                # stands on the floor; answers its number
q.on(desk, &"screen", 0.0, -0.2)                # on top of another thing
q.wall(&"tv_wall", x, y, z, turn); q.hang(&"pendant", x, z)
q.line(&"locker", x, z, 5, 1.2); q.heap(&"tyre", x, z, 6, 1.0); q.pod(x, z); q.lounge(x, z)
q.lamps(&"tube", x, z, 3, 7.0, 0.0, T.COOL)     # the same lamp in a row; its tint is the color of its light
```
Places are in the building's own space, y up from the floor. A new kind is one block in a `kit_*.gd`:
```gdscript
m = InsideMaker.new()
m.mat(&"wood", T.OAK).lump(Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.5))        # seen near and far, and solid
m.mat(&"plaster", T.WARM_LAMP, 3.0).box(Vector3(0, 0.9, 0), Vector3(0.2, 0.2, 0.2))   # glows: lights the room too
m.done(&"sideboard", &"wood", 40.0, 25.0, 9.0, {top = 0.8, bits = [[&"bit_board", _t(0, 0.4, 0)]]})    # weight, points, m/s that break it
```
`far(...)` are the plain boxes it is from afar, and its shadow: one to five are enough. A hanging thing comes down at a push of `cling` m/s (1.6 when nothing is said, a punching bag 45); less only swings it. A lamp whose bulb is small or turned (`lathe`) says itself how much light it throws: `m.shine(3.0, color, middle, size)`; a paper lantern is about 3, a chandelier 9. Write the line of a turned shape from below upwards, or it is inside out. Keep free: 3 m round every stair, door and well edge, a way 3 m wide through every room.

## How it is drawn
Nothing here is a node of its own. Near (34 m on your storey, 20 m in Halden Court, 22 m from outside, 9 m on the storeys above and below): one MultiMesh a kind. Farther (to 62 m): plain boxes, all in one call. Farther still: nothing. Small things on desks and the shadows (plain boxes, one call) only within 20 m. Rows are filled a few cells a tick. Limits are the constants at the top of `inside.gd`.

`-- --rooms=0` leaves the rooms empty, to see what they cost: about 0.3 ms a picture and 5 to 55 draw calls a view.

`tools/godot/godot --headless --path . res://tests/inside/cost.tscn` lists in two seconds what the rooms draw in 17 places: kinds, triangles, boxes, and which kinds cost most.

## Tests
`bash scripts/test.sh inside`: every thing stands on something, in nothing, and stays where it is; and the exo runs, hooks, throws and blasts its way through. `tests/inside/look.tscn` shows every kind in rows. `bash tests/exo/drive.sh ../../inside/live /tmp/out --part=office,jab` films a room being wrecked.
