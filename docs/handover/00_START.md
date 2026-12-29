# Ordan · Continue here, Claude Code

**29 December 2026, 22:47 Israel · 453 of 756 ordered pairs verified.** The count includes 285 earlier approvals and 168 focused local approvals. 303 remain, including one paused. The last film covered 358–407. Next film at 457, in 4 new approvals. No full merge test yet.

## Open the right checkout

This documentation branch carries the handover only. The current code is in the existing local Git worktrees on the development machine. The remote source branch alone is behind. Do not start from this branch's game files or from the old handover.

1. At the local Codex project root read the last entries of `work/ordan_continuity.md`. Run `git -C outputs/Mage_game worktree list`. Find `focusRelay29BB` on the dedicated development drive. Check `git status -sb` and `git log -3 --oneline` in the named worktrees. Preserve newer edits and active runs.
2. From the project root run `python -B -X utf8 work/ordan_combo_status.py` to read the private evidence ledger. Run `python -B -X utf8 work/qaLine27/nextBV29/retry_be.py --plan` to review just the failed methods in completed jobs. Inspect live logs while the other jobs finish. Do not relaunch the preceding tests.
3. If a worktree is missing, recover the pinned refs from the local Git common directory. A verified incremental backup beside the local and evidence directories, `Ordan-resume-453-BE3.bundle`, contains AW, AX, AT, AY, BA, AZ, BB, BC, BD, BE and BF below. It requires `a6145c9b7599bf7a340a58fb196ec5a42562b53a` from `origin/game/aq-ar-proof-2026-12-29`. Run `git bundle verify <bundle>`, then `git bundle list-heads <bundle>`. Fetch selected refs into fresh recovery branches only. Backup SHA-256 `a6ea469f25dc675653a0ebed2edf1c54bf070812ec386411bb66e287f166347e`. Evidence and the orchestration scripts stay on the development machine.

## Completed

BR and BS are closed. Final receipts `brlast`, `bsthree` and `bslast` added nine ordered pairs. The last three were Telekinesis → Illusion, Illusion → Telekinesis and Lightning → Illusion. All 178 targeted methods passed after repairs, plus 288 paid drawing trials, two controls, 72 audio cases and 28 duels. Hollow Wand now releases the actual held wand. The reviewed source is in `067405c49551f51bc78f788956906f644d03f309`. AT4 is a later camera-only change carried into AY.

**BT and BU complete under focused testing.** Six BT orders were added at 22:17 and six BU orders at 22:19. Both orders of Sound with Fire, Water, Earth, Air, Telekinesis and Blades are in the count. No additional full-game checks were run.

- The 178 targeted methods, 168 physical rows, 24 auxiliary cases and 30 Wall comparisons passed. An opposing pair of paid Clapstones impacts no longer cancels in the hit queue. Same-face impacts still merge. Ward blocks the airborne Ground Wave and the separate stone jolt can still arrive. Fire Front and Tremor Hand walls are easier to distinguish at 12 m.
- BA5 corrected one rounded Fire → Sound Imbue. All 288 paid drawing cases and both opposing Bolt and Rune controls passed. AX2 closed 72 live audio cases and 32 bot duels. AY4 closed 48 camera cases including held beams. Siren's Wall now records the real cut, flinch and ringing post. Temporary selectors were removed in AZ5.
- These are joined results from the pinned local revisions below. The source was carried into BB after checking all ten imported paths. Do not cherry-pick the camera, audio and repair branches again.

## Resume here · BV and BW

**All 48 new scripts compiled. No new Chaos orders have been approved yet.** Both orders of Chaos with Fire, Ice, Water, Earth, Telekinesis and Air were staged on BB0 `91057cadcc41492a186d2754dc109aee64aa4442`. BB1 includes the paid contact point for the Flood and Cyclone cards, a local name fix in Landslide, and explicit types for the wind ray and water floor. Use the local refs below.

