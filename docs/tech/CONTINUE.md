# Ordan · Continue development here

Checkpoint BQ, 22 December 2026. The integration snapshot for this change is `integration/2026-12-22-bq`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-22-bq <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Current scope and next playable milestone

Focus on game content and systems. Use targeted checks of the changed mechanics with isolated saves. Release work, recordings, general audits and full independent play campaigns are deferred. Preserve the player's saves, existing music, and the distinction between story progression and the optional lab.

- **6 · Multiplayer.** On wave 5 of co-op, the Forgotten Lecturer asks one question in each half. Copy the glowing Fire or Earth glyph and fire a clean Bolt at the lecturer within five seconds. The first correct reply interrupts that lesson and refunds its mana. A direct hit earns extra wear. The second swing, other enemies, cover and Ward still matter. Short social round 2 features a crab sidestep. Use the same game code on both peers. Map evaluation stays separate from the normal ladder. Next, add counterplay for the Living Spark.
- **7 · Campaign.** Eight chapters, 34 stops, the Rector and 20 Master trials exist. In chapter 3 a Gravity Bolt lowers the Devouring Cloud at the risk of a heavier downdraft. Levitation lifts it and breaks the gust. Both feed it. In chapter 4 a Nature Bolt pins a bookmark for 1.5 s so Fire is easier to land. Aim Nature at a committed lava strip for up to two seconds of safe footing on one lane. In chapter 6 a Necromancy Bolt on the glowing remains of a spell-killed moth lures one other hunter. Next, develop the Time school against the Ink Whale.
- **8 · Magic.** Use F2 in the local school lab to try Lightning then Sound. Fire near a runner. A flash precedes a moving shock wave that cover, Ward or an Air Bolt can stop. Sound then Lightning instead plants a charge on a direct hit. Wetness, metal or contact can discharge it. Reach stone with a free hand to ground it. The lab reads 28 schools and 784 ordered inputs. Only some have dedicated interactions. G or PgDown and PgUp browse twelve practice exercises including Earth and Air Orbit and Air Tether. Advanced forms in practice and the local lab have separate rules from story and network duels. Continue with more Marks and defensive responses. Only Illusion copies the summoner. The chapter 7 glass boss keeps its own appearance.
- **Progression.** Each new promotion above Initiate in a settled ranked match offers an early scroll if one is still locked. A jump of two ranks can yield two scrolls. Both ladders share permanent rewards. The library lectern hints at the next available exercise. Open the book with B, trace the glyph and optionally win the one-round challenge. Story bookmarks and character power do not change. Five academy doors have eleven independent riddles and optional practice. Learning by copying an enemy in combat remains open.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_compile,test_coop_lecture,test_rank_scrolls,test_folio_nature,test_lectern_clue,test_school_storm,test_coop_counter,test_coop_tome,test_coop_floe,test_atlas_boss,test_atlas_leaf,test_atlas_coach,test_ink_scrolls,test_scroll_duel,test_queue_view,test_hub_league
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BQ. This is a source checkpoint.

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
| BQ | 63 focused tests passed across 16 suites after restoring the dedicated Tome hint and timer. Includes fifth-placement doubles from a local ledger, scroll progression, lectern, co-op pose recovery, Nature, delayed Thunderclap and Static contact with wet cloth, metal and a hand. No public servers or independent online players. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
