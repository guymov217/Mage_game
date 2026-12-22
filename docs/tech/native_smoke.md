# Native playtest smoke checks

Run from the matching source checkout on each x86-64 target with Python 3.10+
and a trusted local [portable build](portable_playtest.md). Give the **single
platform folder** and a fresh report directory outside both the bundle and
checkout. Linux needs the executable bit on `Ordan.x86_64`. No editor, Steam
login, network address, installations or downloads are needed.

```text
python -B tools/native_smoke.py --bundle ../playtest/windows --out ../smoke-win
python3 -B tools/native_smoke.py --bundle ../playtest/linux --out ../smoke-linux
```

## Select a subset

```text
python -B tools/native_smoke.py --bundle ../playtest/windows --out ../quick --mode practice --mode trial --mode school-lab
python3 -B tools/native_smoke.py --bundle ../playtest/linux --out ../ice --mode coop --trial devouring_cloud
python3 -B tools/native_smoke.py --bundle ../playtest/linux --out ../trials --all-trials
```

Selection replaces the default matrix. Repeat `--mode` and `--trial` for
additional entries. `--all-trials` takes the free encounter IDs in
`data/creatures/encounters.json` in order. Each starts separately, without
the academy campaign's room, puzzles or progress. Avoid combining
`--mode trial` with `--all-trials` as both select `ink_drops`.

## What the default checks establish

Each row below requires an actual room-start event in a fresh script receipt,
followed by an exit recorded as `left`. The duel observer starts at the fight
phase. The co-op observer must see the first battle wave too.

| Mode | Recorded room | Required detail |
| --- | --- | --- |
| practice | practice | Academy spell lab in the courtyard |
| lesson | lesson | First lesson in the courtyard |
| spell-practice | spell_practice | Standalone courtyard practice |
| trial | trial | Free ink_drops encounter at index 0 |
| duel | duel | Courtyard with 2 seats |
| school-lab | school_lab | Library with 2 seats |
| party | party | Greenhouse with 4 seats |
| teams | teams | Alchemy lab with 6 seats |
| open | open_arena | Graveyard with 8 seats |
| coop | coop | Frozen lake solo at difficulty 2, wave 1 |

The remaining defaults `boot`, `first-run`, `title`, `maker`, `hub` and
`grimoire` count as **startup_only**. Their receipts prove the game observer
started and shut down cleanly. The recorder has no way to establish which
menu appeared. No run counts as human coverage, a successful cast, a round
played or progress. Check controls, rendering, audio, save migration, real
multiplayer and comfort separately.

## Isolation and failure reports

The checker verifies the complete bundle before launching and again after the
last run. This compares the digest of the exported PCK and the manifest list
of the 13 Ordan recordings checked by the pack builder. The transfer manifest
does not establish who produced an executable. Only run your own trusted build.

Every mode gets its own process, headless at 120 fixed frames per second,
a frame limit and a 120-second wall timeout (override with `--timeout N`).
The child has fresh profile and temp paths, an allowlist of OS variables,
`ORDAN_QA_CAPTURE=script` and `ORDAN_MUSIC_TRACE=1`. No host, queue, join,
LAN or Steam commands are selected. In bot training `--duel-friends` supplies
the local seat count. The launcher provides no OS-level network sandbox.

Keep the report directory local. Each mode gets combined console output,
an engine log path and an isolated profile with its QA JSONL receipt.
`summary.json` records each result and whether final verification succeeded.
Inspect individual logs if an engine exits nonzero, times out, reports an
error or leak, lacks its version banner or produces a receipt inconsistent
with the request. A legacy music path, Wrecksmith marker or unknown score
trace also fails. A headless path can legitimately trace zero cues. Hearing
the music and checking transitions still require a rendered run.

Exit 0 means every requested check passed, 1 means one or more modes failed,
and 2 means setup or bundle verification failed. The launcher continues with
later modes after an individual failure.

## Fixture tests

```text
python -B -m unittest discover -s tools -p test_native_smoke.py
```

These tests intercept process launches and feed synthetic receipts, logs,
timeouts and transfer errors to the checker. They never start the game.
