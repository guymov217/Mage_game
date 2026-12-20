<!-- Ordan handover, part 3. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 3. Integration (3A) and the duel core vs bot (3B)

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:35 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

State as of 2026-12-20, about 15:35 UTC. Everything below was read from the clones, the branches on origin, the
workflow scripts and the workflow journals. Nothing was run to produce it.

Two workstreams:
- **3A. Periodic integration.** Claude workflow `wf_a1910444-d29`. Branch `integration/2026-12-19-a`.
- **3B. The duel core.** Stage 2, the first playable duel against a bot. Claude workflow `wf_ea645fbc-030`.
  Branches `game/duel-core`, `game/duel-core-A` and `game/duel-core-B`.

Commands, the render recipe and commit conventions used below are in Part 1 §5-§6 (gate = `sh tools/gate.sh <suites>`, <= 8 suites per call; pure suites = `$G --headless --path . --script res://tests/run_suites.gd`).

---

## 3A. Integration

> **Current chapter card, 20 Dec**
>
> - **DONE** · `integration/2026-12-19-a-gpt` at `7d5ce64` reconciles the saved matter changes behind SolidLink, the shove and recovery logic, rubble cleanup, rendering caches and release sounds. The old 765 lines were 754 IDs. Three knockback checks and another torso recovery case bring the count to 758 passing IDs. All 260 pure checks passed.
> - **Review** · Round 1 video recheck accepted with scripted court casts and a drawn cast against the toad. The dropped lab act and the remaining drawn-cast coverage in issue 5 are outside that acceptance.
> - **COMBINED** · `integration/2026-12-20-b` at `f70e678b` brings the active work together. All 414 pure checks passed. The campaign covered all 958 distinct physics tests in 160 suites, including reruns after fixes. See [PROGRESS.md](PROGRESS.md) for the outstanding checks.
> - **NEXT** · Compare new changes every six hours on Guy's device. Verify each candidate on its own checkout. Report unique test IDs, missing suites, exit errors and review findings in [PROGRESS.md](PROGRESS.md).
> - **OPEN** · Keep older issue reports for reproduction. Recheck any unverified physical or visual cases before closing them. Stage merges stay on new branches.

### Preserved source card for `88ecebd`

> **Chapter card**
>
> - **Goal:** Guy, 19 Dec 09:49: merge all branches periodically to check that everything plays together (CLAUDE.md "INTEGRATE OFTEN").
> - **Branch / clone:** `integration/2026-12-19-a` @ **`88ecebd`** (GATE.min **765** committed; the true unique count is **754**, 3A.7 step 0). Clone on Claude's machine: `/home/user/work/integ`. Workflow `wf_a1910444-d29`.
> - **Design docs:** The workflow procedure is copied in 3A.8. The resolution policy is in Part 2.5. There is no design doc.
> - **DONE:** Merges of 23 branches in groups (3A.3). The full gate green (765 ok lines summed over 16 chunk logs = 754 unique tests, 0 failed). Fix round 1 for critic issues 2, 3, 4, 7 and 8, the freshness re-merges (issue 1), and the test-change records (issue 6, in the `88ecebd` message). Pushed.
> - **IN PROGRESS at handover (16:15 UTC):** The workflow stopped during `fix:r1`. Its render script (court, lab and creature acts) started the court act; try 1 was OOM-killed at 16:11 (exit 137, a 1.2 MB partial `court.avi`). Recheck r1 has not started.
> - **REMAINING:** 3A.7: (0) commit `tests/GATE.min` = 754. (1) merge `vfx/solid-matter` `faa3d87` and render `integration_play.mp4` plus `integration_sheet.png` (court + creature acts; the lab act is dropped, 3A.5 decision). (2) Recheck r1, checks a-d. (3) Promote branches in Guy's order. (4) Run a new dated integration with the newer branches.
> - **OPEN DEFECTS:** 3A.6 has the table, verbatim in substance, plus the "Other open items" list after it: shards of the great charged stone Bolt glance and do not lodge; contact stats are inflated; `Breakable.pieces` keeps debris; defaults that wait on Guy (Strut vs Brace, blades `element.chip`).
> - **Deliverables to show Guy:** `integration_play.mp4` (25-45 s, courtyard, captioned) and `integration_sheet.png`.

### 3A.1 Why it exists (Guy's rule)

CLAUDE.md on main, line 108, "INTEGRATE OFTEN":
- Every few hours, and after any big feature lands, merge ALL active work branches onto a dated branch
  `integration/YYYY-MM-DD-x` cut from main.
- Resolve every conflict by understanding both sides. Never drop one side.
- Run the import, the pure suites and the full gate. Set `tests/GATE.min` to the combined ok count.
- Play the real duel and the trials headless.
- Render ONE combined clip where the features meet: a hit that pushes, chips voxels, lodges stone and severs; a rune; a
  creature.
- Fix cross-feature bugs on the integration branch.
- **A branch whose own workflow and critics are done is promoted to main from a green integration run.** Branch work then
  continues on its branch and merges main afterwards.

Guy's promotion policy (20 Dec, lead notes):
- Promote one branch at a time: merge it to main using the integration's conflict resolution, push, then do the next.
- Planned order, once this integration ends green:
  1. combat/knockback
  2. body/voxel-loss
  3. vfx/solid-matter
  4. body/sever-anything (after the gore showcase finishes)
  5. combat/runes (after its follow-up workflow)
  6. beasts/chapter1
