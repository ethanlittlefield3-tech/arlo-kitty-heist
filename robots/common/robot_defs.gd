class_name RobotDefs
extends RefCounted
## Numbers every robot shares. Physics layers follow the project's list; change them here only.

const LAYER_WORLD := 1
const LAYER_DEBRIS := 2
const LAYER_ROBOT := 4
const LAYER_PLAYER := 8
const LAYER_SHOT := 16

const MASK_ROBOT := LAYER_WORLD | LAYER_DEBRIS | LAYER_ROBOT | LAYER_PLAYER
const MASK_DEBRIS := LAYER_WORLD | LAYER_DEBRIS | LAYER_ROBOT | LAYER_PLAYER
const MASK_SHOT := LAYER_WORLD | LAYER_DEBRIS | LAYER_ROBOT | LAYER_PLAYER

## N s of an impact that make one point of damage. A car (1,400 kg) at 20 m/s does 100.
const IMPULSE_PER_HP := 280.0
