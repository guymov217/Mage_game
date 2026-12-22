# Ordan · Continue development here

Checkpoint BT, 22 December 2026. The integration snapshot for this change is `integration/2026-12-22-bt`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-22-bt <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Current scope and next playable milestone

Focus on game content and systems. Use targeted checks of the changed mechanics with isolated saves. Release work, recordings, general audits and full independent play campaigns are deferred. Preserve the player's saves, existing music, and the distinction between story progression and the optional lab.

- **6 · Multiplayer.** Choose Open Arena with 6–8 wizards. At 48 s, shoes and arrows warn nearby mutual partners before one sideways hop. Either partner can raise Ward, dodge or jump. Walls, protection on return and blocked landings keep both out. This beat skips creature entrances and the end of the match. The short social rounds still have the crab step and the reflected spark. In co-op wave 10, two clean Earth Bolts open the Mother of Moths' lamp. Douse it with Water, or aim Water during the last 0.9 s before launch. The next vortex has 60 percent of its usual push and does not drain mana.
- **7 · Campaign.** Eight chapters, 34 stops, the Rector and 20 Master trials exist. In chapter 2 start the mill with Air. A Metal Bolt can slide it 2.5 m so an Earth Wall reaches the grate from the bank. At each of the five academy doors, solve one riddle to see the student demonstrate the local rival's glyph. Return with a successful copy and that student's book sprouts wings. Reduced motion gives a static example. Continue with alternate counters and interactions that reward paying attention to what the opponent is about to do.
- **8 · Magic.** In the local school lab select Time alone and draw an hourglass followed by a wide, flat loop underneath. Amber clocks slow a crossing shot to 30 percent speed for up to one second according to the power share. Chaos breaks a clock and Ward stops its close strike. A new portal redirect owns the exit velocity. Air then Gravity still casts a cone, while Gravity then Air drops a delayed downdraft. The lab recognises 28 schools and 784 ordered inputs. Many pairs still rely on shared effects. Continue adding school-specific forms and counters. Only Illusion copies the summoner. The chapter 7 glass boss keeps its own appearance.
- **Progression.** After the first stamp at a tower, press T or gamepad X there for one local round. F2 or Y opens the separate school lab after a correct answer. The five rivals demonstrate Lightning, Metal, Shadow, Life or Arcane. Watch the clean paid release, then draw and fire that glyph in the same life and round to obtain an early grimoire page. The rival can repeat once before resuming normal play. Copying, rank prizes, tracing, scroll challenges and chapters have distinct records. No power upgrades. Add further counter lessons in which the new school changes how the fight plays out.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_compile,test_hour_orbit,test_school_orbit,test_school_portals,test_school_picker,test_party_dance,test_party_rules,test_party_return,test_rival_lesson,test_rival_ink,test_tower_rival,test_tower_lesson,test_tower_pupils,test_paper_flight,test_clapper_class,test_observatory
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BT. This is a source checkpoint.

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
| BT | 61 focused cases passed across 17 suites. Five paid rival openings and player replies. A tower riddle, Lightning copy and return changed one reader. Tested a pre-existing portal flag and a new crossing during Time Orbit. Close strikes recorded one contact or zero with Ward. Partner movement, cancellation and guest recovery tested on one machine. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