- **Nothing has been promoted to main yet.** Main is still at `9814e7a` (CLAUDE.md: Guy's duel decisions).

### 3A.2 Where it lives

| Item | Value |
| --- | --- |
| Branch | `integration/2026-12-19-a`. origin is at **`88ecebd`** (16:15 UTC). |
| Clone | `/home/user/work/integ`. It was cloned from `/home/user/mage_game` because a direct GitHub clone failed with curl 18; origin was then reset to `https://github.com/guymov217/Mage_game.git`. |
| Local state | Clean and equal to origin. `8a964ba` (a solid-matter commit brought in by the merge), `72d7b7a` "Integration: merge vfx/solid-matter (a light chip cannot fling a heavy stone)" and `88ecebd` (the styled chips, 3A.5) are pushed. |
| Base | origin/main `86318f0` (19 Dec 09:52), the CLAUDE.md "integrate often" commit. main has since been merged in twice (`a31f8cc`, `add4898`). |
| Workflow script | `chore/workflow-scripts:tools/workflows/ordan-integrate-all-wf_a1910444-d29.js`. Procedure in 3A.8. |
| Old deliverables | `shots/integration_play.mp4` (40.9 s) and `shots/integration_sheet.png`. They were sent to Guy on 20 Dec, then **lost in container restart #1**. The fix round re-renders them (3A.5). |

### 3A.3 What was merged, in order (first-parent history of the branch)

The plan agent simulated merge orders and settled on the order below.

**Skipped because another branch fully contains them:**
- combat/knockback, inside combat/runes
- vfx/language, inside runes, solid-matter and the form branches
- vfx/form-burst, inside solid-matter
- vfx/form-rune, inside runes
- design/blades and design/blades-names, inside design/new-forms and design/combinations
- maps/everything-breaks, inside maps/alive

**Skipped because they are 0 commits ahead of main:** phase2/casting, casting/grammar, casting/recognizer,
casting/recognizer-v2.

**Round 1 (19 Dec):**

| Group | Merge commit(s) | Branch (tip merged) | Notes |
| --- | --- | --- | --- |
| hit | `6dd66fe` | body/voxel-loss (e75f86b) | clean |
| hit | `f05e102` | vfx/solid-matter (c2bf44d, a WIP tip) | spell_hits.gd: kept `Knockback.on_hit`, dropped the dead `made0` (voxel-loss moved the chip API to `HitChips.before/after`) |
| hit | `7ac090f` | combat/runes (45e735e) | schools.json: kept every `element.chip`, added runes' blades school with `"chip": "blow"` (an integration choice). tuning.json: union. DESIGN.md: one table row now carries 3 edits |
| hit | `6bf469d` | body/sever-anything (de258e5, a WIP tip) | courtyard.gd: every var and every `attach` kept (knock, solid, SolidDraw, rules). wizard.gd: kept main's `grip_when_broken` and sever's `cloth_soak_reach` |
| fix | `0d255df` | - | test_solid_matter_data counts the blades school once it lands |
| vfx | `72870f7` `cb73412` `72d524a` `1aea5f7` `b8fe2a4` | form-beam, form-wall, form-nova, academy-ward, form-wall fix round 3 | spell_fx.gd: both var blocks kept and wall delegated to WallFx. breakable.gd and falling_shaft.gd: both sides kept |
| fix | `b23bd87` | - | tracked the generated .uid and .import files |
| design | `7c5107c` `b4dd7ea` | design/new-forms, design/combinations | **Naming decision for Guy: the reversed Tether's English noun "Brace" became "Strut" (`524efd3`)**, because combinations gave "Brace" to the arcane>life reaction. pt_BR new parts were lower-cased to follow main's sentence-case rule |
| fix | `16a2946` | - | test_new_forms name expectations follow main's pt_BR / zh rules |
| world | `248874a` `0c10b25` `15292dd` `5c66104` `418b0ab` `d7e6b40` | maps/alive, body/clothes, look/wizard-detail, music/first-pass, sound/sfx-grounded, ui/hud-and-hub | spell_hits.gd: sever-aware `hit_dict`, then the cloth push scale. The voxel_body shader keeps both `lining8` and `cloth_in`. The 50 `chunk_burst_*.wav` come from sfx-grounded's L1 set (the one Guy chose). wizard.gd: the rune root is applied after sprint, so a rooted wizard cannot sprint |
| fix | `8f87203` (message says "WIP saved") | - | clothes and chips work together (`ClothLayer.whole_at/took_whole/after_chips`), plus test adjustments (3A.6, item 6) |
| fix | `fb6165b` | - | test_ds_room drops freed Debris from `Breakable.pieces`. The root cause stays open: `scripts/destruction/debris.gd:244` never erases them |
| fix | `6ea8d10` | - | tracked music and hub .import files |
| beasts | `0d364cc` | beasts/chapter1 (0ea8317) | main.gd now uses beasts' `_open(index)` structure with `--hub` and `ORDAN_MAP` inside it (B switches rooms) |
| fix | `81221e0` | - | the ink_drops and folding creature JSON got a "blades" entry (an integration default, open for design) |
| fix | `3e5bdb9` | - | `Courtyard._clear_fountain()`: the trial lane removes the fountain's masonry blocks (they blocked every bolt; this caused 8 trial failures) |
| fix | `f52179c` (WIP) + `4e6ab64` | - | Two fixes. (1) fighter.gd `_hold_on` hangs a thin limb as `break_loose` does, so a broken arm drops the wand. (2) `blades.rune_leg_k` set to 0.5. **Full gate green: 727 unique ok, 0 failed. GATE.min = 727** |
| play | `e3e7a48` (WIP) + `d846d8b` + `50cc0f3` | - | `tests/integration_show.gd` probe. Fix: the fountain clears without creaking, which had caused an `add_child` error at every drawn trial start |

**Round 2 (20 Dec, re-merge after critic r1 said "stale"):**

| Commit | What |
| --- | --- |
| `a31f8cc` | merge main (every spell physical, runes look rich, creatures react) |
| `df6c501` | merge body/voxel-loss (`HitChips.reset` between tests) |
| `1c42d41` | merge combat/runes, fix rounds 4-8 (living glyph per school, capped leg damage `3712e1c`, own-push blows never merge in HitQueue) |
| `522e3c8` | merge vfx/solid-matter |
| `bd1e87e` | merge body/sever-anything (body cut in two, halving NaN fix `1585e5a`, gore showcase) |
| `eab0112` | merge vfx/form-wall, fix round 4 |
| `6523c19` | merge beasts/chapter1 |
| `cb595a2` | **Integration fix round 1, part 1** (3A.5) |
| `7398d72` | WIP saved at container restart #1 |
| `0535b9f` | merge body/sever-anything (gore probe only) |
| `0d86dbd` | WIP fix round 1: pure suites clean, `tests/integration_court.gd` probe, SolidLink, the run_suites CompileWatch, the runes x HitQueue test |
| `47e795e` | WIP 2: a creature flinch delays its next attack; test_trial_ordinary parses |
| `f0e5c84` | WIP 3: `blades.rune_leg_k` 0.5 again, now with runes' leg cap |
| `add4898` | merge main (Guy's duel decisions in CLAUDE.md) |
| `0d23a3a` | merge beasts/chapter1 (leech-fire parse fix) |
| `c36cf19` | merge body/sever-anything. Knockback caps test: kept the ward bound, because the courtyard walls are now breakable masonry |
| `1f6ad51` | merge vfx/solid-matter fix round 2. data/vfx.json earth dust: both fixes kept |
| `6f87f43` | **Integration fix round 1**: typed SolidPieces/Fighter uses in spell_fx.gd, burst_fx.gd and vfx_director.gd go through `scripts/spells/solid_link.gd`, so the pure suites compile without autoloads |
| `72d7b7a` | merge vfx/solid-matter ("a light chip cannot fling a heavy stone"); pushed |
| `88ecebd` | Integration fix round 1: a rune's chips fall its own way (styled chips), GATE.min 765 (a sum: the unique count is 754, 3A.7 step 0), the round's record (issue 6); pushed 15:37 |

### 3A.4 Gate history and numbers

| Point | Import | Pure suites | Full gate | GATE.min |
| --- | --- | --- | --- | --- |
| after hit group | clean | 182 tests, 4 failed, then 3 (test_spell_names, pre-existing on runes) | not run | 568 (placeholder) |
| after vfx | clean | 221 / 3 failed (same) | targeted only | 568 |
| after design | clean | 242 / 0 (after `16a2946`) | not run | 568 |
| after world | clean | 246 / 0 | 107 suites: 653 ok, 4 failed | 654 |
| after beasts | clean | 257 / 0 | 119 suites: 736 ok, 2 failed | 736 (wrong: counted repeats) |
| gate step `4e6ab64` | clean | 257 / 0 | 15 chunks, all PASS, 738 ok lines = **727 unique** | **727** (current value in the file) |
| fix r1, now | clean | **259 tests, 0 failed** (`pure6.log`) | 16 chunks in `/tmp/claude-0/s/000975821764/scratchpad/integ_fr1/gate4/`, all PASS: 765 ok lines summed = **754 unique tests**. chunk_08 had 1 FAIL (`test_ordan_runes.test_every_rune_its_own_effect_and_push`); the re-run with the uncommitted styled-chips fix (chunk_08b) gave 60 ok, PASS | committed 765 (a sum); correct to 754 (3A.7 step 0) |

`tests/GATE.txt` now lists **121 suites**.

Counting trap: `tests/runner.gd` filters suites by substring. For example, `test_ordan_wizard` also runs
`test_ordan_wizard_look` and `test_ordan_wizard_inside`, and `test_verify_p3_1` also runs `test_verify_p3_1_warm`. Adding
up ok lines from 8-suite chunks therefore double-counts. **GATE.min must be the UNIQUE ok count** (dedupe the `ok   <suite>.<test>`
lines). The canonical command, for every branch:

```
grep -hoE '^ok +[^ ]+' <all chunk logs> | sort -u | wc -l      # -> tests/GATE.min
```

On `88ecebd` the fix agent's 16 chunk logs held 765 ok lines but **754 unique tests**. The 11 repeats are
`test_ordan_wizard_look` x7, `test_ordan_wizard_inside` x3 and `test_verify_p3_1_warm` x1. So the committed GATE.min 765 is
a sum, and 3A.7 step 0 corrects it to 754. A default `sh tools/gate.sh` (3 chunks) puts GATE.txt lines 65-79 in one chunk,
prints about 754 ok and therefore FAILS with "only 754 ok, expected at least 765" until step 0 is committed. That is the
known GATE.min error, not a lost test. Never use a summed count, whatever the chunking.

Known flake under machine load: `test_env_courtyard.test_physics_tick_budget` fails when other Godot processes run. It
passes alone. Do not weaken it.

Known noise:
- The pure runner used to print "Identifier not found: Data/Sfx/Save" compile errors: autoloads do not exist under
  `--script`. Since `0d86dbd`, `tests/run_suites.gd` has a `CompileWatch` logger that **fails the run on any
  compile or parse error**. Keep it that way; do not reintroduce typed Fighter or SolidPieces references into VFX scripts
  (go through `SolidLink`).
- `data/vfx_wall.json` line ~128 has a duplicate `"hero": 1.0` key, pre-existing from vfx/form-wall and harmless. JSON checks
  must use a duplicate-key hook (`json.load(..., object_pairs_hook=...)`), because `python3 -m json.tool` misses
  duplicates.

### 3A.5 Fix round 1 before the final save

The workflow stopped in phase **Fix, round 1** (`fix:r1`). It was restarted three times: container restart #1 at
~10:46, a usage stop, and restart #2 at ~14:12. The last agent started at 14:12.

The critic r1 found 3 major and 5 minor issues (full list in 3A.6). Since 14:12 the agent has:
1. Re-merged vfx/solid-matter (`72d7b7a`, now pushed).
2. Run the full gate in 16 chunks: all pass after the styled-chips fix.
3. Written the **styled-chips fix** (committed at `88ecebd`), which makes runes' own way of taking voxels apply to HitChips' chips
   too, not only the first wound piece:
   - `SpellHits.apply` builds `style = {piece_max, tint, fling_mps}` from the event's meta and writes it on `h.chip.style`.
   - `HitChips._chips` uses one group when `piece_max > 0` and sets `Chunk.style` around `Chunk.spawn`.
   - `HitChips.rescue(res, dir_w, style)` and `finish()` keep a styled blow's own colours.

   This fixes `test_ordan_runes.test_every_rune_its_own_effect_and_push`.
4. Prepared the renders (Claude-only script `integ_fr1/render.sh`). It renders three movies one at a time, each after
   waiting for 2000 MB available:
   - `court` (`--probe integration_court`, `ACT=court`)
   - `lab` (`--probe integration_show`, `ACT=lab`): **dropped** from the deliverable (3A.7 step 1)
   - `creature` (`--probe integration_show`, `ACT=creature`)

   It then edits them into `shots/integration_play.mp4` plus `shots/integration_sheet.png`. At 16:11 the court act's try 1
   was OOM-killed (exit 137); nothing else had rendered. The new probe `tests/integration_court.gd` (committed in `0d86dbd`) stages the merged features in the
   **real courtyard** (maps/alive), 12 m apart, through the game's real hit path: SolidPieces -> HitQueue ->
   SpellHits.apply -> Knockback + Fighter.apply_hit + HitChips. Its beats:
   1. A great charged stone Bolt from the duel camera.
   2. An ice Bolt from the side.
   3. A stone Bolt close up.
   4. The aftermath.

**What fix:r1 still has to do (if Claude stops, ChatGPT does it):** items 1-3 are DONE and pushed in `88ecebd` (styled chips committed, GATE.min 765 committed but it is a sum: see 3A.7 step 0; branch pushed). Items 4-5 remain; 3A.7 restates them with the render decision.
1. Commit the styled-chips change, e.g. `Integration fix round 1: a rune's styled blow takes all its chips its own way`.
   Re-run `sh tools/gate.sh test_ordan_runes,test_ordan_voxel_loss,test_ordan_spell_hits,test_ordan_knockback`.
2. Recount GATE.min as the unique ok count over all 121 suites and commit it.
3. Push `integration/2026-12-19-a`; the local branch is 2 commits plus the fix ahead of origin.
4. Render the acts (court + creature; the lab act is dropped, see the decision in 3A.7 step 1), encode, and produce
   `integration_play.mp4` (25-45 s, captioned, 1600x900, H.264 yuv420p) and `integration_sheet.png` (a frame grid).
   Extract frames with ffmpeg and look at them before sending.
5. Report each critic issue as fixed or not fixed, with evidence.

Then the workflow runs an **independent re-checker** (`recheck:r1`). If it fails, fix r2, recheck r2, fix r3 and recheck
r3 follow (at most 3 rounds).

### 3A.6 Critic r1 findings and their status

Critic r1 ran on `50cc0f3` and returned **pass=false**. It also confirmed:
- No conflict hunk was lost.
- GATE.txt is a full union.
- The pure suites pass.
- One HitEvent runs `Knockback.on_hit` once, `HitChips.before/after` once and `apply_hit` once.
- The sever rules hold.
- A rune pushes by its own type.

| # | Severity | Issue | Status at 15:35 |
| --- | --- | --- | --- |
| 1 | major | **Stale integration.** The hit branches had moved by 3, 19, 21 and 19 commits, form-wall by 2, beasts by 8, main by 3. The clip showed the old flat rune ring and a toad that did not react | Re-merged (round 2 above). At handover two solid-matter commits were missing, `faa3d87` and `7b85aa2`. The newer branches (3A.7) are deliberately NOT in this run. On `blades.rune_leg_k` the critic said to keep runes' leg cap and drop the 0.5 if the test passes; the fixer kept **0.5 together with the cap** (`f0e5c84`). The recheck should judge that |
| 2 | major | **Creatures bypass the shared hit path.** They had no knockback and no flinch, and lodged stones fell out after 3 s (`fragment_s`) | Fixed in `cb595a2` + `47e795e`. `CreatureDirector.react` applies the KnockbackModel push / tier, a lift, a flinch that holds the attack (`react.flinch_s`) and a lean (`CreatureVisual.animate`). Bosses take half. Lodging follows `data/solid_matter.json` `lodge.stay`. Test: `test_trial_spells.test_a_drawn_stone_pushes_the_toad_and_stays_in_it`. Creatures still do not go through `SpellHits.apply` itself; the bestiary workstream owns the deeper version |
| 3 | major (plausible) | **Solid matter x sever.** `SolidPieces._flush` made a new HitEvent per step, so a Bolt's flakes could finish a second sever stage or cut a second part | Fixed in `cb595a2`: `SpellHits.set_cast` / `spell_state` gives one shared record per cast. Test: `test_ordan_sever_any.test_one_cast_over_several_events_is_one_spell` |
| 4 | minor | Dark earth dust "matter" cubes floated about 4 s over the landed chunk | Fixed: `cb595a2`, data/vfx.json pale dust that settles in 0.8-0.9 s, combined with solid-matter's fix in `1f6ad51` |
| 5 | minor | The clip was shot on the lab stage (black void), captions were stale or overlapping, and the cut was injected (`SpellHits.set_edge`), not a cast spell | Probe `tests/integration_court.gd` added (court act). **Render not done yet** (court try 1 OOM-killed 16:11). Decision for recheck r1 (3A.7 step 1): the lab act is dropped; the "spells played by the VFX director / cut injected, not drawn" part stays **open, accepted** for r1 (minor) and is fixed in the next integration run. Lead notes add: the Lance showed as a glowing square slab, a big white dust cloud at the sever, and the old thin rune ring (until vfx/rune-sigils merges) |
| 6 | minor | Test changes in WIP `8f87203` were not recorded: knockback bounds went to the ward ±0.3 m, dead-ragdoll travel 0.1 -> 0.05 m with dv_h ≥ 0.5, four cloth tests use `light_cut_J`, test_verify_p3_1 accepts cloth fire. `4e6ab64` wrongly says "No test was changed". Merge messages do not record resolutions | **DONE in the `88ecebd` message** (it lists the test changes of `8f87203`, `1aea5f7` and the `blades.rune_leg_k` change, with reasons). Every later merge message must list its resolutions (round 2 messages do) |
| 7 | minor | Pure suites reported "0 failed" despite compile errors | Fixed: `0d86dbd` (CompileWatch in tests/run_suites.gd), `6f87f43` (SolidLink) |
| 8 | minor | Runes x knockback in HitQueue: a rune's own-push event merged with another spell's blow on the same part, so a push was lost or doubled | Fixed by combat/runes round 8 (`3712e1c`, merged in `1c42d41`). Test added in `0d86dbd`: `test_ordan_spell_hits.test_a_runes_own_push_blow_never_merges_with_another_spells` |

Other open items from the play test and the merges. They are recorded, not fixed; owners are given where one exists.
- The great charged stone Bolt (J 283) lodged nothing: its shards glance at 42-97°. Only the plain Bolt lodges, 2
  shards. Owner: vfx/solid-matter.
- Shards resting on a downed wizard report about 70 contacts with J=0. No damage is applied, but the body-contact stats are
  inflated.
- Debris heaps are never erased from `Breakable.pieces` (`scripts/destruction/debris.gd:244`). This is only worked around
  in test_ds_room. Owner: maps.
- Godot prints "BUG, indexing did not unpair geometries from light" at quit after drawn runs. It is an engine message and
  harmless.
- Integration defaults waiting for a design decision:
  - blades `element.chip = "blow"`;
  - the creature "blades" beats in ink_drops.json and folding.json;
  - **Strut vs Brace**;
  - pt_BR lower-casing of the new reaction names;
  - the forms text in interactions.json still names pass-1 reactions.

### 3A.7 Original integration checklist

**Completed on continuation branches** · The recount, matter merge, render and round 1 recheck are recorded above. The next combined branch exists and awaits final evidence. Step 3 promotions are suspended. Use this earlier list only for the original acceptance criteria.

0. **Correct GATE.min** (fix-round finding of the handover check). Re-measure: run every GATE.txt suite in chunks of ≤ 8
   with `GATE_MIN_OK=0` and a `GATE_LOG` per chunk, in a fresh directory (the exact loop is in 3A.8; it is safe to
   re-run after an OOM), then `grep -hoE '^ok +[^ ]+' $D/*.log | sort -u | wc -l`. Expect **754**, 0 failed. Commit `tests/GATE.min` = 754 with
   the message "Gate: GATE.min 754 (765 summed 11 repeats from substring matching: test_ordan_wizard_look x7, _inside x3,
   test_verify_p3_1_warm x1; no test lost)" and push. Acceptance: `sh tools/gate.sh` (default, 3 chunks) prints
   "gate: 754 ok, 0 failed" and PASSES.
1. **Finish fix round 1** (3A.5, items 4-5).
   - Integration was missing two solid-matter commits at handover. Merge `faa3d87` (pinned crush), then review the frost mist WIP `7b85aa2`. Preserve `SolidLink.fighters()` and untyped actor references in `burst_fx.gd` to avoid pulling autoloads into pure tests. Re-run `sh tools/gate.sh test_solid_matter,test_ordan_spell_hits,test_ordan_knockback` and recount (step 0).
   - **Render decision (taken for recheck r1):** drop `ACT=lab`. Render only `--probe integration_court` (court.avi) and
     `--probe integration_show` with `ACT=creature` (creature.avi). Issue 5's remaining part (the court act's spells are
     played by the VFX director, and the sever beat is not in the court act) is recorded as **"open, accepted"** for r1:
     it is minor, and the next integration run (step 4) adds a drawn-cast sever beat and a rune beat to
     `tests/integration_court.gd`, casting through `StrokeSynth` + the recognizer as `integration_show.gd`'s
     `_creature_draw` does. The recheck must not fail r1 for the lab stage, which is no longer in the clip.
   - Render commands (one Godot at a time; lavapipe recipe in Part 0 section 0.4.0):

     ```
     xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie court.avi -- --probe integration_court
     ACT=creature xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie creature.avi -- --probe integration_show
     for n in court creature; do ffmpeg -y -i $n.avi -c:v libx264 -pix_fmt yuv420p -crf 20 -an -r 30 $n.mp4; done
     printf "file '%s'\n" "$PWD/court.mp4" "$PWD/creature.mp4" > list.txt
     ffmpeg -y -f concat -safe 0 -i list.txt -c copy integration_play.mp4
     D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 integration_play.mp4)
     ffmpeg -y -i integration_play.mp4 -vf "fps=20/$D,scale=400:-1,tile=5x4" -frames:v 1 integration_sheet.png
     ```

   Acceptance:
   - Import clean.
   - Pure suites 0 failed and 0 compile errors.
   - Every GATE.txt suite passes in chunks of ≤ 8, and the unique ok count ≥ GATE.min (754 after step 0).
   - Branch pushed.
   - integration_play.mp4 (25-45 s) and integration_sheet.png exist; ffprobe reads them; frames checked (no missing parts,
     floating stones, stale or overlapping captions, black frames).
