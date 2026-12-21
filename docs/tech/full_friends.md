# Full-client friends rooms on loopback

This check starts a dedicated authority and four, six or eight separate Godot processes. Every client constructs the whole arena and every wizard body. It uses the human input command path and ordinary ENet snapshots. The addresses stay on 127.0.0.1 and each role gets an empty, temporary user directory. No real account, address or invitation is required.

## Reproduction

Use 64-bit Python on Windows and an imported project copy. Set `GODOT` to the engine executable. Run from the project root.

```powershell
python tools/full_friends.py --clients 4 6 8 --arena lake
```

Start with `--clients 4` on a busy machine. The launcher runs sizes in ascending order and stops on the first failure or insufficient budget. Repeat the desired size to retry. Pass `--wait 300` to wait up to five minutes for three healthy samples before starting any engines. Pass `--logs` with an existing parent directory to keep the fresh output folder there. Otherwise the output goes to the system temporary directory. The console prints its location. No client processes or profile directories are reused.

| Clients | Scenario | Evidence |
|---|---|---|
| 4 | Two teams of two | Both team rounds, spells from every seat, partner survival, reset, dodge and 0–2 result |
| 6 | Two teams of three | Both rounds, local full bodies for all six seats, synchronized team scoring, terrain and elimination |
| 8 | Open arena | Knockout, protected return, dodge, bonus warning, first creature strike and timed score |

Each size produces a `report.json` plus sanitized process logs. The launcher matches each child PID and live ENet ID to the authority's seat list. Each player must see every wizard torso in its local scene on at least two different pose sequences per round. Every seat must emit a real recognized Bolt on the authority. The report checks layout hashes, per-seat score and knockout state. The open-arena check also compares creature identity, authoritative impact time and exhibit activation where present. A missing seat, partial replica, engine error, disagreement or timeout fails the run.

## Limits

The existing friends probe scripts the knockouts and skips idle portions of the open-arena clock. This checks command handling and state replication. It cannot measure network quality between homes, gameplay balance, rendering performance or independent human play.

The launcher boots at most two new engines at once. All wait outside the network session until the group is ready, then sign in one at a time. Preflight and runtime checks monitor both available physical memory and Windows commit headroom. The launcher reserves 4096 MiB, estimates at least 1280 MiB per process and checks an additional arena budget before connecting. This requires at least 10496, 13056 or 15616 MiB of available RAM and commit for four, six or eight clients respectively. Actual requirements can be higher. Exit 3 and `status: deferred` indicate a capacity stop. A deferred run does not count as passed. Any interrupted size can be rerun in fresh disposable profiles.

Run the report validator's synthetic checks from the tools directory with `python -m unittest test_full_friends`. They exercise the acceptance rules without starting Godot.
