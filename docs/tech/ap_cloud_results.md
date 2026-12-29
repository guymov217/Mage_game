# AP cloud batch · 29 December

Linux, Godot 4.7.2 ed1daf0bf. Scoped evidence only. No full gate, visual review, listening test, network or performance acceptance. No change to the verified roster.

First parent starts at Porter `09df1aa8e7ce59393ccafd6270eb63b0a049edef`. Merge `8d330fd` preserves `21f99883faa21cf52ce950cc14a8101c96ebaa34` including `dfca491` and AP-five evidence `d3fac7a2f05b3b02f110324774c79b4746c8066b`. Merge `b3ca3b0` adds Behemoth `70c981e9e042703add34b29b3a2cc3198298db50`.

## Reproduce from the project root

```sh
mkdir -p .godot
d=$(mktemp -d "$PWD/.godot/import-XXXXXX")
HOME="$d" XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d" XDG_CACHE_HOME="$d" APPDATA="$d" LOCALAPPDATA="$d" \
  godot --headless --path . --import --log-file "$d/engine.log" >"$d/output" 2>&1
python3 tools/ap_cloud.py only all skip bones bots guards shared draw spark lens control logic
```

Cold import took 98.849 s. The runner creates a temporary one-worker override in a clean checkout, uses four processes at most and isolates saves, reports and logs per stage. Each stage name selects its command in `tools/ap_cloud.py`. Common flags are `--headless --single-threaded-scene --fixed-fps 120 --path .`. Each result.json records argv, elapsed seconds, count, errors and exit status. Concurrent times overlap.

## Evidence after the Behemoth merge

All 12 stages exited zero in 1,288.244 s overall. Passed 153 distinct physics methods and 528 logic tests, 144 first draws and 36 completed games. The extra bones rerun is excluded from totals. One NaN-to-null warning came from deliberately malformed input in test_ten_thousand_garbage_values_always_clean.

A = `87f2bb68e52dcc022b01f515a5b2a37642370468` for processes started before the motion lookup fix. B = `35577b19425ac46a596269aba79bfe65a0b06191` for later processes. All completed logs below were checked with B's verifier. The bot games and bot suites ran on A.

| Stage | Coverage | Count | Seconds | Source |
|---|---|---:|---:|---|
| bones | Behemoth and Bone Porter | 19 | 220.361 | A |
| bones rerun | Same, after motion fix | 19 | 224.895 | B |
| guards | Five independent checks and music catalog | 6 | 246.281 | B |
| spark | Felled Tree and Spark Fork | 20 | 159.384 | B |
| lens | Hanging Lens and Waxing | 19 | 144.515 | B |
| shared | Provenance, necromancy pose, wave 3 AP | 26 | 128.830 | B |
| control | Duel controller, spell and blade walls, duel pose | 22 | 44.992 | B |
| bots | Pair bot, duel bot, mixed defense | 41 | 689.857 | A |
| draw | First attempts | 144 | 291.697 | B |
| only | 6 AP orders, tier 5 wins 8–4 | 12 | 693.897 | A |
| all | 268 orders, 6–6 | 12 | 670.079 | A |
| skip | 262 orders, 10–2 | 12 | 623.623 | A |
| logic | Pure suites | 528 | 332.906 | B |

Behemoth immunity expired at 4.308 s. Only stomp 2 of 3 toppled the victim (3.317, 4.542, 7.033 s). The 15 wall comparisons at 12 m peaked at 0.392524 overlap rounded up.

Six orders × eight forms × seeds 12/24/36 (noise 0.16/0.28/0.40) produced 144 unique exact paid launches through live input without retry. This measures release only. Scripted Imbue setups separately needed a second candidate four times in spark and twice in guards.

Wide book, tier 5 vs 4, seeds 1–12, 90 s cap, both seats combined. In AP-only games Bone Porter, Behemoth, Waxing, Felled Tree, Spark Fork and Hanging Lens recorded 4/5/6/4/1/5 releases and 1/1/4/2/0/0 hit events respectively. No AP release occurred in the full pool. These small samples do not establish balance.

## Earlier failures and reruns

- Fixed array lookup, bot coverage, runner binding and sorted catalog expectations before running. On `c96a382`, guards passed 5 and failed 1 in 228.803 s on JSON null. `074e5ce` rejects configured fallbacks and accepts absent ones. Music passed alone in 16.220 s and guards passed 6/6 in 306.724 s. All five tracks remain pending.
- Logic on `074e5ce` ran 528 tests in 490.898 s with one compile failure group (7 messages). Moving colors on `f26a2ba` exposed another dependency path (528 tests, one group, 8 messages, 522.525 s). Reverted that move. Reading motion preferences through the enclosing court removes the pure geometry dependency on Courtyard and Save. Rune sigils passed 9/9 in 59.408 s and pose 4/4 in 21.090 s.
- Stopped superseded bot processes when Behemoth arrived (7 bot checks, 4/3/0 games). Excluded those results. The runner now reports missing headers as failures. Each selected suite is registered once. Eight added methods raise the gate minimum from 5025 to 5033.