2. **Recheck r1.** Repeat the critic checks a-d, using an agent or a person who did not write the fixes:
   - (a) For each merged branch, diff `origin/<branch>` against the integration branch on the files that conflicted. Look
     for lost hunks: functions, rules, tuning keys, tests, DESIGN sections.
   - (b) Trace one HitEvent from a spell through SpellHits to the Fighter. Knockback runs once and chips are taken once.
     Sever keeps its rules: two-stage, one part per spell (now per cast), traps never sever. Solid matter lodges and does
     not pass through. A rune pushes by its own type. Creatures react: push, flinch, keep the stone.
   - (c) Extract frames from the new clip (court + creature acts). Check for missing body parts, floating stones,
     z-fighting, black frames and wrong captions. Issue 5's director-played spells / no drawn sever are "open, accepted"
     for r1 (step 1); do not fail r1 on them.
   - (d) No test was weakened, and GATE.min is honest.

   Pass only with no blocker or major issue. Run at most 3 fix/recheck rounds.
3. **Promote to main**, one branch at a time, in the 3A.1 order, using the integration resolutions:

   ```
   git checkout main
   git merge --no-ff origin/<branch>
   ```

   Re-apply the same resolutions; `git rerere` helps, or copy the resolved file from the integration branch. Then run
   the gate on main and push. Promote only branches whose own workflow and critics have passed:
   - combat/runes passes only after its follow-up workflow `wf_63eea826-4ad` (see the runes section).
   - body/sever-anything passes only after the gore showcase `wf_6d699947-104`.
