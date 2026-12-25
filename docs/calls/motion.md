# How things move: `motion/`, the pilot's arms, the eye (motion thread)

## Every robot: `robot.motion` (class `RobotMotion`)
The robot's own code says what it does; this lays on top how heavy it is while it does it. It shifts the `goal` of the parts and the look of the core after `_pose`, never the core's place or speed, so it changes no rule. Every robot has one and gets this without doing anything:

- The body leans and stays behind when it starts, stops and turns, breathes while it stands, dips when a foot comes down.
- What hangs on it (arms, head, mast, barrels) swings after it. A struck part gives way, what holds it a little less, the rest rattles.
- Lamps, chains, hoses and straps swing: any mesh on a part named `swing_...`, with its origin where it hangs and hanging down from there.
- Thrown out of step (`Robot.open_up`) it is seen to stand open for as long as that lasts: it rears back and reels with its limbs out, its armour springs off the body and rattles, its own lights flare in beats. In the last quarter of a second all of it shuts, with a clap. A heavy blow through the opening throws it back. A stunned one hangs its head instead, with its armour off too. This also plays the cues `robot_open` (once, and as a loop for as long as it lasts) and `robot_open_hit`, so nobody else has to. The mark for the player's eye is `controls/open_mark.gd`.
- Stunned it sags and its head sinks. Swung on the grapple or thrown it hangs like a rag, its legs let go of the ground.
- Dead it falls first and comes apart then (`RobotFall`): on legs the knees fold, it tips over the way it was hit and crushes what it lands on; one on tracks or wheels is thrown up by what bursts inside it and comes down on its belly; in the air it spins out, or drops like a stone when nothing holds it up any more (`spins = false`). The heavy middle of it hits like a stone, what hung on it flies. What a robot held up when it died sinks from there. `dead` and `died` are at once, nobody waits for it. A robot with its own `_die` is left alone; it can still ask for this with `motion.go_down(hit)`.

Parts whose id has `leg`, `thigh`, `shin`, `foot`, `track`, `wheel`, `hip`, `knee`, `toe` or `ankle` in it are taken for what it stands on and stay exactly where `_pose` puts them. An id with `head` or `eye` on the core is what `look` turns.

| Call | What it does |
| --- | --- |
| `flinch(at, dir, power)` | A blow for the eye only. Every hit does this by itself |
| `kick(id, metres, radians)` | One part jumps and comes back (world axes): recoil, a slap. `&"core"` is the body |
| `heave(at, dir, power)` | It throws its weight that way. `react.heaved` does this by itself |
| `bump(speed, side)` | It comes down on something, m/s. A heavy step is 0.6 |
| `strain(place, power)`, `shiver(power)`, `sag(amount)`, `look(place, weight)` | Every tick for as long as it lasts, 0 to 1. They ease in and out |
| `limp(on)` | Hangs like a rag |
| `body` | How the body is shifted in this tick, in its own space: a leg worked out by the robot starts at `core.goal * motion.body * hip` |
| `carry`, `carry_turn` | Where the legs carry the body to (metres, radians). `Gait` writes it |
| `legs` | A Callable that works out the legs without a step. Set it and the feet stay down while a dead robot folds. `Gait` sets it |

**A kind of its own**: `motion/kinds/<class name in snake_case>.gd` extends `RobotMotion` and fills in `_setup()`: numbers for the body (`lean`, `slack`, `idle`, `gives`, `body_hz`, `body_damp`, `falls`, `moves_body`) and for each part, `joint(&"arm_r")`: `still`, `gives`, `swings`, `most`, `gaze`, `hangs`, `hinge` (a flap or a fork turns about this and nothing else), `tune(hz, damping)`. Nothing in the robot's own file changes. A kind without a file takes that of the class it extends. How it stands open: `springs` (metres its armour comes off, times its size), `reels` (1 is a robot on two legs, 0 stands still), and in `_more` the numbers `open` and `_wild` (0 to 1; little when it is only stunned) for what else should come loose, as the Paver's flaps do. Two more places to fill in: `_more(dt)` every tick while it lives (there it may set `joint(id).aims`, the radians a part should be turned by: it gets there on its spring), and `dying(dt)` every tick while it falls dead: its own code stands still then, so rotors run down, arms flail and wings fold there.

What the core is drawn with hangs on a node called `Look` on the core, which is what leans and dips. A robot's own code goes on moving its pieces as before; look a piece up with `find_child`, not by its path from the core.

The Hornet, the Magpie, the Balloonist, the Paver, the Hive Truck and the Bulwark have a file there. They read what the robot does from the robot itself. The Bulwark's shield is a weight on a spring of its own there (`_firm()`: how hard its arms hold it in each act), and its lower edge stays over the street, because a shield that is pushed into the street turns the whole robot round.

## Tracks and wheels: `motion/kinds/vehicle.gd` (class `VehicleMotion`)
Such a machine stands on real springs, so its own code asks here how it holds itself on them and lets them carry it there. Everything that extends `Vehicle` gets this one, or its own that extends it (`paver.gd`).

