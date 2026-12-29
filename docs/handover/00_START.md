# Ordan · Continue here, Claude Code

**29 December 2026, 23:30 Israel · 465 of 756 ordered pairs verified.** The count includes 285 earlier approvals and 180 focused local approvals. 291 remain, including one paused. The 408–457 films were verified and delivered. Eight approvals count toward the next 50. Next threshold 507, 42 more. No full merge test yet.

## Open the right checkout

This documentation branch carries the handover only. The current code is in the existing local Git worktrees on the development machine. The remote source branch alone is behind. Do not start from this branch's game files or from the old handover.

1. At the local Codex project root read the last entries of `work/ordan_continuity.md`. Run `git -C outputs/Mage_game worktree list`. Find `focusRelay29BG` on the dedicated development drive. Check `git status -sb` and `git log -3 --oneline` in the named worktrees. Preserve newer edits and active runs.
2. From the project root run `python -B -X utf8 work/ordan_combo_status.py` to read the private evidence ledger. The BV and BW proofs are already in the private ledger. Use `nextBV29/proof_batch.py bv bw` from the BE worktree only if auditing them.
3. If a worktree is missing, recover the pinned refs from the local Git common directory. A verified incremental backup beside the local and evidence directories, `Ordan-resume-465-BJ3.bundle`, contains AW, AX, AT, AY, BA, AZ, BB, BC, BD, BE, BF, BG, BH, BI, BJ and BK below. It requires `a6145c9b7599bf7a340a58fb196ec5a42562b53a` from `origin/game/aq-ar-proof-2026-12-29`. Run `git bundle verify <bundle>`, then `git bundle list-heads <bundle>`. Fetch selected refs into fresh recovery branches only. Backup SHA-256 `b97e32f768019f0f14155fe5ca8642fbe8de8b46969a2a46a8dd040b55915f23`. Evidence and the orchestration scripts stay on the development machine.

## Completed

BR and BS are closed. Final receipts `brlast`, `bsthree` and `bslast` added nine ordered pairs. The last three were Telekinesis → Illusion, Illusion → Telekinesis and Lightning → Illusion. All 178 targeted methods passed after repairs, plus 288 paid drawing trials, two controls, 72 audio cases and 28 duels. Hollow Wand now releases the actual held wand. The reviewed source is in `067405c49551f51bc78f788956906f644d03f309`. AT4 is a later camera-only change carried into AY.

**BT and BU complete under focused testing.** Six BT orders were added at 22:17 and six BU orders at 22:19. Both orders of Sound with Fire, Water, Earth, Air, Telekinesis and Blades are in the count. No additional full-game checks were run.

- The 178 targeted methods, 168 physical rows, 24 auxiliary cases and 30 Wall comparisons passed. An opposing pair of paid Clapstones impacts no longer cancels in the hit queue. Same-face impacts still merge. Ward blocks the airborne Ground Wave and the separate stone jolt can still arrive. Fire Front and Tremor Hand walls are easier to distinguish at 12 m.
- BA5 corrected one rounded Fire → Sound Imbue. All 288 paid drawing cases and both opposing Bolt and Rune controls passed. AX2 closed 72 live audio cases and 32 bot duels. AY4 closed 48 camera cases including held beams. Siren's Wall now records the real cut, flinch and ringing post. Temporary selectors were removed in AZ5.
- These are joined results from the pinned local revisions below. The source was carried into BB after checking all ten imported paths. Do not cherry-pick the camera, audio and repair branches again.

## BV and BW closed

All 12 ordered pairs of Chaos with Fire, Ice, Water, Earth, Telekinesis and Air passed focused review. The private ledger includes `bv` and `bw`. Retain the existing actor, pen, camera and audio receipts.

- BB1 and BF4 cover 288 paid drawing cases. The last fix separates the six alternating bends inside a Nova from a spiral, preserving Burst. BE5 passed the remaining frontal shield checks. Downburst comes from overhead, so the real frontal Cyclone was used for the Ward control. BE6 removed the temporary form selectors. The joined record contains 178 methods, 168 form rows and 24 additional controls. Blindness and shove are distinct from actual wounds.
- BC3 verified 72 unique audio and hit cases across three runs. A soaked toad blocked fire. The dry target received the paid ray. The late Ice Star hit was confirmed on the same victim one physics tick after payoff. BC1 supplied 32 duels. BD3 closed 48 shots including held Rays. Both contact sheets and audio were reviewed. All results are local and span the pinned revisions.
- The 408–457 release contains one sustained Ray per order in the short cut and 200 shots in the full cut. Both passed chapter, picture, stereo audio and complete decoding checks. Delivery is recorded in the ledger. The remaining two BV and all six BW orders begin the next film.
- BG0 is a fresh worktree on BE6. It carries the BF4 recognizer, BD3 camera and visible chain changes, and BC3 audio probes. Nine additional paths were transferred. All 31 BE changes were preserved. Current groups BX and BY cover Nature with Earth, Telekinesis, Air and Blades, Chaos with Blades, and Ice with Animation, both directions. Leave full regression for final integration.

