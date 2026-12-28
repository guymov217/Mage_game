# Faster feedback for ordered spells

Use the same Godot executable and imported checkout as the failing run. Set GODOT to the Godot console executable.

## Replay the failed drawings

```
python -B tools/recheck_pair.py --log path/to/run.log
python -B tools/recheck_pair.py --draw rear_edge nova 24
```

The first command reads the failed TRIAL records from the original first-draw probe. The second selects a particular input. Repeat --draw or pass several --log paths to replay more than one. IDs are BOOK keys. Valid seeds are 12, 24 and 36. A single Godot process handles the requested attempts in order, once per distinct ID, ending and seed. Each attempt creates a new match. The diagnostic inherits the original gesture, live caster, mana and release checks. A wrong but paid release is a failure.

## Check a repaired combat case first

```
python -B tools/recheck_pair.py --log path/to/scope.log
python -B tools/recheck_pair.py --first test_pairs_rear_edge.test_all_endings_on_a_moving_toad --include test_pair_bot
```

The log option recognizes failing test names. Repeat --first or --include to add cases or complete suites. All methods of each selected suite run. The runner puts the affected suites first and moves the requested methods to the start of their suites. It retains the seed derived from the full method name, new physics world, save reset and error checks. A missing requested test fails the run. Compilation and setup failures require the original command. The wrapper reports elapsed time as soon as a selected outcome arrives and fails on missing or duplicate results.

## Combine a failed drawing and a combat case

```
python -B tools/recheck_pair.py --log first_draw/run.log --log combat/scope.log
```

Run from the checkout containing the fix, its BOOK entries and the matching test files. Both logs share one Godot launch. Each drawing still uses a fresh duel. After the final teardown the test runner creates a new physics world and resets the save and seed for each method. Requested methods come first **within each suite**. All methods of that suite finish before the next suite starts. Missing, duplicate, extra or misordered results fail verification. A failed DIAG_ONLY line can itself be replayed. Use --timeout to change the 3200 second limit for this child process.

A paid launch is a check of the last event. Keep the independent tests for a single payment, the target, the effect and its counterplay.

## Keep the release checks independent

A targeted drawing prints DIAG_ONLY. The full first-draw inventory only accepts TRIAL records. The priority setting only applies to the child process started by the wrapper. Run the normal gate in its default order for certification, including all forms, close and distant targets, opposing guards, the complete drawing set, bot matches and footage review. Do not add a diagnostic result to the verified total. These commands produce fresh local feedback and do not publish changes.
