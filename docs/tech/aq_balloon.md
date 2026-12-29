# AQ · Balloon

One order, Size + Levitation (`less_than`, `omega`), based on `70c981e9e042703add34b29b3a2cc3198298db50`. Hanging Lens keeps the opposite order. No private port or media used.

Bolt swells in flight. Burst splits the budget among three shells that can also lift loose props. Ray lifts along a held lane. Wall floats nearby loose chips, Nova catches nearby foes and Rune inflates the stepper. Raise carries a rider on a swaying collider. Imbue lifts the caster and can answer a close attacker. A tied lilac bulb, amber seams, rising dots and a collapsing pop use the existing `charge_hum_rise` and `bubble_pop` cues.

A confirmed enemy hit starts one shared control window (nominal 2.4 × 0.6 = 1.44 s). Later horizontal pushes get up to ×1.65 within the room and 3.6 m/s combo limits. Air contact and gust share one response. The body step changes load and appearance without rebuilding colliders. Sky Lift compensates gravity per tick to preserve other modifiers. A Size contact uses the existing Size counter path. Wall needs available chips for physical cargo. Raise skips the deck without clearance or capacity.

## Cloud checks

Godot 4.7.2.stable.official.ed1daf0bf, repository root. Run the gate separately so its single-worker override stays local to that run.

```sh
time godot --headless --path . --import > /tmp/aq-import.log 2>&1
time godot --headless --path . -s tests/check_pair_batch.gd -- test_pairs_balloon.gd > /tmp/aq-finalcheck.log 2>&1
time godot --headless --fixed-fps 120 --path . -- --probe pair_first_draw balloon 3 > /tmp/aq-draw.log 2>&1
time GODOT=/usr/local/bin/godot GATE_LOG=/tmp/aq-final.log sh tools/gate.sh test_pairs_balloon,test_pair_bot,test_pairs_hanging_lens,test_pairs_waxing
time godot --headless --path . --script res://tests/run_suites.gd -- test_combinations,test_grammar,test_spell_names > /tmp/aq-focused.log 2>&1
time godot --headless --path . --script res://tests/run_suites.gd > /tmp/aq-logic.log 2>&1
```

- Import 15.808 s. Pair check 269 orders, 270 scripts, 0 errors in 29.773 s.
- First draws 24/24 exact, paid and launched (about 58 s). All eight forms with seeds 12, 24, 36 each, no filtering. This measures release only.
- 120 Hz focused gate 67/67 in 284.574 s (Balloon 15, pair bot 33, Hanging Lens 10, Waxing 9). Registered 15 tests and raised GATE.min from 5026 to 5041. The full physics gate was not run.
- Eight forms in duel fixtures (lab for Raise and Imbue) and moving alchemy toad rooms. Bolt also drawn by the rival. Imbue checks the wearer and separately checks attacker identity. The suite includes Ward, rejected contact, allies, immunity, beam release, cover, ceiling, loan return and retirement. A queued ice cut removes forearm voxels and pops the target. Generic blade and hard earth notifications do not. Gravity and Size use the contact dispatcher. These counters were not additional drawn spells.
- After 48 ticks the normal Bolt raised the torso 0.291 m (32 → 37.888 kg), reversed 0.528 m (32 → 27.584 kg). Both restored the initial load. Raise lifted the rider 0.838 m. Wall silhouette overlap with Hanging Lens at 12 m was 0.04391 (limit 0.80). Duel Bolt spent 8.1 of 18 N·s and removed 14 voxels. Moving toad losses for Burst, Ray, Wall, Nova, Rune and Raise were 291, 184, 166, 500, 261 and 245 cells respectively.
- During development, animation reset creature growth and the bot offered Balloon in Hanging Lens's quiet lane. The new scale survives pose rebuilds until cleanup. The bot offers the near stationary Ray when the opponent draws. The original Hanging Lens choice test passes unchanged.
- Focused logic 86/86 in 27.627 s. Full pure runner exited 1 in 333.813 s. It printed 528 ok lines and reported `528 tests, 1 failed (324412 ms); 7 compile errors`. First diagnostic was unresolved `Save` at `scripts/ordan/courtyard.gd:243` while loading the rune sigil dependency chain. Left for separate work. Counts overlap.
- Headless geometry and reduced-motion checks only. No rendered review or listening pass.
