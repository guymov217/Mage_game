# Automated School Lab Bolt coverage

This local Stage 8 diagnostic follows a stroke from the player's wand to the
other wizard. It records releases and impacts separately. The ordinary
`test_school_picker` suite checks canonical recognition and `test_phase8_pairs`
checks the grammar and contact models. This slower probe exercises those paths
inside live, offline duels and stays outside the test gate.

## Run from the project root

Use an imported checkout, Python 3.9 or newer and the project's Godot binary.
Wait for any other gate run using `override.cfg` to finish. Set `GODOT` or pass
`--godot` with the path to the engine. Choose a new local output folder outside
the project for each invocation. The launcher starts headless, sequential
processes and creates separate profiles under that folder.

```powershell
python tools/spell_route.py --first 29 --count 8 --out ../bolts-sample
python tools/spell_route.py --batch 16 --out ../bolts-full
```

Start with the eight-case sample to estimate run time on this machine. A full
pass needs 812 fresh duels. The default process limit is 600 seconds per batch,
adjustable with `--timeout`. Smaller batches reduce the work to repeat after an
interruption. Omitting `--count` runs from `--first` through case 812.

* Cases 1 through 28 follow the school order in `data/schools.json`.
* Pair number `29 + 28 * (subject - 1) + (payload - 1)` uses the one-based
  numbers above. Fire twice is 29, Fire then Water is 30, Water then Fire is
  57, Blood twice is 406 and Chaos twice is 812. Order and repetitions matter.
* The hand model advances over skipped plans using the same seed as the
  canonical guide suite. For a particular problem, supply its case number and
  `--count 1`. There is one attempt per case and no retry on a miss.
* A completed batch appends its verified rows to `observations.jsonl` and
  updates `summary.json`. Resume from the first unchecked case in a fresh
  folder. For example, if the last completed case was 64, use
  `--first 65 --out ../bolts-next`. Keep the same game revision for comparisons.

The launcher exits with 0 when every case landed a blow or verified a phantom, 1 for a
completed run with gameplay gaps, or 2 for execution or evidence failures.
Inspect the affected `batch-*/engine.log` and its private profile on failure.
The summaries list picker denials, runtime refusals and other gaps separately.
A refusal can follow a misread ending. Compare `symbols`, `glyphs`, `ending`
and `form` before diagnosing a school restriction.

## What counts

Each case starts a new Academy School Lab match in the courtyard's clear lane
about 12 m apart. The second wizard is a living, stationary practice opponent.
Both bow. The picker supplies the normal one- or two-symbol vocabulary. The
probe follows the Bolt guide even for a lone Earth, whose introductory hint
also teaches Raise. A script drives `CasterInput.press/look/unpress` through
the local player's seat on the 120 Hz physics clock. It waits with the
paid spell charged, aims the camera at the opponent's torso, then taps the
wand hand. An intervening arm or robe may take the blow. Each room starts
with normal resources and no carryover. The probe grants no progress.

The [local playtest observer](play_coverage.md) sees the human input seat and
records the session as automation through `ORDAN_QA_CAPTURE=script`. The
launcher validates the receipt independently with `qa_coverage.py` and joins
by session and attempt. Receipt milliseconds are elapsed wall time. The
observation's simulation ticks use 120 ticks per second. Each credited impact
requires all of the following.

* One local draw followed by one matching release in an offline lab attempt.
  The duel ends by leaving. Echoes, repeats of an earlier spell, extra casts
  and unrelated receipts fail this check.
* Clean, forward recognition of every expected symbol in order, the correct
  Bolt subject and payload, and the actual mana or blood payment. Blood can
  pay entirely from debt.
* The same cast and its own primary projectile, first contact on the opposing
  wizard, positive transferred momentum, a corresponding merged blow and a
  matching landed event. A flake, prop, Ward or picture alone earns no hit.
* For mixed standard Bolts, the ordered mixture must be attached. For lab
  Bolts, the shared reaction order and strength budget must agree. Repeating
  the same glyph triggers a single double reaction. Chaos resolves to a
  deterministic school for the selected seed.

## Delayed projectiles

Run each of cases 506, 559 and 775 with `--first N --count 1` and a fresh
`--out` folder. Gravity then Water drops a water projectile after the mark.
Both Space and Beasts orders can produce a bite. Its physical school is
Beasts even when Space was drawn first. A stationary target in this probe
does not fire into the gate, so Beasts first exercises the fallback bite.

The stock opponent starts near the back wall. The wall can prevent an exit
behind them for Space then Beasts, case 559. Preserve that result. Use
`--first 559 --count 1 --gate-space` in a separate folder to test an open
exit. Only that fixture positions the opponent about six metres away before
the draw. It still checks the actual exit, aim and hit. The initial placement is six
metres. During the draw the characters can move, so the receipt checks for
five to seven metres at release and records the actual distance. The row and summary
record the fixture so a later review cannot count it as a twelve-metre hit.

For these orders, check the paid event's `launch_ticket`, its `launch_serial`
and the first body's `piece_serial`. At 120 Hz, `spawn_ticks` counts from
release to observing that body. `travel_ticks` includes the wait and ends
at first contact. The summary counts `delayed_hits` as a subset of hits.
When reviewing archives from before these mechanics, `legacy_subject_bolts`
counts historical direct shots separately. A historical hit establishes
no evidence for the later attack.

## Read the measurements

An Illusion-first missile is a special case. Its phantom body must stop on the
target with zero impulse and no landed blow. The probe asks the lab's bot
perception hook for the shifted target. An Illusion double needs projected
echoes, while a Light payload must dispel the decoy on that contact. These
are counted separately under `verified_phantoms`. A stationary dummy gives
no evidence of how an opponent would react to a decoy.

Use `python tools/spell_route.py --review ../bolts-full` to recheck the
completed batches read-only without launching the game. Older probes stopped
at zero impulse. For Illusion they can verify contact and the ordered reaction
only. Those remain `no_transfer` in the gaps and count separately under
`contacts_only`. Rerun case 22 and cases 617 through 644 for the decoy check.

The summary counts exact releases and confirmed hits separately for singles
and pairs. The observation rows include recognition accuracy, drawing time,
payment, flight ticks, impact part, first contact impulse and the merged blow
in newton-seconds. Blood lost, displacement and the change in attached voxels
are sampled 30 simulation ticks after contact relative to launch. Those
differences can include body motion and other secondary effects. Compare
similar body parts before investigating outliers. One scripted strike cannot
establish long-term damage, successful defenses, visual readability, fun,
human recognition rates or competitive balance.

The local Python fixtures exercise evidence rejection and the launcher without
starting Godot. Run `python -m unittest discover -s tools -p test_spell_route.py`.
