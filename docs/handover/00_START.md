# Ordan · Continue here, Claude Code

**29 December 2026, 22:20 Israel · 453 of 756 ordered pairs verified.** The count includes 285 earlier approvals and 168 focused local approvals. 303 remain, including one paused. The last film covered 358–407. Next film at 457, in 4 new approvals. No full merge test yet.

## Open the right checkout

This documentation branch carries the handover only. The current code is in the existing local Git worktrees on the development machine. The remote source branch alone is behind. Do not start from this branch's game files or from the old handover.

1. At the local Codex project root read the last entries of `work/ordan_continuity.md`. Run `git -C outputs/Mage_game worktree list`. Find `focusRelay29BB` on the dedicated development drive. Check `git status -sb` and `git log -3 --oneline` in the named worktrees. Preserve newer edits and active runs.
2. From the project root run `python -B -X utf8 work/ordan_combo_status.py` to read the private evidence ledger. Inspect `work/qaLine27/nextBV29` for the latest projection. Do not relaunch the preceding tests.
3. If a worktree is missing, recover the pinned refs from the local Git common directory. A verified incremental backup beside the local and evidence directories, `Ordan-resume-453.bundle`, contains AW, AX, AT, AY, BA, AZ and BB below. It requires `a6145c9b7599bf7a340a58fb196ec5a42562b53a` from `origin/game/aq-ar-proof-2026-12-29`. Run `git bundle verify <bundle>`, then `git bundle list-heads <bundle>`. Fetch selected refs into fresh recovery branches only. Backup SHA-256 `50fa1dd55b6b10a855bd2dc1f1983d0290450a9146d9ad25b3947ec14311a4c0`. Evidence and the orchestration scripts stay on the development machine.

## Completed

BR and BS are closed. Final receipts `brlast`, `bsthree` and `bslast` added nine ordered pairs. The last three were Telekinesis → Illusion, Illusion → Telekinesis and Lightning → Illusion. All 178 targeted methods passed after repairs, plus 288 paid drawing trials, two controls, 72 audio cases and 28 duels. Hollow Wand now releases the actual held wand. The reviewed source is in `067405c49551f51bc78f788956906f644d03f309`. AT4 is a later camera-only change carried into AY.

**BT and BU complete under focused testing.** Six BT orders were added at 22:17 and six BU orders at 22:19. Both orders of Sound with Fire, Water, Earth, Air, Telekinesis and Blades are in the count. No additional full-game checks were run.

- The 178 targeted methods, 168 physical rows, 24 auxiliary cases and 30 Wall comparisons passed. An opposing pair of paid Clapstones impacts no longer cancels in the hit queue. Same-face impacts still merge. Ward blocks the airborne Ground Wave and the separate stone jolt can still arrive. Fire Front and Tremor Hand walls are easier to distinguish at 12 m.
- BA5 corrected one rounded Fire → Sound Imbue. All 288 paid drawing cases and both opposing Bolt and Rune controls passed. AX2 closed 72 live audio cases and 32 bot duels. AY4 closed 48 camera cases including held beams. Siren's Wall now records the real cut, flinch and ringing post. Temporary selectors were removed in AZ5.
- These are joined results from the pinned local revisions below. The source was carried into BB after checking all ten imported paths. Do not cherry-pick the camera, audio and repair branches again.

## Resume here · BV and BW

Use `game/bv-bw-focus-2026-12-29` at `91057cadcc41492a186d2754dc109aee64aa4442` as the clean base. Check for newer commits first. Next up are both orders of Chaos with Fire, Ice, Water, Earth, Telekinesis and Air. **No BV or BW order is approved yet.** The twelve source drafts, their two bot additions and the reviewed issues patches are local. Prepare a scoped projection from `work/pairs26bv1` through `pairs26bw6` and the matching `work/qaLine27/bv` and `bw` reviews. Verify the resolved roll, owner, paid cost and real impact for each affected form. The random outcome must agree with the visible spell and its actual consequence. Avoid double counting a child spell. The four next approvals trigger the 408–457 video.

| Worktree | Branch | Pinned local commit |
|---|---|---|
| AW | game/bt-bu-focus-2026-12-29 | 990a113625bf0c49b13b57ba05a78002d0785e2c |
| AX | game/bt-bu-sound-2026-12-29 | 9a10d43455fe4819e41ec478b1144a415d702ee1 |
| AT | game/br-bs-contact-2026-12-29 | daf85d856b007d39dd02ad8839cfa8af1087dbce |
| AY | game/bt-bu-contact-2026-12-29 | f1fe41aae3d6da65625a33eebdd33bb2e8a86280 |
| AZ | game/bt-bu-repairs-2026-12-29 | 091c388a5ce324ddee8b64d483e94c9a88da9da4 |
| BA | game/bt-bu-pen-2026-12-29 | 7d7dd464312ae4d998b39271a3b815ce4e19c651 |
| BB | game/bv-bw-focus-2026-12-29 | 91057cadcc41492a186d2754dc109aee64aa4442 |

## Rules for each completed task

Update this page on `docs/ordan-resume` and the private continuity log with the tested commit, result, remaining failures and next action. Check for newer commits before writing. Keep all game data, isolated saves, recordings and test caches on the development drive. Never upload them.

Only run new, repaired or directly affected cases in Godot 4.7.2. Count an ordered pair once after all eight forms work with imperfect game input, paid casts, real contact at the struck body part, a distinct useful opponent effect, counterplay, balance, visuals and sound. Do not fabricate supporting hits. Record reviewed receipts with `work/ordan_combo_status.py --record`. Keep drafts separate. Reserve a single full regression for final integration. Leave main and the integration schedule untouched until then.

Send a concise Hebrew progress update about every ten minutes. At every 50 new approvals and at completion deliver a new gameplay video and images including sustained Rays, a one-sentence Hebrew explanation per effect and only the original Ordan score.

[Earlier design and development notes](https://github.com/guymov217/Mage_game/blob/10deac01c23c0cf5c3cbd91d8ce8413c95e9a552/docs/handover/00_START.md) are historical background.
