# Ordan integration CA

This branch starts at main a130c20ad386d4b568938694ea90ea60355cff93. It preserves the previous BZ integration and adds these published tips, in order.

| Branch | Commit | Scope |
| --- | --- | --- |
| integration/2026-12-26-bz | 9a5702f347e0dd3fc7c4be8567e2fba51441ead8 | Prior campaign, local and network modes, combat, pair titles and rendering |
| game/longer-fights-2026-12-25 | 751b61fb27369bee9f2ec48c01ba11e87cad2e29 | Boss acts, readable cues, root movement and the suspended pot |
| game/pairs-wave3p-2026-12-26 | 8b40021bc2781a48093194637b6e81c3129abd8b | Dedicated combinations through P, field book and gesture controls |
| game/people-walk-2026-12-25 | 6af6937230e530669fdcdd88724581e67e759680 | Campus walkers, collision, navigation, school symbols and the journal |

The snapshot is specific to these commits. The experimental book pages and alternate symbol branch were left out. The latter has unresolved recognition and timing regressions. Backups, old workflow and audio experiments, handover notes, and local pair work after P are outside this snapshot. No main or source branch was updated.

## Integration decisions

- Keep the story journal and next destination consistent across all eight chapters, including Lio. Physical pupils may block a walker. Their capsules must never become spell targets, sight blockers or collision for lesson decorations.
- Keep both the ordered spell names and encounter-specific reactions. A new stone must follow Fire in the book fight. A second phase cannot spend the same whale hit. Anchor the lecturer's desk while its owner recoils.
- Use the current glyph vocabulary for live and network reads. Keep archived raw drawing samples isolated from the new templates. Preserve the hook when the wand reaches the caster off centre, and reject a retraced line as a flat ring. If every learned profile rejects a crooked drawing, allow a close runner-up with the same winning shape only within the mixture band. Never upgrade that draw to a clean cast. The original mana assertions and thresholds remain.
- Check every ordered school loadout against the independent paid-pair test roster and rune definitions, including repeated schools and the partial Fire then Nature entry. The Levitation scroll earns the full Lantern set only with its partner.
- The storm tells a player about draining Ice only while there are charges during the closed eye phase. The hail boundary takes priority outside the eye. Check the plain and story rules separately. In the ink vault the hit signal now follows the lifetime of the leech's brain. Play the initial pair within its original limit and then fight all three additional tides with normal controls.
- In the mirror fight, the bolt can carry through the robe directly over a marked limb. Score the closest aligned live mark in the same physical radius. An orbiting shard absorbs a shot on its own surface. In the camera regression, move back and aim between the fork and the arm instead of firing through the intercepted shard.
- In the controller lesson, the tutor was substituting Telekinesis then Earth for the requested Ray while the player drew. Reserve the tutor for the lesson. Tests cover the actual Ray boundary on both sides of a network round trip, the meter, a paid counter-Ray, and winding the stick in a live collision.
- Route Black Ice in the school lane through the paid Nightglass body. One payment cannot also launch a second school projectile. Preserve the ground and stride conditions in class. Keep the existing open duel slip threshold.
- Check the ink whale's clock separately from surfacing. The player has to stand on the sealed lid to get the opening. Earth is due when the whale actually surfaces dazed.
- A Cold Twist fan could miss a creature whose closest foot was outside the fan. Trace the exposed surface inside the original reach and fan angle. A misread Bolt is now held and discarded in the instant-form test, and an unrelated death cannot earn credit. On the replay Cold Twist Burst removed 526 cells from the toad, and Permafrost Nova removed 1,345.

## Verification

Godot 4.7.2 stable on Windows, private save directories, single engine process, fixed physics ticks. Editor import and the standalone logic run were repeated on the final code. The physics run used the explicit filenames in tests/GATE.txt, up to eight suites per process. Each method is counted exactly once. The totals combine the initial run with complete reruns of affected suites after repairs.

| Check | Observed |
| --- | --- |
| Final import | Completed |
| Logic | 498 passed |
| Physics | 3,063 unique methods across 554 files in 73 groups. Zero missing or duplicate method names after retesting. Previous floor 3,037. |
| Bot sample | Four of four duels finished. Tier 5 vs tier 4, all pairs available, seeds 1 to 4. Three wins for tier 5 and one win for tier 4. |
| Film | A 38.03 s local review clip at 1600 by 900 and 30 fps. 1,141 frames decoded, no blank frames. |

For reproduction, run the editor import, then the headless tests/run_suites.gd entry point. Use the main scene with --fixed-fps 120 -- --test and comma-separated exact filenames from tests/GATE.txt including the .gd suffix. Reproduce the bot sample with --fixed-fps 120 -- --probe duel_bot_batch 5 1 --count=4 --pairs --only-pairs=all.

The initial run left 21 methods without passing results. Original outputs were preserved locally. Full groups with known failures were repeated for mana, physical students, school runes, the story and scroll prompts, the two hunts, the bell class, the mirror, and cloud height. For the later groups, the rechecked suites were test_ink_hourglass, test_prism, test_pair_bot, test_ending_hand, test_tip_meter, test_school_murk, test_beam_contest, test_beam_stick, test_beam_exam, test_pairs_wave1b and test_pairs_wave1d. The newer complete suite results replace their earlier results. No failed methods are omitted. The ledger matched every test method declared by the 554 scripts. The subsequent groups ran with the repaired code.

The local film is from the integration during development. It includes an arena demonstration, a triggered frozen rune and a drawn blade strike on a shin, and a creature impact. The director and stroke generator provide repeatable input. These are automated checks. No separate computers, human difficulty assessment, or balance conclusion are implied.

Five physics processes reported one to three resources still in use on exit. The save recovery probe deliberately wrote invalid JSON and loaded the backup. An earlier run logged stale lambda captures during death or cleanup. The leech callback and veil and beast lifetime checks were fixed and those suites repeated. Exit diagnostics remain open for investigation.
