# The special thing of each social map: how one is added

One ordinary physical thing stands in each social map (Guy, 31 Dec 2026). The shared part is built; a builder writes one file.

| File | What it is |
|---|---|
| `scripts/ordan/maps/map_things.gd` | the board (`court.things`): places, hears the triggers, keeps the row, holds and frees, holds the limit, says what ground is dangerous |
| `scripts/ordan/maps/map_thing.gd` | what a thing extends: its hooks, each with a doc line |
| `scripts/ordan/maps/thing_shell.gd` | its solids (`add_shell`): a Breakable that is bitten, never broken; `stand(false)` takes it away |
| `scripts/ordan/maps/thing_cells.gd` | its look in voxels: `set_cells`; a blow takes voxels where it landed, `mend` puts them back |
| `scripts/ordan/maps/danger_mark.gd` | the chalk edge on the floor, from `danger()` |
| `tests/map_thing_block.gd` | the smallest whole example |

## Adding one

1. Write `scripts/ordan/maps/things/<kind>.gd`, `extends "res://scripts/ordan/maps/map_thing.gd"`. The kinds, their places and switches are already
   there (`KINDS`, `SPOTS`, `party.fun`): `fountain`, `open_book`, `ice_block`, `boiler`, `cactus`, `tomb_angel`. Until the file exists nothing is placed. A new
   kind goes at the END of `KINDS` (its place is its number on the wire).
2. `build()`: the solids always, the look only where `drawn`. Fill the voxels; nothing is hollow. Set `room`, the box that must be empty before it stands again.
3. `play_s()`: from the touch to the ruin. `pose(age)`: where the solids are. `draw(age)`: where the look is. `look(state, old)`: once at each change (LOOSE: the
   visible loosening; ACTIVE; SPENT: the ruin and the trace, `stand(false)`; READY: whole). A late guest goes from READY to any state, so `look` alone must be enough.
   **Everything comes from `age` and the row (`blow`, `seat`, `extra`), never from a clock or a random number of your own.**
4. `took(f, hit)`: the host, at the first touch by a body. `board.hold(self, f)` takes him along wherever `carrier(age)` says; `board.release(f, v, true)` throws him.
   `step(age, dt)`: the host, every step: `board.push(f, v, from)`, and with `fell` it takes his feet. Nobody is taken twice; the Ward and a dash answer as to any pulse.
5. `danger(age)`: discs, rings and strips. The mark, the bots and the open arena's return places read it. Give it early: a bot needs its reaction time first.
6. A suite of its own `tests/test_thing_<kind>.gd`, a line in `tests/GATE.txt`, and a film.

## What the base promises

- **Social rooms only.** Not ranked, teams, cup, trials, the School Lab, nor a room whose switch is off. An older version is refused (`DuelArenas.VERSION` 14).
- **What sets it off.** A thrown body always, any part of him. A spell of 60 N s in one cast; a weaker one (12 and up) only loosens it, and a second then sets it
  off. A dash into its face; not past it.
- **The limit.** From the first touch to standing 3.4 s at most. A hold ends by itself in time; jump or a fresh direction key ends it sooner (a key he was
  already holding does not count). `board.lost` is who is without control now: one loss at a time.
- **The wire.** Seven numbers for each thing in every pose: kind, state, due, bearing, strength, seat, extra (0 to `extra_most`).
- **Open arena.** It stands again after `rearm_s` (60 s), when nobody and nothing is in its `room`. Every new round has a whole one.
- **The arena's own pulses** are silent while it plays. A hanging sign that hung over its place is taken down before the match.

Numbers: `party.things` in `data/tuning.json`. Checks: `test_map_things`; `-- --probe map_things_throws` throws fifty men at the bare shapes.
