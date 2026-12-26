# Ordan · Continue development here

Checkpoint BX, 26 December 2026. The integration snapshot for this change is `integration/2026-12-26-bx`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-26-bx <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Current scope and next playable milestone

Focus on game content and systems. Use targeted checks of the changed mechanics with isolated saves. Release work, recordings, general audits and full independent play campaigns are deferred. Preserve the player's saves, existing music, and the distinction between story progression and the optional lab.

- **6 · Multiplayer.** A player sees their own prepared form, then the actual result even for repeated casts. On guests, use the owner's authoritative cast notice, not the opponent's wand. The last local input pilot used loopback-style HUD data. Check latency on two machines separately.
- **7 · Campaign.** The star and short floor trail lead to one contact for the first unfinished chapter, then the Rector. Talk with E, press F5 to resume directly or use F4 and Tab for optional classes and trials. Test from the four arrivals and verify that the marked pupil's action resumes the bookmark without granting a seal.
- **8 · Magic.** Flick and release for Bolt, hold at its tip for 0.35 s for Ray. Small terminal hand tremors stay within the hold. A charge before the flick is separate. Continue work on unique reactions in the local school lab. It has 784 ordered inputs, not 784 individually finished implementations. Keep single-school balance, the existing dedicated spell handlers and the Illusion decoy's appearance.
- **Private Windows playtest.** Use Play_Ordan with the separate academy_playtest.json profile. The December 22 BU package predates these fixes. Packaging and test receipts stay local.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_cast_readout,test_duel_pose,test_duel_hud,test_order_guide,test_enemy_mirage,test_story_guide,test_living_classes,test_ordan_hub,test_lectern_clue,test_academy_path,test_ending_hand,test_ending_help,test_tip_meter,test_duel_charge,test_duel_aim,test_held_guide,test_book_flow,test_spell_practice,test_ordan_casting,test_lesson_slate,test_cast_preferences,test_duel_controller,test_compile,test_mirror_garden
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BX. This is a source checkpoint.

