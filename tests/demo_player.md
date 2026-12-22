# Local demo input regression

Use a source checkout with imports and Godot 4.7.2. The private playable
[demo](../docs/tech/local_demo_he.md) itself runs with `-- --demo`. This probe
is a separate, opt-in scripted test.

Set `GODOT` or pass `--godot` and choose an output directory outside the
checkout. Each invocation creates a new, disposable `demo-*` subdirectory.

```text
python -B tools/demo_player.py --out ../demo-runs
python -B tools/demo_player.py --out ../demo-runs --fps 30
python -B tools/demo_player.py --out ../demo-runs --movie
```

The first two runs are headless at 120 and 30 render frames per second.
The last opens a rendered window, captures the game and its own audio to
`demo.avi` at 1280×720 and 30 fps, and can use several GiB. Leave the
keyboard and mouse alone during capture. The match has its normal 120 Hz
physics, round timers, intermissions, health, mana, reactions and bot tier.
The pilot timestamps its mouse samples and camera placement on physics steps
as in `campaign_hand.gd`. It never changes the simulation clock.

The test uses the disposable probe save and starts the same demo branch
of `Main._academy`. Save selection with competing command-line flags and the
in-memory preview profile have separate checks in `test_local_demo.gd`. To run this probe
directly, set `ORDAN_DEMO_HOME` to the same fresh absolute directory as
`APPDATA` on Windows or `XDG_DATA_HOME` on Linux, leave
`ORDAN_DUEL_ADDRESS` unset and set `ORDAN_QA_CAPTURE=script`.

```text
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --probe demo_player
```

The script selects English through the language grid, starts the game,
changes the robe, accepts the look, then follows the eight exercises.
Strokes come from seeded `StrokeSynth` paths sent as relative mouse events
to the local player's seat. Ward, movement, dash, bow, aim, release, Enter
and the final menu selection are viewport inputs too. The duel policy
reads the bot's position and velocity, the current phase and available mana.
It leads a moving target with a fixed cycle of Bolt glyphs. These advantages
make the run unsuitable for estimating how beginners play.

A pass requires a natural win or loss, an actual hit, the end page with
the same score and one of the player's discoveries, and a fresh second
match reaching combat after selecting **Play again**. The script exits
during that rematch. The first match is the only completed one.
`tools/demo_player.py` checks the stages and round scores in `pilot.log`
against the script-labelled QA journal under `qa_coverage` before writing
`result.json`. A menu stall, missing gesture, draw, forfeit, unexpected
profile, malformed log, engine error or timeout fails the run.
