# Ordan · Continue development here

Checkpoint BN, 22 December 2026. The integration snapshot for this change is `integration/2026-12-22-bn`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-22-bn <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Current scope and next playable milestone

Focus on game content and systems. Use targeted checks of the changed mechanics with isolated saves. Release work, recordings, general audits and full independent play campaigns are deferred. Preserve the player's saves, existing music, and the distinction between story progression and the optional lab.

- **6 · Multiplayer.** A crab warns and sidesteps in the second short social round. Both peers need matching game code. Retain checks for ordinary timing, team play and open arena. Two recorded guest input schedules now preserve the held Nova and receive the normal accuracy discount. Do not infer general WAN parity. Continue gameplay work on competitive map eligibility, cooperative encounters and social counterplay.
- **7 · Campaign.** Eight chapters, 34 stops, the Rector and 20 Master trials exist. Five tower doors now offer eleven glyph riddles. Use E at a door, draw, then Enter for the next question or F2 for a one-round lab pairing. The latter returns to the same door. The marks on the doors neither grant power nor bypass scrolls. Next, add a tactical opportunity in the chapter 6 moth hunt.
- **8 · Magic.** In local practice, G reveals two more Mark exercises after Imbue. A single Bolt triggers an Air gust or a Telekinesis grip. Earth and Arcane clear the corresponding mark. In the offline school lab, C then X can drag a Trawl by aiming after landing on the ground. Next, develop the downward palm for X then C. Keep the stationary lab, story and multiplayer rules separate. The lab accepts 28 schools and 784 ordered inputs. The advanced endings and bespoke physical interactions still need work. Illusion copies the caster. The chapter 7 glass boss keeps its own appearance.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_compile,test_party_crab,test_motion_marks,test_tower_lesson,test_school_trawl,test_duel_held_ring,test_guest_precision
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BN. This is a source checkpoint.

| Snapshot | Changes and verification |
| --- | --- |
| [BH](https://github.com/guymov217/Mage_game/commit/f0a37c929af2acd53b3a30bf1fffd6708d144570) | Ink rain counters. 1,820 tests in 363 suites passed on the frozen source. 17 Windows checks and 17 Linux checks through WSL on the same machine. |
| [BI](https://github.com/guymov217/Mage_game/commit/8e27b74fccd648490adf09ba8a1d57388a7407c0) | Charged practice diagrams and localized drawing action. 48 focused tests. |
| [BJ](https://github.com/guymov217/Mage_game/commit/57501903e408e4d57628c0ef4f43de162df595f5) | Ink on exposed Foldling seams. 72 focused tests. Ward overlap compared at 12 m. |
| [BK](https://github.com/guymov217/Mage_game/commit/17302c57567af0f08bf6eef5d9af35236c5406be) | Charged Sound Nova can set up an aimed Earth Bolt on exposed Mirror limbs. Lightning and Shadow wire states are distinct. 59 focused tests. |
| [BL](https://github.com/guymov217/Mage_game/commit/d6ede0dc3546357477aab2ebb73a12cf50363f02) | Summoner-specific single, enemy and triple Illusions. 62 focused tests, a separate rendered identity check and two staged, paid cast sequences per costume. Light dispersed the three images before expiry. |
| [BM](https://github.com/guymov217/Mage_game/commit/3f254937de7f08c085dac25e96e63f7c8f5507cf) | 82 focused tests. Guest Nova opening and a moving target crossing a paid Lightning → Shadow wire with controls. A scripted fresh profile reached the seal after all 35 steps, one loss and five game launches. |
| BN | Tower exercises with optional paired practice, two Marks, steered Trawl, Crab shuffle, and held-ring timing. First focused run 99 passed, second run 59 passed including overlap. No claim of full coverage. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
