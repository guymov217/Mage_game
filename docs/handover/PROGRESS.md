# Ordan • 20 December 2026 • playable integration

Start at [integration/2026-12-20-b](https://github.com/guymov217/Mage_game/tree/integration/2026-12-20-b) at [`f70e678b`](https://github.com/guymov217/Mage_game/commit/f70e678bbce3ef7d410d6c295d52acbbee93e076). The fetched Git tree is `55c7caa2f54e3895de72917c9d9b5d19a2ea2271`. The remote commits combine local development steps. Use the published heads below for checkout. The shorter checkpoint IDs in the original chapter cards can refer to local steps.

Guy authorized publishing to new branches only. Keep existing refs, including `main` at `9814e7a6`, unchanged. A local six-hour check compares active work with the latest integration while the device is available. When gameplay changes land, carry forward the previous fixes on a fresh integration branch, test the combination, and record its results. Skip unchanged runs. Do not restart the former scheduler.

## Play with Godot 4.7.2

Import the project first. Launch normally for language, title, character creation and the academy. On Duel or Training press **F** to enter the offline match. Esc pauses, a confirmed forfeit counts as one loss, and returning to the dais requires another F for a rematch. For a standalone match run `godot --path . -- --duel-bot 2 1` (Student, seed 1). The direct entry bypasses the academy.

With a right-handed wand, click right to bow, then hold right to draw an M with a short outward flick. Release to charge a bolt, aim, then click right to fire. Hold the empty hand's button for the Ward. Move with WASD and dodge with Shift. The standard round lasts 90 seconds, with the final test at 60. Two wins decide a match, capped at three rounds. At timeout the player who lost fewer voxels wins the round. Equal damage is a draw.

## What joined the build

| Remote head | Work carried forward |
|---|---|
| [combat/knockback-gpt](https://github.com/guymov217/Mage_game/tree/combat/knockback-gpt) `d014027` | Simultaneous impacts, recovery, stable single-voxel contacts and ordinary kick damage. 109 pure and 548 distinct physics checks passed. |
| [integration/2026-12-19-a-gpt](https://github.com/guymov217/Mage_game/tree/integration/2026-12-19-a-gpt) `7d5ce646` | Saved solid-matter work with those fixes, rubble and renderer cleanup, audio and torso recovery. 260 pure and 758 distinct physics checks passed. |
| `game/duel-core-gpt` `456d4d50` | Step 0c tracking base only. Excludes the five temporary worktree links. Superseded after the first combined checks exposed failures. |
| [game/duel-offline-2026-12-20](https://github.com/guymov217/Mage_game/tree/game/duel-offline-2026-12-20) `b71fca7f` | B → A → C → D. Ward, dash and injuries, draw then aim, round controller, HUD, playback and an opponent using the actual player controls and recognizer. |
| `integration/2026-12-20-b` `f70e678b` | Academy roundtrip, title and maker, courtyard, bodies and severing, physical spells, rune sigils and forms, creature framework and both ordinary groups, sound director, approved mixes and voices. Includes the latest corrections below. |

The [branch table](02_branches.md#published-branch-coverage-on-20-dec-2026) checks ancestry. The two backup branches, the old workflow scripts and the original handover stay separate. The archived voxel sound treatment was rejected. Keep the approved sound mix. Integration of an experimental form or creature does not open it for ranked play or imply art approval.

The combined work counts each Ward contact once, preserves direction and push share, clears rune scars, releases Burst contacts during room transitions, and avoids invalid rendering and shape requests. A named foot-tracking method becomes invalid with its trap, so a lingering rune effect does not call a freed object. The bot reviews charged shots at the pace of its hand, checks the sightline to the trace and the orb independently and delays its observations. The two advanced ranks wait for their mana reserve to recover at close range, avoiding repeated attempts that can wound their own casting arm. A replay label is localized across 16 languages. A tied match can show its score above the last round's outcome. The camera and the aim ray share the same obstruction checks, including alternate sweeps when pressed under a slab.

## Evidence and reproduction

- Import and pure checks ran on the candidate with `godot --headless --path . --import` and `godot --headless --path . --script res://tests/run_suites.gd`. All 414 passed.
- The physics campaign ran the 160 suites from `tests/GATE.txt` in groups of eight at 120 Hz, with one worker per process and isolated saves. After fixes and selective reruns there were 969 passing method lines, 11 repeats and **958 distinct expected IDs, zero missing**. The minimum is 958. This is aggregate evidence across revisions. Repeat the complete gate on a clean checkout before promotion.
- The final duel and spell group passed 36/36, including repeated decision history, body victories, both match verdicts, replay timing and 272 HUD strings across 16 languages. The title, maker and academy group passed 22/22. After the camera and mana changes, the alternate order with aim, bot, HUD, match, hub and camera passed 47/47. The seven-school rune group passed 14/14 after retaining the old viewport world through the test swap. The pure run preceded only this three-line physics-test cleanup. The pure suite still notes the expected Foldling palette conflict with the Ward. Keep the live palette review open. These overlap the gate. Both orders gave Archmage at least two body wins over Initiate in three 45-second rounds. Exact long-round outcomes varied by suite order. The five-second seeded decision test passed. Full long-run determinism remains open.
- `godot --headless --path . --fixed-fps 120 -- --probe duel_acceptance` runs five six-second Scholar vs Student rounds and a separate simulated mouse round. The integrated run produced two wins for Student and three draws. Mouse input produced fire, ice and earth bolts and no probe failures. The mouse round drew. These short rounds check control paths. Longer gated fights recorded hits, wounds and knockout outcomes.
- `godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie duel.avi -- --probe duel_vs_bot` records two Scholars on real controllers, seed 17. The film deliberately caps the match at two 30-second rounds with a 20-second final test threshold. The rendered match ended 1–1. The replay identifies Fire Lance. The recording covers 2,306 frames at 1600×900. It was captured after the camera change, before the close-range mana and rune callback fixes.
- Local videos and contact sheets are separate from source. The earlier court montage uses scheduled effects, followed by a drawn shot at a toad. The knockback film isolates the impacts. Neither establishes how the live mouse feels.

## Next checks

1. Run `duel_bot_ladder` and `duel_bot_beginner` as headless probes. Report 20 seeds per adjacent pair and 20 against the beginner, including draws, timeouts and win rates. Keep them separate from the gate.
2. Play the normal match by hand. Check replay framing, visibility by torches and cover, and camera recovery in moving debris. The movie writer returned success but reported four leaked ObjectDB instances and two resources still in use during engine shutdown. Verify the remaining references with verbose movie capture. Some tests also intentionally inject invalid save data or rejected network messages. Investigate unexpected diagnostics separately.
3. Finish the round 3 knockback review. The second camera lost the head near 24.1 seconds, the fountain occluded the view at 32.1–32.6 seconds, and the small hit at 12 metres still needs confirmation. Keep the remaining drawn-cast, rune, form, creature and voice reviews open. Follow Parts 4–7 for the outstanding boss groups and art decisions.
4. Online matchmaking, Steam and ranked play remain outside this offline milestone. No source branch or main promotion has been authorized.
