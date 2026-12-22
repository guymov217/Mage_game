# Local playtest coverage

Ordan can record what happened during an individual traversal. The recorder is off by default. It reads no save files, makes no network requests and grants no progress. A normal play session still uses the game's usual save.

## Run one session

Use the project’s usual Windows environment. Start a separate game process for each test. Set `GODOT` to the engine executable. For a first-time playthrough, use a clean test profile or a fresh OS user directory. Replaying rooms on an existing character also generates real room events.

```powershell
$env:ORDAN_QA_CAPTURE = "person"
try {
    & $env:GODOT --path .
} finally {
    Remove-Item Env:ORDAN_QA_CAPTURE -ErrorAction SilentlyContinue
}
```

Choose `person` for a human tester, `agent` for an independently controlled desktop session, or `script` for a scripted baseline. The same variable works with an ordinary graphical launcher. The test gate never records. Headless launches, probes, script-controlled clocks and detected movie runs go into the automation group even if another label was selected. To measure the scripted campaign runner, set `ORDAN_QA_CAPTURE=script` before launching it. Its evidence stays inside that runner's disposable profile.

One new `session-*.jsonl` file is written under `user://qa_coverage` per opt-in process. Each file has a random ID, elapsed milliseconds and a sequence of events. The recorder stores no names, account identifiers, addresses, device identifiers, raw mouse paths, keys, save contents or chat. It retains only the in-memory stroke instance number long enough to match drawing to release. Keep only the local files needed for review. Removing the coverage folder leaves the save intact.

The [native smoke checker](native_smoke.md) also opts into
`ORDAN_QA_SCREEN=1` for its headless script processes. This permits one
`screen` event in the initial slot of a fresh session. Its only added
fields are fixed `entry` and `screen` identifiers. The observer verifies
the actual live controls before emitting the event. Ordinary coverage
sessions, probes and the test gate leave screen tracing off. The receipt
reader still supports older gameplay sessions without this optional event.
Only the smoke checker requires it for the six screen routes.

## Summarize locally

Run from the project root with Python 3.9 or newer. The default Windows profile uses the following location. Supply more than one directory to review multiple profiles.

```powershell
$receipts = Join-Path $env:APPDATA "Godot/app_userdata/Ordan/qa_coverage"
python tools/qa_coverage.py $receipts
python tools/qa_coverage.py $receipts --json
```

The first command shows the session, chapter, Rector and spell totals. The second adds each beat's starts, losses, wins, early exits and unfinished attempts, room sizes, arenas, co-op waves by difficulty, forms, schools and exact glyph order. A nonzero exit flags inconsistent files or conflicting copies. Identical session IDs count once. Invalid records never add coverage.

## Read the evidence

* A trial starts when its live director is attached. Its result comes from the director's resolution signal. The Rector and other duels start on the first fight phase, and their results come from the match verdict. Forfeits, early exits, unfinished games and Rector rematches have separate labels.
* A chapter counts as completed in one session only after each of its beats was won in order, with a verified local spell release on every winning attempt. The complete-route metric adds a victory in the normal Rector exam. A restart creates another session. Two partial traversals can cover all beats across the team without qualifying as a single complete route. No graduation stamp is read.
* A spell release must match a local stroke start, release and the actual cast leaving the wand. Cancelled strokes, fizzles, backfires, echoes and unpaired events are separate. A release does not prove a hit. A network replica may receive the result without a locally verifiable cast. Bot and remote-seat casts are excluded.
* A wave start requires observation of the live battle. A clear requires an increase in the actual cleared-wave value. The last wave alone earns no credit for skipped observations. The catalogue includes experimental schools and forms. Availability varies by mode. Fire then Water and Water then Fire are separate orders, as are repeated glyphs.
* A source label is a declaration. One file records one process, and separate files do not prove distinct people or independent agents. Keep assigned testers, their observations and manual review separate. Readability, comfort, humor, difficulty, perceived fairness and network quality require direct feedback. This tool supplies no automatic grade for them.

## Checks

Run `python -m unittest test_qa_coverage` in the tools directory for the report fixtures. The game’s `-- --test test_play_coverage` suite checks the live drawing path and room exit handling in memory without producing playtest files.