## Resume here · BX and BY in progress

BG1 registered all 35 new scripts after correcting the inherited Grove Wood seed call and the random range in Cold Shackle. All 288 paid first attempts passed on BG1, including the imperfect strokes. The local `nextBX29/proof_all_pen.py` confirmed 24 inputs per order, with no pen patch or retakes. All BG1 jobs finished. Keep the 151 passing combat methods out of 178. BJ2 applies the first fixes to Root Jack, Seam Roots, Graft, Root Gate, Whistling Draw and Sawgrass. BJ2by passed all three Whistling Draw methods. Sawgrass Nova landed but Raise missed, so its combined method remains open. BJ2jack passed 10 of 12 methods. That leaves 14 of the original 178. BJ3 passed 11 of those 14, including all four crowded Imbue checks. The farther attacker took the response and the closer bystander was untouched. The joined actor reader confirms 175 of 178 methods, 166 of 168 form rows and all 24 auxiliary rows. Recheck only Sawgrass Raise, Graft Ray against a wizard and the Root Jack fire counter after the next corrections. Never rerun the successful paid inputs.

BK1 and BH1 supplied all 72 live audio checks. Two real bench throws against Ward were correctly identified after fixing the private reader for signed engine instance IDs. Retest the directly affected Graft Ray against a wizard once its recoil changes. The BH duel queues are separate. BI1 is superseded. BI2 samples the moving target throughout the response and places Springpost growth beside the sustained beam. Retain successful shots and repeat only failed views. No new BX or BY approvals yet. Keep the full regression for the merge.

| Worktree | Branch | Pinned local commit |
|---|---|---|
| AW | game/bt-bu-focus-2026-12-29 | 990a113625bf0c49b13b57ba05a78002d0785e2c |
| AX | game/bt-bu-sound-2026-12-29 | 9a10d43455fe4819e41ec478b1144a415d702ee1 |
| AT | game/br-bs-contact-2026-12-29 | daf85d856b007d39dd02ad8839cfa8af1087dbce |
| AY | game/bt-bu-contact-2026-12-29 | f1fe41aae3d6da65625a33eebdd33bb2e8a86280 |
| AZ | game/bt-bu-repairs-2026-12-29 | 091c388a5ce324ddee8b64d483e94c9a88da9da4 |
| BA | game/bt-bu-pen-2026-12-29 | 7d7dd464312ae4d998b39271a3b815ce4e19c651 |
| BB | game/bv-bw-focus-2026-12-29 | 7f56dc590a3f558a5516674c21b17648a0bdca44 |
| BC | game/bv-bw-sound-2026-12-29 | 6e040de0e3966d0324a7718d41863186e915974b |
| BD | game/bv-bw-contact-2026-12-29 | b88f026fa8f48c5a50db81fde1fa82eabf20d25d |
| BE | game/bv-bw-repairs-2026-12-29 | 600be314751f60f607dde9a1d939fcf9b413a780 |
| BF | game/bv-bw-pen-2026-12-29 | 68a15672c04aa0392ad5a1e84d83a32124ca738b |
| BG | game/bx-by-focus-2026-12-29 | 45b6fc16d0fb73464f781b62237b4673662c32fd |
| BH | game/bx-by-sound-2026-12-29 | 7565611714eb045590ca426bcc951dfcfd5ddb5e |
| BI | game/bx-by-contact-2026-12-29 | 90095c9caf1dff2e521ed566b50e7a2418d7aed8 |
| BJ | game/bx-by-repairs-2026-12-29 | 85c2f57d4ebd32f6e401de3646c062d66b08d20c |
| BK | game/bx-by-audio-fix-2026-12-29 | f8ffc37192a24d3d90a9c8f3ffd38e1a18524c73 |

## Rules for each completed task

Update this page on `docs/ordan-resume` and the private continuity log with the tested commit, result, remaining failures and next action. Check for newer commits before writing. Keep all game data, isolated saves, recordings and test caches on the development drive. Never upload them.

Only run new, repaired or directly affected cases in Godot 4.7.2. Count an ordered pair once after all eight forms work with imperfect game input, paid casts, real contact at the struck body part, a distinct useful opponent effect, counterplay, balance, visuals and sound. Do not fabricate supporting hits. Record reviewed receipts with `work/ordan_combo_status.py --record`. Keep drafts separate. Reserve a single full regression for final integration. Leave main and the integration schedule untouched until then.

Send a concise Hebrew progress update about every ten minutes. At every 50 new approvals and at completion deliver a new gameplay video and images including sustained Rays, a one-sentence Hebrew explanation per effect and only the original Ordan score.

[Earlier design and development notes](https://github.com/guymov217/Mage_game/blob/10deac01c23c0cf5c3cbd91d8ce8413c95e9a552/docs/handover/00_START.md) are historical background.
