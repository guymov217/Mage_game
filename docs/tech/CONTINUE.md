# Ordan · Continue development here

Checkpoint BM, 22 December 2026. The integration snapshot for this change is `integration/2026-12-22-bm`. Later integration commits may supersede this page. Confirm with Git before starting. The default branch intentionally lags development.

## Recover the working state

1. On the existing machine open the checkout with `project.godot` inside `outputs/Mage_game`. Read `git status --short --branch`, `git log -5 --oneline --decorate` and `git diff --stat`. A quota stop can leave local edits ahead of a commit. Preserve any such edits and inspect them before switching branches. Check for another running editor, tester or agent on those files.
2. When online run `git fetch origin` and `git branch -r --list "origin/integration/*" --sort=-committerdate`. Check the recent candidates for this document and verify ancestry with `git merge-base --is-ancestor origin/integration/2026-12-22-bm <candidate>`. An exit code of zero means the candidate includes this checkpoint. Read the newer copy of this page if present. A separate integration job also produces branches. Do not assume that the first name in the list contains every line of work.
3. Start a fresh work branch from the confirmed integration commit. Leave `main` and published snapshots intact. The original [Claude handover](https://github.com/guymov217/Mage_game/blob/docs/handover/docs/handover/00_START.md) explains the workflow at an earlier date. Read [CLAUDE.md](../../CLAUDE.md), the [design](../DESIGN.md), the [current roadmap](implementation_roadmap_he.md) and the [independent play procedure](agent_play_he.md).
4. If available outside this checkout, the local continuity log is `../../work/ordan_continuity.md`. Read its tail for test processes, local evidence and work in progress. On a new computer use the committed sources and reproduce the checks. Local captures, private packages, caches and automation state do not travel with a Git clone.

## Next playable milestone

Prioritize a current end-to-end candidate. Work in parallel on separate files, with one lead responsible for merging, Godot and packaging. Maintain these distinctions when reporting progress.

- **6 · Multiplayer.** First reproduce the [held ring becoming Burst](phase4_network_he.md) at simulated 120 ms. Do not relax the cost or Perfect threshold. Local competitive duels, teams, open fights, cooperative waves and cups exist. A long local 50-games-per-mode run is on an older revision. Five earlier open-game failures were replayed after changes. Check new failures on current code, verify reconnects, spectator and rating flows, and test across machines when available. A local pair of processes cannot establish internet performance.
- **7 · Campaign.** Eight chapters, 34 stops, the Rector encounter and 20 Master trials are present. Repeat the scripted route with the other hand, include optional trials, and verify the ending after another restart. Review chapter timing and difficulty, academy activity and optional counters. First-time player feedback still belongs to Guy.
- **8 · Magic.** The local lab has 28 schools. Drawing all 784 ordered pairs checks recognition. Continue evaluating tactical usefulness, clarity at 12 m, physics, counters and cost in actual encounters. Keep lab-only effects out of ranked rules until separately tested. Illusion copies the summoner's visible gear and pose. The chapter 7 Mirror Double remains a separate glass boss.
- **9 · Release work.** Profile the long library load and first spell stalls. Check controller, accessibility, languages, audio, saves and clean installs. Keep Ordan music only. Produce private Windows and Linux builds. After independent development, run multiple agents from the beginning through completion on separate saves, using the real UI where possible. Split additional coverage across modes, arenas, schools, co-op, menus, accessibility, saves and local networking. Record blockers, fun, clarity, difficulty, timing and evidence, fix issues and replay. Keep scripted runs, agent runs and human results separate. Store publication, purchases and public services require separate approval.

## Evidence and repeatable checks

Use Godot 4.7.2, Jolt at 120 Hz. Use fresh scratch user data, never a player's save. The following PowerShell example assumes `GODOT` points at the executable. Run from the project root in a fresh test shell.

```powershell
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("ordan-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:APPDATA = $scratch
$env:LOCALAPPDATA = $scratch
& $env:GODOT --headless --single-threaded-scene --path . --editor --import
& $env:GODOT --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_compile,test_mirage_look,test_enemy_mirage,test_mirage_choice,test_double_perception
```

Check exit codes, errors and individual assertion totals. For complete checks use the suites registered in [GATE.txt](../../tests/GATE.txt) and its matching [minimum](../../tests/GATE.min) in an isolated checkout. The most recent fully verified test package was built from BH. It predates BI through BM. Recheck both bundles on the current source.

| Snapshot | Changes and verification |
| --- | --- |
| [BH](https://github.com/guymov217/Mage_game/commit/f0a37c929af2acd53b3a30bf1fffd6708d144570) | Ink rain counters. 1,820 tests in 363 suites passed on the frozen source. 17 Windows checks and 17 Linux checks through WSL on the same machine. |
| [BI](https://github.com/guymov217/Mage_game/commit/8e27b74fccd648490adf09ba8a1d57388a7407c0) | Charged practice diagrams and localized drawing action. 48 focused tests. |
| [BJ](https://github.com/guymov217/Mage_game/commit/57501903e408e4d57628c0ef4f43de162df595f5) | Ink on exposed Foldling seams. 72 focused tests. Ward overlap compared at 12 m. |
| [BK](https://github.com/guymov217/Mage_game/commit/17302c57567af0f08bf6eef5d9af35236c5406be) | Charged Sound Nova can set up an aimed Earth Bolt on exposed Mirror limbs. Lightning and Shadow wire states are distinct. 59 focused tests. |
| [BL](https://github.com/guymov217/Mage_game/commit/d6ede0dc3546357477aab2ebb73a12cf50363f02) | Summoner-specific single, enemy and triple Illusions. 62 focused tests, a separate rendered identity check and two staged, paid cast sequences per costume. Light dispersed the three images before expiry. |
| BM | 82 focused tests. Guest Nova opening and a moving target crossing a paid Lightning → Shadow wire with controls. A scripted fresh profile reached the seal after all 35 steps, one loss and five game launches. |

After each tested milestone, update the branch pointer, evidence, unresolved findings and next action here. Commit source and tests on a work branch and verify the corresponding integration tree. Keep generated videos, user data, private paths and machine-specific log files outside Git.
