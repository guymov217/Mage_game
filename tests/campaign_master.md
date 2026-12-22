# Master combat replay

Run all 20 Master rooms or replay individual fights with the same scripted controller. This opt-in diagnostic runs separately from the normal test suites and GATE.

## Run

Use Python 3 and Godot 4.7 in an imported project. From the project root in PowerShell, set `GODOT` to the full engine executable path and run either command.

```powershell
python tests/campaign_master.py
python tests/campaign_master.py --rooms 7 13 15 16 18 20
```

Room numbers start at 1 and run once each in the requested order. Supply `--godot` to override the engine path or `--logs` to choose an existing parent directory outside the project. The default parent is the system temporary directory.

Each launch creates a fresh `campaign-master-*` directory. Only the child process uses it for profile data and temporary files. The game starts with `--probe campaign_master` and a disposable process-specific test save. The probe checks the redirected profile and test path before starting. One headless process resets that test profile, the physics world and the random seed between rooms. It opens each selected encounter directly through `AcademyCourse` in expert mode, without acquiring a bookmark or replaying earlier rooms as prerequisites.

## Read the trace

The launcher prints each result and keeps the full `master.log` in the new directory. Each `MASTER_OPEN` pairs a one-based Master index with the zero-based story fight used to choose input. `CAMPAIGN_ACTION` records intent and `CAMPAIGN_CAST` records an actual spell release. A release can miss. Room 16 defeats the Echo by cancelling partial drawings in range, so zero casts and `MASTER_CANCEL` events are expected.

`MASTER_RESULT` includes the outcome, simulation time, turns including waits, walks, gestures, casts and cancellations. A failed fight also reports the player's position and mana, the latest status and remaining opponents. A defeat or a limit of 64 physics seconds or 380 turns leaves the following rooms eligible to run. `MASTER_SUMMARY` lists failures. The launcher returns a nonzero exit status on a loss, a missing or inconsistent record, an engine error, or the 30-minute process timeout. Rerun any failed index with `--rooms` to investigate.

## Scope

The policy can read enemy poses, memories, attack clocks and weak points. It sends keyboard and mouse events through `campaign_hand.gd` at 120 Hz. The game handles drawing recognition, aim, movement, costs, collisions and victory. The replay checks for a working combat solution. Unlocks, saved progress through the hub, visuals, audio and human difficulty require separate checks.
