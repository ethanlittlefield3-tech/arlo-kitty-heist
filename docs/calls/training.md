# Warm-up, free play, challenges

Folders: `flow/training/`, `flow/challenges/`, `tests/training/`. All three are a `Mode` (`flow/mode.gd`), started by the menu or by a word:

    godot --path . res://flow/main.tscn -- --challenge=strike --noscenes      (swing, strike, give_back, never_land, bring_down, off_rails, hands_off)

## A new challenge

1. A script in `flow/challenges/` that extends `Challenge`. It says where to stand (`start_spot`), builds its things (`set_up`), starts (`go`), looks every tick (`tick(dt)`) and ends with `finish(won)`. `rewind()` puts everything back for another try and answers true, or false when the block has to be built again.
2. A row in `ChallengeList.ROWS`: id, title, a line of six words at most, the unit, whether less is better, and what earns bronze, silver and gold.
3. A test that extends `ChallengeCase` (`tests/training/challenge_case.gd`) and wins it with the real buttons. `HandBot` does the looking and pressing, `CoursePilot` flies through rings. Take the medals from its runs.

The menu shows seven rows. More need smaller ones (`ui/menu/challenges_page.gd`).

- `hint()` answers `[button, words]` or `[]`: one small prompt at a time, only until the first medal is won.
- `goes_on = true`: losing the suit costs time, not the run. The next one lands at the first free place of `next_spots()`.
- Best results are in `user://challenges.cfg` (`Bests`). A test points `Bests.file` at its own.
- `FightGround.of(area, tree)` remembers the cars and things in an area. Its `put_back()` clears up after a fight and puts them back in an instant; it answers false when a house or the water tower is broken.

## The yard

`Yard` is the bare lot with a brick wall, a crane, a car, barrels and a machine that throws barrels (`YardThrower`: `pause`, `sweep()`, signal `threw`). The warm-up, Strike and Give it back use it.