| Call | What it does |
| --- | --- |
| `stance(dt)` | Once a tick, in `_move`: radians its nose is up, metres it stands higher, radians its right side is up. By itself it squats when it pulls away, dives when it brakes, leans out of a bend, rides over the unevenness of the street and sits down when it is stunned |
| `poise(nose, high, right, hz)` | Every tick for as long as it lasts: it holds itself like that. Rears up before a slam (`0.17`), puts its head down before a charge (`-0.075`) |
| `rev(power)` | Every tick for as long as it lasts: the engine works hard, everything on it rattles and thin pipes whip. How fast it goes counts by itself |

## Legs: `Gait`
```gdscript
gait = Gait.new(self)                                   # in _ready_robot
gait.add(&"thigh_l", &"shin_l", &"foot_l", home, pair, Vector3.FORWARD, sole)
gait.walk(dt)                                           # in _pose, last
gait.height()                                           # the ground under its feet, for _move
```
Feet that stand do not slide, two pairs are never in the air together, thigh and shin follow. `stepped(foot, at, power)` is for the sound and what the foot does to the street. Two, four or six legs. Limbs hang down their own -Y. `tests/motion/strider.gd` is a whole robot made that way.

## The Landlord: `motion/kinds/landlord.gd` (class `LandlordMotion`)
Somebody stands on that one, so its own code moves the deck and asks here how: `ride(dt)` once a tick, then the core goes to `high` and `tip`, and the house to `sway`. `poise(hz, damping, lift)` says how it carries itself, `plunge(speeding)` lets its front fall, `trod(leg, power)`, `lurch(way, power)`, `buckle(at)`, `rise()` and `recoil(tube)` are what happens to it. With somebody aboard every knock is less than half as hard.

## The pilot's arms: `exo.arms` (class `ExoArms`)
| Call | What it does |
| --- | --- |
| `lead_l(hand, weight, grip, in_view, elbow)` | Holds the left hand somewhere, every frame or tick: middle of the palm, -Z the fingers, +Y the back of the hand. `in_view` false: a place in the world, exact. True: the camera's space, with sway on top. Eases home in 0.15 s when the calls stop |
| `lead_r(tip, weight, grip, in_view, elbow)` | The same for the right arm: the tip of the pile at rest, -Z along it |
| `strike(reach, hard)` | The pile shoots out and comes back, only the picture of it |
| `exo.hand_l`, `exo.palm_l`, `exo.hand_r` | Follow what is drawn: left wrist (the launcher's mouth while the hook is out), left palm, tip of the pile |

`exo.pose_l(name)` once, in the tick something leaves the left hand: `&"tether"` is shot over the fist with a kick, `&"puck"` goes out flat from the chest (pressed again: `&"stay"` shuts the hand round it from afar, `&"flip"` turns the fist over and opens it; for `&"puck"` the arm finds out by itself which it is), `&"resonator"` is thrown overhand, `&"throw"` and any other name is the palm's throw across. `&"palm"` holds the hand open for as long as it is set.

The punch rhythm is read from the pile (`pile.combo`, `beat_in`, `timed`): the second jab comes from the other side, then the arm winds up high while the beat runs and the lamps count one, two, three; the timed third comes over the top. After a blow into an opening (`Hit.in_opening`) the pile stays buried for a tenth of a second and tears itself out, and the eye goes in after it (`eye.smash(power)`). Mashed or late, the third is a slap and the arm droops.

By themselves the arms also: snap the hammer back and light all three lamps while a caught blow is loaded (`pile.gift`), shudder when a dash is asked for and none is left (`thrust_refused`), draw in at a wall, drop and spark now and then when the hull is under 45 %, and do something with their hands after about eight quiet seconds. Any move ends that.

## The eye: `exo.eye` (class `ExoCamera`)
`push(metres a second, radians a second)`, `knock(dir, power)`, `land(speed)`, `burst`, `mantle` throw the head about; the aim (`yaw`, `pitch`, `eye_now()`, `forward()`) never moves with it. `steer(dir, weight)` turns the view softly toward a direction while it is called, 2 radians a second at most, and the player's own hand wins. All of it shrinks with the setting `shake`; at 0 the eye holds still.

## Looking at it
```bash
bash tests/motion/film.sh jab jab.png --from=0 --every=2 --count=12               # from inside the suit, tests/motion/takes.gd
bash tests/motion/film.sh third third.png --from=0 --every=3 --count=16           # two quick, then the timed third; also: mash, through (a ram into an opening)
bash tests/motion/film.sh --bot open open.png --kind=paver --every=8 --count=8 --secs=1.4 --ram=0.8   # it stands open, and is hit through it after 0.8 s
bash tests/motion/film.sh --bot guard guard.png --kind=bulwark --every=12 --count=8 --exo=0,0,-30             # also: come (it walks up to you), trip
bash tests/motion/film.sh --bot die die.png --kind=bulwark --every=9 --count=12   # a robot from outside, tests/motion/bot_takes.gd
bash tests/motion/film.sh --bot act aim.png --kind=hornet --act=1 --at=0,12,-22 --exo=0,0,0 --cam=7,1.2,-6 --every=8 --count=8   # it does one of its own things
```