| Snapshot | Changes and verification |
| --- | --- |
| [BH](https://github.com/guymov217/Mage_game/commit/f0a37c929af2acd53b3a30bf1fffd6708d144570) | Ink rain counters. 1,820 tests in 363 suites passed on the frozen source. 17 Windows checks and 17 Linux checks through WSL on the same machine. |
| [BI](https://github.com/guymov217/Mage_game/commit/8e27b74fccd648490adf09ba8a1d57388a7407c0) | Charged practice diagrams and localized drawing action. 48 focused tests. |
| [BJ](https://github.com/guymov217/Mage_game/commit/57501903e408e4d57628c0ef4f43de162df595f5) | Ink on exposed Foldling seams. 72 focused tests. Ward overlap compared at 12 m. |
| [BK](https://github.com/guymov217/Mage_game/commit/17302c57567af0f08bf6eef5d9af35236c5406be) | Charged Sound Nova can set up an aimed Earth Bolt on exposed Mirror limbs. Lightning and Shadow wire states are distinct. 59 focused tests. |
| [BL](https://github.com/guymov217/Mage_game/commit/d6ede0dc3546357477aab2ebb73a12cf50363f02) | Summoner-specific single, enemy and triple Illusions. 62 focused tests, a separate rendered identity check and two staged, paid cast sequences per costume. Light dispersed the three images before expiry. |
| [BM](https://github.com/guymov217/Mage_game/commit/3f254937de7f08c085dac25e96e63f7c8f5507cf) | 82 focused tests. Guest Nova opening and a moving target crossing a paid Lightning → Shadow wire with controls. A scripted fresh profile reached the seal after all 35 steps, one loss and five game launches. |
| [BN](https://github.com/guymov217/Mage_game/commit/7159ac73e3a5c5ef54cb6d7988b7765730d3668f) | Tower exercises with optional paired practice, two Marks, steered Trawl, Crab shuffle, and held-ring timing. First focused run 99 passed, second run 59 passed including overlap. No claim of full coverage. |
| [BO](https://github.com/guymov217/Mage_game/commit/a9ead0cd4c334c7eab3919a01e1b7ffce035db9b) | Reversed Gravity and Telekinesis order, original hand interrupted, recovery and counters. Ghost moth lure and hunter pursuit. 47 focused tests passed, then 7 focused checks after the Echo guard. |
| [BP](https://github.com/guymov217/Mage_game/commit/17f8b08159c82e0e2fbcafa389706268bbba19be) | 74 focused tests passed across 15 suites. Paid casts moved the chapter 3 kernel to 2.50 and 6.90 m from 4.90 m. Practice covered the twelve cards, Ward, one-spend interception, cover, loose pages and steam along the line. |
| [BQ](https://github.com/guymov217/Mage_game/commit/c022ff595e3e057e127c0113bb362a048178c595) | 63 focused tests passed across 16 suites after restoring the dedicated Tome hint and timer. Includes fifth-placement doubles from a local ledger, scroll progression, lectern, co-op pose recovery, Nature, delayed Thunderclap and Static contact with wet cloth, metal and a hand. No public servers or independent online players. |
| [BR](https://github.com/guymov217/Mage_game/commit/5bb1ee6a48a7dcadcefcddefd584e1fe0777d286) | 61 focused tests passed across 15 suites. The Water follow-up spent 1.43 extra mana on one joint. A 0.6 s facing Ward cleared the mark for 15 durability with no control fee. A paid Time Bolt extended the Ink Whale opening from 2 to 4 s and Earth hit at 3.375 s. Short-party guard, cover, dodge and missed-pose recovery tested locally. |
| [BS](https://github.com/guymov217/Mage_game/commit/68c41f931b3ca80f3fecccf6916574ff4b434096) | 69 focused tests passed across 16 suites. A visible Lightning release followed by a fresh copy produced a saved study page. Steam, a held glyph and a misaddressed packet did not. Air then Gravity moved the target 1.08 m in the test. The reverse order dropped a flying Bolt. The canal path cost 14.56 mana for Metal. Both group and solo lantern shots passed on one machine. |
| [BT](https://github.com/guymov217/Mage_game/commit/06543b82428ee1168852d431376d8861071a3554) | 61 focused cases passed across 17 suites. Five paid rival openings and player replies. A tower riddle, Lightning copy and return changed one reader. Tested a pre-existing portal flag and a new crossing during Time Orbit. Close strikes recorded one contact or zero with Ward. Partner movement, cancellation and guest recovery tested on one machine. |
| [BU](https://github.com/guymov217/Mage_game/commit/ef6eea829c1dbdb8bdca01065a954d41cc161a72) | 23 focused tests in 6 suites. The new Windows x64 playtest passed a pack audit with 13 Ordan cues and six isolated launch checks including the academy, lesson, eight-seat arena, wave one and school lab. A separate Vulkan launch played theme_own and exited cleanly. Screen receipts come from the headless checks. No full campaign or human playtest claim. |
| [BV](https://github.com/guymov217/Mage_game/commit/cf97e7f5ed34b993664f2b3416ad1abd4177da3d) | 69 focused tests passed across 20 suites on one machine. All five tower answers reflected real paid shots, including both mouse mappings. A wrong answer stayed a normal block. Tested the root shock, both Space and Arcane orders, simultaneous steam fields, a blocked line and guest removal. No independent online players. |
| [BW](https://github.com/guymov217/Mage_game/commit/267f2769832b6e2ddf10bfe32203fcf8cab554c6) | 94 distinct checks across 23 suites passed in two focused runs, with compilation repeated after adding the bell. A prepared Telekinesis shot stopped a hard wave 10 bell from 7.9 m after 0.30 s in a four-seat fixture. A second-seat rescue reached a local replica. Tested the physical letter, a low Echo shot blocked by cover, advanced exam returns, tower reader and Ice Tether. One machine only. |
| BX | Tip hold recognition, live Bolt / Ray meter, result labels and story pupil guidance. 105 focused tests passed. A further 20 passed after caption polish, including repeats. Checked the hub, journal, conversation, meter and result in rendered frames. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
