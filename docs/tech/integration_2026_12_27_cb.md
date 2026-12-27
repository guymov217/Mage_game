# Ordan integration CB

## Scope

This is an integration branch for testing. The protected base stays at a130c20ad386d4b568938694ea90ea60355cff93. The worktree was created there and fast-forwarded to CA before the two feature merges.

| Input | Frozen head | Contribution |
| --- | --- | --- |
| integration/2026-12-26-ca | 2a3f93e925d46ac6e91c567bc623c63cc70d6de7 | Campaign, academy, duel, physical effects, earlier orders and glyphs |
| game/pairs-wave3ab-2026-12-27 | 679284c026bb7d1c6d8e34aac1300f6112c0dabc | Twelve batches Q through AB, including 74 additional ordered pairs, bot responses and noisy stroke corrections |
| game/embedded-shards-2026-12-27 | dfdaf9db2846646ab4eb30233e0f151ef5bae324 | Includes necromancy-summons 3057749c. Articulated skeletons, distinct single and double effects, spent bone and ice on a struck limb |

The registry now has 181 different-school orders supporting all eight forms. Fire followed by Nature still has five. The solo Nature entry is excluded. The count measures implemented coverage. A full balance assessment needs separate matches.

## Decisions and observed regressions

- Retain both the current symbol set and the previous recorded stroke fixtures. Use the active stairs, anchor and swell for the new broad-book tests.
- A creature hit must match the paid release, form, ordered pair and original target. The harness looks up the target by its instance ID after a killing blow. The result of the dynamic test assertion needs an explicit boolean type.
- Keep the two geometric wakes for mixed casts. Repeated Necromancy uses the articulated skull, shroud and ribs. Read reduced motion via the existing effect helper so logic-only loads avoid the game's save singleton.
- The single paid Ice then Shadow Bolt in the School Lab uses the shared floor with stone paving and glaze. Light reveals it, and Fire clears exposed ice. A single event cannot create a second surface through the dedicated pair handler. Ordinary duels and creature trials retain the dedicated Murk. Shadow then Ice keeps Nightglass.
- A splinter already queued before a Frost Cocoon forms could become embedded after the shell intercepted it. The added regression draws both spells, drains a real hit and checks the limb, the shell and the absence of a lodged piece. The test failed before the receipt guard and passed afterwards.

## Exclusions

The snapshot leaves out the unpublished local boss guidance, subsequent draft pairs and the earlier experimental book-pages and alternate-symbol branches. The latter have unresolved recognition and timing issues. The obsolete voxel sound proposal, historical backups, handover material and workflow scripts remain archived. No original work branch was changed.

## Verification in progress

The 27 December integration is a candidate. Do not use this revision as a release sign-off. Godot 4.7.2 imported the project, 517 logic tests completed without failures on the corrected dependency path, and the full loading check covered 838 scripts. The focused reruns for the shared floor, the skeleton and mixed effects, spent shards and creature reactions passed. The full physics run has 656 suites and 3,869 distinct methods including one new test. Record the unique results, duel seeds, trials and demonstration before accepting this integration.
