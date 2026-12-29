# Psychic + Size • Wand Scale

Only `psychic+size`. A paid, facing brow hit must match its HitQueue receipt or trial ticket before the grip changes. The second glyph selects staff or twig. Ray increases the same load while watched, with no extra strike or extension. Imbue equips the caster for melee. Light deflects the lens, Size clears the grip. No penalty to recognition or changes to pen samples. Handling comes from real mass and grip-relative collision boxes. The visible trace plane follows the same length factor.

One control per victim, at most 1.48 s. Creatures adjust melee sweep reach instead (heavy jaw shorter, light jaw longer), with reduced boss strength and duration. Older brains without moves use their own reach setting. No new damage, cooldown or projectile. The toad test checks the received modifier and removal, not a boss fight.

Godot 4.7.2 on managed Linux, disposable saves, concurrent jobs. Wall times are observations.

```sh
godot --headless --import
godot --headless --script res://tests/check_pair_batch.gd -- test_pairs_wand_scale.gd,test_wand_scale_grip.gd
godot --headless --fixed-fps 120 -- --probe pair_first_draw wand_scale 3
godot --headless --fixed-fps 120 -- --test test_pairs_wand_scale,test_wand_scale_grip
godot --headless --fixed-fps 120 -- --test test_pair_bot
godot --headless --fixed-fps 120 -- --test test_pairs_sight_edge
```

Import 20.5 s. Pair check 269 orders, 271 scripts, zero errors. First draw 24/24 exact paid launches (seeds 12, 24, 36, no retries, 102 s). New suites 12/12 (143 s), including all eight forms on both rigs, rival, Ward, Ray, immunity, disarm, exact restoration, changed allegiance and 12 m monochrome wall overlap 0.572 vs Sight Edge. Bot 33/33 (137 s). Sight Edge alone 10/10 on both branches.

The same runner with `--test test_pairs_sight_edge,test_ordan_conducting,test_creature_framework,test_psychic_coats` missed three Sight Edge toad contacts (Burst, Wall, Rune) here and on clean bb862df. No changes to that order or its checks. Headless geometry only. No film, listening review or full gate.
