# AR · Life + Size

Cloud Linux, Godot 4.7.2 ed1daf0bf, base `fe73910364d5eeb4f9692b27783c384c2349ba98`. Only `life+size`.

The pod is a yielding ellipsoid owned by the cast. A rigid Breakable would create a wall impact. Earth shots enter through the existing SolidPieces sweep clipped at nearer solids. An incoming wizard compresses the pod on torso contact. The catch brakes limb velocities, consumes that flight's landing and allows a small rebound. No grip, stun or mass lease. Creatures keep their own movement and boss resistance. The pod uses the fixed height key directly instead of a generic payload size multiplier. A confirmed hit funds one shove per target. Wall, Burst and Nova share three catches across their pods. A reversed Size Bolt shrinks the struck pod to one catch at most. Fire and cuts split it. The coat answers an accepted blow and cushions fast recoil.

## Reproduce from the project root

```sh
ar_run() (
  d=$(mktemp -d)
  export HOME="$d" XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d" XDG_CACHE_HOME="$d" APPDATA="$d" LOCALAPPDATA="$d" ORDAN_DUEL_RESULTS="$d" ORDAN_TEST_TRACE=1
  time godot --headless --path . --log-file "$d/log" "$@" >"$d/out" 2>&1
)
ar_run --import
ar_check() { ar_run --single-threaded-scene --fixed-fps 120 -- "$@"; }
ar_check --test test_pairs_ar_cushion.gd
ar_check --test test_pairs_ar_pod.gd,test_pairs_ar_credit.gd
ar_check --probe pair_first_draw ar_cushion 3
ar_check --test test_pairs_waxing.gd,test_pairs_regrowth.gd,test_duel_controller.gd
ar_check --test test_pair_bot.gd
ar_check --test test_hook.gd
```

Cold import 136.446 s, incremental 29.071 s. Concurrent wall times in command order after import.

| Check | Passed | Seconds |
|---|---:|---:|
| Paid forms, seats, Ward, tactics and walls | 6 | 120.832 |
| Pod physics, receipts and comparison | 10 | 93.956 |
| Independent first draws | 24/24 | 89.544 |
| Waxing, Regrowth, controller | 27 | 278.191 |
| Pair bot | 33 | 161.590 |
| Hook | 13 | 133.977 |

Eight forms on a wizard and a moving alchemy toad, including a separate coat reply to the actual attacker. Pot Heart lost 754 cells and moved at 0.03 m/s. First draws used seeds 12/24/36 with noise 0.16/0.28/0.40, exactly one paid launch each. Only this probe measures first attempts. Form sweeps use the standard practised hand.

A planted pod caught a 5.07 m/s knockback without voxel loss. Skin span along the impact axis went 1.49 → 0.68 → 1.88 m. At 12 m the colourless wall overlaps were 0.359 with Lifeline after inflation, 0.175 with Regrowth and 0.162 with Waxing at the shared sample. Geometry only. Existing bank cues, no listening or rendered review. No full gate, network test or certification.

Earlier runs exposed a native name collision (discarded 0/24), stiff outer leaves and a test shove that fell short. Renamed the constant, compressed the complete skin and planted closer within the measured flight. A Hook process stalled before its first test and was restarted. Controller, Waxing, Regrowth and bot regressions ran before the final sweep integration. The AR suites and first draws ran again after it.
