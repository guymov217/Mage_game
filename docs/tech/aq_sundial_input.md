# Sundial first-draw follow-up

Base `97fcf4e94432862c948f281bfc44fde8cced585a`, fix `cc0c93954452ef071c61e16740cfbf5eed26349b`. Linux Cloud, Godot 4.7.2.stable.official.ed1daf0bf, physics and fixed FPS 120, fresh HOME and XDG data/config/cache paths per run. Times below are elapsed seconds with overlapping jobs.

## Why the ring disappeared

The stock probe paid for Shadow+Air Burst on Sundial Nova at seed 36, noise 0.40. The controller stroke had 123 samples before wire packing. Replaying its 64-point packet reproduced the error at heights 720, 900 and 1600. The inner angle turned 107.4° at sample 16 of the second sign's ring search. At cut 27 its two chord/path ratios were 0.989 and 0.999. The separate loop finder located the join at 29. The continuing turn veto discarded a 0.884 inner match because it was neither closed nor a hollow arch. Reading the entire shape as a spiral scored 0.661.

The recognizer now also accepts a single sharp angle with two straight sides and separated outer tips when the enclosing loop clears it and an independent join agrees within one search step. This path still requires the existing 0.88 floor and no competing hypothesis. No input, sampling, tuning, polarity, ending thresholds or spell changes. The packet is test data only.

## Reproduction

Run from the project root, with isolated settings for each invocation.

```sh
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --probe pair_first_draw sundial,snuffer 3
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --probe pair_first_draw rolling_smoke 3
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --probe pair_first_draw bone_porter,behemoth,waxing,felled_tree,spark_fork,hanging_lens 3
godot --headless --fixed-fps 120 --path . --script tests/run_suites.gd -- aq_angular_ring,fire_space,nova_inner_join,flick_reversal
godot --headless --fixed-fps 120 --path . --script tests/run_suites.gd
godot --headless --fixed-fps 120 --path . --script tests/casting/aq_ring_comparison.gd -- --rows
```

## Recognition comparison

Run the same comparison script against each recognizer. Compare rows in order including glyphs, ending, quality and polarity. All 2,952 rows matched across revisions (39.762 s before, 45.099 s after). These are direct reader inputs. The controller packet above exercises a different sampling path.

| Set | Correct glyphs and ending before | After | Also clean before and after |
| --- | ---: | ---: | ---: |
| HumanHand, 28 signs × 6 forms × 6 | 780/1008 | 780/1008 | 712/1008 |
| 54 ordered pairs × 6 forms × 3 | 961/972 | 961/972 | 961/972 |
| Same pairs, both strokes reversed | 963/972 | 963/972 | 963/972 |

Correct pair readings also preserved the requested polarities. Shadow+Size and Size+Shadow each scored 36/36 across directions on both revisions. Shadow+Air scored 34/36 on each. Its reversed Bolt and Beam at the middle sample both read Burst. All 12 Shadow+Air Burst and Nova readings were correct. The focused suite also distinguishes a spiral from one with an enclosing ring and rejects a remote loop as Nova. It passed 15/15 in 19.354 s, including Fire/Space and flick reversals.

## Paid controller launches

Stock first attempts across eight forms with seeds 12, 24 and 36 (noise 0.16, 0.28 and 0.40), no retries. Matching by BOOK id, form and seed gave 216 unique rows on each revision. Only Sundial Nova at 36 changed. The probe verifies payment and pair dispatch, not damage.

| Order | Base | Fix |
| --- | ---: | ---: |
| Shadow+Size | 23/24 | 24/24 |
| Shadow+Air | 24/24 | 24/24 |
| Air+Shadow | 24/24 | 24/24 |
| Six AP orders above | 144/144 | 144/144 |
| Total | 215/216 | 216/216 |

Base runs took 52.357 s for sundial (exit 1), 91.343 s for snuffer,rolling_smoke and 200.676 s for AP. Fixed runs took 116.434 s for sundial,snuffer, 72.563 s for rolling_smoke and 243.536 s for AP. Size+Shadow has no registered pair on this base, so its evidence is reader-only. No full game gate, media review or certification.

The pure suite passed 528/528 on base (306.575 s) and 530/530 after (294.553 s). All 528 original method names matched. The latter run included the packet and neighbour tests. The remote-loop method was added after that run started and passed in the focused run, giving 531 distinct passing methods across the two post-fix runs.
