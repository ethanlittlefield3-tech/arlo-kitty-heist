# Controls: eight buttons, two hands, no modes

Files: `core/controls.gd` (the buttons), `core/hands.gd` (who gets a press), `controls/` (sticks, rumble, the mark in the middle, the buttons as drawings). Checks: `tests/controls/`.

## The rule
What you look at and what you hold decide what a press does. Never a second button, never a mode. A new move needs a new *offer*, not a new button.

| Action | Mouse and keys | Controller | A press does |
| --- | --- | --- | --- |
| `pile` | left button | RT | right hand: ends a robot that is done for, else throws what the hook or the left hand holds, else hits. Held: a ram, or winds the hook up |
| `guard` | F, side button, Ctrl, C | RB | left hand: tears off what can come off, else the plate goes up and the palm opens. Let go: it all flies back |
| `grapple` | right button | LT | held: a sound wall pulls you to it, what is loose or cracked comes to you |
| `jump` | Space | A | twice in the air |
| `thrust` ("Dash") | Shift | LB | one dash, one of three, however long it is held. None left: nothing but a sign |
| `tether`, `puck`, `resonator` | Q, E, R | X, Y, B | the three gadgets, a press each |

`Controls.MANUAL` is the whole manual in eight lines; use the same words everywhere.

## Reading a press
Moves read nothing themselves. The exo fills `exo.raw` (what is pressed), `Hands` gives each press to one job and leaves in `exo.inp` only what belongs to the plate and the pile.

| Ask | Answer |
| --- | --- |
| `exo.hands.left`, `.right` | the job of each hand now: `Hands.TEAR`, `GUARD`, `THROW`, `FINISH`, `HIT` or `&""` |
| `exo.hands.guard`, `.wind` | the plate is up and the palm open; what hangs on the hook is wound up |
| `exo.hands.full()`, `on_hook()`, `in_hand()` | is there something to throw |
| signal `exo.hands.took(hand, job)` | the moment a press gets its job |

Everything else asks `Controls.down(action)` and `Controls.tapped(action)`, never `Input`. The difference: a press made in a menu is not the game's until it was let go, so the A that picks "Go on" is no jump and the click no blow. What was held since before the menu opened goes on. Something that takes a press for itself (a scene that is skipped) says `Controls.take(event)`. In a menu A picks and B goes back (`ui_accept` has A from `Controls`; the engine's own has only keys).

A press belongs to its job until it is let go. A press up to 0.25 s early, or while the hand is busy, still counts.

A full left hand keeps what it has: a car just caught stays in it when a door passes the crosshair. Only scraps under 400 kg fall for the arm of a robot that reels, and they fall, they are not thrown.

The guard alone wins no fight: what a robot holds on to, and a flying one over 150 kg, comes into the hand only while that robot stands open. What it shoots, throws or drops can always be caught.

The guard stops what comes from where you look. What comes up out of the street or down on the head has no side of its own: there it counts who dealt it (`Hit.by`), so looking at him is enough. A blow that shall be blocked needs its `by`.

A throw goes to what is under the crosshair (`GadgetKit.throw_at`), whatever the thing leans on. What hangs behind the wall you look at flies on, away from you.

**A hole to throw things into** (`controls/drop_in.gd`): a robot that has one answers `mouth(on, thing) -> {at, wide}`: where it has to come down (in the world), and how many metres round that the eye may be; `{}` while it is shut, when `on` (the part under the crosshair) is rather meant itself, or when `thing` does not fit in. The mark, the arc of the throw and the little steering on its way follow from that, off the hook, out of the hand and out of the fist. The Paver's throat is the pattern (`robots/ground/paver.gd`).

**A new move for a hand**: answer `offer(hand)` as `robots/finish/hands.gd` does: `{what, body, at, name}` or `{}`; then `go(offer)` gets the press and `busy()` says how long both hands are taken.

## What the player sees
`exo.hands.mark` says what a press would do right now; `AimMark` draws it as a shape in the middle of the screen.

| Sign | Means |
| --- | --- |
| ring | the hook gets you there |
| four corners round a thing | it comes to you (hook), or into your hand (guard) |
| solid wedge, right | a blow reaches. Orange: a blow you just caught makes the next one a full ram |
| hollow wedge | a robot that only a ram gets to |
| arrow | something hangs on the hook or is in the hand: it will fly |
| arrow falling into a bowl | what you hold goes down the open mouth you look at: one click, it sails over the edge and drops in |
| four wedges round the point | a robot at its end: finish it |
| claw on a part | it can be torn off |
| four thick orange arcs | a robot stands open (INTERFACES, "Openings"). Big, round the point: a ram gets there, now, with everything. Small, on the robot or at the rim where it is: it is open, get there |
| the wedge draws back and shoots in | two punches landed: the third counts as heavy while wedge and point are orange (`exo.pile.beat_in`, `beat_left`) |
| three flames under the point | the dashes that are left: for a second after each dash. Shaking, all out: a press asked for one and there is none |

The arcs (`OpenMark`) close in by 46 pixels a second, always, and touch the ring of the pile when the time is up. So their size says how long there is: a quarter of a second to see it, one second for a full ram and a third for the leap to it need the arcs 135 pixels out. A robot that lies there keeps them wide until it gets up. Whoever makes openings only calls `Robot.open_up(seconds, why)`; everything here follows from the signals.

Left hand left, right hand right, inside 34 pixels (at 1080 lines). The button stands beside its sign until it was used three times (`user://hands.cfg`).

- `add_child(AimMark.new())`: that is all a display has to do. `quiet = true` while a prompt is up. `forget()` shows every button again.
- `KeyIcon.make(action, how, height)`: a button as a drawing, for the device in hand; `how` is `STILL`, `TAP`, `HOLD`, `LET_GO`, or `KeyIcon.usual(action)`. `KeyIcon.paint(canvas, at, height, action, how, seconds, alpha)` draws it inside your own `_draw`. `KeyIcon.for_words(action, text)` picks `how` from the words beside it.

## Words
A prompt: 6 words at most, 3 are better, no "press" and no "hold" (the drawing shows that). A robot's tip: one line of 8 words. `tests/controls/test_words.gd` reads the game's own files and says which line is too long.

## A controller
- `PadFeel.move()` and `Controls.look(exo, dt)`: round dead zones, fine in the middle, fast at the rim. Over a robot, a loose thing or an edge the turn slows, and while the player steers it goes along with a share of the target's own movement. It never turns by itself.
- `Controls.rumble.knock(heavy, light, seconds)`, `.hum(what, heavy, light)`. Blows, landings, catches, throws, dashes and being hurt do it already.
- Settings, read live: `pad_speed`, `invert_y`, `aim_help` (0 to 1), `rumble` (0 to 1), `plate_hold` (off: press once for the guard, once more to let go).

## Trying it
- `HandsCase` (tests/controls/hands_case.gd) presses the real buttons in an empty yard: `press`, `down`, `up`, `aim_at`.
- `bash tests/exo/drive.sh ../../controls/city_course /tmp/out --from=warmup_1 [--dry]` plays them in the real city, with pictures or without.
- `../../controls/dash_course` shows the three flames.
- `bash scripts/shot.sh res://tests/controls/mark_look.tscn out.png --state=hit --play=1.6` shows one sign (go, bring, hit, ram, throw, tear, finish, take, open, open_late, open_far, open_side).
- `../../controls/robot_course --who=paver --part=open`: does a person's hand land the heavy blow inside an opening, from 5, 9 and 13 m.
