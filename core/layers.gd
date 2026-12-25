class_name Layers
## Physics layers as bit values, for `collision_layer`, `collision_mask` and queries.

const WORLD := 1      ## 1: everything that stands still: ground, rail, buildings that still stand.
const LOOSE := 2      ## 2: loose rigid bodies: rubble, cars, crates, a cut crane hook.
const ROBOTS := 4     ## 3: bodies of robots.
const PLAYER := 8     ## 4: the exo.
const SHOTS := 16     ## 5: flying things with a body: rockets, bombs.
const ZONES := 32     ## 6: trigger areas.
const WEAK := 64      ## 7: areas on a robot that count as weak spots (for queries only).
const FIELD := 128    ## 8: the force field round the block.
const SCRAPS := 256   ## 9: small bits for the look. They touch only the world.

## What a body bumps into.
const PLAYER_MASK := WORLD | LOOSE | ROBOTS | FIELD
const ROBOT_MASK := WORLD | LOOSE | ROBOTS | PLAYER | FIELD
const LOOSE_MASK := WORLD | LOOSE | ROBOTS | PLAYER | FIELD
const SHOT_MASK := WORLD | LOOSE | ROBOTS | PLAYER | FIELD

## What the player can aim at, hook, tag or strike.
const AIM := WORLD | LOOSE | ROBOTS | SHOTS | WEAK
## What blocks sight.
const SIGHT := WORLD | LOOSE