4. **Next integration run** on a NEW dated branch (e.g. `integration/2026-12-20-a`), cut from the new `main`. This is
   the **complete** merge list (the single source: `00_START.md` 0.4 action 10 points here). Counts are commits not in
   `integration/2026-12-19-a`, measured at 16:35 UTC; re-measure with
   `git rev-list --count origin/integration/2026-12-19-a..origin/<branch>`:
   - everything already in `integration/2026-12-19-a` (merge that branch first, after its fix round 1 and recheck r1);
   - vfx/solid-matter `7b85aa2` (2, including `faa3d87`) if not already integrated
   - body/sever-anything `45d8df4` (1 commit: `Fx.ground_only` + 2 `.uid`) and any later gore-showcase commits;
   - vfx/spell-physics `097fa9f` (19)
   - vfx/spell-look `1ba1973` (22, includes spell-look-audit and an older spell-physics)
   - vfx/rune-sigils `b75c1cd` (14, includes `492389c`)
   - beasts/chapter1 `9f5368a` (1, the shots probe)
   - beasts/bestiary `3660a1c` (56, includes chapter1 through `1845061`)
   - beasts/bestiary-small_a `8d175c9` (60, four beyond bestiary)
   - beasts/bestiary-small_b `6e9742c` (64, eight beyond bestiary)
   - ui/title-and-maker `43d5f0a` (15)
   - game/duel-core `8f34cf5` (9, includes five temporary worktree links to remove), A `b4646aa` (16),
     B `097360a` (15) and C `d43f425` (9, unreviewed). Combine through the duel branch after 3B.6 steps 3-4.
   - combat/runes, combat/knockback, body/voxel-loss had no missing commits. Re-merge if they moved.

   The six-hour check was disabled per FINAL_STATE. Check the fetched branches before starting a new dated run.
   If another run exists, read its commits and continue from it. In this run also fix issue 5 properly. Add a
   drawn-cast sever beat and a rune beat to `tests/integration_court.gd` (step 1).

### 3A.8 Exact procedure to repeat an integration (as the workflow does it)

The rules (from the workflow script):
- **One Godot process at a time.** Before each launch, wait until `free -m` shows at least 2000 MB available (2500 for the
  duel work). Check every 30-60 s, for up to 20 min.
- Never kill a process you did not start.
- Never push to main or to any branch other than the integration branch.
- Always merge `origin/<branch>`, never a local branch. Run `git fetch -q origin` right before each merge, because WIP
  branches move.

```
cd /home/user/work/integ            # or: git clone -q /home/user/mage_game /home/user/work/integ2 && cd ... && \
                                     #     git remote set-url origin https://github.com/guymov217/Mage_game.git
git fetch -q origin
git checkout -b integration/2026-12-20-a origin/main
# 0. Inventory: every origin branch ahead of main, with its last date
for b in $(git branch -r | grep -v HEAD | sed 's#origin/##'); do
  echo "$b $(git rev-list --count origin/main..origin/$b) $(git log -1 --format=%cd --date=short origin/$b)"; done
# Skip a branch contained in another: git rev-list --count origin/<container>..origin/<b> == 0
# Predict conflicts: git merge-tree --write-tree --name-only HEAD origin/<b>
```

Merge order: by group. Run import plus pure suites after each group, and the gate after each group if time allows, so
that you know where a break started.
1. **hit**: body/voxel-loss, vfx/solid-matter, combat/runes, body/sever-anything. Order matters: solid-matter already
   contains knockback, language and burst.
2. **vfx**: vfx/form-beam, vfx/form-wall, vfx/form-nova, vfx/academy-ward. Keep every form registered in
   `scripts/ordan/vfx/spell_fx.gd`.
3. **design**: design/new-forms, then design/combinations.
4. **world**: maps/alive, body/clothes, look/wizard-detail, music/first-pass, sound/sfx-grounded, ui/hud-and-hub.
5. **beasts**: beasts/chapter1, or beasts/bestiary which contains it.
6. **New for the next run (suggested)**: vfx/spell-physics, vfx/spell-look, vfx/rune-sigils, ui/title-and-maker,
   game/duel-core, plus the duel package branches once they merge into it.

For each branch:

```
git fetch -q origin
git merge --no-ff origin/<branch> -m "Integration: merge <branch> (<what is new>)"
```

