# Air robots: Kites, Balloonist, Magpie, Hornet

The player has no guns: piledriver and rail spike, Rebound Plate, grapple (also as a wrecking ball), tether, gravity puck, resonator, magnet palm, and the city.
So every flyer is a real physical thing: rigid bodies with true masses, moved only by forces with a limited budget. Nothing is scripted to fall: pull harder than it can fly and it comes down.

## Rules for all four
- Look: clean chunky shapes, dark hull, `MARK` (off-white) used sparingly as each one's own pattern, worn edges. **Cyan glow (#6FF3FF) only on weak spots. Red only on danger** (laser, landing rings, hot cable, rocket flame).
- Fair: every attack has a wind-up you can see and hear for at least 0.7 s, and a moment after it when the robot is open. At most two flyers attack at once (`Flyer.may_attack`).
- Heavy and fast things hurt what they hit, whoever threw them. Robots' shots, bombs and wrecks hurt other robots.
- Dead robots do not vanish: the wreck falls, burns, breaks up and becomes loose rubble to throw.
- Nose is -Z in Godot (+Y in Blender). 1 unit = 1 m. Exo: 2.4 m tall, 450 kg, runs 9.5 m/s, swings up to 35.
- Speed budget: under 25,000 triangles a robot (kite 6,000), one material each, one mesh for each moving piece, no script work in `_process` that `_physics_process` can do at 60 Hz, at most 3 rays a tick for each robot.

## Hornet: a big quadcopter with a turret
**Look.** 6.4 m across, 700 kg. Wasp body: armoured nose with a dark sensor slit, thick chest, striped battery abdomen, four short legs tucked under. Four arms in an X to ducted rotors (ring 1.15 m radius); the motor caps glow. Under the chest a turret: yaw ring, cradle, two long barrels, drum. On the back a battery hatch, shut; it opens and glows when the gun has to cool.
**Flight.** Four rotors, each pushing at its own place. Tilts to move. One rotor gone: it spins and limps. Two gone: it falls.
**Fight.** Circles 20 to 28 m out and 9 to 16 m up, uses buildings as cover. Aim: red laser and rising whine 0.9 s. Burst: 6 slugs. Then it cools for 2.5 s with the hatch open. Every third attack two slow homing rockets instead (catchable). Cannot fire upwards: get above it. Dodges a thrown thing it can see, but not while it fires or cools.
**Ways to win.** Rubble or a spike into a rotor; hook it while it stands open and swing it into a wall (in step it carries you off instead); tether an arm to something heavy; send its slugs and rockets back; ride it and spike the hatch; puck; drop something on it; make it shoot its friends.

## Kites: seven on one cable
**Look.** Manta-like, 2.4 m span, 1.9 m long, 80 kg, thick middle with a glowing core seen from above and below, two flaps, a cable reel in the tail and a ring in the nose. The leader is 1.35 times as big (120 kg) with a crest. Chain of seven, 6 m of cable between each.
**Flight.** The leader finds the way, the others fly its trail like a dragon kite. Each lifts 2.4 times its own weight, so four dead ones pull the rest down.
**Fight.** *Ring*: circle the player, the cable glows red, the ring tightens at chest height; jump out, go under, or block it. *Trawl*: a line across the street sweeps through at 18 m/s; over or under. *Dart*: the tail kite dives like a spear and sticks in the ground or wall for 2.6 s; the whole chain hangs on it.
**Ways to win.** Hook one and swing the lot into a wall; tether one to the train; puck them into a tangle (cables short out); spike the stuck one to the ground; block the hot cable and the jolt goes back down the line; throw anything at one (a dead kite is dead weight, and its spark hurts its neighbours).

## Balloonist: bombs under a gas bag
**Look.** Bag 9.5 m long, 6 m thick, dark cloth gores between steel hoops, straps, patches; three glowing valves (top, two at the back). Under it a hunched one-eyed cab with two long arms and a rack of four bombs, each on a glowing clamp. Two small fans.
**Flight.** Floats: gas carries the weight, a burner trims it slowly. Cut the bombs and it shoots up; hang on it and it sinks.
**Fight.** Comes over the player (10 m/s from afar, 6 near), hangs 16 to 20 m up, shows a red ring where the bomb will land, lets go. If the player is level or higher it lobs one. Builds a new bomb every 5 s. No single accident ends it: down in the street it patches its bag and goes up again, until less than half of its hull is left.
**Ways to win.** Set off a bomb on its rack; punch holes (each one is a jet that pushes the bag about and lets it down); pull all bombs off so it rises into the force field and falls down; catch a bomb and throw it back; pull it down; tether it to the train; or leave it up and use its bombs on the others.

## Magpie: steals rubble and drops it on you
**Look.** Bird, 7 m wings, 4.2 m long with the long tail, 250 kg. Black with off-white wing panels and belly like a real magpie, pickaxe beak, one eye, two big three-toed claws. Glowing shoulder joints; a glowing cell in the chest that shows when the claws are full.
**Flight.** Flaps, glides, banks. Lifts up to 1,500 kg, slower the heavier it is.
**Fight.** Perches and looks about; picks loose rubble (likes shiny things best: bombs, pucks, resonators); swoops, grabs, climbs over the player, red ring, drops it where the player will be. After each drop, and with nothing to steal, it dives at the player twice with its claws; then it rests on a perch.
**Ways to win.** Tether its cargo to something heavy (it is greedy and will not let go: it is torn out of the sky); let it steal a bomb; crack a wing, then take it off: it comes down and hops; hook it while it is out of step and swing it; catch what it drops and throw it back; reel up to it and spike it.
