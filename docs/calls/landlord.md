# The Landlord

Folder `robots/landlord/`, `Game.spawn(&"landlord", at)`, class `Landlord extends Robot`. A deck 11 m up on four legs, a tenement on four glowing supports over it, the heart under the house. 27 m tall, its feet stand 11 x 14 m apart, its deck passes over the railway (10.2 m).

## How it is beaten
| Way | What happens |
| --- | --- |
| **Its supports** | Each slides out by any hard pull or blow and stays where it got to (three notches): grapple 2.4 to 3.5 s, a full ram about half, a driven spike nearly all, tether to a wall while it walks off, Resonator. Out, it is a loose steel column of 1.4 t to swing. For 7 s after that it braces the others (a pull does a fifth, a blow about a third) and its heart is open. Two out: its heart stays open and it gets wild. Three out: it strains, and the house comes down in 8 s, or at once when the last one is pulled. Meta `way` = `supports` |
| **Its legs** | A tight tether across its path, or from one leg to another, brings it to its knees for 7.5 s (then 14 s without). A knee breaks at 420 points: it limps; two broken and it lies down for good |
| **Its heart** | 1.8 times the points while open: when it kneels, throws shells, staggers, or has lost two supports |
| **Heavy things** | Crush, blast and rebound get 55% through its plates, small tools 25%, a spike 80% (40% in the deck or the frame under the house). One of 150 points staggers it |
| **Its own shells** | `catchable`; thrown back 190 points. The two chimneys break at 170 points |

## What it does
Walks at the player through the streets (it hears the goods train and gets off the line; held there it loses nearly half its hull to one train) (`LandlordPath`: a cost map of the block, brought up to date by `Wreck.changed`), and to and fro when the player is on its back. `STOMP` one foot at the player; `SLAM` a wave 36 m through the street, jump over it; `KICK` boots a parked car at the player (`by` on the car is the Landlord); `VOLLEY` 4 to 6 shells with a ring where each lands (a second ring closes in as it comes down); `SHAKE` after 7 s aboard: who is not on the grapple is thrown; `CALL` crawlers out of its door when wild.

## For others
- `act_name()`, signals `acted(what)`, `support_out(which, left)`; `supports_left()`, `legs_left()`, `heart_open` (0 to 1), `has_aboard(node)`.
- It breaks what it steps on with `Wreck.crush(box, xform, amount, velocity)`; loose things do not push it (its parts collide only with robots, everything else collides with them), cables and hits do.
- `tests/landlord/film.tscn` takes several pictures in one run: `-- --out=/tmp/x --do=slam|stomp|volley|shake|kneel|strain|die --times=1,2 --at=x,y,z --look=x,y,z`.

## Newer calls
- `hold_still(seconds)`: it stops what it does and stays quiet, no cooldown (finishing moves, scenes). `can_finish(who) -> bool`: its heart may be torn out by hand.
- `supports[i].yank(who)`: that support comes out on the next tick, and counts as `who`'s.
- `down` (signal): it lies in the street, the end of the fall.
- `house: LandlordHouse`: `live` is the `Breakable` on its back (plan in `landlord_tenement.gd`), which stands on the part `tray`; it follows the tray by itself, also while the robot's own processing is off. `placed()` builds it and is called by the robot once its parts stand; `jolt(power)`, `corner_out(i)`, `let_go(velocity, lean)`.
- Loose bits that only hang there: meshes named `swing_lamp`, `swing_chain`, `swing_hose` under the deck, each with its origin where it hangs.
- Somebody on a roof beside it: the mortars at once, and after 5 s it walks through the house they stand on.

`Wreck.crush(box, xform, amount, vel, but)` leaves the house `but` alone: a robot with a house on its back passes its own.

## How hard it is (tests/play, the bot that does not dodge, 8 fights each)
**When it stands open** (docs/INTERFACES.md, "Openings"; `tests/landlord/test_openings.gd` holds the rules). One heavy blow for each: while its heart is open (`heart`, a new one each time it opens), on its knees (`down`), its blow caught at the last moment (`guard`, 2.5 s, it is big and the way to it is long), a foot at the end of a cable (`tied`, 2.2 s, once in 9 s), a shell of its own sent back (`shell`), a heavy thing thrown at it or a support gone (`stun`), a round of timed punches (`stagger`, once in 8 s). Its weak spots blink as long as it lasts. In an opening a full ram moves a support three times as far as otherwise; quick punches hardly move one.

A bot that aims well and punches in rhythm wins with fists, spikes and the hook alone in 45 to 109 s (8 fights, half of them within 91 s), with gadgets in 58 to 99 s (3 fights). Its blows out of the 100 points: a slam 42 near it, an aimed foot 38, a shell that lands on you 42, all shown at least 0.7 s ahead; a second one within 1.5 s takes 18 (`blow()`). A walking step 15, a shell beside you up to 24, the ring round a stomp 16. While the player is down it starts nothing, and it keeps its damage when he gets up.
