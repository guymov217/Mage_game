# Ordan · Continue development here

Checkpoint BV, 22 December 2026. The integration snapshot for this change is `integration/2026-12-22-bv`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-22-bv <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Current scope and next playable milestone

Focus on game content and systems. Use targeted checks of the changed mechanics with isolated saves. Release work, recordings, general audits and full independent play campaigns are deferred. Preserve the player's saves, existing music, and the distinction between story progression and the optional lab.

- **6 · Multiplayer.** In casual 2v2 or 3v3, watch for two feathers on steam. Two teammates can clear one screen early by firing Air Bolts at the same spot within 0.8 s. Both shots must cross that field with clear lines. Timing, cover and mixing are authoritative. Guests use the existing field removal. Ranked matches, cups and Open Arena keep their own rules.
- **7 · Campaign.** Eight chapters, 34 stops, the Rector and 20 Master trials exist. Shoot a root of the Pot Heart with Lightning to stop its stab or ankle pull for 1.5 s. Water on the roots first doubles this to 3 s. There is a 1.5 s recovery before another shock. The glass, seed and heart puzzle still matter. Continue with alternate physics solutions to the atlas and more opponent-specific counters.
- **8 · Magic.** In the local F2 lab, Space then Arcane draws a foe in and fires out from the fold. It can consume a nearby Space gate. Arcane then Space drops the shot from overhead. Move after the warning, seek a roof or aim Ward up at least 45 degrees. The lab recognises 28 schools and 784 ordered inputs. Many pairs still rely on shared effects. Continue with school-specific forms, counters and impacts. Only Illusion copies its caster. The chapter 7 glass boss retains its own appearance.
- **Progression.** After the first stamp at each tower, T or gamepad X offers a rival lesson. Observe and copy a real release for the early scroll. Return to the same door for up to three attempts to turn the rival's shot around. Hold Ward, trace the displayed bare answer with the drawing button, release that button on gold and keep Ward facing the Bolt. The temporary reply only works under Ward. A paid reflection saves a separate book mark and refunds half the price once. No permanent power change. Next bring that same school identity to the Rector's advanced shots.
- **Private Windows playtest.** The supplied Windows build is still BU. Use its Play_Ordan launcher to select the separate academy_playtest.json save. Source work after BU is outside that build.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_compile,test_tower_guard,test_rival_lesson,test_tower_rival,test_rival_ink,test_rector,test_team_gust,test_team_battle,test_team_hud,test_greenheart,test_pot_seed,test_pot_trellis,test_pot_lightning,test_school_implosion,test_late_ledger,test_pressure_ledger,test_school_picker
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BV. This is a source checkpoint.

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
| BV | 69 focused tests passed across 20 suites on one machine. All five tower answers reflected real paid shots, including both mouse mappings. A wrong answer stayed a normal block. Tested the root shock, both Space and Arcane orders, simultaneous steam fields, a blocked line and guest removal. No independent online players. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
