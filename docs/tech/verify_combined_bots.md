# Combined AQ and AR bot probes · 29 December 2026

## Source and scope

Created `game/verify-combined-bots-2026-12-29` directly from `game/verify-ap-aq-ar-2026-12-29` at `e27de19165501328bfd688f9e5324e6cad40c1b8`. Its parents are AQ `47cefe818c2b81a7fc1799c137e0c78fb7c42a8d` and AR `23e58e4dc6974489ff78c40e12e3ed07380e866c`. Fetching the source again at the end of import returned the same SHA. No newer Sundial fix was available then. All games use this integrated gameplay tree.

Codex Cloud Linux x86-64, official Godot 4.7.2 ed1daf0bf. Cold headless import exited 0 without warnings or errors. The real `duel_bot_batch` runs one round per seed, tier 5 in slot 0 against tier 4 in slot 1, both using wide glyphs, 90 s cap at 120 Hz. The filters change which pair overrides are available. They leave other casts possible. These observations do not establish balance or certify any order. The separate [Sundial first-draw issue](aq_sundial.md) concerns a different probe and seed.

## Reproduction

Use a dedicated clean checkout with Python 3.10+ and the above Godot on PATH. From the project root run the following once.

```sh
d=$(mktemp -d)
HOME="$d" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" \
  godot --headless --path . --import --log-file "$d/engine.log" >"$d/output" 2>&1 &&
  python3 tools/verify_combined_bots.py
```

The runner prints a fresh temporary directory. Use `python3 tools/verify_combined_bots.py --audit DIR` on completed logs, or `--restricted DIR` for the first checkpoint. Neither audit starts games. For the original run the audit was added while the probes ran and invoked separately. Each process has its own home, XDG paths, results and logs. The checkout shares imported resources and a temporary one-worker override as in `tools/ap_cloud.py`. Four CPU equivalents, at most four concurrent probes, single-threaded scene and fixed 120 fps.

Each restricted pool and the shared full book use one process with seeds 1–12. Each skip pool uses three disjoint blocks starting at 1, 5 and 9, four seeds each. The audit checks exit status, matching console and engine logs, exact line structure, complete START settings and active lists against `data/pairs.json` (excluding metadata and solo tether), consecutive seeds, ended results, summary winners and both seats' pair keys.

## How to read the tables

Triples are **plans / launches / credited hits**, summed over both seats. Plans count pair decisions in bot history. Launches count PairCast entries recorded by the duel kit. Credited hits count landed enemy hit events tagged with the pair. A launch can generate several hits. Diagnostic projectile contacts, damage totals and generic hits taken are excluded. A dash means unavailable. A zero is an observed count. Pool totals include every active order, while the order tables focus on the twelve requested orders.

## Restricted checkpoint · 24/24

Both processes exited 0 with clean logs and exact six-order lists. All seeds 1–12 ended once per pool.

| Pool | Active | Finished | Tier 5 / tier 4 / draw | Plans / launches / hits | Round endings |
|---|---:|---:|---:|---:|---|
| onlyAQ | 6 | 12 | 11/1/0 | 53/30/13 | bleed 11, wounds 1 |
| onlyAR | 6 | 12 | 7/5/0 | 37/19/4 | bleed 11, wounds 1 |

| Order | onlyAQ | onlyAR |
|---|---:|---:|
| size+levitation | 8/6/2 | — |
| metal+size | 6/4/1 | — |
| size+psychic | 10/3/0 | — |
| psychic+size | 9/6/4 | — |
| size+metal | 12/7/4 | — |
| shadow+size | 8/4/2 | — |
| arcane+size | — | 1/0/0 |
| life+size | — | 11/5/1 |
| size+shadow | — | 10/6/2 |
| size+life | — | 7/5/1 |
| size+blood | — | 8/3/0 |
| blood+size | — | 0/0/0 |

All six AQ orders launched. size+psychic recorded no credited hit. In AR, blood+size had no plan, arcane+size had one plan without a launch, and size+blood launched without a credited hit. These are coverage gaps in autonomous play. No forced casts or replacements were used.

## Final evidence · 60/60

Checkpoint `addd3124a0542472a638dd9518328c0629ca3c02` contains the restricted results above. The tables below include those same 24 games once. All nine probes exited 0. Nine exact headers, 60 distinct (pool, seed) keys, 60 ended rounds and zero missing or duplicate keys. Console and engine logs matched with no unexpected lines, errors or warnings. An independent count from engine logs confirmed 221 plans, 124 launches, 58 credited hits and 42/18 wins. No retries, substitutions or discarded games.

| Pool | Active | Finished | Tier 5 / tier 4 / draw | Plans / launches / hits | Round endings |
|---|---:|---:|---:|---:|---|
| onlyAQ | 6 | 12 | 11/1/0 | 53/30/13 | bleed 11, wounds 1 |
| onlyAR | 6 | 12 | 7/5/0 | 37/19/4 | bleed 11, wounds 1 |
| full | 280 | 12 | 7/5/0 | 39/21/8 | bleed 7, hands 1, heart 1, wounds 3 |
| skipAQ | 274 | 12 | 8/4/0 | 46/26/15 | bleed 10, ko 1, wounds 1 |
| skipAR | 274 | 12 | 9/3/0 | 46/28/18 | bleed 12 |

| Order | onlyAQ | onlyAR | full | skipAQ | skipAR |
|---|---:|---:|---:|---:|---:|
| size+levitation | 8/6/2 | — | 0/0/0 | — | 0/0/0 |
| metal+size | 6/4/1 | — | 2/0/0 | — | 0/0/0 |
| size+psychic | 10/3/0 | — | 0/0/0 | — | 0/0/0 |
| psychic+size | 9/6/4 | — | 0/0/0 | — | 0/0/0 |
| size+metal | 12/7/4 | — | 0/0/0 | — | 0/0/0 |
| shadow+size | 8/4/2 | — | 1/1/0 | — | 0/0/0 |
| arcane+size | — | 1/0/0 | 0/0/0 | 1/1/1 | — |
| life+size | — | 11/5/1 | 2/2/1 | 1/1/0 | — |
| size+shadow | — | 10/6/2 | 0/0/0 | 1/1/0 | — |
| size+life | — | 7/5/1 | 0/0/0 | 0/0/0 | — |
| size+blood | — | 8/3/0 | 0/0/0 | 0/0/0 | — |
| blood+size | — | 0/0/0 | 0/0/0 | 0/0/0 | — |

The shared full book yielded 5/3/1 across the twelve target orders. Its only credited target hit was life+size. With AQ excluded, AR produced 3/3/1 including an arcane+size hit. With AR excluded, AQ had no plan. Across all eligible pools blood+size never appeared in a plan despite being active. size+psychic and size+blood never received a credited hit. This sample cannot explain the missing decisions or establish whether those launches made physical contact.

No same-configuration baseline was identified for these five pools on this tree. Differences between filters are observations under different registries. There was no failed probe or established changed result to reproduce.
