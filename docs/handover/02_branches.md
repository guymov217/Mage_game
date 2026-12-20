<!-- Ordan handover, part 2. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 2. Branch map, lineage, merge and promotion order

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:30 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Repo [Mage_game](https://github.com/guymov217/Mage_game.git). All heads in §2.1 were verified in the fetched origin refs. The original machine inventory is preserved in §2.6.

## 2.0 Continuation branches

| Ref | Use |
|---|---|
| `combat/knockback-gpt` at `d014027` | Round 3 fixes built from the saved hit path and current rules. 548 distinct physics checks, 109 pure |
| `integration/2026-12-19-a-gpt` at `7d5ce64` | Reconciled the original `88ecebd` with `faa3d87`, `7b85aa2` and `d014027`. 758 distinct physics checks, 260 pure, video recheck accepted |
| `game/duel-core-gpt` at `456d4d50` | Tracking base for step 0c only. The five temporary gitlinks from `8f34cf5` were removed |
| `game/duel-offline-2026-12-20` | Playable offline branch at `b71fca7f`. B → A → C → D and shared hooks |
| `integration/2026-12-20-b` | Earlier combination at `f70e678b`, including the academy session, duel, spell presentation, physical hits, creature groups, maker and sound. Check the actual tested head in [PROGRESS.md](PROGRESS.md) |
| `game/ordan-music-2026-12-20` | Ordan playback at `c79aaf96` |
| `integration/2026-12-20-c` | Previous integration at `def3b3d5` with the score and balance data |
| `game/impact-readability-2026-12-20` | Lighting and audio cleanup and weak hits at `393e7016` |
| `integration/2026-12-20-d` | Active integration at `86d19173` with the corrected resting contacts and Burst and Beam visuals |
| `docs/handover-2026-12-20-d` | Current documentation. Previous continuation at `docs/handover-2026-12-20-c`. Original snapshot preserved at `docs/handover` |

Use the new dated branch for coverage checks. An equivalent fix applied in a new merge can have different ancestry. Check the diff before treating it as missing.

How to read the original numbers:
- **behind / ahead** = `git rev-list --left-right --count origin/main...origin/<b>`. Left is commits on main that are
  not in the branch; right is commits on the branch that are not in main.
- **GATE.min** = `tests/GATE.min` on that branch: the minimum number of `ok` lines the physics gate (`tools/gate.sh`,
  suite list in `tests/GATE.txt`) must print. Each branch measures it on its own tree, so the numbers are NOT comparable
  across branches and must never be added up. After a merge, re-measure it (see 2.5, rule G).
- **not in integ** = `git rev-list --count origin/integration/2026-12-19-a..origin/<b>`. 0 means the integration
  branch already holds every commit of that branch.
- "Critic" verdicts come from Claude's workflow journals (adversarial critic / verifier / feel agents). `pass:false` in
  round N means that round's critic did not pass the branch. Later fix rounds may have fixed some findings, but no critic
  has passed them yet unless this section says so.

Commands used, so you can refresh everything:

```bash
cd <clone of Mage_game> && git fetch -q origin
git branch -r                                                     # 49 refs incl. origin/HEAD
git rev-list --left-right --count origin/main...origin/<b>        # behind / ahead
git merge-base --is-ancestor origin/<a> origin/<b> && echo "<b> contains <a>"
git show origin/<b>:tests/GATE.min
git merge-tree --write-tree --name-only --no-messages origin/<x> origin/<y>   # predicted conflicted files (git >= 2.38)
```

---

### Published branch coverage on 20 Dec 2026

These 59 remote heads were fetched just before publishing this documentation. The table excludes this documentation branch and the symbolic default. The last column counts commits reachable only from the named head compared with `integration/2026-12-20-d`. Zero means the tip is an ancestor of the integration, including any explicit conflict resolutions. See [PROGRESS.md](PROGRESS.md) for the seven exceptions. The test floor belongs to each branch at the time it was measured. Older floors can count repeated test IDs.

| Branch | Commit | Committed UTC | Behind / ahead of main | Test floor | Outside integration |
|---|---|---|---|---|---|
| `backup/env-courtyard-wip` | [`13b9eae2`](https://github.com/guymov217/Mage_game/commit/13b9eae2ea20c5d6fec2af130b662489ff51471f) | 2026-12-20 16:32 | 59 / 4 | 474 | 1 |
| `backup/maps-library-wip` | [`0a3bd206`](https://github.com/guymov217/Mage_game/commit/0a3bd206a000df236c9e3d999fdfc22029e834b0) | 2026-12-20 16:32 | 45 / 4 | 501 | 1 |
| `beasts/bestiary-small_a` | [`8d175c96`](https://github.com/guymov217/Mage_game/commit/8d175c9664b7c46dc54fd4936aad66c6ed530a43) | 2026-12-20 16:35 | 1 / 329 | 769 | 0 |
| `beasts/bestiary-small_b` | [`6e9742ca`](https://github.com/guymov217/Mage_game/commit/6e9742cad420bcbc26dc8f2472cc27635c4916aa) | 2026-12-20 16:35 | 1 / 333 | 768 | 0 |
| `beasts/bestiary` | [`3660a1c7`](https://github.com/guymov217/Mage_game/commit/3660a1c76c543eb62fba06b7a32646f6596b421d) | 2026-12-20 14:01 | 1 / 325 | 739 | 0 |
| `beasts/chapter1` | [`9f5368a6`](https://github.com/guymov217/Mage_game/commit/9f5368a6ec638ec22e6dbc5cc3cd9a5e9b59407e) | 2026-12-20 16:35 | 5 / 15 | 619 | 0 |
| `body/clothes` | [`0309b33f`](https://github.com/guymov217/Mage_game/commit/0309b33fb4c3cf23ac4de1018e7fcd01f5c8f83e) | 2026-12-17 13:19 | 61 / 5 | 502 | 0 |
| `body/sever-anything` | [`45d8df48`](https://github.com/guymov217/Mage_game/commit/45d8df48acd7cd9d8efeba0927e03aa8483528a5) | 2026-12-20 16:14 | 4 / 51 | 581 | 0 |
| `body/voxel-loss` | [`01857daf`](https://github.com/guymov217/Mage_game/commit/01857daf22a76e57c7b44d19a5a4b247c1bbd55a) | 2026-12-19 15:01 | 4 / 14 | 546 | 0 |
| `chore/workflow-scripts` | [`887381df`](https://github.com/guymov217/Mage_game/commit/887381dffe9edce90f9fa0cbe529572657418f3b) | 2026-12-20 16:31 | 0 / 1 | 542 | 1 |
| `combat/knockback-gpt` | [`d0140278`](https://github.com/guymov217/Mage_game/commit/d0140278345fdffa4e72f9b504559764c6aecfca) | 2026-12-20 17:11 | 0 / 14 | 548 | 0 |
| `combat/knockback` | [`09d5223b`](https://github.com/guymov217/Mage_game/commit/09d5223bf2a88d764fc6af5a78ca872b243bfe98) | 2026-12-19 14:45 | 4 / 12 | 555 | 0 |
| `combat/runes` | [`7205d795`](https://github.com/guymov217/Mage_game/commit/7205d79573991e368bb4b6bf4f37371e4749131c) | 2026-12-20 09:23 | 4 / 57 | 555 | 0 |
| `design/blades-names` | [`d3d84e36`](https://github.com/guymov217/Mage_game/commit/d3d84e365ba6bee0350731195e20ab5994a1e17a) | 2026-12-17 13:11 | 33 / 4 | 514 | 0 |
| `design/blades` | [`d9d78692`](https://github.com/guymov217/Mage_game/commit/d9d78692efc6a982ab018de40d9d9ee666c2dfdb) | 2026-12-17 12:49 | 46 / 2 | 486 | 0 |
| `design/combinations` | [`b1687630`](https://github.com/guymov217/Mage_game/commit/b1687630a304ab62130af940fbf93a0ebaf7a056) | 2026-12-18 20:20 | 33 / 16 | 514 | 0 |
| `design/new-forms` | [`629d663d`](https://github.com/guymov217/Mage_game/commit/629d663d2766617bf93d3ae12008d688ec2d7c39) | 2026-12-18 09:42 | 33 / 13 | 514 | 0 |
| `docs/handover-2026-12-20-c` | [`0562e89a`](https://github.com/guymov217/Mage_game/commit/0562e89ac73ce8c95fdac941d68acdb2022f5e52) | 2026-12-20 18:37 | 0 / 8 | 542 | 8 |
| `docs/handover-gpt` | [`10deac01`](https://github.com/guymov217/Mage_game/commit/10deac01c23c0cf5c3cbd91d8ce8413c95e9a552) | 2026-12-20 17:57 | 0 / 7 | 542 | 7 |
| `docs/handover` | [`e2c6e206`](https://github.com/guymov217/Mage_game/commit/e2c6e2068a1b871b3b0e7c099dd43aacb0d396f1) | 2026-12-20 16:35 | 0 / 6 | 542 | 6 |
| `game/duel-core-A` | [`b4646aa6`](https://github.com/guymov217/Mage_game/commit/b4646aa6908e305ca04c0812ed990e5e1a1c6e8a) | 2026-12-20 16:11 | 0 / 280 | 727 | 0 |
| `game/duel-core-B` | [`097360a8`](https://github.com/guymov217/Mage_game/commit/097360a82c2c75820eb430581ed5bebb5a85dc99) | 2026-12-20 15:19 | 0 / 279 | 727 | 0 |
| `game/duel-core-C` | [`d43f4251`](https://github.com/guymov217/Mage_game/commit/d43f425115b8ac5f405ee5cde08ebebb581dd35f) | 2026-12-20 16:35 | 0 / 273 | 727 | 0 |
| `game/duel-core-gpt` | [`456d4d50`](https://github.com/guymov217/Mage_game/commit/456d4d50cc59d101ca2c7898e6cb17ca1e448426) | 2026-12-20 17:05 | 0 / 315 | 765 | 0 |
| `game/duel-core` | [`8f34cf5d`](https://github.com/guymov217/Mage_game/commit/8f34cf5d31316fbd34a6442b110f57caf750271c) | 2026-12-20 16:35 | 0 / 273 | 727 | 0 |
| `game/duel-offline-2026-12-20` | [`b71fca7f`](https://github.com/guymov217/Mage_game/commit/b71fca7f9fd7c71ccd6c2580ab1d6855c239a5a3) | 2026-12-20 17:34 | 0 / 337 | 849 | 0 |
| `game/impact-readability-2026-12-20` | [`393e7016`](https://github.com/guymov217/Mage_game/commit/393e70162f8a5636180ccb3e4aa918ae84764344) | 2026-12-20 19:07 | 0 / 457 | 965 | 0 |
| `game/ordan-music-2026-12-20` | [`c79aaf96`](https://github.com/guymov217/Mage_game/commit/c79aaf96591f542b3f158498e365f297d4d80474) | 2026-12-20 18:25 | 0 / 455 | 962 | 0 |
| `integration/2026-12-19-a-gpt` | [`7d5ce646`](https://github.com/guymov217/Mage_game/commit/7d5ce6469037440dbd24fabb3010b0e392622b9c) | 2026-12-20 17:15 | 0 / 288 | 758 | 0 |
| `integration/2026-12-19-a` | [`88ecebd5`](https://github.com/guymov217/Mage_game/commit/88ecebd597e926871542b40038a4589c702211e2) | 2026-12-20 15:37 | 0 / 283 | 765 | 0 |
| `integration/2026-12-20-b` | [`f70e678b`](https://github.com/guymov217/Mage_game/commit/f70e678bbce3ef7d410d6c295d52acbbee93e076) | 2026-12-20 17:56 | 0 / 454 | 958 | 0 |
| `integration/2026-12-20-c` | [`def3b3d5`](https://github.com/guymov217/Mage_game/commit/def3b3d5d1a4d8a7603386be1a530075a553faab) | 2026-12-20 18:36 | 0 / 456 | 962 | 0 |
| `integration/2026-12-20-d` | [`86d19173`](https://github.com/guymov217/Mage_game/commit/86d191730c8ffbd210c83146cad1543e99940d1e) | 2026-12-20 19:28 | 0 / 458 | 965 | 0 |
| `look/wizard-detail` | [`6b676256`](https://github.com/guymov217/Mage_game/commit/6b67625684c885cfe6deb4bb1522867719fbda98) | 2026-12-17 13:20 | 60 / 2 | 496 | 0 |
| `main` | [`9814e7a6`](https://github.com/guymov217/Mage_game/commit/9814e7a65fd3ec10ab52132bec9a4fe72d3de8ec) | 2026-12-20 12:03 | 0 / 0 | 542 | 0 |
| `maps/alive` | [`847c301e`](https://github.com/guymov217/Mage_game/commit/847c301e2de01edee8ca1c868fa38866bd63f2f3) | 2026-12-18 09:05 | 32 / 14 | 504 | 0 |
| `maps/everything-breaks` | [`f676ea8e`](https://github.com/guymov217/Mage_game/commit/f676ea8efb6817ad42e2fa5b3ad0b1c7e8470619) | 2026-12-17 13:35 | 62 / 3 | 484 | 0 |
| `music/first-pass` | [`709513ea`](https://github.com/guymov217/Mage_game/commit/709513eabc12f5996ffd67edb34b23b7c9daf5b3) | 2026-12-17 19:43 | 54 / 11 | 466 | 0 |
| `phase2/casting` | [`74300abf`](https://github.com/guymov217/Mage_game/commit/74300abfdcfb17f478e1e788ca3fb1f5bc584b94) | 2026-12-18 14:37 | 7 / 0 | 542 | 0 |
| `sound/first-pass` | [`a6468893`](https://github.com/guymov217/Mage_game/commit/a6468893b53a10bb3abf2eafcfd0177527a2f085) | 2026-12-17 13:16 | 58 / 6 | 472 | 0 |
| `sound/sfx-grounded` | [`c6e7c018`](https://github.com/guymov217/Mage_game/commit/c6e7c0187ee54b8f3eee37cb69b350ecc3089eda) | 2026-12-17 16:46 | 60 / 9 | 466 | 0 |
| `sound/sfx-voxel` | [`544e8095`](https://github.com/guymov217/Mage_game/commit/544e80958eb51c3c25125e632311c65e56ad418e) | 2026-12-17 09:01 | 60 / 5 | 466 | 4 |
| `sound/voices` | [`a76e9435`](https://github.com/guymov217/Mage_game/commit/a76e9435a5b0bf5c7b6d69e041e70e1541839e39) | 2026-12-17 06:50 | 60 / 1 | 466 | 0 |
| `ui/hud-and-hub` | [`af95689f`](https://github.com/guymov217/Mage_game/commit/af95689f86f460b01e86454f1e8933bcd95c741f) | 2026-12-17 13:23 | 48 / 4 | 486 | 0 |
| `ui/title-and-maker` | [`43d5f0a3`](https://github.com/guymov217/Mage_game/commit/43d5f0a3f64072ab42474ffbd22dded0d6909b3d) | 2026-12-20 16:35 | 4 / 26 | 589 | 0 |
| `vfx/academy-ward` | [`bd6bcc43`](https://github.com/guymov217/Mage_game/commit/bd6bcc4308f7a30eeeb175bb1d415e5f8e8bcbe0) | 2026-12-17 13:29 | 62 / 3 | 484 | 0 |
| `vfx/form-beam` | [`f4c86fed`](https://github.com/guymov217/Mage_game/commit/f4c86fed9fd670f22b3c98e73a4c28e06d220853) | 2026-12-19 06:15 | 62 / 25 | 475 | 0 |
| `vfx/form-burst` | [`62d3fc10`](https://github.com/guymov217/Mage_game/commit/62d3fc104c8a959e2a4225daf46eb08527213db9) | 2026-12-18 15:45 | 62 / 8 | 475 | 0 |
| `vfx/form-new` | [`197beab3`](https://github.com/guymov217/Mage_game/commit/197beab344d8fac7aef7d952404e39e1838cd454) | 2026-12-20 16:30 | 62 / 10 | 475 | 0 |
| `vfx/form-nova` | [`d300b98d`](https://github.com/guymov217/Mage_game/commit/d300b98d94594ce64428922fda17eb2775132d96) | 2026-12-17 13:07 | 62 / 5 | 475 | 0 |
| `vfx/form-raise` | [`4e45615d`](https://github.com/guymov217/Mage_game/commit/4e45615d4ffc801b70e9d82712beeefa41914dcf) | 2026-12-20 16:30 | 62 / 6 | 475 | 0 |
| `vfx/form-rune` | [`3986efa2`](https://github.com/guymov217/Mage_game/commit/3986efa2c9c3018072db0fc0591e5863c8cd33a1) | 2026-12-19 19:56 | 62 / 18 | 475 | 0 |
| `vfx/form-wall` | [`ed0448be`](https://github.com/guymov217/Mage_game/commit/ed0448beb97b4b5c092c3bff291ff1cae543d7a8) | 2026-12-19 19:56 | 62 / 23 | 475 | 0 |
| `vfx/language` | [`cd340800`](https://github.com/guymov217/Mage_game/commit/cd34080022442870ba6bad2872060b22fbf3842b) | 2026-12-18 10:00 | 62 / 10 | 475 | 0 |
| `vfx/rune-sigils` | [`b75c1cda`](https://github.com/guymov217/Mage_game/commit/b75c1cdad672eb34e91b604362e0de9e9c46fe70) | 2026-12-20 16:26 | 2 / 71 | 555 | 0 |
| `vfx/solid-matter` | [`7b85aa29`](https://github.com/guymov217/Mage_game/commit/7b85aa296af68a797b98e76590cdb42bbe8604d2) | 2026-12-20 16:35 | 4 / 65 | 568 | 0 |
| `vfx/spell-look-audit` | [`9dda92e8`](https://github.com/guymov217/Mage_game/commit/9dda92e8770c2d32ddcb8ac349c009d92caab525) | 2026-12-20 10:00 | 2 / 198 | 727 | 0 |
| `vfx/spell-look` | [`1ba19739`](https://github.com/guymov217/Mage_game/commit/1ba19739accbbefc61d63c13cee376efefdb5243) | 2026-12-20 14:31 | 0 / 237 | 754 | 0 |
| `vfx/spell-physics` | [`097fa9f1`](https://github.com/guymov217/Mage_game/commit/097fa9f1dbfc141954d2d482812219c6d68ff098) | 2026-12-20 16:35 | 3 / 82 | 606 | 0 |

## 2.1 All 48 remote branches at handover

| branch | head | head date (UTC) | behind / ahead of main | GATE.min | not in integ | state |
|---|---|---|---|---|---|---|
| `docs/handover` | `e2c6e20` | 2026-12-20 16:35 | 0 / 6 | 542 | 6 | Final save. Scheduled integration disabled. |
| `game/duel-core-C` | `d43f425` | 2026-12-20 16:35 | 0 / 273 | 727 | 9 | Unreviewed round, HUD and replay WIP. Review before continuing. |
| `beasts/bestiary-small_b` | `6e9742c` | 2026-12-20 16:35 | 1 / 333 | 768 | 64 | Leech cuts at ec09d6e. Review toad and trial WIP. |
| `beasts/bestiary-small_a` | `8d175c9` | 2026-12-20 16:35 | 1 / 329 | 769 | 60 | Six creatures. Review shots WIP and render. |
| `game/duel-core` | `8f34cf5` | 2026-12-20 16:35 | 0 / 273 | 727 | 9 | Plan complete at 3b4c8c3. Remove temporary worktree links before integration. |
| `vfx/spell-physics` | `097fa9f` | 2026-12-20 16:35 | 3 / 82 | 606 | 19 | Nova and rune fronts built. Caption WIP. Recheck needed. |
| `beasts/chapter1` | `9f5368a` | 2026-12-20 16:35 | 5 / 15 | 619 | 1 | Gameplay merged through 1845061. Shots WIP. Recheck pending. |
| `vfx/solid-matter` | `7b85aa2` | 2026-12-20 16:35 | 4 / 65 | 568 | 2 | Pinned crush fix followed by a frost mist WIP. Re-render and recheck. |
| `ui/title-and-maker` | `43d5f0a` | 2026-12-20 16:35 | 4 / 26 | 589 | 15 | Unreviewed probe changes. Fix cuffs first. |
| `backup/maps-library-wip` | `0a3bd20` | 2026-12-20 16:32 | 45 / 4 | 501 | 1 | Old library probe. Review before reuse. |
| `backup/env-courtyard-wip` | `13b9eae` | 2026-12-20 16:32 | 59 / 4 | 474 | 1 | Old courtyard dressing. Compare against maps/alive. |
| `chore/workflow-scripts` | `887381d` | 2026-12-20 16:31 | 0 / 1 | 542 | 1 | 50 workflow briefs and acceptance criteria. |
| `vfx/form-new` | `197beab` | 2026-12-20 16:30 | 62 / 10 | 475 | 1 | Mark, Tether and Orbit WIP. Review pending. |
| `vfx/form-raise` | `4e45615` | 2026-12-20 16:30 | 62 / 6 | 475 | 2 | Rising, Pit, lab and tuning WIP. Review pending. |
| `vfx/rune-sigils` | `b75c1cd` | 2026-12-20 16:26 | 2 / 71 | 555 | 14 | Seven-school film and sheet committed. Two critics pending. |
| `body/sever-anything` | `45d8df4` | 2026-12-20 16:14 | 4 / 51 | 581 | 1 | Ground-only marks. Resume gore showcase. |
| `game/duel-core-A` | `b4646aa` | 2026-12-20 16:11 | 0 / 280 | 727 | 16 | Charge package and clip probe. Recheck after 0c. |
| `integration/2026-12-19-a` | `88ecebd` | 2026-12-20 15:37 | 0 / 283 | 765 | 0 | Fix r1 committed. Correct the summed minimum to 754 unique tests after verification. Render and recheck pending. |
| `game/duel-core-B` | `097360a` | 2026-12-20 15:19 | 0 / 279 | 727 | 15 | Combat package complete. Recheck after 0c. |
| `vfx/spell-look` | `1ba1973` | 2026-12-20 14:31 | 0 / 237 | 754 | 22 | Toolkit wired. Film and wire check pending. Walls first. |
| `beasts/bestiary` | `3660a1c` | 2026-12-20 14:01 | 1 / 325 | 739 | 56 | Framework saved. Merge and verify groups after the boss builds. |
| `main` | `9814e7a` | 2026-12-20 12:03 | 0 / 0 | 542 | 0 | the trunk; only phase 2 + CLAUDE.md rules |
| `vfx/spell-look-audit` | `9dda92e` | 2026-12-20 10:00 | 2 / 198 | 727 | 2 | DONE (audit deliverable of wf_71fbf798-26d) |
| `combat/runes` | `7205d79` | 2026-12-20 09:23 | 4 / 57 | 555 | 0 | Round 8 committed. Film and critics pending. |
| `vfx/form-rune` | `3986efa` | 2026-12-19 19:56 | 62 / 18 | 475 | 1 | paused at a WIP commit (forms A); the WIP is NOT in integ |
| `vfx/form-wall` | `ed0448b` | 2026-12-19 19:56 | 62 / 23 | 475 | 0 | paused at a WIP commit (forms A); in integ |
| `body/voxel-loss` | `01857da` | 2026-12-19 15:01 | 4 / 14 | 546 | 0 | QUEUED to resume (wf_f1d62d8a-583, round 3) |
| `combat/knockback` | `09d5223` | 2026-12-19 14:45 | 4 / 12 | 555 | 0 | QUEUED to resume (wf_f9446fff-a72, round 3) |
| `vfx/form-beam` | `f4c86fe` | 2026-12-19 06:15 | 62 / 25 | 475 | 0 | paused (forms A: recheck pending); in integ |
| `design/combinations` | `b168763` | 2026-12-18 20:20 | 33 / 16 | 514 | 0 | finished (pass 2 + translations); in integ |
| `vfx/form-burst` | `62d3fc1` | 2026-12-18 15:45 | 62 / 8 | 475 | 0 | paused (forms A wf_17285e8b-ace: recheck pending); in integ |
| `phase2/casting` | `74300ab` | 2026-12-18 14:37 | 7 / 0 | 542 | 0 | DONE, fully in main. Stale; can be deleted |
| `vfx/language` | `cd34080` | 2026-12-18 10:00 | 62 / 10 | 475 | 0 | DONE-ish (stopped after critic r1-r3 fails); in integ |
| `design/new-forms` | `629d663` | 2026-12-18 09:42 | 33 / 13 | 514 | 0 | finished (design + recognizer/grammar); in integ |
| `maps/alive` | `847c301` | 2026-12-18 09:05 | 32 / 14 | 504 | 0 | finished/stopped; in integ |
| `music/first-pass` | `709513e` | 2026-12-17 19:43 | 54 / 11 | 466 | 0 | finished/stopped (5 rounds); in integ |
| `sound/sfx-grounded` | `c6e7c01` | 2026-12-17 16:46 | 60 / 9 | 466 | 0 | finished (Guy's pick L1 "game-crisp"); in integ |
| `maps/everything-breaks` | `f676ea8` | 2026-12-17 13:35 | 62 / 3 | 484 | 0 | finished; superseded by maps/alive (contained) |
| `vfx/academy-ward` | `bd6bcc4` | 2026-12-17 13:29 | 62 / 3 | 484 | 0 | finished/stopped; in integ |
| `ui/hud-and-hub` | `af95689` | 2026-12-17 13:23 | 48 / 4 | 486 | 0 | finished/stopped; in integ |
| `look/wizard-detail` | `6b67625` | 2026-12-17 13:20 | 60 / 2 | 496 | 0 | finished/stopped (spec + audit only); in integ |
| `body/clothes` | `0309b33` | 2026-12-17 13:19 | 61 / 5 | 502 | 0 | finished/stopped; in integ |
| `sound/first-pass` | `a646889` | 2026-12-17 13:16 | 58 / 6 | 472 | 5 | Sound bank and director. L1 integration pending. |
| `design/blades-names` | `d3d84e3` | 2026-12-17 13:11 | 33 / 4 | 514 | 0 | finished; superseded (in new-forms, combinations) |
| `vfx/form-nova` | `d300b98` | 2026-12-17 13:07 | 62 / 5 | 475 | 0 | stopped (forms B wf_35df39a6-199, see forms_wf.js); in integ |
| `design/blades` | `d9d7869` | 2026-12-17 12:49 | 46 / 2 | 486 | 0 | finished; superseded (contained in the 3 below) |
| `sound/sfx-voxel` | `544e809` | 2026-12-17 09:01 | 60 / 5 | 466 | 4 | Rejected restyle. Archive only. |
| `sound/voices` | `a76e943` | 2026-12-17 06:50 | 60 / 1 | 466 | 1 | Voice recordings saved. Review pending. |

Integration test count: `tests/GATE.txt` has 83 suites on main, 121 on integration, 128 on vfx/spell-look, 123 on
beasts/bestiary, 121 on game/duel-core, 100 on ui/title-and-maker, 96 on vfx/spell-physics.

---

## 2.2 Lineage: which branch already contains which

Checked with `git merge-base --is-ancestor` over every pair. "contains X" means X's head commit is an ancestor.

```
main 9814e7a  ⊇ phase2/casting (and the old local-only casting/*, phase1, phase3/foundations, look/conducting-arm, probe/blade-cuts)
│
├─ combat/knockback      ⊇ phase2/casting
├─ body/voxel-loss       ⊇ phase2/casting
├─ body/sever-anything   ⊇ voxel-loss, knockback, phase2
├─ combat/runes          ⊇ knockback, vfx/language, phase2 (and form-rune up to 18743a1, an older form-rune head)
│    └─ vfx/rune-sigils  ⊇ runes 7205d79 (= current runes head), knockback, language, phase2
├─ vfx/solid-matter      ⊇ form-burst, language, knockback, voxel-loss, phase2
│    └─ vfx/spell-physics ⊇ solid-matter up to 8a964ba (missing faa3d87 and 7b85aa2), form-burst, language, knockback, voxel-loss
├─ beasts/chapter1       ⊇ phase2/casting (ChatGPT-built creatures + Claude's fixes)
├─ ui/title-and-maker    ⊇ hud-and-hub, body/clothes, look/wizard-detail, phase2 (+ main up to 86318f0)
├─ design/blades ⊂ design/blades-names ⊂ {design/new-forms, design/combinations}
├─ maps/everything-breaks ⊂ maps/alive
├─ vfx/language ⊂ {form-beam, form-wall, form-rune}          (form-burst, form-nova are siblings off the VFX toolkit commits)
│
└─ integration/2026-12-19-a 88ecebd
     ⊇ chapter1 up to 1845061, sever-anything up to 0bfa8c4, solid-matter up to 8a964ba,
       clothes, voxel-loss, knockback, runes, blades, blades-names, combinations, new-forms,
       wizard-detail, maps/alive, everything-breaks, music, phase2, sfx-grounded, hud-and-hub, academy-ward,
       form-beam, form-burst, form-nova, form-wall and language.
     Missing heads include solid-matter, chapter1, sever-anything, form-rune WIP 3986efa, spell-physics,
       spell-look-audit, spell-look, rune-sigils, title-and-maker, bestiary* and duel-core*.
     │
     ├─ vfx/spell-look-audit ⊇ integration@d846d8b (before fix round 1) + main
     │    └─ vfx/spell-look  ⊇ spell-look-audit + spell-physics@29c4262 (11 spell-physics commits missing) + main 9814e7a
     ├─ game/duel-core       ⊇ integration@7398d72 (a WIP in the middle of integration fix round 1) + main 9814e7a
     │    ├─ game/duel-core-A (cut from duel-core 3b4c8c3)
     │    ├─ game/duel-core-B (cut from duel-core 3b4c8c3)
     │    └─ game/duel-core-C (cut from duel-core 3b4c8c3)
     └─ beasts/bestiary      ⊇ chapter1 up to 1845061 + integration@47e795e (WIP 2 of integration fix round 1)
          ├─ beasts/bestiary-small_a
          └─ beasts/bestiary-small_b
```

Consequences:
- `game/duel-core*` and `beasts/bestiary*` carry **WIP commits of the integration branch** (7398d72; 0535b9f, 0d86dbd,
  47e795e). Do not promote them to main before integration itself is green and merged, or main gets half-done
  integration fixes. Merge the finished integration branch into them first, then promote.
- `vfx/spell-look` carries an older `vfx/spell-physics` (29c4262) and an older integration (d846d8b). Merging the newest
  spell-physics and integration into it conflicts on the hit path (see 2.5).
- Every second-generation branch (solid, sever, runes, knockback, voxel-loss, chapter1) is 3-5 commits behind main. The
  missing main commits are only CLAUDE.md rules (5653bc4 every spell physical, ac7e29d runes look rich, 6c2e364
  creatures react, 9814e7a duel decisions), so merging main into them never conflicts.

---

## 2.3 Per-branch detail

Workflow scripts are archived under `chore/workflow-scripts:tools/workflows/`. Recreate scratch videos from the probes when needed. The seven-school sigil film and contact sheet are tracked in `vfx/rune-sigils`.

### main (`9814e7a`, GATE.min 542)
Phase 0-2: project skeleton, contracts, recognizer ($Q) + grammar, wizard in courtyard, magister camera, wand trail,
casting hookup (mana/focus/failure/cancel, translated names in 16 languages). Last code commit is the phase2 merge
`74300ab` (2026-12-18); every commit after it is a CLAUDE.md rule from Guy (21d8d6b, 9909b1f solid matter; 86318f0
integrate often; 5653bc4 every spell physical; ac7e29d runes look rich; 6c2e364 creatures react; 9814e7a duel decisions).
Docs: `docs/DESIGN.md` (Hebrew, source of truth), `CLAUDE.md`. **Nothing from phase 3 is on main yet.** Guy's order
(20 Dec): promote finished stages to main one at a time (2.5).

### integration/2026-12-19-a (`88ecebd` on origin; Claude's clone is clean and equal to origin)
- Purpose: Guy's rule "integrate often" (CLAUDE.md, 86318f0): merge every active branch on a dated integration branch,
  run the gate, play them together, critics. Cut from main 86318f0.
- Workflow: `wf_a1910444-d29` (script `ordan-integrate-all-wf_a1910444-d29.js`). Stages: Plan → Merge (groups hit,
  vfx, design, world, beasts) → Gate → Play → Critic r1 → up to 3 × (Fix rN → Recheck rN). **No promotion to main in
  this script.**
- DONE (all `ok:true`): plan; merge:hit (6dd66fe voxel-loss, f05e102 solid-matter@c2bf44d, 7ac090f runes@45e735e,
  6bf469d sever@de258e5, fix 0d255df); merge:vfx (72870f7 beam, cb73412 + b8fe2a4 wall, 72d524a nova, 1aea5f7
  academy-ward, fix b23bd87); merge:design (7c5107c new-forms, b4dd7ea combinations, fixes 524efd3 Brace→Strut, 16a2946
  pt_BR / zh); merge:world (248874a maps/alive, 0c10b25 clothes, 15292dd wizard-detail, 5c66104 music, 418b0ab
  sfx-grounded, d7e6b40 hud-and-hub, fixes 8f87203, fb6165b, 6ea8d10); merge:beasts (0d364cc chapter1, fixes 81221e0
  blades lines for ink drops/Foldling, 3e5bdb9 trial lane clears the fountain); gate (f52179c + 4e6ab64: **full gate
  green, 727 unique ok, 0 failed**, 119 suites in 15 runs of <= 8); play (d846d8b, 50cc0f3: 42 headless smoke runs exit
  0; clip `integration_play.mp4` + `integration_sheet.png`).
- Critic r1: **pass:false**, 3 major + 5 minor issues:
  1. major, freshness: the branch heads had moved since they were merged (voxel-loss +3, solid +19, runes +21, sever
     +19, form-wall +2, chapter1 +8, main +3). Fix: re-merge all of them, re-run import, pure suites, full gate,
     GATE.min, re-render.
  2. major, creatures did not go through the shared hit path (no knockback, no HitChips, no flinch; lodged matter fell
     out after 3 s).
  3. major (plausible, not reproduced), solid matter made a new HitEvent per step, so sever's one-spell/one-part rules
     did not hold across steps of the same cast.
  4. minor, floating dark earth dust cubes for about 4 s in the clip.
  5. minor, clip captions out of date or overlapping; duel shot on the lab stage, not in the courtyard; the forearm cut
     is injected (SpellHits.set_edge), not a real cast.
  6. minor, records: WIP 8f87203 changed tests (test_ordan_knockback bounds widened to ward±0.3; dead-ragdoll travel
     0.1→0.05 m with dv_h>=0.5; 4 cloth tests moved to light_cut_J; test_verify_p3_1 accepts cloth fire) while 4e6ab64
     says "No test was changed"; merge messages do not record non-trivial resolutions (e.g. 1aea5f7 breakable.gd sort).
  7. minor, pure suites printed 24 SCRIPT ERROR / "Failed to load test_vfx_beam.gd" yet reported 0 failed.
  8. minor, HitQueue.push merges a rune's own_push blow with another spell's blow on the same part, losing or doubling
     the second push.
- IN PROGRESS, fix round 1 (`fix:r1` started 4 times = resumed after restarts/usage limits). Already pushed:
  a31f8cc + add4898 (main re-merged), df6c501 (voxel-loss 46b2e2d+01857da), 1c42d41 (runes fix rounds 4-8), 522e3c8 +
  1f6ad51 (solid fix rounds), bd1e87e + 0535b9f + c36cf19 (sever, body cut in two, gore probe, build cache), eab0112
  (form-wall round 4), 6523c19 + 0d23a3a (chapter1), cb595a2 (issue 3: one cast = one spell via SpellHits.set_cast /
  spell_state, test `test_ordan_sever_any.test_one_cast_over_several_events_is_one_spell`; issue 2: CreatureDirector.react
  gives creatures the knockback push, flinch, lean and solid_matter.json lodge.stay, test
  `test_trial_spells.test_a_drawn_stone_pushes_the_toad_and_stays_in_it`; issue 4: earth dust settles in 0.8-0.9 s),
  WIPs 7398d72 / 0d86dbd / 47e795e / f0e5c84 (blades.rune_leg_k back to 0.5 with the runes leg cap), 6f87f43 (issue 7:
  pure effect suites compile again through `SolidLink`), `8a964ba` (solid: a light chip cannot fling a heavy stone),
  `72d7b7a` (merge of it) and **`88ecebd`** ("Integration fix round 1: a rune's chips fall its own way; GATE.min 765; the
  round's record": the styled-chips fix, and the test-change records for issue 6). All pushed.
- REMAINING for this branch: **Part 3A.7 is the single source** (GATE.min 754 correction, `faa3d87`, the render
  decision, recheck r1, promotions, the next run). Issues 6 and 8 are DONE (3A.6); do not redo them.

### phase2/casting (`74300ab`) — STALE
Phase 2 casting. 0 ahead of main (main merged it). Nothing to do; safe to delete.

### combat/knockback (`09d5223`, GATE.min 555) — in integration
- Purpose: Guy's rule "every hit knocks the victim back" (impulses on ragdoll parts by spell momentum; blasts throw from
  the centre; the Ward lets half through; tiers rock / stagger / knockdown / fly). Code: `scripts/spells/knockback.gd`,
  `KnockbackModel`, hooks in `scripts/fighter/fighter.gd`.
- Docs: `docs/tech/knockback.md` (model + plan, sections 2.x, 8, 9), `docs/DESIGN.md`.
- Workflow `wf_f9446fff-a72` (script `ordan-knockback-wf_f9446fff-a72.js`): design, build, critic r1 **false** (combat
  feel), verify r1 **false** (caps), fix r1 (174a1ff), critic r2 **false**, verify r2 **false**, fix r2 (commits 7bf12be
  WIP + 09d5223 "gate in chunks 545 ok, GATE.min 555"; its report is not in the journal). Next stages: verify r3, critic
  r3. **QUEUED to resume.** Deliverables: `knockback.mp4`, `knockback_sheet.png`.
- Fully contained in combat/runes, body/sever-anything, vfx/solid-matter, rune-sigils, spell-physics and integration.

### body/voxel-loss (`01857da`, GATE.min 546) — in integration
- Purpose: Guy's rule "every hit takes voxels at the point of impact" (each element its own way, lost voxels fall as
  real capped sleeping pieces). Code: `scripts/fighter/hit_chips.gd` (HitChips.before/after; the old Chunk.made/rescue/
  finish API is gone), `element.chip` per school in `data/schools.json`, tuning `chip.*`.
- Docs: `docs/DESIGN.md` (damage-by-voxel row).
- Workflow `wf_f1d62d8a-583`: audit; build (7e27d6c); critic r1 **false** (looks vs effects bar / VFX bible), verify r1
  **false** (merging with sever broke sever tests, cost ×3.6 per hit, a gate split failed one test). Later commits
  46b2e2d (HitChips.reset between tests) and 01857da (impact dust = puff only). Next: fix r2 → critic r3 / verify r3.
  **QUEUED to resume.** Deliverables `voxel_loss.mp4`, `voxel_loss_sheet.png`.

### vfx/solid-matter (`7b85aa2`, GATE.min 568) — 2 commits outside integration
- Purpose: Guy's rule "spell matter is solid": stone and shards hit, lodge or bounce, never pass through a body or the
  floor; for every physical school. Code: `scripts/spells/solid_pieces.gd` (SolidPieces sweep each physics step),
  `SolidDraw`, `SolidLink`, `data/solid_matter.json` (lodge.stay, lodge.max_per_wizard).
- Docs: `docs/DESIGN.md`, `docs/style/spell_vfx_bible.md`, `docs/tech/knockback.md`.
- Based on vfx/form-burst 62d3fc1; merges knockback and voxel-loss ("integrate often").
- Workflow `wf_c5c9e6b9-e93`: audit, design (32a0973), build, critic r1 **false** (Frost Burst shards drawn through
  the body, lodged shards lie flat, Stone Burst as one rigid 4x4 board, Stone Lance # lattice + hovering cubes, ice tree
  hanging in air), verify r1 **false** (root cause: Jolt `cast_motion` returns [1,1] for a shape already overlapping,
  so pieces starting a step inside a part/floor pass through; rubble at rest never swept; on_impact bypass on walls).
  Fix commits since: 02ded8e, 8106e98 (fix round 2), 8a964ba, faa3d87. Review the frost mist WIP 7b85aa2, then
  verify r2 / critic r2. Deliverables: `solid_matter` reel + sheet.

### body/sever-anything (`45d8df4`, GATE.min 581) — in integration up to `0bfa8c4` (1 commit missing)
- Purpose: Guy's rules "every body part can be cut and severed, head included, from any angle" and "the body can be
  cut in two". Code: sever in `scripts/fighter/fighter.gd` (_nosever/_hold_on two-stage rule), `SpellHits`
  (touched / severed_once / severed_part), `scripts/ordan/wizard.gd`, bisection test `test_ordan_bisect`, probe
  `tests/ordan_gore_show.gd`.
- Docs: `docs/DESIGN.md`, `docs/tech/knockback.md`.
- Workflow `wf_3306415e-e8d` (sever): audit, build (822bb78), critic r1 **false** (head never visibly leaves), verify
  r1 **false**, fix r1 (7274cf6, 8e22e49, 6726d27), critic r2 **false**, verify r2 **false**, fix r2 (7c7b1b7, "two
  things still need a decision from the lead" + one outside test failing). Finished.
- Workflow `wf_6d699947-104` (gore showcase: body cut in two, one demo video of knockback + limbs + head + bisection):
  stages build → verify rN → gore critic rN → fix rN. **PAUSED: build** (resumed 3x). Pushed: 0bfa8c4 (full
  gate 581 ok in chunks of 8), then `45d8df4` (16:14: `Fx.ground_only`, courtyard floor layer, the two `.uid` files).

### combat/runes (`7205d79`, GATE.min 555) — in integration
- Purpose: Guy's rule "every rune is different" (28 runes, own mechanic and push each; traps never sever; no throw off
  the map). Code: `scripts/spells/rune_trap.gd` (RuneTrap carve/_burst/_strike/_blows), `data/runes.json`,
  `scripts/ordan/vfx/rune_fx.gd`. Also cherry-picked the blades school into `data/schools.json` (32aac7d).
- Docs: `docs/DESIGN.md` section "הרונות: כל רונה אחרת", `docs/tech/knockback.md` 2.10 / 8 / 9,
  `docs/style/spell_vfx_bible.md`.
- Workflow `wf_59ff1a55-6e8`: design critic r1 + r2 **false**, build (095fbe3), feel r1/r2/r3 **false**, verify
  r1/r2/r3 **false**; fix rounds 4-8 in commits (3712e1c, e4925ee, 7205d79). Open findings from the last round are
  written up in `/home/user/work/runes_r3_findings.md` on Claude's machine (fire has almost no visible knockback 0.54 m/s;
  razor ring too small and he walks 2.3 m; captions contradict visuals; stone spikes outside the glyph and sandy;
  stiff flight/landing poses; frost hold without struggle; charge made a rune push LESS; leg damage unbounded by power;
  five MVP runes chip the same way; the "7 differ" test only compares names).
- Workflow `wf_63eea826-4ad` (runes follow-up fixes, stages fix rN → verify rN → feel rN): **PAUSED fix:r1**.
  Uncommitted in /home/user/work/runes: only generated `.import` files and `hitches.txt` (a dev log; never commit it).

### beasts/chapter1 (`9f5368a`, GATE.min 619) — in integration through `1845061`
- Purpose: the creature trials. 4 commits authored by Guy (built with ChatGPT): 10b8869 (24 creature/boss models),
  d63abdd (12 Academy creatures + 7 puzzle bosses playable, in-game bestiary), c09d4b0, 0ea8317; plus Claude's design
  (bad1fd9 Ink Drops + Foldling) and fixes (611eee5 attacks land where they touch, 47d62ee/aa3a98c/2090f18 burning
  paper, 41f5792 leech burns off, 1845061 leech-fire parse fix + numbers into data).
- Docs: `docs/CREATURE_IDEAS.md`, `docs/CREATURE_TRIALS.md`, `docs/DESIGN.md`. Data `data/creatures/*.json`,
  encounters `data/creatures/encounters.json`; run a trial with `-- --trials <id>`.
- Workflow `wf_c28d0740-55d` (creatures ch1 design): design critic r1 **false**; later stages not recorded. Workflow
  `wf_7f5a3b7f-861` (creatures verify): tests **ok** (import clean, 115 pure tests 0 failed), review **ok:false**,
  renders ok (`creatures_lineup.png` etc.), critic **FAIL** (hit-flash dome bug; Foldling weakest: striped box, QR-like
  knot, no fire on burn; "Clear" panel hides the kill; Mirror Double not a copy of the player; toad's jar opaque; Leech
  hot pink / toad bright green vs muted bodies; Echo opaque; 9 of 19 encounters never shown in action).
  `tests/creature_shots.gd` is saved at `9f5368a`. Resume fix r1, then recheck.

### vfx/spell-physics (`097fa9f`, GATE.min 606) — 19 commits outside integration
- Purpose: Guy's rule "every spell is physical" (every school and form carries momentum, pushes what it hits and is
  stopped, deflected or scattered). Code: `SpellContact` (the contact law), `SpellPhysics` (incl. `blast`, Ward contact),
  `SprayDraw`; every school's Bolt is a physical piece; physical Walls (solid walls are Breakables).
- Docs: `docs/tech/spell_physics.md` (section 14 = build status), `docs/tech/spell_physics_predicted.txt` (generated
  table), `docs/DESIGN.md`.
- Workflow `wf_c3e5db93-792`: audit ("no spell does anything physical in a real duel yet": Caster.cast has no listener
  in the duel), design (f379e39, 322492c), design critic (5 critical defects), design fix (a7a56e8). **PAUSED: build**
  (resumed 3x), then verify rN / look rN / fix rN. Pushed builds: 4f94f82 … 01f6936 (gate 606 ok) … `271eca9` (15:54, the film's captions).
- The film probe is saved in `097fa9f`. Includes solid-matter through 8a964ba. Still missing faa3d87 and 7b85aa2.

### vfx/rune-sigils (`b75c1cd`, GATE.min 555)
- Purpose: Guy's rule "runes look rich": the rune floor mark is a carved, layered sigil per school, never a plain ring.
  Code: `RuneSigil`, shaders, data, `RuneFx` draws the sigil, `RuneTrap` carves it where no RuneFx plays (blades).
- Docs: `docs/style/rune_sigils.md` (section 9 = art-direction review), `docs/DESIGN.md`, concept
  `shots/rune_sigils_concept.png`.
- Contains combat/runes at its current head 7205d79.
- Workflow `wf_71fbf798-26d`: design, audit (on spell-look-audit), critic:design **REVISE** (applied by the critic,
  c12fdd2). The lean stage `492389c` and the film and sheet `b75c1cd` are on origin. Assess trigger whiteout, faintness at 12 m and air versus telekinesis.

### vfx/spell-look-audit (`9dda92e`, GATE.min 727) — DONE
- Purpose: audit of every school × form look, scored worst first, contact sheets, two in-play look probes. Main finding:
  the VFX bible's lab look is not what players see; nothing outside tests/ called VfxDirector.play / NovaFx.play.
- Doc: `docs/style/spell_look_audit.md`. Based on integration@d846d8b. Consumed by vfx/spell-look.

### vfx/spell-look (`1ba1973`, GATE.min 754) — 22 commits NOT in integration
- Purpose: wire the VFX toolkit into play (one presentation path `SpellPresenter`; trials executor and the duel's
  `DuelSpells` play every cast through it; placeholder art gone), then upgrade the weakest looks (nova, beam, walls,
  bolt burst, blades). Gate suite added: `test_spell_look_wired`.
- Workflow `wf_25221d15-0fd` (script `ordan-spell-look-upgrade-wf_25221d15-0fd.js`): stages wire → wire verify/critic/
  fix rN → `up:<group>` / `crit:<group>:rN` / `fix:<group>:rN` → merge → panel critics. **PAUSED: wire** (resumed 3x;
  5f325c2 = WIP when the workflow was paused to add the walls group). No critic verdict yet.
- After it lands (lead note): launch a per-school VFX workflow for the 21 non-MVP schools (telekinesis bolt invisible on
  contact, sound is a plain dotted ring = forbidden, lightning/arcane white blobs, time, shadow, metal, nature, beasts,
  psychic, light are placeholders).

### ui/title-and-maker (`43d5f0a`, GATE.min 589) — 15 commits outside integration
- Purpose: title screen, first-run wizard maker, robing room in the academy; save/look data; net passes a guest's look.
- Docs: `docs/style/title_and_maker.md`, `docs/DESIGN.md`, `docs/style/hud_hub.md`, `docs/style/wizard_detail.md`,
  `docs/tech/clothes.md`. Cut from ui/hud-and-hub, merged main, clothes, wizard-detail.
- Workflows: `wf_62237f23-c4a` (older title screen, branch `ui/title-screen`, never pushed; superseded) and
  `wf_a18322d3-081`: spec (ce9619f) done; **PAUSED: build**, then verify rN / look rN / fix. Lead review notes to
  carry: no women among 12 presets (partly done in 4322c9d), Randomise kept the same name (done in 4322c9d),
  silhouettes too similar, glowing teal cuff rings, faces 7/9/11 too dark, brass line through SETTINGS/QUIT (done in
  95531e9), sleeve cuffs read as hollow donuts, oversized shoulders, stiff wand arm. WIP `43d5f0a` covers
  `look_maker.gd`, `tests/data/test_loc.gd`, `tests/title_shots.gd`.

### game/duel-core (`8f34cf5`, GATE.min 727) and packages -A (`b4646aa`), -B (`097360a`), -C (`d43f425`)
- Purpose: the playable duel vs a bot: draw-then-aim (A), combat systems mana/focus/failure/stance/cancel/injuries/Ward
  (B), round controller + minimal HUD in 16 languages (C), a bot that draws through the recognizer (D). Guy's duel
  decisions are in CLAUDE.md 9814e7a.
- Doc: `docs/tech/duel_core.md` (rev 2; section 8 = order, section 1.6 = the 10 spell-look conflicts, R1..R8 = hook
  requests to other branches). Based on integration@7398d72 + main (525e703).
- Revision 2 (`3b4c8c3`) addressed the 18 plan findings. A and B are built. C is a 36-file WIP. The parent branch's `8f34cf5` contains only five temporary gitlinks. Keep them out of the combined tree.
- Resume `wf_ea645fbc-030` with step 0c and package checks. Merge B, A, C, build D and play headless. The rules, feel and HUD critics follow.
- Caution: the plan's step 0c ("merge vfx/spell-look before any package is cut") was NOT done; A, B and C were cut from
  3b4c8c3 anyway, and the merge+play stage is to merge spell-look later. B contains "HOOK (R3)" 2f8bb29
  (SolidPieces.sweep lets an aimed piece pass a dashing wizard) and "HOOK (R8)" 63584c7 (Knockback.ward_take,
  dodge_check): these edit files owned by solid-matter / knockback and will conflict with `scripts/spells/solid_pieces.gd`
  on integration (2.5).
- Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).

### beasts/bestiary (`3660a1c`, GATE.min 739) and -small_a (`8d175c9`, 769), -small_b (`6e9742c`, 768)
- Purpose: bestiary deep: animations/mechanics/attacks for 12 creatures + 7 bosses; creatures react to every spell
  (Guy's rule, CLAUDE.md 6c2e364): pushed, lose voxels, flinch, cry, school status on their own matter.
- Docs: `docs/bestiary/*.md` (one per creature, `FRAMEWORK.md`, `REACTIONS.md`, `boss_rules.md`, `ch1to4_shared.md`),
  `docs/DESIGN.md`. Data: `data/creatures/react.json`, `react_oracle.json`; tool `tools/react_oracle.py --check`.
- Workflow `wf_3619b2be-2a9`: audit; designs for small_a (ink drops, foldling, root lurker, mirror shard, rune snake,
  star grain), small_b (leech, lantern eater, glyph moth, wandering echo, alchemy toad, living bell), boss_a (pot heart,
  devouring cloud, open tome, ink whale), boss_b (moth mother, mirror double, forgotten lecturer, `academy_head` (the Rector), data/creatures/bestiary/academy_head.json); each
  had an adversarial critic and a design fix round (all findings answered); reactions probe+design → critic **FAIL** →
  revise (55e5e42); framework built (08b2818 merge of integration@47e795e, 4604d48, 0271cf0, ad54205, 3660a1c:
  CreatureKnock, CreatureReact, KnockbackModel creature ladders; 2 test_ordan_runes tests fail already on the merge
  base). **PAUSED: build:small_a, build:small_b** (worktrees under `/home/user/work/duel/.claude/worktrees/
  wf_3619b2be-2a9-18` and `-19`); boss builds follow, then merge → verify rN / anim critic rN / fix rN.
- Local clone /home/user/work/bossA (detached HEAD d34d5ca) is contained in beasts/bestiary: nothing to save.

### vfx/language (`cd34080`) — in integration
VFX bible `docs/style/spell_vfx_bible.md`, toolkit + VFX lab, the 6 MVP bolts; last commit records Guy's decisions on
the open questions. Workflow `wf_392d6d94-e68`: critics motion/read/craft r1 **false**; r2/r3 started, results not
recorded; stopped.

### vfx/form-burst, form-beam, form-wall, form-rune (forms A, `wf_17285e8b-ace`) — paused
- Purpose: the BURST (bible 4.2), BEAM (4.3), WALL (4.4) and RUNE forms for the six MVP schools, each with a lab, tests,
  sheets and a reel. Blades is not in them (the blades lookdev clone never existed).
- Verdicts: critic burst/wall/beam/rune all **false** (r1); fix:burst done (62d3fc1; colour-vision gate still failing on
  engine renders); fix:beam done (Frost Ray median L* 78.9 vs 74±4); wall had fix rounds 3-4 (236ac60, 69407d7) then a
  WIP ed0448b; rune had fix round 1 (f21ff9f), reel f5e8faf, then WIP 3986efa. Next stages: recheck burst/beam/wall/rune.
  **QUEUED to resume.** All but the form-rune WIP are in integration (via solid-matter, runes and direct merges).
- Note: vfx/spell-look's upgrade groups (nova/beam/walls/boltburst/blades) overlap these looks; resume forms A only
  after deciding with spell-look which one owns each look, or close forms A.

### vfx/form-nova (`d300b98`) — stopped
Nova floor wave + robe aura for the six MVP schools. Forms B workflow `wf_35df39a6-199` (build nova/raise/imbue/
variants; see forms_wf.js, no results recorded). In integration.

### vfx/academy-ward (`bd6bcc4`) — in integration
Academy ward (arena bound) with three concept looks (woven light, leaded veil, aurora script) instead of a honeycomb.
Contains the everything-breaks structure commits. Workflow `wf_7f5e7b24-e1e` (no results recorded). Doc
`docs/tech/destruction.md`.

### maps/everything-breaks (`f676ea8`) and maps/alive (`847c301`) — in integration
Structure/masonry destruction system + destruction test room (`ORDAN_MAP=destruction_room`); then courtyard and Great
Library built of masonry. Docs `docs/tech/destruction.md`, `docs/maps/courtyard_dressing.md`,
`docs/maps/great_library.md`, `docs/style/environment_bar.md`. Workflows `wf_16f6c0d8-6ed`, `wf_162ba5be-42d`,
`wf_f53b02cc-1fd` (results mostly not recorded). maps/everything-breaks is fully inside maps/alive.

### body/clothes (`0309b33`), look/wizard-detail (`6b67625`), ui/hud-and-hub (`af95689`) — in integration
Clothes as their own breakable layer (`docs/tech/clothes.md`, ClothLayer, 13 test_cloth_* suites); wizard detail spec +
audit (`docs/style/wizard_detail.md`); HUD + walkable academy hub (`docs/style/hud_hub.md`, `docs/maps/academy_hub.md`,
`--hub`). Workflows `wf_fc0f216c-532`, `wf_ce42b7d1-2a7`, `wf_6ef41692-be0` (critic rounds r3 started, results not
recorded).

### music/first-pass (`709513e`), sound/sfx-grounded (`c6e7c01`) — in integration
Music: main theme + battle music, 5 rounds (`docs/style/music_brief.md`; critics r1/r2 **false**, round 5 horns).
Sound effects at L1 "game-crisp" (Guy's pick from the style ladder; `docs/style/sound_style.md`; L1 critic 3 **pass**
in r2, critics 1-2 **false**).

### design/blades, design/blades-names, design/new-forms, design/combinations — in integration
Blades school (data, cut-and-barb glyph, recognizer, names in 16 languages); new forms Mark / Tether / Orbit (recognizer
+ grammar); combinations pass 2 (every pair unique, names in 16 languages, cost rule 11 approved by Guy). Integration
renamed the reversed-tether noun "Brace" to "Strut" (524efd3) because combinations uses Brace for arcane>life.

---

## 2.4 Workflows queued, finished, and branches with no workflow

- QUEUED, not running: knockback `wf_f9446fff-a72` (resume at verify r3 / critic r3), voxel loss `wf_f1d62d8a-583`
  (resume at fix r2 → critic r3 / verify r3), forms A `wf_17285e8b-ace` (resume at the 4 rechecks).
- Finished long ago, branch merged into main: casting core `wf_290c529b-1bf` (casting/recognizer, casting/grammar),
  recognizer v2 `wf_b75d064e-dcf`, phase 1 `wf_4dd77729-dfe`, phase 2 `wf_c0b1f570-6ca`, wand arm `wf_07f17abf-be9`,
  P3-1 foundations `wf_ec891e93-d51`, physics-layer map `wf_fcc2418f-340`, phase 3 plan `wf_28eabc32-91e`, effects
  critique `wf_061f2b9c-2c9`.
- Finished, no branch of their own: combinations pass 1 `wf_4a3d07d7-ad1` (→ design/combinations), sound ladders
  `wf_5766fc87-483`, `wf_f499ee4f-8be`, `wf_10945768-9bd`, `wf_b7484ead-ed0` (→ sound/sfx-grounded), music quality
  `wf_7979e02a-c8c`, round 5 `wf_dd6e100b-d40` (→ music/first-pass), blades `wf_7800e205-14a` (→ design/blades*), new
  forms `wf_637b0224-bc9` (→ design/new-forms; its VFX are on `vfx/form-new`, 2.6).

## 2.5 Original merge plan and predicted conflicts

**Current use.** These predictions and the old approval sequence explain the resolutions. Do not repeat the source-branch or main writes. The new merge already includes the active packages. Follow Part 3A for verification and preserve the conflict history below.

### Original promotion criteria

Guy's standing instruction (20 Dec): "continue the rest of the plan and merge stage by stage". Promote each finished
stage to main ONE AT A TIME: a branch goes to main only when (1) its workflow and critics are done and (2) it is green
on the latest integration run. Then merge it to main using the integration's conflict resolutions, push, then the next.
**Order once integration wf_a1910444-d29 ends green: knockback → voxel-loss → solid-matter → sever (after the gore
showcase) → runes (after the follow-up) → creatures chapter1.** Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).

### Step A: finish the integration (prerequisite for every promotion)
See Part 3A.7 (the single source for the integration's REMAINING steps). Then add the branches it does not have yet, each followed by import +
pure suites, and the full gate after each group. Order and the conflicts `git merge-tree` predicts from the local
integration head `72d7b7a` (later steps estimated on top of the earlier simulated merges):

| # | merge into integration | predicted conflicted files |
|---|---|---|
| 1 | `origin/vfx/solid-matter` (`faa3d87` followed by `7b85aa2`) | Keep the integration SolidLink indirection when resolving burst_fx.gd. |
| 2 | `origin/vfx/spell-physics` | data/tuning.json, scripts/casting/grammar/grammar.gd, scripts/ordan/courtyard.gd, scripts/ordan/vfx/spell_fx.gd, scripts/spells/hit_queue.gd, scripts/spells/solid_pieces.gd, scripts/spells/spell_hits.gd, tests/GATE.min, tests/GATE.txt |
| 3 | `origin/vfx/spell-look-audit` | none |
| 4 | `origin/vfx/spell-look` | data/tuning.json, data/vfx.json, docs/tech/knockback.md, grammar.gd, scripts/creatures/creature_spells.gd, courtyard.gd, scripts/ordan/vfx/burst_fx.gd, spell_fx.gd, scripts/spells/knockback.gd, spell_hits.gd, GATE.min, GATE.txt |
| 5 | `origin/vfx/rune-sigils` (`b75c1cd` includes `492389c`) | none |
| 6 | `origin/vfx/form-rune` (WIP 3986efa) | none (or skip until forms A resumes) |
| 7 | `origin/ui/title-and-maker` | data/tuning.json, scripts/main.gd, scripts/ordan/wizard.gd, spell_hits.gd, GATE.min, GATE.txt, tests/test_ordan_no_wrecksmith.gd, tests/test_verify_p3_1.gd |
| 8 | `origin/beasts/bestiary` then `-small_a`, `-small_b` | knockback.gd, GATE.min, GATE.txt, tests/test_trial_ordinary.gd; small_b also scripts/creatures/creature_director.gd |
| 9 | `origin/game/duel-core` with packages B, A and C | tuning.json, GATE.txt and the R3 hook in scripts/spells/solid_pieces.gd. See Part 3B.6. |

Alone against the integration head, without the earlier steps: solid, spell-look-audit, rune-sigils, form-rune, main,
duel-core, duel-core-A merge clean; bestiary* conflict only on tests/test_trial_ordinary.gd; duel-core-B only on
solid_pieces.gd. These predictions predate the styled chip changes at `88ecebd`. Re-check with current heads.

Resolution policy the integration used (keep it):
- Keep both sides; never drop a feature's line. Hit path order for one HitEvent on one part: `Knockback.on_hit` (once;
  areas return early and go through push_area) → `HitChips.before` (cloth share) → `f.apply_hit` → sever's
  severed_part meta and send_off → blast_shock → element_side → `HitChips.after` (chips). Sever-aware hit_dict
  (`sever and not severed_once(ev) and not touched.has(key)`), then clothes' push scaling
  (`if ev.kind == "push" and ClothLayer.on(): h.impulse *= ClothLayer.push_k(f)`). One cast = one spell via
  `SpellHits.set_cast` / spell_state.
- courtyard.gd: keep every var and every attach() (rules/RoundRules, knock/Knockback, solid/SolidPieces+SolidDraw,
  cloth/ClothLayer, ward.wizards, trial_room, `_clear_fountain()` for trials).
- main.gd: beasts' `_open(index)` structure; `--hub` stays an early return; `ORDAN_MAP=destruction_room|library` open
  in `_open(-1)`; never stack entry blocks. ui/title-and-maker adds its boot flow there; the duel puts
  `-- --duel-bot` in duel_entry.gd.
- wizard.gd: keep sever's cloth_soak_reach/blood_reach_k AND main's grip_when_broken; sprint input then the rune root
  (a rooted wizard cannot sprint).
- JSON (tuning.json, schools.json, interactions.json, i18n/*): union of keys; check with a duplicate-key script
  (`json.load(..., object_pairs_hook=...)`), not just `json.tool`. "blades" appears once in schools.json (design side's
  data). Main's name fixes win (pt_BR sentence case, zh "Great" = 巨型). The only known duplicate key is "hero" in
  data/vfx_wall.json (from form-wall).
- Binary audio add/add: take sfx-grounded's chunk_burst_*.wav and .import; keep every art/CREDITS.md section.
- Rule G (gate): `tests/GATE.txt` = union of lines; `tests/GATE.min` = the unique ok count measured on the merged tree.
  Never weaken or delete a test to pass; a test change needs its reason in the commit message.
- Statics that leak across rooms (Knockback.current, SolidPieces.current, RuneTrap.waiting/_status, HitChips._pending):
  reset them when rooms swap.

### Step B: promote to main, stage by stage (Guy's order)
Simulated with `git merge-tree` from main 9814e7a, each step on top of the previous:

| # | promote | what it also brings | predicted conflicts |
|---|---|---|---|
| 1 | `combat/knockback` | — | none |
| 2 | `body/voxel-loss` | — | data/tuning.json, tests/GATE.min, tests/GATE.txt |
| 3 | `vfx/solid-matter` | vfx/form-burst, vfx/language (VFX bible) | tuning.json, GATE.min, GATE.txt |
| 4 | `body/sever-anything` | — | tuning.json, GATE.min, GATE.txt |
| 5 | `combat/runes` | vfx/language (already), form-rune@18743a1, blades in schools.json | data/schools.json, docs/DESIGN.md, scripts/spells/spell_hits.gd, GATE.txt |
| 6 | `beasts/chapter1` | — | scripts/ordan/caster_input.gd, GATE.min, GATE.txt |

Each one alone onto main merges clean; the conflicts are only between them. For every conflicted file, take the
integration branch's version as the reference (`git show origin/integration/2026-12-19-a:<file>`), keep only the
parts that belong to the branches already promoted, then run import, pure suites, the full gate in chunks of <= 8, set
GATE.min to the measured count, commit "Promote <branch> to main", push. Acceptance for each promotion: the branch's
own suites (e.g. test_ordan_knockback, test_ordan_voxel_loss, solid matter suites, test_ordan_sever_any +
test_ordan_bisect, test_ordan_runes, test_trial_*) pass on main, plus the Wrecksmith body suites (test_inner_flesh,
test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out), 0 failed.

Alternative (only if Guy agrees): main is an ancestor of the integration branch (0 behind), so once integration is
green, `git merge --ff-only origin/integration/2026-12-19-a` on main promotes everything at once with the
integration's resolutions. It ignores the "one stage at a time" rule and brings branches whose critics have not passed
(world, VFX forms, music), so do not do it without Guy.

Later promotions (after their workflows end and they are green on integration): spell-physics → spell-look-audit →
spell-look → rune-sigils → title-and-maker → bestiary (+small_a/b, bosses) → duel-core (+A..D). The design/*,
maps/*, clothes, wizard-detail, hud-and-hub, music, sfx-grounded and VFX form branches are already in integration;
promote them when Guy wants them on main. Watch: promoting runes before design/* puts runes' blades entry on main;
later the design branches conflict on schools.json and test_blades.gd (take the design side, blades once).

## 2.6 Historical clone inventory and archived branches

On GitHub, safe to delete once you have checked (fully contained elsewhere): `phase2/casting` (in main),
`design/blades`, `design/blades-names` (in new-forms and combinations), `maps/everything-breaks` (in maps/alive),
`combat/knockback`, `vfx/language`, `vfx/form-burst` (in runes / solid-matter) — but knockback still has a queued
workflow, so keep it until that ends.

The paths below record the original clone layout. For current branches use §2.1.

| clone dir | local branch | head | content | status |
|---|---|---|---|---|
| /home/user/work/sound | `sound/first-pass` | a646889 | SoundDirector, stone room, murmur and tests | saved |
| /home/user/work/voices | `sound/voices` | a76e943 | CC0 recordings | saved and included in sound/first-pass |
| /home/user/work/sfxvox | `sound/sfx-voxel` | 544e809 | rejected restyle | archive only |
| /home/user/work/vfxf_raise | `vfx/form-raise` | 4e45615 | Rising, Pit and lab | tuning WIP saved |
| /home/user/work/vfxf_newforms | `vfx/form-new` | 197beab | Mark, Tether and Orbit effects | 25 files saved |
| /home/user/work/env | `env/courtyard` | 8b5fcc3 + 64 dirty files | courtyard dressing | its content went into maps/alive (e57e326 "from env/courtyard's working tree"); stale |
| /home/user/work/library | `maps/library` | 5a6b9c7 | Great Library critic round 1 | in integration (via maps/alive); stale |
| /home/user/work/sfx | `sound/sfx` | 1446ef8 | first synthesized/CC0 SFX | in integration; stale |
| /home/user/work/voxloss_m, voxloss_sm | `tmp/vl-merge`, `scratch` | 2635e46, c0759e5 | scratch merges | discard |
| /home/user/work/vfxf_wall_r | `vfx/form-wall` | 236ac60 | an older second clone of form-wall | discard (origin is newer) |
| /home/user/work/fw | `fw/framework` | 3660a1c | = beasts/bestiary | nothing to save |
| /home/user/work/bossA | detached | d34d5ca | boss group A round 2 | contained in beasts/bestiary |
| /home/user/work/handover | `docs/handover` | `2ee833a` (first push, 20 Dec 16:2x UTC) and later refresh commits | this handover: `docs/handover/*.md`, `tools/handover_status.sh` | **on origin**; the newest head is `git log -1 origin/docs/handover` |
| /home/user/work/{arm, bladecut, grammar, recognizer, recognizer2, p3, phase1} | look/conducting-arm, probe/blade-cuts, casting/grammar, casting/recognizer, casting/recognizer-v2, phase3/foundations, phase1/body-and-world | — | early phases | all contained in main; stale |
| (title clone history) | `ui/title-screen` | — | older title-screen workflow wf_62237f23-c4a | superseded by ui/title-and-maker |

Original WIP paths and saved heads are indexed in Part 0 §0.6. The old dressing and library changes are also preserved in `backup/env-courtyard-wip` at `13b9eae` and `backup/maps-library-wip` at `0a3bd20`. Compare them against maps/alive before reusing any change. Appendix D contains the original fallback diffs.

Never commit `hitches.txt` (the fps meter's dev log, now in .gitignore on vfx/spell-look) or stray `*.import` /
`*.uid` files of probes you did not mean to add.
