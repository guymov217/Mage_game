# Combined AR verification · 2026-12-29

Cloud Linux, `game/verify-ar-combined-2026-12-29`. Six non-fast-forward merges from `fe73910364d5eeb4f9692b27783c384c2349ba98` (cloud-ap-checked). Tested code checkpoint `23e58e4dc6974489ff78c40e12e3ed07380e866c`. Source branches follow `game/cloud-ar-<name>-2026-12-29`.

| Name | Published tip | Order | ID | First draws | Physics | Wall s |
|---|---|---|---|---:|---:|---:|
| bigfoot | `df2c5ad9813489daa6ea594cc5072c14c9d41a09` | Arcane + Size | `ar_bigfoot` | 24/24 | 15/15 | 129.215 |
| cushion | `8080de269b0f7c7306a847a8610eb60ca8e53aab` | Life + Size | `ar_cushion` | 24/24 | 16/16 | 148.545 |
| dusk | `70e175aa8bbabdc682ce08f64403e4b07350d33c` | Size + Shadow | `dusk_spire` | 24/24 | 16/16 | 143.949 |
| hopvine | `393cd37a28c53228101d43e6a3af597a22431578` | Size + Life | `hopvine` | 24/24 | 15/15 | 130.810 |
| redlens | `df1e9fdd67edfc5813731709ef04963b58189991` | Size + Blood | `red_lens` | 24/24 | 15/15 | 154.975 |
| seam | `0ee4f8b6ec0488cfe47be5b716f1b926baf67134` | Blood + Size | `ar_seam` | 24/24 | 14/14 | 139.206 |

## Merge checks

- Compared parsed pairs, tuning and BOOK against the exact union of the base and all six tips with duplicate-key rejection. All base values survived. Six added pair rows and eleven tuning keys. BOOK grew from 268 to 274 unique orders. The only additional registry row is the existing `nature+` tether. Each addition maps to one interactions row, its own script and tuning, all eight forms, bot offers and one direct sweep entry.
- Retained reverse Size routing for Life, Shadow and Blood, the Hopvine cut hook and both new measured handlers. Cushion and Hopvine keep their own hit checks. Reviewed limb and creature teardown, pod deregistration and step release. Seam uses `blood_finger`, which Red Lens excludes. Life and replacement cuts invalidate wound work.
- 2,410 tracked UID sidecars, 4,214 unique UID definitions including import and resource headers, no duplicates. All 14 added suite files match their source tips. Counted test methods against each branch delta and checked GATE.txt membership. GATE.min went from 5,036 to 5,127 (+15 +16 +16 +15 +15 +14 = 91).

## Runs

Godot 4.7.2.stable.official.ed1daf0bf. Separate HOME, XDG, app data and logs per process. Up to four processes under one `/tmp/ordan_gate.lock` for the runs. Wall times overlap. Command prefix was `godot --headless --single-threaded-scene --fixed-fps 120 --path . --log-file "$dir/engine.log"`. Arguments in run groups below.

```text
--import
-- --probe pair_first_draw ar_bigfoot,ar_cushion,dusk_spire,hopvine,red_lens,ar_seam 3
-- --test test_ar_bigfoot_limb.gd,test_pairs_ar_bigfoot.gd,test_pairs_ar_bigfoot_boss.gd
-- --test test_pairs_ar_credit.gd,test_pairs_ar_cushion.gd,test_pairs_ar_pod.gd
-- --test test_pairs_dusk_spire.gd
-- --test test_pairs_hopvine.gd,test_pairs_hopvine_contact.gd,test_pairs_hopvine_step.gd
-- --test test_pairs_red_lens.gd,test_pairs_red_lens_flow.gd
-- --test test_ar_seam_edges.gd,test_pairs_ar_seam.gd
-- --test test_pair_bot.gd
--script res://tests/run_suites.gd
```

- Import passed in 22.504 s. First draws took 265.443 s. All 144 records had the requested order and form, exact recognition, payment and launch. One attempt each for Bolt, Burst, Ray (beam), Wall, Nova, Rune, Raise and Imbue at seeds 12/24/36 with noise 0.16/0.28/0.40. No filtering or retries.
- 91/91 focused methods matched the manifest by name. Includes controller forms against wizards and moving trial creatures, rival Bolt, real Ward, held Ray, counters, retirement, boss adaptations and per-order bot choices. The separate first-draw run measures first attempts. Ordinary physics fixtures retain their existing practice helpers.
- Shared bot suite 33/33 in 124.653 s. Official pure runner reported `528 tests, 0 failed (382336 ms)` in 400.128 s wall time. The look-data garbage-input test triggered a JSON NaN-to-null warning.

## Additional interaction checks

Temporary Cloud harness (`-- --probe ../.godot/arcombined`, seed 1234, 62.309 s, exit 0, zero failures). Ran `test_where_the_pairs_live` including ranked and cup exclusions. Scoped the loop in `test_every_pair_from_both_seats` to the six IDs with its original checks. All 12 wide-book duel Bolts passed at 7 m. Each displaced the target and removed voxels within the impulse budget.

In three fresh wide-book duels, planted Life + Size using `test_pairs_ar_pod._plant_mid`, then drew a paid rival Bolt aimed at the caster's torso. After 120 steps Blood + Size cut the pod with zero strikes. Size + Blood and Size + Life each passed it and hit the caster once (shallow and coil respectively). After retirement the curtain list was empty and no step, chain or boot flags remained on the target.

No integration failure required a gameplay change. The supplemental harness was local to the Cloud checkout. Coverage is focused and excludes the full gate, tournaments, filming and separate sound probes.
