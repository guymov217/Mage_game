# AQ integration · 29 December 2026

Godot 4.7.2.stable.official.ed1daf0bf on cloud Linux. Balloon `812aed4` is the first parent line. Merged Shards `5fc742c`, AP Batch `bb862df`, AP Checked `fe73910` and Pinweight `a358c23`. Checked descends from Batch and Pinweight from Shards. Each is counted once.

Conflicts were in GATE.min, GATE.txt, pairs.json, tuning.json, pair_duel_kit and pair_wave_kit. Preserved both orders and their symbols, both direct sweeps and close-range placement, and Pinweight's extra pin/release checks. Compared the parsed pair and tuning tables against both AQ parents and Checked. HookPen and StrokeSynth match Checked. Retained the Godot import UID for the checked live sound probe.

810 unique suite rows. Counted added methods by name from Porter `09df1aa` and checked all parent registrations. Floor 5025 + Behemoth 1 + Balloon 15 + Shards 3 + Batch 7 + Checked 3 + Pinweight 7 + integration 1 = **5062**.

## Animated target regression

At `05eab9f`, five ticks after a paid Pinweight Bolt pinned a moving toad, its pose had reset to scale (1, 1, 1). The new test failed. Both AQ orders now opt into the same measure-body pose adjustment, which ends with the size lease. The regression checks persistent shrink, then restored scale and cleared ownership and pose metadata when the creature becomes friendly.

## Reproduce

From the repository root with fresh save directories. Physics runs at 120 Hz. The first command imports the project. The second isolates the regression. The full AQ command prioritizes it without filtering the suites.

```sh
time XDG_DATA_HOME=/tmp/aqi-importfinal godot --headless --path . --import >/tmp/aqi-importfinal.log 2>&1
time ORDAN_TEST_FIRST=test_pairs_pinweight.test_pin_tracks_the_animated_creature_and_restores_its_pose XDG_DATA_HOME=/tmp/aqi-skin godot --headless --fixed-fps 120 --path . -- --test test_pairs_pinweight.gd --diag-cases-only > /tmp/aqi-skin.log 2>&1
time ORDAN_TEST_FIRST=test_pairs_pinweight.test_pin_tracks_the_animated_creature_and_restores_its_pose XDG_DATA_HOME=/tmp/aqi-fixed godot --headless --fixed-fps 120 --path . -- --test test_pairs_balloon,test_pairs_pinweight > /tmp/aqi-fixed.log 2>&1
time XDG_DATA_HOME=/tmp/aqi-finaldraw godot --headless --fixed-fps 120 --path . -- --probe pair_first_draw balloon,pinweight 3 > /tmp/aqi-finaldraw.log 2>&1
time XDG_DATA_HOME=/tmp/aqi-regression GODOT=/usr/local/bin/godot GATE_LOG=/tmp/aqi-regression.log sh tools/gate.sh test_pair_bot,test_pairs_pyre,test_splinter
time XDG_DATA_HOME=/tmp/aqi-finalpure godot --headless --path . --script res://tests/run_suites.gd > /tmp/aqi-finalpure.log 2>&1
```

## Results on `5e493a7`

- AQ 23/23 in 221.716 s (Balloon 15, Pinweight 8). Both orders covered eight forms in duel and moving creature fixtures, rival casting, Ward, control and reversal. Balloon rose 0.291 m normally and 0.528 m reversed over 48 ticks. Pinweight Bolt spent 26 of 42 N·s, Ray 16.9 of 27. Pinning, release and one wound per spool passed.
- 48/48 first draws in 126.281 s. Both orders × eight endings × seeds 12, 24 and 36. Checked all 48 distinct tuples, school order, form, stroke, payment and launch. These are releases, separate from the contact tests.
- 51/51 in 263.702 s (pair bot 33, Pyre 12, Splinter 6). Together with AQ this covers 74 distinct physics cases on the final code.
- Official full pure runner 528/528, exit 0 in 385.384 s (368333 ms inside runner). No compilation failures. One JSON NaN warning in the deliberate garbage-input test in test_look_data, which passed.

Before the fix the combined draw and bot checks also passed. A running physics process cached the old helper and loaded a newer Pinweight script, producing a missing `track_pose` error. Stopped that mixed run and the earlier logic attempt. Only fresh processes count above.

Earlier checks overlap. Started on `08f9b68` before Checked landed, 52/52 shard and related physics tests in 295.522 s and 34/34 AP provenance, necromancy pose and Hanging Lens cases in 137.664 s. The checkout advanced during those runs. On `64d4f64`, grimoire, spell wall and music catalog passed 17/17 in 18.115 s and Balloon passed 15/15 in 107.041 s.

Scoped headless evidence only. No full physics gate, new bot tournament, renderer or listening pass. Keep the through-AO count unchanged. Next run the full gate and review both orders in play.
