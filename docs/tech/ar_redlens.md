# Red Lens · Size then Blood

Base `fe73910364d5eeb4f9692b27783c384c2349ba98`. The public matrix supplies the order. Size changes the carrier, mass and footprint. A clean wizard gets one shallow cut. Otherwise the nearest exposed cut takes the focus. A widening footprint includes more facing cuts until the whole visible side qualifies. Reversing Size swaps the ends. No wound-size step or body scaling.

One cut record per limb is available (`wind_cut`). Its local normal rotates with the limb. World cover, seals, incompatible flow modifiers and replaced cuts exclude it. A paid contact can allocate 0.30 extra flow per victim for up to 2.1 s through the ordinary bleed step. Each share is capped by residual flow and wound headroom. Lost shares expire without redistribution. Ray pulses spend remaining impulse, with no repeat partition or control. The shared Imbue answers a nearby attacker once. Trial creatures use material damage and their own recoil rules. Bosses get no added stagger or human bleed.

## Reproduce

Managed Linux, Godot 4.7.2.stable.official.ed1daf0bf. Use a fresh directory per command from the project root. The cold import took 86.160 s with isolated XDG paths. Timings overlap.

```bash
godot_isolated() (
  d=$(mktemp -d)
  export HOME="$d" XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d" XDG_CACHE_HOME="$d" APPDATA="$d" LOCALAPPDATA="$d"
  time godot --headless --path . --log-file "$d/engine.log" "$@"
)
godot_isolated --import
lens_check() {
  godot_isolated --single-threaded-scene --fixed-fps 120 -- "$@"
}
lens_check --test test_pairs_red_lens.gd
lens_check --test test_pairs_red_lens_flow.gd
lens_check --probe pair_first_draw red_lens 3
lens_check --probe ar_red_lens_sound
lens_check --test test_pairs_spark_fork.gd,test_pairs_waxing.gd,test_pairs_scab_wind.gd
lens_check --test test_pair_bot.gd
lens_check --test test_pairs_blood_scent.gd,test_pairs_bruise_bleed.gd
lens_check --test test_pairs_hanging_lens.gd
```

| Run | Passed | Seconds |
|---|---:|---:|
| Forms, credit, choices and geometry | 8 | 109.266 |
| Flow, turns, refusal, hold, retirement and Pot Heart | 7 | ~74 |
| Independent first attempts | 24 | 90.945 |
| Live SFX, Ward and hold | 6 | 44.099 |
| Spark Fork, Waxing, Scab Wind | 26 | 240.726 |
| Pair bot | 33 | 100.895 |
| Blood Scent and Bruise Bleed | 22 | 162.295 |
| Hanging Lens | 10 | 96.885 |

The initial runs exposed two GDScript inference errors and a missing School Lab reverse-order allowance. The three-order and bot regressions ran during development. Flow time is from log creation to last output. The gate floor adds 15 methods to 5036.

- First draw used each ending once per seed 12/24/36 at noise 0.16/0.28/0.40, with exact paid launch and no retry. Separate gameplay setups use practised pens and can retry. Both wizard pens fired for Imbue. The moving toad's attack used the director strike path.
- The range test opened four limb wounds and one rear wound. Near/far paid Bolts produced 1/4 threads, reversed 4/1, always 0.30 total extra flow. A separate physical turn protected the same live cut. Life used the suture and room contact paths. The in-flight Size counter used room contact.
- All eight live forms exposed finite voxel geometry (146–1064 cubes per sample). At 12 m, wall mask intersection over union was 0.329 against Spark Fork, 0.125 against Waxing and 0.226 against Hanging Lens. Ray held 48 frames, faded at 49 and stopped at 59. Both Ward cases took one strike and no body impact.

Headless evidence only. No full gate, subjective render or listening review, bot tournament, network testing or certification.