- All six BB1 jobs closed. The two drawing batches produced 287 correct casts in 288 paid attempts. The remaining Ice → Chaos Nova (seed 36) became Burst. BF captured this one misread and removed its observer. The BF2 retry passed the Burst control but still missed Nova. Inspect the accelerating exit after the third loop and the earlier cut, then retry only those two inputs. BF2 is experimental.
- The initial gameplay jobs selected 43 methods for follow-up, with 28 individual field cases. Use the filtered plan in `nextBV29/retry_be.py`. Keep clean results. Check who actually struck a coat, the true landed debit on physical pieces, allied targets, and the paid card at impact. BE2 is committed locally with 22 affected files and temporary test selectors. Both first BE2 jobs stopped before gameplay. A scoped compiler check found a duplicate child parameter in `tests/pair_wave_kit.gd` at line 89. BE3 moves that callback to a typed helper. The standalone compiler cannot load the game singletons. Check the in-game logs for the two submitted queues (BE3stone then BE3cold, BE3flow then BE3wind). After they close, handle the nine deferred methods for fire and Pool Reading. Preserve the distinction between actual blindness with shove and physical injury. Remove temporary selectors after the repairs.
- BC1 has the live audio and duel jobs. BD1 closed with 18 of 24 shots passing both mechanical and image checks. BD2 corrected the Skater breaking its own fresh ice and the clap retiring its own parent Wall. The five affected captures and the new BW queue are in progress. Reserve the remaining Chaos → Water Ray visual retake for BD3. Inspect `nextBVSound29/proof_bc.py --status` and the BD1 results before adding work. These are submitted jobs, not approvals. Confirm the actual native actor and original opponent impact, budget and counterplay for each rolled card.
- The 408–457 video is four approvals away. The private cut list already contains 46 orders and 184 shots. Use exactly the next four additions, then check all captions against the actual effects and verify held Rays and audio before delivery.

| Worktree | Branch | Pinned local commit |
|---|---|---|
| AW | game/bt-bu-focus-2026-12-29 | 990a113625bf0c49b13b57ba05a78002d0785e2c |
| AX | game/bt-bu-sound-2026-12-29 | 9a10d43455fe4819e41ec478b1144a415d702ee1 |
| AT | game/br-bs-contact-2026-12-29 | daf85d856b007d39dd02ad8839cfa8af1087dbce |
| AY | game/bt-bu-contact-2026-12-29 | f1fe41aae3d6da65625a33eebdd33bb2e8a86280 |
| AZ | game/bt-bu-repairs-2026-12-29 | 091c388a5ce324ddee8b64d483e94c9a88da9da4 |
| BA | game/bt-bu-pen-2026-12-29 | 7d7dd464312ae4d998b39271a3b815ce4e19c651 |
| BB | game/bv-bw-focus-2026-12-29 | 7f56dc590a3f558a5516674c21b17648a0bdca44 |
| BC | game/bv-bw-sound-2026-12-29 | de58e08c005c18bc1fee8f35e330f083fcc07a76 |
| BD | game/bv-bw-contact-2026-12-29 | 645fb434d6661e04557d0645299eca02b56fb8d9 |
| BE | game/bv-bw-repairs-2026-12-29 | 41227d2330fd6fba1d8c8b46cfb4721ada77b675 |
| BF | game/bv-bw-pen-2026-12-29 | a96bbfb3458630424661e7f2f86840e1edf679a8 |

## Rules for each completed task

Update this page on `docs/ordan-resume` and the private continuity log with the tested commit, result, remaining failures and next action. Check for newer commits before writing. Keep all game data, isolated saves, recordings and test caches on the development drive. Never upload them.

Only run new, repaired or directly affected cases in Godot 4.7.2. Count an ordered pair once after all eight forms work with imperfect game input, paid casts, real contact at the struck body part, a distinct useful opponent effect, counterplay, balance, visuals and sound. Do not fabricate supporting hits. Record reviewed receipts with `work/ordan_combo_status.py --record`. Keep drafts separate. Reserve a single full regression for final integration. Leave main and the integration schedule untouched until then.

Send a concise Hebrew progress update about every ten minutes. At every 50 new approvals and at completion deliver a new gameplay video and images including sustained Rays, a one-sentence Hebrew explanation per effect and only the original Ordan score.

[Earlier design and development notes](https://github.com/guymov217/Mage_game/blob/10deac01c23c0cf5c3cbd91d8ce8413c95e9a552/docs/handover/00_START.md) are historical background.
