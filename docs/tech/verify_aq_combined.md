# AQ combined verification · 29 December 2026

## Integrated code checkpoint

Base `a2af278` contains Balloon, Pinweight and AP Checked. Preserved the four published histories through `efac4b42e5991bc111b26750c186be155430e815` (Scale Vertigo `10800cb`, Wand Scale `b4e4726`, Wrench `adf51a1`, Sundial `97fcf4e`). Resolved registry, tuning, BOOK, direct sweep, close lane, polarity, measured contact and registration overlaps. Sundial uses the existing equivalent whole-body option. HookPen unchanged.

Cloud Linux Godot 4.7.2 ed1daf0bf. Import 17.742 s. Pair check 274 orders, 284 scripts, zero errors in 33.790 s. All parent pair, tuning, book and suite entries retained. 274 distinct symbol pairs and 2407 distinct tracked UID sidecars. GATE.min 5062 + 13 + 12 + 17 + 8 = 5112 across 818 suite rows.

## Verification checkpoint

Published `47cefe818c2b81a7fc1799c137e0c78fb7c42a8d` after import and registry checks. Ran from frozen exports with isolated saves, up to four concurrent main jobs under one `/tmp/ordan_gate.lock` and separate controls. Times are elapsed seconds and overlap.

| Order | BOOK id | Focused cases | Seconds | Paid first launches | Seconds |
|---|---|---:|---:|---:|---:|
| Size + Levitation | balloon | 15/15 | 166.365 | 24/24 | 81.793 |
| Metal + Size | pinweight | 8/8 | 131.329 | 24/24 | 82.222 |
| Size + Psychic | scale_vertigo | 13/13 | 167.725 | 24/24 | 96.536 |
| Psychic + Size | wand_scale | 12/12 | 162.786 | 24/24 | 95.730 |
| Size + Metal | wrench | 17/17 | 153.743 | 24/24 | 94.108 |
| Shadow + Size | sundial | 8/8 | 131.994 | 23/24 | 89.259 |

73/73 AQ methods. All eight forms in wizard and moving alchemy toad fixtures, rival Bolt, Ward, held Ray and bot offers. Imbue can target the wearer. Only Bolt is systematically checked from both seats. Separate pair bot 33/33 (166.113 s). Official pure logic 528/528 (479.515 s), including a passing malformed-input test that logs a NaN warning. No full gate, tournament or media checks.

**Sundial integration fix** `79f8d7f85709b423fb2e735d8f2e6239138efd7e`. The original eight methods passed in 127.597 s. Extending the moving trial caught two failures after a paid Bolt. The toad had scale (1,1,1) after five ticks and retirement enlarged it. Opted into `Body.track_pose` on accepted size changes. The table uses the strengthened rerun and the fresh Sundial draw run. Reimport (29.127 s) and registry check (40.397 s) passed. Other rows and logic use the integrated checkpoint. No shared gameplay or recognizer changes after that checkpoint.

**Draws** 143/144 exact paid launches. Each form used seeds 12, 24, 36 with noise 0.16, 0.28, 0.40. Checked all distinct tuples, actual payment, stroke, order, form and launch. Release is separate from damage. Sundial Nova seed 36 paid for `shadow+air/burst` before dispatch. The 24 TRIAL records were identical on clean `97fcf4e` (80.014 s), integrated `47cefe8` (92.990 s) and corrected `79f8d7f` (89.259 s). Each exited 1. Counted once.

**Sight Edge** standalone 10/10 (82.591 s), with 740, 378 and 377 cells removed by Burst, Wall and Rune. With the four suites below, 30 methods passed out of 31. The runner counts three failed assertions in `test_pairs_sight_edge.test_sight_edge_trial`. Identical on integrated (292.770 s), clean `a2af278` (313.908 s) and clean `bb862df` (299.536 s). Burst, Wall and Rune each removed zero toad cells, with empty marks. Ray, Nova and Raise removed 461, 1165 and 371 cells. This reproduces the pre-existing combined miss. Its cause remains open. No thresholds changed.

## Reproduce

From the project root after `godot --headless --path . --import`. Give each process a fresh HOME and XDG directories and one worker thread in a disposable checkout. Use the same combined command on the clean controls. The draw loop runs each order once and continues across a nonzero probe exit.

```sh
run_aq_check() (
  home=$(mktemp -d) || exit 1
  export HOME="$home" XDG_DATA_HOME="$home" XDG_CONFIG_HOME="$home" XDG_CACHE_HOME="$home"
  godot --headless --single-threaded-scene --fixed-fps 120 --path . "$@"
)
run_aq_check -s tests/check_pair_batch.gd -- test_pairs_balloon.gd test_pairs_pinweight.gd test_pairs_scale_vertigo.gd test_pairs_wand_scale.gd test_wand_scale_grip.gd test_pairs_wrench.gd test_wrench_contact.gd test_wrench_fixtures.gd test_pairs_sundial.gd test_pairs_sundial_read.gd
run_aq_check -- --test test_pairs_balloon
run_aq_check -- --test test_pairs_pinweight
run_aq_check -- --test test_pairs_scale_vertigo
run_aq_check -- --test test_pairs_wand_scale,test_wand_scale_grip
run_aq_check -- --test test_pairs_wrench,test_wrench_contact,test_wrench_fixtures
run_aq_check -- --test test_pairs_sundial,test_pairs_sundial_read
run_aq_check -- --test test_pair_bot
run_aq_check --script res://tests/run_suites.gd
run_aq_check -- --test test_pairs_sight_edge
run_aq_check -- --test test_pairs_sight_edge,test_ordan_conducting,test_creature_framework,test_psychic_coats
for id in balloon pinweight scale_vertigo wand_scale wrench sundial; do
  run_aq_check -- --probe pair_first_draw "$id" 3 || echo "inspect $id"
done
```
