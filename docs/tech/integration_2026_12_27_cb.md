# Ordan integration CB

## Scope

This is an integration branch for testing. The protected base stays at a130c20ad386d4b568938694ea90ea60355cff93. The worktree was created there and fast-forwarded to CA before the two feature merges.

| Input | Frozen head | Contribution |
| --- | --- | --- |
| integration/2026-12-26-ca | 2a3f93e925d46ac6e91c567bc623c63cc70d6de7 | Campaign, academy, duel, physical effects, earlier orders and glyphs |
| game/pairs-wave3ab-2026-12-27 | 679284c026bb7d1c6d8e34aac1300f6112c0dabc | Twelve batches Q through AB, including 74 additional ordered pairs, bot responses and noisy stroke corrections |
| game/embedded-shards-2026-12-27 | dfdaf9db2846646ab4eb30233e0f151ef5bae324 | Includes necromancy-summons 3057749c. Articulated skeletons, distinct single and double effects, spent bone and ice on a struck limb |

The registry has 181 ordered pairs of different schools with all eight forms defined. Fire followed by Nature still has five. The solo Nature entry is excluded. The room determines which forms can be cast. The ordinary offline duel allows Burst, Bolt, Beam, Wall, Rune and Nova. Raise and Imbue can be exercised in the School Lab. Ranked, cup and network duels do not load this registry. The count measures implemented coverage. A full balance assessment needs separate matches.

## Decisions and observed regressions

- Retain both the current symbol set and the previous recorded stroke fixtures. Use the active stairs, anchor and swell for the new broad-book tests.
- A creature hit must match the paid release, form, ordered pair and original target. The harness looks up the target by its instance ID after a killing blow. The result of the dynamic test assertion needs an explicit boolean type.
- Keep the two geometric wakes for mixed casts. Repeated Necromancy uses the articulated skull, shroud and ribs. Read reduced motion via the existing effect helper so logic-only loads avoid the game's save singleton.
- The single paid Ice then Shadow Bolt in the School Lab uses the shared floor with stone paving and glaze. Light reveals it, and Fire clears exposed ice. A single event cannot create a second surface through the dedicated pair handler. Ordinary duels and creature trials retain the dedicated Murk. Shadow then Ice keeps Nightglass.
- A splinter already queued before a Frost Cocoon forms could become embedded after the shell intercepted it. The added regression draws both spells, drains a real hit and checks the limb, the shell and the absence of a lodged piece. The test failed before the receipt guard and passed afterwards.
- A normal paid Air then Metal Bolt in the School Lab was taken by Scrapwind. The lab now launches its promised turbine. A charged preview cannot start the machine, and replaying either order cannot spend a second serial or create another body. The seven other endings and the dedicated combat actor keep their normal routes. The opposite Bolt still launches its spring glove.
- A native Raise test used Fire then Light even after that order acquired a dedicated Flare. The suite keeps that exact paid drawing and now checks the resulting flame, reveal, displacement, single hit, capped momentum and absence of a second column. It also draws Fire then Beasts through the same aim and verifies the entire native outer-prong contract, including the original warning, movement and budget checks. This order has no dedicated actor in this snapshot. Revisit the native fixture before registering it. The live dispatcher stays enabled in both trials.
- Razorleaf's four teeth were opening a sleeve on the second seat's cast without taking any cells from the opponent. Only a non-severing, bone-safe tooth from Life then Blades, on a slit it actually opened, can use the existing capped single-layer skin chip. The new far-seat check recorded zero cells before this fix and eight afterwards. The rest of the impact, mana and kick stay the same.
- The Moth Mother's lantern moves independently of the root. The Heat Mirage test shot at empty space even with a clear line. The shared creature test driver now sights the exposed lantern before drawing and at release for all Bolts in this room, using the same aim point as the campaign guide. Real input, geometry and impact checks stay in place. The dedicated regression checks both a paid optical path and a physical result.
- A follow camera in the gore demonstration could evaluate the type of a fighter after the fighter had been freed. Validate the reference first.

## Exclusions

The snapshot excludes the unpublished local boss guidance, subsequent draft pairs and the earlier experimental book-pages and alternate-symbol branches. The latter have unresolved recognition and timing issues. The obsolete voxel sound proposal, historical backups, handover material and workflow scripts remain archived. No original work branch was changed.

## Verification

Godot 4.7.2, local Windows worktree with separate saves and logs. The last two long headless replays ran concurrently with independent profiles, temporary files and logs. Editor imports and movie captures ran separately.

- Editor import succeeded after the corrections. The final logic run passed all 517 cases. The final load check covered 838 scripts with zero errors. All eight focused Wind Machine and live mixed-floor cases passed after the last edits. The full groups containing those cases, plus all fourteen dedicated Flare and Scrapwind tests, passed.
- Match entry ran for 600 frames each at boot, in a duel and against a bot. All 19 creature encounters opened for 300 frames apiece. The separate roster probe reported live creatures in each encounter.
- Four seeded full-book duels finished. Tier five won all four against tier four, in 51.342, 51.775, 31.092 and 25.467 seconds. These are smoke tests. The sample is too small for balance conclusions.
- A separate 37.87-second local film contains 1,136 decoded frames at 1600 by 900, 30 fps. The first scenes use directed effects at 12 m. The following scenes include a drawn ice rune, three blade contacts and a severed left shin. The Alchemy Toad moved 2.82 m and lost 20.8 percent of its cells. Only Ordan courtyard tracks appeared in the music trace. The entry probes and duels ran on the candidate before the last Lab corrections. The demonstration was captured again after the corrections.
- All 3,869 distinct physics cases passed across 656 registered suites, counted by suite and method against GATE.txt and GATE.min. Missing, duplicate and unexpected cases were all zero. This is the combined record across the integration and its corrections. The affected suites were rerun after each correction. Targeted reruns passed 26 Razorleaf, Heat Mirage and Crimson cases, then another 33 tests for spell hits, cloth, voxel loss and moth encounters.
- The complete two-seat replay resolved 364 casts. The separate ten-second single-Bolt check passed for every entry. The four live rooms resolved another 728 casts against the Alchemy Toad, Living Bell, Heart of the Pot and Moth Mother. The airborne replay registered a Heat Mirage hit and the target died. The harness stops sampling push when the target dies. The creature check accepts a death or a surviving target that took damage and moved. Investigate that hit during boss balance work.

## Additional observations

- The camera probe completed after the freed-fighter guard. VFX, knockback, sever, voxel loss, rune film, solid matter, courtyard and creature demonstrations completed. A second rendered run on the corrected tree again rooted the opponent and recorded three blade contacts and a severed left shin.
- The intentionally truncated save in the recovery test generated a JSON parse diagnostic as expected. Five process exits reported one to three resources still in use. Those reports remain open. The final selected suite logs contained no script errors.
- The movement of the drawn blade remains sensitive to occlusion. The filmed input sequence succeeded. An extra headless replay of the same guide rooted the opponent but only landed one blade contact and did not sever the shin. Changing the headless resolution did not resolve it. First-surface diagnostics during aiming experiments recorded real cover including a stone column, debris and even a falling hat. These experiments are not in the delivered code. Keep the sever requirement and treat repeatability as open.
- The independent damage-location audit recorded 16 FAR flags in 2,418 samples. The affected casts were Water, Earth and Metal Bursts, Air direct and Nova hits, and Arcane then Nature Novas. The closest removed cell in each flagged sample was within 29 mm of impact. The centre of the removed group went up to 127 mm off the hit line. This exceeds the audit's 80 mm lateral threshold. Leave the threshold unchanged for follow-up.
