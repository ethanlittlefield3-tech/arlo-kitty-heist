# Big things: crane, water tower, cars, train (`destruction/big/`)

Groups: `crane`, `water_tower`, `car`, `train`; every body made of steel parts is in `big`. All of them
take a `Hit`, are `loose` once they are off their feet, and can be grappled, thrown and pulled
like any loose thing. Whoever did it stays on them as the meta `by`, so a crane that falls on a
robot counts for the player.

## Placing (the city does this)
`BigThings.make(plan, parent)` for the ids in `BigThings.MINE`, `BigThings.cars(places, parent)`, `BigThings.train(line, parent)`.

## Playing with them
| Thing | What works on it | Call | Tells you |
| --- | --- | --- | --- |
| `BigCar` | any hit dents it; at 0 it burns, then goes up (6 m); a flood puts it out | `douse()` | `state`: FINE, BURNING, BURNT |
| `BigCrane` | the rope or hook lets the load go; pulling the arm turns it; the mast (3 spikes), the head or the counterweight brings it down, away from the blow and towards the arm | `drop()` | `toppled(toward)`, `dropped(body)` |
| `BigTower` | lose a leg and it tips to that side; the tank bursts on landing | `leak(at)` | `tipped(toward)`, `burst` |
| `BigTrain` | every minute; stops for nothing under 8 t; a gap in the line or 8 t on it throws it off | `call_now()`, `auto`, `whole()` | `coming`, `derailed(at)`, `hit_something(what)` |
| `Flood` | the wave out of the tank: shoves, stuns 3 s, puts out fires, walls stop it | `Flood.start(at, dir, power, by)` | |

## Tearing parts off a car
- `car.rip_spots() -> [{id, at, out, kg}]`, in the car's own space: `door_l`, `door_r`, `hood`, `wheel_0`..`wheel_3`,
  the pickup's `tailgate`, the truck's `rollerdoor`, the bus's `busdoor_front` and `busdoor_middle`, as far as
  it has them and they are still on. Empty while it burns.
- `car.rip_off(id, by) -> RigidBody3D`: the loose piece, exactly where it was, with the car's dents, colour and scorch.
  Meta `rip_way`: `cardoor` (all doors and the tailgate), `hood` or `wheel`. Null when it is gone already. Under 1 ms: the mesh is cut
  on another thread, so the piece has its body, weight and boxes at once and its look (`_whole.mesh`) a picture or two later.
  `car.settle()` waits for it (tests).

## Dust, scraping, windows
- `car.dust(0..1)`: a coat of grey dust that settles on it. Cars do it by themselves when something of 3 t or more lands near (`Wreck.landed`).
- Whatever steel of ours slides over the street faster than 5 m/s has the loop `skid`, three at once at most. Nothing to call.
- `BigShape.car_mesh(arrays)` makes a mesh whose windows are see-through; `BigShape.inside` marks what is behind them, which is never cut with the skin.

## A car under a roller
- `car.flatten(from, way, by)`: `from` the middle of the roller, `way` where it drives. Pressed flat from that end within
  0.3 s, wheels out to the sides, no fire. What stays is the same `BigCar` with one box 0.34 m high: hook it, tie it,
  catch it, throw it. Calling it again does nothing. A car that burns already is left to its bang.

## Bodies made of parts (`BigBody`, `BigPart`)
- `take_hit(hit)`, `shake(at, power, delta)`, `rip(at, toward)`, `push(impulse, at)`, `velocity_at(at)`.
- `part_near(at)`, `part_info(shape)`: what is there and how much it can still take.
- They do their own crashes, both ways (meta `own_crash`): never `Wreck.adopt` one, or a landing counts twice.
- Small steel cleans itself up when it lies still, out of sight or far off. `Wreck.keep(body, true)` stops that.

## Looking at them
`scripts/shot.sh res://destruction/big/show_city.tscn out.png --do=crane|load|tower|train|wreck --play=4 --at=.. --look=..`
(`--from=400` starts the train that far along). `show_cars.tscn` and `show_block.tscn` show them without the city.
`-- --crashes` prints every crash with its points.

Everything here is drawn by code; nothing is from elsewhere.

## Speed

`tests/big/measure.tscn` lets cars, crane, tower and train go in the real city and prints the slowest
ticks (`--do=cars|pile|hits|crane|tower|wreck`; the line on top of `measure.gd` says how to start it).
"meshes read back" must be 0: a mesh that comes back from the graphics card in play stops the picture.
Ask for a mesh's points through `MeshCut.arrays(mesh)`, and once while the game loads.
A dent is seen a picture or more after the blow: one car a picture gets a new mesh.
Every shape drawn with `BigShape` carries two simpler lists of triangles on the same points, which the
engine takes by itself from about 40 m and 90 m (`MeshCut.ROUGH`). A torn or dented car has only the full one.