End the message with your own attribution line, if any (never Claude's trailer lines; Part 0 section 0.5 rule 12).
On a conflict, put a "Conflicts:" list in the message saying what each side did and what you
kept.

Conflict policy:
- Keep BOTH intents.
- `tests/GATE.txt`: the union of the lines, with no duplicates.
- `tests/GATE.min`: the measured unique ok count, never a sum of the branch values.
- `data/*.json` and `i18n/*.json`: valid, with no duplicate keys:

  ```
  python3 -c "import json,sys; [json.load(open(f), object_pairs_hook=lambda p: (len(p)!=len(dict(p)) and sys.exit(f+' DUP')) or dict(p)) for f in sys.argv[1:]]" data/*.json
  ```

- `docs/DESIGN.md` (Hebrew, the source of truth): keep both sections.
- `courtyard.gd`: keep every var and every `attach()`.
- main.gd: entry points live inside beasts' `_open(index)`.

The hit-path order must stay, for one HitEvent on one part:
1. `Knockback.on_hit` (once, the full blow)
2. `HitChips.before` (the cloth share)
3. `f.apply_hit`
4. sever (`severed_part` meta, now per cast via `SpellHits.set_cast`)
5. `blast_shock`, element side
6. `HitChips.after` (chips)

Then:
- Import: `$G --headless --path . --import`. Must be clean.
- Pure suites: `$G --headless --path . --script res://tests/run_suites.gd`. Must report 0 failed and 0 compile errors.
- Full gate in chunks:

  ```
  export GODOT="$G"                                              # gate.sh reads $GODOT, not $G (Part 0 section 0.4.0)
  D=$(mktemp -d)                                                 # a fresh directory every run: re-runnable after an OOM
  grep -vE '^\s*(#|$)' tests/GATE.txt | split -l 8 - $D/c_
  for c in $D/c_??; do GATE_LOG=$c.log GATE_MIN_OK=0 sh tools/gate.sh "$(paste -sd, $c)" > $c.out 2>&1; tail -2 $c.out; done
  grep -h '^FAIL ' $D/*.log                                      # must print nothing
  grep -hoE '^ok +[^ ]+' $D/*.log | sort -u | wc -l              # -> tests/GATE.min (the UNIQUE count; never the sum)
  ```

- For each failure, decide whether it comes from the combination (fix it on the integration branch, commit as
  `Integration fix: ...`) or the branch already had it alone (check with `git worktree add /tmp/x origin/<branch>` and run
  the suite there; record it as pre-existing). Never weaken or delete a test.
- Play, headless, exit 0, with no `SCRIPT ERROR` or `push_error`:
  - the default duel: `$G --headless --path . --fixed-fps 30 --quit-after 600`;
  - every `--trials <id>` from `data/creatures/encounters.json` for 300 frames;
  - the probes in tests/ (vfx_lab, knockback_audit, sever_audit, voxel_loss_audit, runes_film, solid_matter_lab,
    integration_show, integration_court, ordan_gore_show).

  Drawn (non-headless) runs catch errors that headless runs miss. Example: the fountain creak `add_child` error.
- Render the combined clip in the **real courtyard**, never the dark lab:
  - a hit that pushes, chips, lodges and severs;
  - a rune stepped on;
  - a creature trial hit by a spell.

  Output: `integration_play.mp4` and `integration_sheet.png`.
- Independent critic, then the fix loop (3A.7, item 2).

### 3A.9 The restart incident (backup/integ-detached-a31f8cc)

At ~10:46 on 20 Dec, container restart #1:
- It wiped `scratchpad/shots/`, which is why integration_play.mp4 is gone, and killed running renders.
- The resumed fix:r1 agent found that fix round 1 (`cb595a2`) had not been pushed. It checked out the old origin
  `50cc0f3` and committed a detached merge of main, `a31f8cc`.

The lead repaired it:
1. Stopped that run.
2. Created the **local-only** ref `backup/integ-detached-a31f8cc` pointing at `a31f8cc`.
3. Checked out the branch (`cb595a2`) and popped the agent's stash (`tests/integration_show.gd`).
4. WIP-committed `7398d72`, pushed, and resumed.

`a31f8cc` is now an ancestor of the branch, because round 2 re-used it. The backup ref holds no unique commit
(`git log integration/2026-12-19-a..backup/integ-detached-a31f8cc` is empty), so it can be deleted
(`git branch -D backup/integ-detached-a31f8cc`) whenever convenient.

Lesson: push after every fix commit. WIP commits named "WIP saved when the usage limit stopped / container restarted"
(`8f87203`, `f52179c`, `e3e7a48`, `7398d72`, `0d86dbd`, `47e795e`, `f0e5c84`) hold real fixes under misleading messages.
Their real content is described in the commits that follow them, listed above.

Container restart #2 at ~14:12 restarted fix:r1 and the duel package builders A and B. No data was lost.

---

## 3B. The duel core (stage 2: the first playable duel vs a bot)

> **Current chapter card, 20 Dec**
>
> - **DONE** · `game/duel-core-gpt` at `456d4d50` is the 0c tracking base. The playable work combines B → A → C → D and the hooks on `game/duel-offline-2026-12-20` at `b71fca7f`. The original package branches remain intact.
> - **Play** · Use `-- --duel-bot` for the direct match. On `integration/2026-12-20-b`, use `-- --hub`, walk onto Duel or Training, then press F. Both start an offline Student match by default. Ranked play and online matchmaking remain closed.
> - **Academy** · `d75de043` connects the real best of three. Esc pauses the offline simulation. A confirmed forfeit counts once as a loss and returns to the dais. Quit asks first and returns to the title. The normal verdict returns to the original dais. F requests a rematch. Standing still never requeues. `7924b5d7` keeps the exit fade in real time during hitstop. `3cc3b10b` releases Burst contacts.
> - **Evidence** · `tests/duel_acceptance.gd` (`54925e98`) uses five six-second Scholar vs Student rounds and one synthetic mouse round against Student. Three real spells were cast through the player input path. Run `--headless --path . --fixed-fps 120 -- --probe duel_acceptance`. This exercises input routing and recognition. Manual mouse feel still needs human play.
> - **Regression** · `test_ordan_hub.test_session_walks_into_a_bot_match_and_back_to_the_same_dais` covers walking in, bows, pause, a 2–0 result, return, explicit rematch and forfeit. The hub, title and match suites passed 23/23 together without retained resources after the Burst fix.
> - **NEXT** · Check the candidate refs, film and outstanding rules, feel and HUD reviews in [PROGRESS.md](PROGRESS.md).

### Preserved source card for the separate packages

> **Chapter card**
>
> - **Goal:** Guy, 20 Dec 11:31: "Can't you run stage 2 in parallel with what you are doing now?" This is stage 2 of the lead's 5-stage estimate: the first playable duel against a bot. Guy's four duel decisions are in 3B.1.
> - **Branch / clone:** `game/duel-core` at `8f34cf5` on plan `3b4c8c3`. A `b4646aa`, B `097360a`, C `d43f425`. See 3B.2 for paths.
> - **Design docs:** `docs/tech/duel_core.md` on `game/duel-core`, 755 lines (**read it first**). DESIGN "צייר, ואז כוון", "הגנה והתחמקות", "מצבי משחק". `docs/style/hud_hub.md`.
> - **DONE:** Plan rev 1, then the critic's 18 findings, then rev 2. Stubs, tuning markers and the gate lock. Package A (7 commits). Package B (7 commits; its builder has finished, see 3B.8).
> - **PAUSED:** C has a 36-file WIP on origin. Review it before building D.
> - **REMAINING:** 3B.6 steps 1-8: step 0c (merge integration, then `vfx/spell-look`), C, D, merge back in the order B, A, C, D, the R-hook wiring, a headless play, `duel_vs_bot.mp4`, and the 3 critics (rules, feel, HUD).
> - **OPEN DEFECTS:** The plan-critic findings and how rev 2 answers them are in `duel_core.md` §11. Package B's "Not done" list (3B.8): R8 call sites, deflect, R6/R7 assets, no check clip. Base failures on every package: 2× `test_ordan_runes` (the blades leg piece of 67-71 voxels over the cap of 60) and a parse error in `test_trial_ordinary.gd`. Both are fixed on the integration branch.
> - **Deliverables to show Guy:** `shots/duel_vs_bot.mp4` (60-90 s, courtyard, the player's camera) and `duel_vs_bot_sheet.png`.

### 3B.1 Origin and Guy's decisions

On 20 Dec at 11:31 UTC Guy asked: "אתה לא יכול למקבל נגיד את שלב 2 ביחד עם מה שאתה עושה עכשיו?" ("Can't you run, say, stage
2 in parallel with what you are doing now?"). So the duel runs in parallel with the integration and promotion work.

**Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).**

**Guy's four duel decisions.** They are in CLAUDE.md on main (`9814e7a`), in section 9.1 of the plan, and binding:
1. A charged spell whose 1.5 s run out while the Ward is held **fires anyway**. Its mana is never lost. The manual click
   stays blocked under the Ward. The spell never strikes its own caster's pane or body.
2. A time-out round with exactly equal voxels lost is a **draw** that nobody scores. There is no extra round. The match
   ends after `duel.max_rounds` = 3 regardless: the higher score wins, and an equal score is a drawn match
   (`match_ended(-1)`).
3. The bot's tiers are the academy ranks **Initiate, Student, Scholar, Magister, Archmage**. A new player first meets
   **tier 2, Student**, which should win about half its matches against a beginner.
4. Between rounds the arena (the courtyard) is **rebuilt whole**.

Other binding rules for the duel, from CLAUDE.md and DESIGN:
- Networked duels have **no hitstop at all**. Offline keeps a 40-60 ms hitstop that stops both bodies.
- The Ward is neutral warm white `#f3ead2`, never a school colour.
- HUD: no health bar; mana reads at the wand tip; show only what the world cannot (docs/style/hud_hub.md).
- Every player-visible string in all 16 languages via i18n; `test_loc` stays green.
- No magic numbers: everything goes in `data/tuning.json` with a doc field.
- Deterministic (seeded).
- `scripts/contracts` changes only with the lead's OK, in a separate `CONTRACT:` commit.
- No Hebrew in game text. No Harry Potter names.

### 3B.2 Where it lives

| Item | Value |
| --- | --- |
| Main duel branch | `8f34cf5` on `3b4c8c3` (plan rev 2). The WIP contains only five worktree gitlinks, which must stay out of gameplay merges. |
| Its base | integration `7398d72` plus main (`525e703` merged origin/main `9814e7a`). It does **not** have the integration's later fixes (cb595a2 onward is partly in, `0d86dbd`+ are not) and does **not** have vfx/spell-look |
| Clone | `/home/user/work/duel` (on game/duel-core, clean except untracked files) |
| Package A branch | `game/duel-core-A` at **`b4646aa`** (pushed 16:11; it adds A's check-clip probe `tests/duel_a_clip.gd` + `.uid` on top of `7f59309`). Worktree `/home/user/work/duel/.claude/worktrees/wf_ea645fbc-030-4` |
| Package B branch | `game/duel-core-B` at **`097360a`** (pushed). Worktree `/home/user/work/duel/.claude/worktrees/wf_ea645fbc-030-5` |
| Package C branch | `game/duel-core-C` at `d43f425`, 36 unreviewed files on `3b4c8c3`. |
| Stale worktrees (ignore) | `/home/user/mage_game/.claude/worktrees/wf_ea645fbc-030-4` (local commit `806454b`, superseded by `7f59309`; untracked `tests/duel_a_film.gd`) and `-5` (at `743eb9b`). They are from the first attempt before restart #2. Do not use them |
| Package branch names | The plan text says `game/duel-a .. game/duel-d`, but **the real names are `game/duel-core-A`, `-B`, `-C`, `-D`** |
| The plan | `docs/tech/duel_core.md` on game/duel-core (755 lines). **Read it first.** Sections: 1 audit with file:line, 2 the DESIGN numbers, 3 what is missing, 4 interfaces, 5 packages, 6 file ownership, 7 stubs, 8 order and requests R1-R9, 9 decisions, 10 gate per package, 11 critic findings mapped to fixes |
| Workflow script | `chore/workflow-scripts:tools/workflows/ordan-duel-core-wf_ea645fbc-030.js` (3B.7) |
| Deliverable (not made yet) | `shots/duel_vs_bot.mp4` and `shots/duel_vs_bot_sheet.png` |

`tools/gate.sh` on game/duel-core only (`67dfb5c`): a machine-wide lock (`flock /tmp/ordan_gate.lock`) plus a wait while
free memory is under 2500 MB (60 s steps, up to 20 min). main and the integration branch do not have it yet. It should
reach main.

### 3B.3 Plan history (DONE)

| Commit | What |
| --- | --- |
| `c59ce4d` | interface stubs for the four packages |
| `ad73b48` | tuning keys per package under markers `_duel_a` .. `_duel_d`; GATE.txt marker pairs |
| `de61ff5` | plan rev 1 |
| (no commit) | independent plan critic: 18 defects (1 critical, 7 high, 8 medium, 2 low). The critical one: merge vfx/spell-look before cutting the packages |
| `525e703` | merge origin/main (Guy's decisions) |
| `67dfb5c` | gate.sh lock and memory wait |
| `e340a5b` | stubs rev 2 |
| `697aa02` | tuning rev 2 (`casting.fire_grace_s` 0.25, `defense.ward_beam_cost_per_s`, `defense.ward_area_cost`, `duel.max_rounds` 3, `duel.replay_s` / `duel.replay_hz`, `bot.tiers.hold_charge` renamed from `charge`, `bot.tiers.turn_deg_s`, `bot.tiers.bow_s`, `bot.beginner`) |
| `3b4c8c3` | plan rev 2: answers all 18 findings (section 11 maps each) |

**Plan step 0c was NOT done.** The plan says to merge `origin/vfx/spell-look` into game/duel-core and get the full gate
green BEFORE cutting the packages. The workflow cut A and B from `3b4c8c3` anyway. As a result, no spell executor exists on
these branches:
- `scripts/spells/spell_physics.gd`, `scripts/spells/duel_spells.gd` and `scripts/ordan/vfx/spell_presenter.gd` exist
  only on vfx/spell-look and vfx/spell-physics.
- The packages test against stubs and the old paths.

Merging vfx/spell-look (tip `1ba1973`) into game/duel-core predicts **10 conflicts**:
- data/tuning.json
- docs/tech/knockback.md
- scripts/creatures/creature_spells.gd
- scripts/ordan/courtyard.gd
- scripts/spells/hit_queue.gd
- scripts/spells/knockback.gd
- scripts/spells/solid_pieces.gd
- scripts/spells/spell_hits.gd
- tests/GATE.min
- tests/GATE.txt

Resolution: spell-look's tuning keys go ABOVE the `_duel_a` marker; keep the duel GATE markers.

Base-branch failures that every package sees (NOT caused by the packages):
- `test_ordan_runes.test_every_rune_its_own_effect_and_push` and `test_push_grows_with_size`: the blades leg piece is 67-71
  voxels against a cap of 60. Fixed on the integration branch (`f0e5c84` plus the styled chips). They clear when
  game/duel-core merges the finished integration.
- `tests/test_trial_ordinary.gd` parse error. Fixed on beasts/chapter1 `1845061` and in integration `0d23a3a`.

### 3B.4 The four packages: interfaces, ownership, and what each has done

#### File ownership

No two packages edit the same file.

| Package | Owns |
| --- | --- |
| A | `scripts/ordan/caster.gd`, `caster_input.gd`, `cast_event.gd`, `magister_cam.gd`, `rune_crosshair.gd`, `wand_trace.gd`, `wand_conduct.gd`; `scripts/duel/charged_spell.gd`, `charge_view.gd` (+ `charge_rules.gd` it added) |
| B | `scripts/duel/duel_ward.gd`, `duel_dodge.gd`, `duel_deflect.gd`; `scripts/ordan/cast_body.gd`, `wizard.gd`; `scripts/casting/grammar/mana_pool.gd`; `scripts/fighter/fighter.gd` ONLY a `stand_veto` hook if needed (in a "HOOK (fighter):" commit; turned out not needed) |
| C | `scripts/duel/duel_match.gd`, `duel_replay.gd`, `duel_entry.gd`; `scripts/ordan/round_rules.gd`, `ordan_hud.gd`, `spell_label.gd`; `scripts/ordan/courtyard.gd` (the build seed only); `scripts/main.gd` (ONE line: `DuelEntry.maybe_start(self, args)`, entry `-- --duel-bot [tier] [seed]`); `i18n/*` (one contiguous block appended at the end of catalog.json and each of the 16 language files) |
| D | `scripts/duel/bot/*` (duel_bot.gd, bot_eyes.gd, bot_brain.gd, bot_hand.gd, bot_aim.gd) |

Shared files and files outside the packages:
- `data/tuning.json`: each package adds keys only under its own `_duel_x` marker.
- `tests/GATE.txt`: suites only between the package's own `# duel X ...` / `# (end of duel X)` lines.
- `tests/GATE.min` and `tools/gate.sh`: the lead.
- `scripts/contracts/*`: nobody.
- Not ours: `scripts/ordan/vfx/*`, `duel_spells.gd`, `spell_physics.gd`, `solid_pieces.gd`, `knockback.gd`,
  `hit_queue.gd`, `spell_hits.gd`, the creatures, the trial tests, the hub. Use requests R1-R9. As a fallback, make a
  minimal edit in a separate "HOOK (Rn):" commit and forward it to the owning branch.

Requests to other branches (plan section 8):
- **R1**: the Beam follows `ev.aim_fn` and stops on `ev.held_fn`, draining mana.
- **R2**: `SpellPresenter.orb(d, spec, tip_fn, {mana_frac})`, `fire_orb`, `drop`.
- **R3**: bolt sweeps and `beam_contact` skip a fighter while `DuelDodge.passing(f)` is true. Areas, blasts, debris and
  falls never skip.
- **R4**: the deflect, via `DuelDeflect.armed`.
- **R5**: FeelService has no hitstop at all when networked.
- **R6**: sound cues via `sound_cues.gd`: `duel_bell` ×3, `duel_final_bell`, `academy_ward_flare`, `palm_runes_seal`,
  `ward_crack_1..3`, `ward_break`, `dash`, `charge_hum_rise`.
- **R7**: VFX hooks `WardFx.crack`, `SealFx.palms`, `AcademyWardFx.flare`, `DashFx.dust`.
- **R8**: `Knockback.ward_take(f, cost, at, school) -> hp_left`, used by `SpellPhysics.ward_contact`, the beam window and
  `DuelSpells._area`.
- **R9**: `SpellPhysics.in_flight()`.
- **R-B1**: `CasterInput.counter_released(stroke)`, only if the deflect is built.

#### Package A: draw-then-aim (`game/duel-core-A`, 8 commits, pushed; head `b4646aa` adds the check-clip probe `tests/duel_a_clip.gd`)

Commits:
- `68a84de`: charge, fire, auto-fire and the 4.1 input table.
- `fcdfb5b`: form reticle with fuse ring; caster-only world ghosts (`ChargeView`).
- `f2e71ef`: gate suites.
- `e150a63`: aim from the camera's yaw and pitch, so a click in the same input batch as a turn fires where he looks.
- `4cdddfc`: the controller suite, one case per row.
- `b51f5ff`: `scripts/duel/charge_rules.gd` holds the pure rules, so `test_charge_rules` runs in the pure runner (before
  this it was silently skipped).
- `7f59309`: `CastEvent.to_dict` leaves the press point out; this fixed `test_ordan_mana.test_the_same_strokes_cost_and_fail_the_same`.

The rules A implements:
- `Caster.draw_then_aim` is off by default, so the trials and today's suites are unchanged. DuelMatch turns it on.
- Fired forms charge at the release: Bolt, Beam, Wall, Rune, plus Mark and Tether. Instant forms leave at the release:
  Burst, Nova, Imbue.
- The click fires at the crosshair. Auto-fire comes at `casting.charge_max_s` 1.5 on the physics clock, even under the
  Ward.
- `casting.fire_grace_s` 0.25 swallows a late click after an auto-fire, so it does not become a 60% Echo.
- Walk speed while charged: ×0.7.
- The standing +15% power is fixed at the release; running momentum and the airborne angle are taken at the fire.
- `forms_allowed = duel.forms`: Burst, Bolt, Beam, Wall, Rune and Nova. Any other form crumbles in the duel.
- The Beam follows at no more than 120°/s.
- Ghosts mark the third wall (the first wall will fall) and a rune moved back from a ledge.

Tests, all green in A's last gate: `test_ordan_mana`, `test_duel_charge`, `test_duel_aim`, `test_duel_controller` and the
trial suites gave 56 ok, PASS (`/tmp/claude-0/s/000975821764/scratchpad/gate3.out`).
- **test_duel_charge**:
  - `test_fired_forms_charge_and_instant_forms_leave_at_the_release`
  - `test_auto_fire_at_charge_max_on_the_physics_clock_to_the_crosshair_then`
  - `test_the_ward_refuses_the_click_but_not_the_auto_fire_and_it_never_strikes_its_caster`
  - `test_a_tap_is_an_echo_only_with_nothing_charged`
  - `test_a_dash_keeps_the_charge_and_losing_the_wand_hand_fizzles_it`
  - `test_the_standing_power_is_the_releases_and_the_running_momentum_the_fires`
  - `test_a_form_outside_the_duel_crumbles_and_plays_with_none_set`
  - `test_off_is_the_phase2_behaviour_and_the_same_strokes_give_the_same_events`
  - `test_the_charged_spells_fuse_and_what_the_foe_sees`
- **test_duel_aim**:
  - `test_the_camera_is_free_after_the_release_and_the_spell_goes_to_the_crosshair_then`
  - `test_a_held_beam_follows_at_most_its_turn_rate_and_ends_when_let_go`
  - `test_the_reticle_shows_the_charged_form_and_its_fuse`
  - `test_a_third_walls_ghost_marks_the_wall_that_will_fall`
  - `test_a_runes_ghost_is_where_it_will_be_carved_and_marks_the_rune_that_goes_out`
- **test_duel_controller**:
  - `test_idle_row`
  - `test_drawing_row`
  - `test_charged_row`
  - `test_grace_row_the_click_a_frame_after_an_auto_fire`
  - `test_ward_row`
  - `test_hold_row`
  - `test_bow_row`
  - `test_press_look_unpress_is_the_mouse`
  - `test_a_bot_input_ignores_the_real_mouse`
- **Pure `tests/casting/test_charge_rules.gd`**:
  - `test_fired_and_instant_forms_split_every_ending`
  - `test_duel_forms`
  - `test_running_momentum_is_taken_at_the_fire`
  - `test_standing_power_is_the_releases`
  - `test_airborne_launch_is_taken_at_the_fire`
  - `test_reticle_per_form_and_fuse_ticks`
- Helper: `tests/duel_a_kit.gd`.

In progress at 15:35: rendering A's check clip. The probe is `tests/duel_a_clip.gd` (`b4646aa`), writing
`/tmp/claude-0/s/000975821764/scratchpad/clip.avi`. An earlier attempt is in `.../scratchpad/duelA_clip/duel_a.avi`.

Left for A:
- Commit the clip probe.
- R2: the orb through SpellPresenter, which needs spell-look. Until then charge_view plays the form with `charge_too` /
  `draw_only` and drops it at the fire.
- R1: the Beam's aim_fn and held_fn in DuelSpells, which needs spell-look.
- R6: the `charge_hum_rise` cue.
- The acceptance demo (plan 5A).

#### Package B: combat systems (`game/duel-core-B`, 7 commits, pushed; builder FINISHED, final report in 3B.8)

Commits:
- `63584c7` **HOOK (R8)**: `Knockback.ward_take` and `Knockback.dodge_check` statics in `scripts/spells/knockback.gd`.
  When unset, behaviour is unchanged.
- `12aad3f`: DuelWard and DuelDodge, `Wizard.jump/airborne/dash_v`, CastBody medium cuts and `walk_k`.
  - DuelWard is the single owner of durability: raised and lowered by the empty hand, covers from the front,
    `take` / `beam_take` / `area_take`, broken for 2.5 s with a recoil, regen, seal, hooks.
  - DuelDodge: a dash impulse program (never a teleport), the pass-through window, charges, the limp.
- `71347d1`: the dash steers to `defense.dodge_m`. Adds test_duel_dodge and test_duel_injuries.
- `743eb9b`: check-clip probe `tests/duel_b_probe.gd`.
- `79879e4`: pure `tests/casting/test_combat_rules.gd`.
- `2f8bb29` **HOOK (R3)**: `SolidPieces.sweep` lets an aimed piece (`defense.dodge_pass_forms`: bolt, mark) pass a dashing
  wizard. Burst chunks, debris and falls still meet him.
- `097360a`: dodge test: a Bolt passes in the window, a Burst still lands, and after the window the Bolt meets him.

Tests:
- **test_duel_ward**:
  - `test_raised_by_the_empty_hand_no_refill_slow_walk_no_stroke_and_lowered`
  - `test_durability_cracks_break_at_once_broken_time_and_regen`
  - `test_the_front_takes_the_push_at_half_the_side_and_behind_pass`
  - `test_a_burst_and_a_held_beam_from_the_front_charge_the_pane`
  - `test_sealed_in_the_final_test_and_hooks_follow_the_new_court`
- **test_duel_dodge**:
  - `test_three_metres_along_the_move_or_back_and_the_pass_window`
  - `test_a_bolt_passes_through_during_the_window_and_meets_him_after`
  - `test_a_burst_still_lands_on_a_dashing_wizard`
  - `test_two_charges_three_seconds_each`
  - `test_mid_stroke_it_drops_the_stroke_free_and_keeps_a_charge`
  - `test_not_in_the_air_not_down_not_under_ice_root`
- **test_duel_injuries**:
  - `test_a_medium_cut_on_the_casting_arm_shakes_the_line_until_it_clots`
  - `test_a_medium_cut_on_a_leg_limps_until_it_clots`
  - `test_a_leg_off_he_falls_for_good_and_casts_from_the_ground`

  The fighter.gd hook was not needed.
- **Pure test_combat_rules**:
  - `test_mana_regen_after_the_delay_at_its_rate_and_tick_free`
  - `test_no_mana_refill_under_the_ward_or_with_a_charged_spell`
  - `test_focus_drains_drawing_refills_slower_bleeding_and_hits_and_falls_cost`
  - `test_cancel_refund_and_debt`
  - `test_failure_bands_by_confidence`
  - `test_burning_costs_focus_except_water_and_ice`
  - `test_standing_adds_power_over_running`

B's last gate (`/tmp/claude-0/s/000975821764/scratchpad/duelB/gateB.out`) gave 69 ok and 2 FAIL. Both failures are the
pre-existing base `test_ordan_runes` failures (3B.3); the base alone (`duelB/base_runes.out`) fails the same way.

In progress at 15:35: rendering B's check clip, which was killed for memory once and retried at 720p.

Left for B:
- **R8 callers**: `SpellPhysics.ward_contact`, the beam window and `DuelSpells._area` must call `Knockback.ward_take` /
  `DuelWard.beam_take` / `area_take`. These files exist only on vfx/spell-look and vfx/spell-physics, so this must be
  wired right after spell-look merges.
- R3 for `beam_contact`, which is also on spell-physics.
- **Forward the two HOOK commits** (`63584c7` knockback.gd, `2f8bb29` solid_pieces.gd) to the owners (vfx/spell-physics /
  vfx/solid-matter). Expect conflicts there.
- R6 and R7 cues (ward cracks, dash dust).
- The deflect: a stretch goal, not built. The plan allows it to slip to the next stage.
- The acceptance demo (plan 5B).

#### Package C: round controller and minimal HUD (`game/duel-core-C`): IN PROGRESS (started ~15:57)

The 36 files at `d43f425` include `test_duel_round`, `test_duel_match` and `test_duel_hud`. The parent duel branch still contains the stub. Review the package diff against `3b4c8c3` and verify it against plan 4.4 and 5C.
- **DuelMatch**: `start(parent, {mode:"bot", bot_tier, seed, headless, rounds_to_win, max_rounds, round_s,
  final_test_at_s, foe})`.
  - Phases: bow -> fight -> final_test -> over -> match_over.
  - The bow: a press from both, or a 3 s timeout (`duel.bow_timeout_s`). Three bells (R6).
  - Round of 90 s (`duel.round_s`). Final test at 60 s (`duel.final_test_at_s`): mana regen ×2, Wards sealed, bell,
    flare, palm runes sealing.
  - Best of three: `rounds_to_win` 2, `max_rounds` 3, drawn rounds and matches handled.
  - `round_seed(seed, i) = hash([seed, i])`.
  - Signals `round_ended` and `match_ended`.
- **Rebuild between rounds**, in this order:
  1. `holds["round_over"]`, `drop_charge("dropped")`.
  2. Free the old court.
  3. Await one physics frame.
  4. Build `Courtyard` seeded with `round_seed`, `spawn_duelists`.
  5. `DuelSpells.attach`, `DuelWard` / `DuelDodge.attach`, **`DuelWard.install_hooks()` every round**.
  6. Set `draw_then_aim = true` and `forms_allowed` on both casters.
  7. `DuelBot.attach`.
- **RoundRules causes**: every `Fighter.died` cause (decap, bisect, brain, heart, bleed), `hands` (both hands off),
  `ring_out` (`duel.ring_out_below_m`; there is no ring-out in the closed courtyard, but it exists for maps with a drop),
  `time` (by `voxels_lost`; equal is a draw), and simultaneous outs (a draw).
- **Time and hitstop**: FeelService is the single owner of `Engine.time_scale`. Offline: `feel.drive_time_scale = true`,
  and the round-end slow motion goes through `feel.base_time_scale`. Networked: none (R5).
- **DuelReplay**: `duel.replay_s` 3 at `duel.replay_hz` 30, from the loser's camera, with the decisive glyph and its name,
  inside `duel.between_rounds_s` 10.
- **HUD v2** (hud_hub.md part A), calm budget ≤ 3 elements, nothing in the centre box but the reticle, no focus bar:
  - the mana quill (cost preview, debt hatch)
  - the Ward arc
  - dash diamonds
  - the duel dial (time, final-test notch, pips)
  - the damage crescent (off-view hits only)
  - captions instead of world labels in the duel (`SpellLabel.policy`)
  - the time-out verdict caption
  - Victory / Defeat / Draw
- **Strings in 16 languages**:
  - "Victory", "Defeat", "Draw"
  - "Round {n}", "Round drawn"
  - "Bow (click)"
  - "Time. You were wounded less.", "Time. Your foe was wounded less.", "Time. Equal wounds: a draw."
  - "Final test: Wards are sealed, mana flows twice as fast."
  - "That form has no power in a duel yet."
  - the five tier names
- **Out of scope this stage**: the school ban (each player bans one school before the fight) and crouch.
- **Gate suites**: `test_duel_round`, `test_duel_match`, `test_duel_hud`. `tests/data/test_loc` must stay green. Every test
  runs short rounds (`opts.round_s` ≤ 20 s).

#### Package D: the bot (`game/duel-core-D`): NOT STARTED

Only the stub `scripts/duel/bot/duel_bot.gd` (rev 2) exists. Build per plan 4.5 and 5D:
- `DuelBot.attach(court, w, tier, seed, profile)`. It has its own MagisterCam and a `CasterInput` with `human = false`.
  It casts **only by drawing**: `StrokeSynth` strokes go through `press`, then `look` per pen sample on the physics clock,
  then `unpress`. Each stroke lasts at least `casting.cast_time_min_s`. Aim with `look`, fire with `press`.
- **BotEyes** gets plain Dictionary snapshots, delayed by the tier's `reaction_s` and never earlier than
  `bot.read_floor_s` 0.2 after the thing became visible:
  - the foe's body
  - the trace colours
  - the orb via `ChargedSpell.seen()` -> `{school, hand}`
  - spells in flight via R9 or a read-only copy of `SolidPieces.current.pieces`
- **A source-scan test forbids** `RecognitionResult`, `SpellSpec`, `.samples` and `charge.ev` under `scripts/duel/bot/`.
  `bot_brain.gd` must be pure.
- **Tiers** (`bot.tiers`, 5 rows; default tier 2): `reaction_s`, `aim_error_deg`, `lead_k`, `noise`, `speed_k`, `think_s`,
  `read_p`, `ward_p`, `dodge_p`, `feint_p`, `schools`, `forms`, `chains`, `hold_charge`, `echo`, `aim_arms`, `turn_deg_s`,
  `bow_s`. A `bot.beginner` profile for measuring.
- **Gate**: `test_duel_bot`:
  - every bot SpellSpec comes from `Recognizer.recognize` of a stroke it drew;
  - casts = released strokes;
  - the stroke duration floor;
  - turn rate ≤ `turn_deg_s`;
  - no reaction before visible + read floor;
  - tier ≥ 3 raises the Ward or dashes against an incoming Bolt;
  - the source scan;
  - a tier-3 vs tier-3 round (`round_s` 30) lands ≥ 3 body hits and ends by a legal cause;
  - tier 5 beats tier 1 by a body cause in ≥ 2 of 3 seeds (`round_s` 45);
  - the same seed gives the same `history`.

  Pure: `tests/casting/test_bot_brain.gd`.
- **Probes (not gated)**:
  - `tests/duel_bot_ladder.gd`: 20 seeds per adjacent tier pair; the higher tier wins more.
  - `tests/duel_bot_beginner.gd`: tier 2 against the beginner over 20 seeds; the win rate must be 0.5 ± 0.2. Report the
    measured number.

### 3B.5 How the Claude workflow continues (and what ChatGPT does instead)

Phases of `wf_ea645fbc-030`:
1. Plan: done.
2. Build: A and B built and pushed; C paused at `d43f425`, started at ~15:57; D after C.
3. Merge+play.
4. Verify: up to 3 rounds of three parallel critics, each followed by a fix.

### 3B.6 Original package order and acceptance criteria

Step 0c, the four packages and hook integration have advanced on the new branches above. Retain the original briefs as checks for remaining review. Do not merge back into the source refs.

1. **Finish A and B.**
   - A's `tests/duel_a_clip.gd` (+ `.uid`): DONE, `b4646aa` (16:11), "duel A: check-clip probe (main.gd --probe
     duel_a_clip): charged Bolt with free aim and the click, auto-fire under the Ward, Burst, three Walls, Rune, swept
     Beam". Render it (`--probe duel_a_clip`) and look at the frames.
   - Both branches pushed.
   - Each package's own gate suites green.
   - test_ordan_mana, test_ordan_casting, test_ordan_phase2_fixes, test_ordan_conducting, test_ordan_magister and the
     trial suites green, apart from the 2 known base `test_ordan_runes` failures.
2. **Step 0c, late.** In your clone of `game/duel-core` (`git checkout -B game/duel-core origin/game/duel-core`):
   - `git fetch -q origin`;
   - exclude the five `.claude/worktrees/` gitlinks introduced by `8f34cf5`. They refer to other checkouts on the original machine.
   - merge the finished `origin/integration/2026-12-19-a` (this brings the runes and test_trial_ordinary fixes);
   - merge `origin/vfx/spell-look` (10 conflicts, 3B.3; keep both sides);
   - run the import, the pure suites and the full gate in chunks of ≤ 8, and re-measure GATE.min;
   - push game/duel-core.

   Acceptance: 0 failed, 0 compile errors.
3. **Finish C, then build D**, from the step-2 commit, on `game/duel-core-C` and `game/duel-core-D`. Follow plan sections 4.4, 4.5,
   5C and 5D and the ownership table. Acceptance: each package's gate suites (3B.4), plus `test_loc` for C.
   - **`origin/game/duel-core-C` is based on `3b4c8c3`** (cut before step 0c). Do step 0c on game/duel-core
     first, then `git checkout game/duel-core-C && git merge origin/game/duel-core` (do NOT rebase a pushed branch), re-run
     C's suites (`test_duel_round`, `test_duel_match`, `test_duel_hud`, `test_loc`), then continue C from there.
   - **`game/duel-core-A` and `-B` are on the old base too** (`3b4c8c3`). Do the same before step 4: merge
     `origin/game/duel-core` (after step 0c) into each, re-run A's suites (`test_charge_rules`, `test_duel_charge`,
     `test_ordan_mana`) and B's (`test_duel_ward`, `test_duel_dodge`, `test_duel_injuries`, `test_ordan_knockback`).
   - If a Claude agent moved one of these branches in the last 2 hours, work on `<branch>-gpt` instead (Part 0 section 0.4).
4. **Merge back into game/duel-core in the order B, A, C, D**, with the gate after each. Then wire everything for real:
   - R8 callers in SpellPhysics and DuelSpells;
   - R3 in `beam_contact`;
   - R1 Beam aim and hold;
   - R2 orb;
   - R5 (no hitstop when networked);
   - R6 and R7 cues where the owning branches have not done them (each in a separate "HOOK (Rn):" commit, listed in the
     report).

   Replace every fake and stub.
5. **Play (headless):**
   - a bot-vs-bot match of 5 rounds with two tiers;
   - a player-vs-bot match with a scripted human input that draws strokes along a mouse path.

   Log every round. Acceptance: no errors; every round ends by a DESIGN cause; the numbers make sense (mana, Ward hp,
   voxels lost).
6. **Deliverables** for Guy:
   - `shots/duel_vs_bot.mp4`: 60-90 s, 1600x900, in the **courtyard or the library, never the dark test room**, from the
     player's camera. A full round or two showing:
     - drawing a spell;
     - the orb charging at the wand tip;
     - aiming;
     - firing;
     - the bot answering with its own drawn spells and the Ward;
     - hits that push and wound;
     - an injury changing the casting;
     - the round-end beat and the next round's start;
     - the HUD as built.
   - `shots/duel_vs_bot_sheet.png`: a labelled frame grid.

   Look at the frames before sending.
7. **Verify, with three independent reviewers in parallel; repeat up to 3 rounds, fixing between rounds:**
   - **Rules verifier.** At HEAD, run the import, the pure suites and the gate, then use temporary probes (removed
     afterwards) to check:
     - draw-then-aim timings and auto-fire at 1.5 s;
     - mana, focus, failure, stance and cancel per the DESIGN numbers;
     - injuries changing casting;
     - every win condition ends the round correctly;
     - the round reset;
     - no hitstop flag in networked mode;
     - the bot casts only by drawing through the recognizer, at human speed, and the tiers differ;
     - determinism: the same seed gives the same duel.
   - **Game-feel critic.** Dense frames from duel_vs_bot.mp4:
     - Do charging and aiming feel good?
     - Does the firing read?
     - Do hits land with weight?
     - Does the bot feel like a wizard and not a turret?
     - Is the round end clear and satisfying?
     - Is the camera good?
   - **HUD critic.** Against CLAUDE.md "HUD AND THE ACADEMY HUB" and docs/style/hud_hub.md:
     - Is there any display that is not needed?
     - Is mana readable at the wand tip?
     - Is the round state clear?
     - Does anything cover the 12 m duel lane?
     - Are all translations present (test_loc)?

   Pass only when all three pass.
8. **Then integration and promotion:** include game/duel-core in the next dated integration run (3A.8). It reaches main only
   from a green integration, after the promotion order in 3A.1.

### 3B.7 Machine notes for whoever runs this

- The machine has about 15 GB and runs many Godot jobs. Renders are killed by the cgroup OOM killer at about 14.3 GB.
- Disk is about 7 GB free; write .avi files to `/dev/shm` or the scratchpad and delete them after encoding.
- On a normal workstation with one job at a time none of this matters, but keep "one Godot at a time" for the gate,
  because tests are timing-sensitive (`test_env_courtyard.test_physics_tick_budget`).

### 3B.8 Package B's final report (the builder's result, 20 Dec 15:57; the "Not done" list verbatim in substance)

PACKAGE B is on `origin/game/duel-core-B` at `097360a`, 7 commits on `3b4c8c3`.

**Done:**
- `63584c7` HOOK (R8): `Knockback.ward_take` and `Knockback.dodge_check`.
- `12aad3f` DuelWard, DuelDodge, `Wizard.jump`, and the CastBody tremor and limp.
- `71347d1` tests: test_duel_ward (5), test_duel_dodge (6), test_duel_injuries (3).
- `743eb9b` `tests/duel_b_probe.gd`.
- `79879e4` the pure suite `tests/casting/test_combat_rules.gd` (7).
- `2f8bb29` HOOK (R3): `SolidPieces.sweep` → `_dodge_exclude`, new key `defense.dodge_pass_forms` ["bolt","mark"].
- `097360a` a Bolt passes a dashing wizard while a Burst chunk still meets him.

**Measured:**
- Gate on `test_duel_ward,test_duel_dodge,test_duel_injuries,test_ordan_mana,test_ordan_knockback`: 36 ok, PASS.
- The dash measured 2.88 m. Aimed spells pass for 35 frames (about 0.29 s).
- GATE.min was left alone; it belongs to the lead. B adds 14 gate tests (test_duel_ward 5, test_duel_dodge 6, test_duel_injuries 3) plus 7 pure tests (test_combat_rules).

**Not done:**
1. **R8 call sites.** Nothing calls `Knockback.ward_take`, `DuelWard.beam_take` or `DuelWard.area_take` from real spell contact. A real Bolt on a raised Ward gives the half push, but durability does not drop. The calls belong in `SpellPhysics.ward_contact`, the beam window and `DuelSpells._area`, which are vfx/spell-look's files. Wire them after step 0c, and add the plan's test that `SpellPhysics.current.ward_hp` stays empty.
2. **Deflect not built.** It needs R-B1 (A's `counter_released`), R4 and a counter-school table that no data file has yet.
3. **R6/R7 assets missing.** The Ward and dash cues are asked for by name only. `WardFx.crack` and `DashFx.dust` do not exist.
4. **No check clip.** The `duel_b_probe` render was OOM-killed three times. To render it: `MOVIE=1 ... --write-movie x.avi -- --probe duel_b_probe`. Also: `free -m` overstates the headroom under the machine's cgroup limit (about 14.3 GB).
5. No contract changes, and `fighter.gd` was not touched.
