# Ordan · Continue here, Claude Code

**29 December 2026, 22:12 Israel · 441 of 756 ordered pairs verified.** The count includes 285 earlier approvals and 156 focused local approvals. 315 remain, including one paused. The last film covered 358–407. Next film at 457, in 16 new approvals. No full merge test yet.

## Open the right checkout

This documentation branch carries the handover only. The current code is in the existing local Git worktrees on the development machine. The remote source branch alone is behind. Do not start from this branch's game files or from the old handover.

1. At the local Codex project root read the last entries of `work/ordan_continuity.md`. Run `git -C outputs/Mage_game worktree list`. Find `focusRelay29AW` on the dedicated development drive. Check `git status -sb` and `git log -3 --oneline` in the named worktrees. Preserve newer edits and active runs.
2. From the project root run `python -B -X utf8 work/ordan_combo_status.py` to read the private evidence ledger. Use `python -B -X utf8 work/qaLine27/nextBT29/retry_az.py --plan` to list just the failed cases. Wait for outstanding receipts before treating a pack as failed. Do not relaunch the whole group.
3. If a worktree is missing, recover the pinned refs from the local Git common directory. A verified incremental backup beside the local and evidence directories, `Ordan-resume-441-AZ2.bundle`, contains AW, AX, AT, AY, BA and AZ below. It requires `a6145c9b7599bf7a340a58fb196ec5a42562b53a` from `origin/game/aq-ar-proof-2026-12-29`. Run `git bundle verify <bundle>`, then `git bundle list-heads <bundle>`. Fetch selected refs into fresh recovery branches only. Backup SHA-256 `958cd29a48e2faaa174f4db2147914ebcfc6651530e19bcbcc052ae502e1bbe7`. Evidence and the orchestration scripts stay on the development machine.

## Completed

BR and BS are closed. Final receipts `brlast`, `bsthree` and `bslast` added nine ordered pairs. The last three were Telekinesis → Illusion, Illusion → Telekinesis and Lightning → Illusion. All 178 targeted methods passed after repairs, plus 288 paid drawing trials, two controls, 72 audio cases and 28 duels. Hollow Wand now releases the actual held wand. The reviewed source is in `067405c49551f51bc78f788956906f644d03f309`. AT4 is a later camera-only change carried into AY.

## In progress · BT and BU

Sound in both orders with Fire, Water, Earth, Air, Telekinesis and Blades. **None of these 12 is counted yet.** Local branch suffixes below are dated 2026-12-29.

| Worktree | Branch | Pinned local commit |
|---|---|---|
| AW | game/bt-bu-focus-2026-12-29 | 990a113625bf0c49b13b57ba05a78002d0785e2c |
| AX | game/bt-bu-sound-2026-12-29 | 9a10d43455fe4819e41ec478b1144a415d702ee1 |
| AT | game/br-bs-contact-2026-12-29 | daf85d856b007d39dd02ad8839cfa8af1087dbce |
| AY | game/bt-bu-contact-2026-12-29 | 8c8dbb1b71789fb79729c9d0d923fa97c6ac17f7 |
| AZ | game/bt-bu-repairs-2026-12-29 | aaba0c586f230585f5ad3e107e0d53ae9b9b00c5 |
| BA | game/bt-bu-pen-2026-12-29 | 7d7dd464312ae4d998b39271a3b815ce4e19c651 |

- Drawing is closed. 287/288 original trials plus one repaired Fire → Sound Imbue. BA5 measures the width from the middle of the rounded turn. Bolt and Rune stayed distinct in the two matched paid controls. `nextBT29/proof_all_pen.py` confirmed 288/288 and both controls. Carry the final `scripts/casting/recognizer/recognizer.gd` diff from AW1 to BA5. Do not replay temporary diagnostic commits.
- AW1 is closed. `nextBT29/proof_aw.py` accepted 163/178 methods, 157/168 physical rows and 24/24 auxiliary checks. Preserve the 163 passes. `retry_az.py --plan` selected 15 methods and 11 specific field cases. AZ2 staged 3 disjoint retry packs, in progress. Check `nextBT29/queue_az2.py` outputs for AZ2bu, AZ2bt and AZ2walls before further changes. Check the glass sight line in Thunderclap, the two real impacts of Water Hammer, Tremor, Tremor Hand and the remaining failed keys in the report. In Clapstones opposing impacts merge and cancel. Verify the proposed narrow split in `nextBT29/repair/clap_faces.patch` on real hits, retaining same-side merging. Draft fixes have no credit.
- Ground Wave has independent air and stone paths. Ward stops the airborne front. Preserve the one paid stone jolt, verify the attacker and prevent a second payment. Skip the draft `ground_block.patch`. Check both 12 m Wall silhouette conflicts.
- AX1 live audio closed at 69/72. BT 36/36, BU 33/36. Remaining duel cases are Clapstones Bolt and Ray, and Sawtooth Ray. Preserve real physical damage checks. Bot trials are separate. AY1 BT held beams 6/6 and standard views 18/18. AY2 replaces the changed Fire Front Wall shot and adds BU. Check `queue_ay2.py` receipts before launching more. AX1 BT bot checks closed with 16 seeds, 37 casts and 23 hits. AX2 is already installed. Check `nextBTSound29/queue_ax.py` results for the three live contacts and the extra Clapstones duels. Do not install it again. AY2, AX2 and AZ2 contain overlapping fixes. Carry a shared change once and remove the temporary test selectors before taking the next baseline. Local helper folders under `work/qaLine27` are `nextBT29`, `nextBTSound29` and `nextBTFilm29`. Fold only reviewed corrections into the next working branch. Keep temporary tracing out.

## Rules for each completed task

Update this page on `docs/ordan-resume` and the private continuity log with the tested commit, result, remaining failures and next action. Check for newer commits before writing. Keep all game data, isolated saves, recordings and test caches on the development drive. Never upload them.

Only run new, repaired or directly affected cases in Godot 4.7.2. Count an ordered pair once after all eight forms work with imperfect game input, paid casts, real contact at the struck body part, a distinct useful opponent effect, counterplay, balance, visuals and sound. Do not fabricate supporting hits. Record reviewed receipts with `work/ordan_combo_status.py --record`. Keep drafts separate. Reserve a single full regression for final integration. Leave main and the integration schedule untouched until then.

Send a concise Hebrew progress update about every ten minutes. At every 50 new approvals and at completion deliver a new gameplay video and images including sustained Rays, a one-sentence Hebrew explanation per effect and only the original Ordan score.

[Earlier design and development notes](https://github.com/guymov217/Mage_game/blob/10deac01c23c0cf5c3cbd91d8ce8413c95e9a552/docs/handover/00_START.md) are historical background.
