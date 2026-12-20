<!-- Ordan handover, part 7. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 7. Backlog: not started, paused, and the rest of the DESIGN plan

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:50 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Snapshot: 2026-12-20, about 15:50 UTC. Read only. Nothing in this section was re-run: Godot and the gate were NOT run while it was written, because the machine was short of memory. Every number below comes from commits, workflow journals, critic outputs or the lead's messages to Guy. Re-verify a number before you rely on it in a promotion.

Status tags:
- **DONE**: committed, and the commit is named.
- **IN PROGRESS**: work exists but was never accepted by a critic, or it is uncommitted.
- **REMAINING**: not started, or must be redone. Written as ordered steps, each with acceptance criteria and the critic check to repeat.

Cross references:
- Section 01 has the rules (CLAUDE.md), run recipes, the critic process (01 §7) and the saved and local resources (01 §9).
- Section 02 has the branch map, the merge order (02 §2.5) and the archived branches (02 §2.6).
- Section 03 has the integration and the duel core (packages A to D).
- Section 04 has looks, runes and the VFX bible. 04 §5 is the short version of the 21-school VFX item.
- Section 05 has knockback, voxel loss, solid matter, spell physics and gore. Their open critic findings are listed there, not here.
- Section 06 has beasts and the title/character maker.

**Forms scripts.** Forms B (`wf_35df39a6-199`, `vfx/form-nova`) used `forms_wf.js`; forms A (`wf_17285e8b-ace`) used `forms_wfA.js`. Both are saved in `chore/workflow-scripts:tools/workflows/` (verify in 7.0). Their briefs are summarised in 7.2.

Workflow files on Claude's machine (ChatGPT cannot run these, so the briefs and acceptance criteria are copied into this section):
- Run records: `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/wf_<id>.json`
- Scripts: `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/`

---

## 7.0 Work saved at handover

**20 Dec continuation.** The combined candidate includes the saved spell, audio, creature and title packages. The offline duel is playable. Keep online matchmaking, ranking, progression and human playtesting on the backlog. Coverage of a saved branch in integration establishes neither critic approval nor approval of a main-branch release.

### Original saved refs

The lead's checklist is complete. The original clone-only inventory is preserved in Appendix A.
This table matches Part 0 §0.6 at the handover. Review the diffs before resuming any unfinished work.

| Branch | Verified head | Evidence and next step |
|---|---|---|
| `docs/handover` | `e2c6e20` | Final state and the original checklist are preserved. |
| `sound/first-pass` | `a646889` | 64 sound events, SoundBank, SoundDirector and tests. Integrate the selected L1 set in 7.8. |
| `sound/voices` | `a76e943` | Real, wordless wizard recordings. Voice review is pending. |
| `sound/sfx-voxel` | `544e809` | Rejected restyle archived for reference. Keep L1. |
| `vfx/form-raise` | `4e45615` | WIP tuning and probe on `8297526` (Raise, Pit and lab). See D.4. |
| `vfx/form-new` | `197beab` | WIP on `b636940`, 25 files for Mark, Tether and Orbit. Critique pending. |
| `vfx/rune-sigils` | `b75c1cd` | Includes `492389c` (D.5), the seven-school film and its contact sheet. |
| `vfx/solid-matter` | `7b85aa2` | WIP on `faa3d87`, two files to stop frost mist behind the target. Use SolidLink when integrating. |
| `vfx/spell-physics` | `097fa9f` | WIP on `271eca9` adds the SCHOOLS filter to the Nova film probe. |
| `game/duel-core` | `8f34cf5` | Only five temporary worktree gitlinks on top of plan `3b4c8c3`. Keep them out of the game. |
| `game/duel-core-A` | `b4646aa` | Includes the check clip probe and UID. |
| `game/duel-core-B` | `097360a` | Dodge test and combat package. |
| `game/duel-core-C` | `d43f425` | WIP on `3b4c8c3`, 36 files for DuelMatch, HUD, replay and round tests. |
| `ui/title-and-maker` | `43d5f0a` | WIP on `5f23d40`, three files for fixed seeds, localization tests and captures. See D.1. |
| `beasts/chapter1` | `9f5368a` | WIP on `1845061`, creature shots probe. See D.2. |
| `body/sever-anything` | `45d8df4` | Ground-only decals and two UIDs. |
| `beasts/bestiary-small_a` | `8d175c9` | WIP on `6ad8f27`, shots probe. See D.3. |
| `beasts/bestiary-small_b` | `6e9742c` | WIP on `ec09d6e`, toad and ordinary trial test changes. Inspect both before use. |
| `backup/env-courtyard-wip` | `13b9eae` | Compare the old dressing to maps/alive before reuse. |
| `backup/maps-library-wip` | `0a3bd20` | Old library probe. Diff before reuse. |
| `chore/workflow-scripts` | `887381d` | 50 scripts under `tools/workflows/`, including the two forms workflows. |

Keep generated scratch files out of commits.

---

## 7.1 The rest of the DESIGN plan (docs/DESIGN.md, chapter "שלבים")

### 7.1.1 Stage status

| Stage (DESIGN) | Content | Gate (from DESIGN) | Status |
|---|---|---|---|
| 0 Foundations | repo, Godot 4.7.2, Jolt, gate | n/a | DONE (main) |
| 1 Body and world | wizard in the courtyard, falling column, camera, wand trail | n/a | DONE (main `9814e7a`) |
| 2 Casting | recognizer, grammar, mana, focus, fail, hold, cancel, 16-language names | 542 tests | DONE (on main per 02; see 03) |
| 3 Spells | steps 5, 6, 10 of the build order: forms in play, endings, combos | in-game spells, not only in the VFX lab | IN PROGRESS. Duel core packages A to D (section 03) |
| 4 Opponent | step 8: wizard bot. Step 9: 1v1 over Steam, best of 3, host-authoritative | 120 ms of latency with no drift | REMAINING. Nothing built for the network |
| 5 Vertical slice | step 11: grimoire and lab. Step 12: playtest of 20 duels in the courtyard, 6 MVP schools | no combo wins more than 60%; a beginner wins at least 1 duel in 5 against an experienced player | REMAINING |
| 6 Full multiplayer | 5 modes, ranking, dedicated server, tournament, 6 ranked maps, wands | 50 test matches per mode with no blocking bug | REMAINING |
| 7 Single player | 8 academy chapters (25-40 min each, ending in a duel with the academy head), creatures, 7 bosses. Runs in parallel with stage 6 | a new player finishes chapter 1 unaided | Started early: beasts chapter 1 (section 06). Rest REMAINING |
| 8 All schools | the remaining 21 schools, all endings and modifiers, scrolls, summoned creatures with their schools | no combo above 60% | Design data exists (combos, blades, new forms). VFX REMAINING (7.4) |
| 9 Polish and launch | everything | Guy approves | REMAINING |
| Agent 17: Steam and distribution | one-command CI build, Steam depots | publish only with Guy's approval | REMAINING (7.13) |

### 7.1.2 The lead's estimate and order (sent to Guy on 20 Dec, 11:29)

Total estimate: 4 to 6 weeks of work, in 5 stages.
1. Finish the running work and merge it: 1-2 days. This is section 03 plus 02 §2.5.
2. Duel core: 2-3 days. This is section 03.
3. Content breadth: 5-8 days. This is this section: VFX for the 21 schools, new forms, combos, blades, clothes, wizard detail, live maps, SFX, and music per map.
4. Modes: 6-10 days. Network, waves, deathmatch, hub, progression.
5. Polish and launch: 3-5 days.

Original instruction (20 Dec, 10:18, before Guy restricted work to new branches): "בינתיים לא, תמשיך לממש את שאר התוכנית ותאחד אחד לשלב". In English: "Not for now. Keep building the rest of the plan and merge stage by stage." So:
- no download build yet;
- don't jump the duel ahead of the plan;
- the original main promotion plan is suspended. Keep stage merges on new branches.

### 7.1.3 Recommended order for the backlog in this section

Do these after section 03 lands and after `vfx/spell-look` (wf_25221d15) lands:
1. Review the WIP diffs for your workstream (7.0).
2. Forms A and B (7.2), because every other form and school builds on them.
3. The 21-school VFX (7.4), one school at a time.
4. New forms VFX (7.3), then the combos round-3 fixes (7.10).
5. Sound: sound system plus L1 SFX plus voices (7.7, 7.8). Music (7.6) can run in parallel.
6. Maps alive and everything breaks (7.5). The Ward (7.9.4).
7. Clothes, wizard detail, HUD and hub (7.9).
8. Blades VFX (7.11), only if `vfx/spell-look` did not already cover it.
9. Stage 4 originally listed bot, then network (7.1.1). The offline opponent is now playable. Keep networking separate.
10. Steam build (7.13), only when Guy asks.

---

## 7.2 Spell forms A and B (form showcases)

Shared pipeline for both (copied from the scripts):
- **build** agent: works in its own clone `/home/user/work/vfxf_<form>` on branch `vfx/form-<form>` from the VFX language base. It renders the deliverables headlessly with the recipe in 01 §5.5.
- **critic** agent: an independent reviewer, separate context. It returns a CRIT schema:
  `{pass: bool, issues: [{school, lens: "read"|"motion"|"craft"|"data", problem, fix}]}`.
- **fix** agent: fixes every issue and re-renders.
- **recheck**: the same critic schema. Up to 3 rounds.
- Shared rules in every brief:
  - Air and telekinesis must never look alike. Air is pale, fast, streaked, and moves dust and cloth. TK is violet, a lens or warp, grips and holds, with no wind streaks.
  - The colour-vision gate (L* step per school from the bible §2.4) must pass on engine renders, not only on data.
  - No magic-number colours in `.gd`. Colours come from data or the bible tables.
  - Every school must read from 12 m on the foe.

### 7.2.1 Forms A: burst, beam, wall, rune (`wf_17285e8b-ace`, "ordan-spell-forms-showcase")

Script: `/tmp/claude-0/s/000975821764/scratchpad/forms_wfA.js`, also in the json `script` field.

Args: items `burst`, `beam`, `wall`, `rune`. Each item has a task text and deliverables:
- `shots/spell_<form>_matrix.png`: 6 MVP schools by phases.
- `shots/spell_<form>.mp4`: the reel.
- Extra stills `shots/spell_<form>_*.png` per the item.

Status at the last run (19 Dec, about 15:30):

| Form | Branch / clone | Last commits | State |
|---|---|---|---|
| Burst | `vfx/form-burst`, `/home/user/work/vfxf_burst` | `62d3fc1` (fix round) | IN PROGRESS. Critic r1 FAIL with 12 issues; fixed. The colour-vision gate still fails on engine renders. Recheck errored (usage limit) |
| Beam | `vfx/form-beam`, `/home/user/work/vfxf_beam` | `f4c86fe` (fix round) | IN PROGRESS. Critic r1 FAIL with 12 issues; fixed. Open: Frost Ray median L* is 78.9, target 74±4. Recheck errored |
| Wall | `vfx/form-wall`, `/home/user/work/vfxf_wall` (at `ed0448b`) | `236ac60` r3, `69407d7` r4, `ed0448b` WIP (only `screens/vfx_wall_*.png`) | IN PROGRESS. Critic FAIL with 9 issues. The fix errored on the 5-hour limit after pushing partial work. Discard the old clone `/home/user/work/vfxf_wall_r` (at `236ac60`) |
| Rune | `vfx/form-rune`, `/home/user/work/vfxf_rune` (at `3986efa`) | `f21ff9f`, `f5e8faf` (two-take reel), `d62e4f2` WIP, `3986efa` WIP (`tests/vfx_rune.gd`, `tools/vfx_rune_edit.py`) | IN PROGRESS. Critic FAIL with 13 issues. The fix errored. **form-rune is the only backlog branch NOT in integration** |

Open wall issues (critic r1, 9 issues; the fix status is unknown, so treat them all as open):
1. Water, motion: the break ignores bible 4.4 ("collapses into a wave that washes 1 m forward and leaves a puddle"). It breaks like a rigid board.
2. All schools (worst on water, ice and fire), craft: Stone Lance hits leave near-black opaque cubes, 0.1-0.3 m across, hovering for more than 1 s. Dust must take the school colour or warm white (Guy's glow-dust decision, 18 Dec).
3. Water, craft: the hold doesn't read as water. The light bands are static dashes on a flat navy slab.
4. Air, motion: the dispersal pops at the end (about ten full-size cubes vanish in 2 frames).
5. Earth, craft: the break is a muddy, low-value brown heap. It needs readable stone pieces that TK can throw later.
6. Ice, motion: no crisp shards (a few huge rigid slabs), and it never melts to a puddle.
7. `scripts/ordan/vfx/wall_fx.gd`, data: unexplained literals (for example line 251, comet fade 0.2; `/2.4`). Move them to `data/vfx_wall.json`.
8. Lineup, read: `spell_wall_lineup.png` is shot over a black void, not the night academy.
9. Reel, motion: clips hard-cut while the break is still on screen (ice at 25.6 s, water at 10.27 s).
The TK wall lens already follows the bible ("a dark warped centre inside a violet frame, closes like an iris", `2f60236`).

Open rune issues (critic r1):
1. Chips bury the waiting glyph.
2. There is no 12 m foe shot.
3. The water geyser reads as a "bucket".
4. The water crown pops.
5. Earth spikes read as "candles".
6. Air reads as a DNA helix.
7. Ice pops.
8. TK rings are drawn at 2x the radius.
9. The trigger is weak (`lerp 0.35` at line 363 of the rune fx script).
10. Fire is upside down.
11. There is no body reaction.
12. Magic-number colours in `rune_fx.gd`.
13. The set is a lab placeholder.
Guy's rule (18 Dec): a rune is visible at any range. It is clear up to 8 m, faint beyond that, and never vanishes.

Evidence directories (machine-only, not in the repo): `burstcrit/`, `crit_beam/`, `critic_wall/`, `critic_rune/`.

**Overlap to settle first.** `vfx/spell-look` (wf_25221d15, paused) upgrades the IN-PLAY look of walls, beam, nova and burst, with a walls group and 3 critic rounds. Guy's 20 Dec 13:25 "improve the magical walls" means the Wall SPELL, and spell-look owns that. Before resuming forms A:
- Diff `vfx/spell-look` against `vfx/form-wall` and `vfx/form-beam`.
- One owner per look: in-game look from spell-look, showcase reels from forms A, and the reels must render the spell-look code.
- Otherwise the merge will conflict on `wall_fx.gd` and the beam scripts.

REMAINING, in order:
1. Merge `origin/vfx/spell-look` into each form branch, or rebase each form branch on it. Keep the spell-look look where they overlap.
   Acceptance: the gate is green (GATE.txt count not below GATE.min of either side).
2. Burst: fix the engine-render colour gate.
   Acceptance: every school's median L* on engine frames is within the bible §2.4 step ±4, and the gate test passes.
   Critic: rerun the burst critic with the same CRIT schema; `pass: true`.
3. Beam: Frost Ray L* to 74±4.
   Acceptance: measured on `shots/spell_beam_matrix.png` crops.
   Critic: rerun.
4. Wall: fix the 9 issues.
   Acceptance: `shots/spell_wall_matrix.png` shows rise, stand, damaged (after 3 stone spear hits) and break for 6 schools in the courtyard; no black dust; water collapses to a wave and a puddle; ice can melt.
   Critic: wall critic, all 9 issues closed, `pass: true`.
5. Rune: fix the 13 issues. The rune physics push already exists on `combat/runes` (section 04 and 05).
   Acceptance: a 12 m foe shot exists; every school's trigger is readable; no magic colours.
   Critic: rune critic `pass: true`. Then merge `vfx/form-rune` into integration.
6. Wire blades into every form. There is a `TODO(blades)` in each form.
   Acceptance: a blades row in every matrix (colour `#fff096`, barb glyph).

### 7.2.2 Forms B: nova, raise, imbue, variants (`wf_35df39a6-199`)

Script: `/tmp/claude-0/s/000975821764/scratchpad/forms_wf.js`. Same pipeline as A, plus the air vs TK paragraph.

Items and deliverables:
- `nova`: `shots/spell_nova_matrix.png`, `shots/spell_nova.mp4`.
- `raise` (Rising plus the reversed Pit): `shots/spell_raise_*`.
- `imbue` ("Mantle": wand, body or object): `shots/spell_imbue_*`.
- `variants`: sizes, quality (perfect, crumble, mix, fail), charge (up to x2.5), mixes in both orders.
  Deliverables: `shots/spell_sizes.png`, `spell_quality.png`, `spell_charge.png`, `spell_mixes_matrix.png`, `spell_mixes.mp4`.

Status: all 4 builds errored on the usage limit (17 Dec, 14:10). Still:
- **Nova**: IN PROGRESS. `vfx/form-nova` at `d300b98` is on origin and in integration: a floor wave and a robe aura for the 6 MVP schools. Clone `/home/user/work/vfxf_nova` has dirty `aura_wrap.gd` and `tests/vfx_nova.gd`; check them and commit if useful. Never critiqued.
- **Raise** is on `vfx/form-raise` at `4e45615`. The tuning and probe accompany Rising, the reversed Pit and the lab at `8297526`. Critique is pending.
- **Imbue**: REMAINING. Never built.
- **Variants**: REMAINING. Never built.

REMAINING, in order:
1. Review the Raise WIP at `4e45615`.
2. Nova: run the critic.
   Acceptance: the nova matrix and reel exist; air vs TK distinct; `pass: true` within 3 rounds. Spell-look also touches nova, so apply the 7.2.1 overlap rule.
3. Raise: render the deliverables and run the critic.
   Acceptance: Rising and Pit for 6 schools; each summoned structure is a breakable voxel body (rule: everything breaks).
4. Imbue: build "Mantle" for wand, body and object for 6 schools.
   Acceptance: the foe reads which school his enemy is imbued with from 12 m.
   Critic: the same CRIT loop.
5. Variants: build the 4 sheets and the mixes reel.
   Acceptance: mixes in both orders look different (A then B is not B then A; DESIGN grammar); charge x2.5 is visibly bigger; the 4 quality grades are distinguishable.
   Critic: the same loop.

---

## 7.3 New forms: Mark, Tether, Orbit (`wf_637b0224-bc9`, branch `design/new-forms`)

What Guy approved (17 Dec, 23:34 lead message):
- **Mark**: marks the foe with no damage. The next spell that hits the mark explodes at double strength. The foe sees the mark and can clear it.
- **Tether**: a school thread between two things (foe to pillar, foe to foe, crate to foe) that pulls them together.
- **Orbit**: 3 to 5 school chunks circle the caster, intercept projectiles and hit whoever comes close.
Gesture sheet sent to Guy: `shots/new_forms_gestures.png`.

DONE (on origin, in integration). Clone `/home/user/work/newforms`.
- `27bf495`, `cec09f9`, `bb595ed`: the design work.
  - DESIGN chapter "שלוש צורות חדשות".
  - `data/interactions.json` gets `forms.*.rules`.
  - 14 tuning keys, including `tether.max_held_foes_per_cast = 2`, short hold 2.5 s, second-click window 1.5 s, and 10 control schools at x1.15 cost.
- `629d663`: `recognizer.gd`, `grammar.gd`, `stroke_synth.gd` and `tests/casting/test_new_forms.gd`. 129 tests pass.
- Integration renamed the reversed-tether noun "Brace" to "Strut" (`524efd3`).

IN PROGRESS: recognition quality. The gate is NOT met.

The gate is 95% per symbol on recorded strokes. Measured confusion on synthetic strokes (the 400-per-form prototype said 99.5 / 96.2 / 99.5, but the real confusion run says):

| Ending | Recognised | Main confusion |
|---|---|---|
| Mark | 91.4% | after a spiral: 55% |
| Tether | 89.3% | |
| Orbit | 88.6% | after a wave: 65% |
| Nova | 51.4% | regressed |
| Imbue | 80% | |

Other problems:
- `recognize()` takes 6.1 ms on average; the budget is 1 ms.
- Thresholds were lowered to get here:
  - per-glyph 0.6 to 0.5;
  - the old endings lost 2-3%;
  - the comma threshold went from 0.83 to 0.66.
- The question mark reads as Mark 1-3% of the time; the target is 0.5% or less.
- Fallback recorded in the design doc: teach "pause then tick". If that also fails, replace the Mark gesture with a new one (ask Guy; he approved the gesture sheet).

IN PROGRESS. `vfx/form-new` has 25 WIP files at `197beab` on `b636940`. Review before continuing.
- `data/vfx_new_forms.json`
- `mark_fx.gd`, `tether_fx.gd`, `orbit_fx.gd`, `nf_data.gd`
- bible edits
- `test_vfx_new_forms.gd`
The VFX brief is in the workflow script, lines 90-125.

REMAINING, in order:
1. Inspect the saved VFX diff at `197beab`.
2. Recognizer:
   - Get Mark and Orbit apart from spiral and wave, and restore Nova to at least 95%.
   - Bring `recognize()` under 1 ms mean.
   - Restore the old thresholds, or justify each change in `docs/tech/`.
   Acceptance: `tests/casting/test_new_forms.gd` plus the confusion test show at least 95% per symbol, question mark to Mark at 0.5% or less, no old ending below its pre-change rate, and recognize() under 1 ms. Then record real mouse strokes (not only `stroke_synth.gd`) and repeat.
   Critic: the "gesture" critic (can a normal mouse player draw these without confusion), as in the design phase.
3. VFX for the 6 MVP schools.
   - Mark lands on the foe, reads from 12 m, and detonates on the second hit.
   - Tether is a rope that is shot and catches, pulls a foe to a pillar or a crate to a foe, stretches and snaps. The pull is a real physics impulse.
   - Orbit chunks circle the caster, intercept a bolt and hit whoever comes near.
   Deliverables: `shots/spell_mark_matrix.png`, `shots/spell_tether_matrix.png`, `shots/spell_orbit_matrix.png`, `shots/spell_new_forms.mp4` (about 40 s).
   Critics: an effects critic (including air vs TK) and a motion/feel critic. Both must pass, within 3 rounds.
4. Names in 16 languages for the forms, e.g. "Fire Mark" and "Frost Tether". Check `i18n/spells/` on integration; add what is missing.
   Acceptance: `tests/casting/test_spell_names.gd` and `tests/data/test_loc.gd` pass.
5. Add the forms to the combos matrix (see 7.10).

---

## 7.4 Per-school VFX for the 21 non-MVP schools

Source of truth: `docs/style/spell_vfx_bible.md` on `vfx/language`.
- §2.4: the 28-school table. For each school: glyph, shape, L* step, pattern, light and decal. Examples:
  - Lightning: Z, L* 90.
  - Shadow: crescent, L* 15, dims nearby lights by 30%.
  - Light: +, L* 95.
  - Sound: ((( three arcs.
- §4.6: the other endings.
- §10: Guy's decisions.
Short version: 04 §5.

Current state (lead's notes from the `spell_physics_sheet`): the 21 are placeholders.
- The telekinesis bolt is invisible.
- Sound is a dotted ring, which is forbidden.
- Lightning and arcane are white blobs.
- Time, shadow, metal, nature, beasts, psychic and light are placeholders.
The lead told Guy (20 Dec, 11:12) that these schools get their own VFX work after the current upgrade (`vfx/spell-look`).

REMAINING. One workflow per school, after `vfx/spell-look` lands.
1. For each school: Bolt first, then Burst, Beam, Wall, Nova, Rune, Raise, Imbue, then Mark, Tether, Orbit.
   Use the spell-look code and the bible row. Branch `vfx/school-<name>`.
2. Deliverables per school: `shots/school_<name>_matrix.png` (every form, phases) and a reel.
3. Acceptance per school:
   - the L* step matches §2.4 within ±4 on engine renders;
   - the glyph shape reads from 12 m (at least 15% of the foe's screen height, Guy's rule);
   - the school's pattern, light and decal are present;
   - no school looks like another (air vs TK especially; also light vs lightning, shadow vs psychic);
   - no magic-number colours.
4. Critic: the same CRIT loop, plus a cross-school lineup critic that sees all 28 side by side, after every 5 schools.
5. Blades (school 28) is covered in 7.11.

---

## 7.5 Maps alive and everything breaks

### 7.5.1 Everything breaks (`wf_16f6c0d8-6ed`, branch `maps/everything-breaks`, in integration)

DONE:
- `b2d27b7`: the spec.
- `0282414`: the system.
- `f676ea8`: "masonry pieces read on first break".
- Limits per tick: at most 6 wakes and 2 bursts, 32 moving pieces, 220-piece cap, `LAYER_WARD = 128`, AcademyWard ΔE ≥ 20.
- Docs: `docs/tech/destruction.md`.
- Test room: `ORDAN_MAP=destruction_room`.

IN PROGRESS: the build, verify and effects-critic stages all failed on the usage limit. **It has never had an independent check.**

REMAINING:
1. Verify: an independent agent runs the destruction suites and the test room.
   Acceptance: the caps hold under a 20-spell barrage (no frame over budget, piece count ≤ 220).
2. Effects critic.
   Acceptance: every material breaks into readable pieces; no black dust; the debris is usable (TK can throw stone pieces).

### 7.5.2 Maps alive (`wf_162ba5be-42d`, script "ordan-maps-alive", branch `maps/alive`, in integration)

Script: `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/ordan-maps-alive-wf_162ba5be-42d.js`

Phases:
1. **Base**.
2. **Direct**: an art director writes `docs/style/maps_alive.md` (life, detail, light, shot list).
3. **Build**: courtyard and library in parallel.
   - Tests: `tests/test_<map>_alive.gd`.
   - Deliverables: `shots/maps_after_<map>.png`, `shots/maps_alive_<map>.mp4` (25 s), `shots/maps_beforeafter_<map>.png`.
4. **Critics**: env and alive. Every score ≥ 4, up to 3 rounds.

DONE:
- `847c301` "Courtyard and Great Library built of masonry". Courtyard 2152 blocks; library 2495 blocks. Suites: `test_court_breaks`, `test_lib_breaks`. Docs: `docs/tech/destruction.md`, section "18-19 as built".
- Earlier merges:
  - `e57e326`: courtyard dressing, from `env/courtyard`.
  - `876d4ea`.
  - `df616f0`: `maps/library` `5a6b9c7`.
  - `2788b22`: everything-breaks.
- Art direction from `wf_f53b02cc-1fd`:
  - `docs/style/environment_bar.md`: 11 gates and 10 criteria. Gate 4: the foe separates from the background by at least 0.10 luma, 0.08 for the hat.
  - `docs/maps/courtyard_dressing.md`, `docs/maps/great_library.md`.
- Guy's decisions:
  - an Ordan emblem;
  - statues are bareheaded;
  - no ambient sparks;
  - the library is reached with `ORDAN_MAP=library`.

IN PROGRESS: nothing. Direct, Build and Critics all failed (3 attempts each, usage limit). The before-stills (`maps_before_*.png`) were never confirmed.

REMAINING:
1. Render the before-stills first, from the current branch.
2. Direct: write `docs/style/maps_alive.md`.
   Acceptance: lists for each map the moving life (cloth, water, birds, candles, dust motes, but no ambient sparks), fine detail and light, and a shot list.
3. Build the courtyard and the library.
   Acceptance: `tests/test_courtyard_alive.gd` and `tests/test_library_alive.gd` pass; everything added is breakable; environment_bar gate 4 still passes (foe luma separation); the frame budget holds.
4. Critics env and alive: every score ≥ 4, within 3 rounds.
5. Later (stage 6): the other ranked maps. DESIGN wants 6 ranked maps, and music has sketches for 10 maps.

---

## 7.6 Music (`music/first-pass`, in integration)

Branch `music/first-pass` at `709513e`. Clone `/home/user/work/music` (1 dirty file; check it before any reset).

Brief: `docs/style/music_brief.md`.
- D dorian, 75 BPM, one motif.
- Battle layers A and B; the final test is at 60 s; stings.
- 10 maps sketched.
- Data: `data/music.json`.

Engine: our own renderer, `tools/music/build_ours.py` plus `omusic/`.
- ElevenLabs is blocked: HTTP 402 `paid_plan_required`. Logged in `art/music/eleven/requests.md` (`f3a266a`).
- Guy's rule: ElevenLabs only on a paid plan. He will not use it if credit or a copyright declaration is legally required.

Commit history:
- `927e1aa`: engine rewrite.
- Fix rounds.
- `03ceed7`: round 4.
- `88d81b2`: sample libraries.
- `709513e`: round 5. The Iowa horn is used at pitch (maximum shift 1 semitone); Iowa bassoon; Smolken pizzicato.

What Guy heard (files sent to him):

| When (Dec) | Files |
|---|---|
| 17, 08:25 / 08:27 / 08:35 | `music_ours_courtyard_round.mp3`, `music_ours_library_round.mp3`, `music_ours_theme.mp3` |
| 17, 10:01 | `fix1_music_theme.mp3`, `fix1_music_courtyard_round.mp3`, `fix1_music_library_round.mp3` |
| 17, 19:43 | `music_r5_before_after.mp3`, `music_r5_theme.mp3`, `music_r5_courtyard.mp3`, `music_r5_library.mp3` |
| (internal) | the `music_q_*` quality-round files |

What Guy said:
- 17 Dec, 08:29: invest more in the sound quality of the music.
- 17 Dec, 08:40: let the music critic listen and give criticism.
- He gave **no verdict on round 5**.
- Do not misattribute his 17 Dec 09:03 "the processed version sounds very very weird and not good". It was about the SFX voxel restyle (`sfx_reel_voxel_r2.mp3`, `sfx_before_after_r2.mp3`), not about music.

Hosts:
- Guy allowed `theremin.music.uiowa.edu` and `karoryfer.com` (17 Dec, 18:39). The Iowa licence wording is "without restrictions".
- On 18 Dec he also allowed `shop.karoryfer.com` for the Bigcat Cello, but it returned 403. The cello is not in yet.

Critics: they never passed.
- `wf_7979e02a` (quality): round 3 FAIL on production and FAIL on composition.
- `wf_dd6e100b` (round 5): critics r3 errored.
- Open items:
  1. The tail loop entry jumps +5.3 dB around 120 s.
  2. Repeated bassoon takes (machine-gun effect).
  3. The spectrum is too dark.
  4. The music masks spells (it must sit under SFX).

Sample stash, for re-downloading. Local copy: `/home/user/work/samples_cc0` (17 GB, machine-only). Pins:

| Library | Source and pin |
|---|---|
| VSCO-2-CE | git `440300901dfe` |
| VSCO-2-CE-sfz | branch `6dd651d55dde` |
| VCSL | github.com/sgossner, `c1ea7bcc3c73` |
| meatbass | `ac9e859564bd` |
| Smolken double bass | sfzinstruments, `c2985eb64710` |
| War Tuba | v1002 zip, sfzinstruments releases |
| Horse Pulse | v1.000 zip, sfzinstruments releases |
| Iowa MIS | `https://theremin.music.uiowa.edu/sound%20files/MIS/...`, with a sha256 per zip in `tools/music/LIBRARIES.md` |
| karoryfer, ganjo | see `tools/music/LIBRARIES.md` |

- Re-download scripts: `tools/music/fetch_samples.sh` and `tools/music/fetch_samples_extra.sh`.
- Renderer: sfizz built from `github.com/sfztools/sfizz` at `5cd3693`, into `/home/user/work/tools/bin/sfizz_render`.

REMAINING:
1. Fix the 4 open items.
   Acceptance: no loop seam above 1 dB; no identical sample take twice in a row; the spectral balance is matched against a reference; the music sits under SFX (sidechain or ducking under spell events).
2. Optional: try `shop.karoryfer.com` again for the cello. Check its licence first.
3. Critics production and composition, both pass, 3 rounds.
4. Send Guy a before/after plus the theme, courtyard and library. Wait for his ear. He has the final say on quality ("music sound quality is high", CLAUDE.md).
5. Later: a track per map for the 10 sketched maps, and hook into the sound director (7.8).

---

## 7.7 SFX at L1 (`sound/sfx-grounded`, in integration)

How Guy got to L1:
- 17 Dec, 06:04: SFX must fit voxels, but not be fully realistic.
- The voxel restyle (`sound/sfx-voxel` `544e809`, archived on origin) was rejected at 09:03: "the processed version sounds very very weird and not good".
- The grounded set was "too realistic" (11:35).
- A style ladder L0-L3 was sent at 13:54. Guy picked **L1** at 13:57.
- CLAUDE.md now says: SFX at L1, "game-crisp".

DONE:
- `cfa8a16`: the full L1 set, 84 effects plus about 100 chunk bursts.
- `c6e7c01`: the L1 fix round.
- Recipe: `tools/sfx_grounded.py --src DIR --l1 --chunks` (with `tools/sfx_l1.py`).
- Style: `docs/style/sound_style.md` §10.
- Sources, in `art/CREDITS.md` on this branch:
  - `lavenderdotpet/cc0-public-domain-sounds` @ `f2b6264f` (rubberduck packs, Kenney, Burnes);
  - `hoffspot/conquest` @ `2720044b`, with Freesound IDs;
  - VCSL hand bells.

IN PROGRESS: critics `wf_b7484ead`.
- r1: FAIL x3.
- r2: FAIL, FAIL, PASS.
- r3: errored on billing.

REMAINING:
1. Rerun the 3 L1 critics on `c6e7c01`. All must pass.
2. Send Guy an L1 reel and a before/after. His ear decides.
3. Wire the sounds to events through the sound system (7.8).
   Acceptance: every spell form x school, every break material and every body hit has a sound event, and the event names exist in `data/sounds.json`.

---

## 7.8 Sound system and voices (saved on origin)

**Continuation** · `7d5ce64` restores short release cues and tests each take. `8cfbc563` wires courtyard sound while retaining the selected L1 mixes. Guy's listening review still governs sound approval. Preserve the original voice restrictions.

**Original scope**

### 7.8.1 Sound system

Branch `sound/first-pass`, clone `/home/user/work/sound`.
- `df75d08`:
  - `data/sounds.json` with 64 events;
  - `scripts/ordan/sound_bank.gd` and `scripts/ordan/sound_director.gd`;
  - `tests/data/test_sounds.gd` and `tests/test_ordan_sound.gd`;
  - GATE.min raised from 466 to 472.
- `a646889`: `test_verify_sound`.
Verified `scripts/ordan/sound_director.gd` on `sound/first-pass`.

REMAINING:
1. Review `a646889` against the current integration branch.
2. Merge the newest integration branch into it (never rebase a pushed branch). GATE.min will conflict: re-measure the unique count.
3. Connect the L1 set (7.7) and the music layers (7.6).
4. Acceptance: the sound tests pass in the gate; a duel in the courtyard plays every event with no missing file.

### 7.8.2 Voices

Guy's rules:
- Voices are never AI or TTS. Real recordings only, CC0 or public domain.
- "The characters must not speak any language. They should mumble, relatively quietly."
- So: a wordless mumble at about -29 LUFS.

Branch `sound/voices` at `a76e943`, clone `/home/user/work/voices`.
- 212 files in `art/audio/wizard_voices/`.
- 3 identities: adept, scholar, master.
- Built by `tools/build_wizard_voices.py`.

Rebuild:
- Install: `pip install numpy scipy soundfile pyworld praat-parselmouth matplotlib`, plus ffmpeg with rubberband.
- Run: `python3 tools/build_wizard_voices.py --src <sources dir>`.

Source recordings (from the branch's CREDITS; download again from these pins):

| Source | Pin |
|---|---|
| LibriVox, via github `rifs-is-free-speech/LibriVoxDansk` | `5d1059a6` |
| github `vislupus/Bulgarian-TTS-dataset` (the human-read recordings, not TTS output) | `8f321553` |
| github `heitorchang/fleursdumal_librivox` | `81961cf3` |
| github `readbeyond/aeneas` (`es.mp3`) | `4d200a05` |
| Warfork male and Motion Monkey vocal pack, via `lavenderdotpet/cc0-public-domain-sounds` | `f2b6264f` |
| Freesound 218895 (Halgrimm), 347337 (aphexx_), 609482 (Lashim), via `hoffspot/conquest` | `2720044b` |

The URLs are `https://github.com/<owner>/<repo>` at the pinned commit, and `https://freesound.org/s/<id>/`.

REMAINING:
1. Review the recordings and source credits at `a76e943`.
2. Audit that no output contains understandable words. Play the files and run a speech-to-text check: it should find no words.
3. Critic: a "voice" critic checks for no words, a quiet level, and the 3 identities being distinct.
4. Send Guy a sample. He has not heard the voices yet.
5. Hook the voices into the sound director (grunts on hit, casting mumble).

---

## 7.9 HUD and hub, clothes, wizard detail, academy Ward

All four branches are in integration. None has passed a critic.

### 7.9.1 HUD and academy hub (`ui/hud-and-hub`)

**Continuation** · Part 3B now covers playable best-of-three matches, the actual package C HUD, offline pause, explicit rematches and quitting. `tests/test_ordan_hub.gd` exercises the path from the academy. Check the original visual criteria and any open HUD findings in [PROGRESS.md](PROGRESS.md).

**Original scope**

DONE:
- `d4db250`: `docs/style/hud_hub.md` plus mockups.
- `ba46ba8`.
- `c418765`: a walkable night academy where everything is Breakable; `docs/maps/academy_hub.md`; launch flag `--hub`.
- `af95689`: stills and a repair video.
- Design:
  - a calm screen with only the crosshair and the timer;
  - at most 3 marks;
  - mana shown at the wand tip;
  - no focus bar;
  - 25 m from spawn to the great hall.

IN PROGRESS: `wf_6ef41692`'s build and critics failed, so it was never critiqued. The minimal duel HUD is part of duel-core package C (section 03). Don't build it twice.

REMAINING:
1. HUD and hub critic, with `docs/style/hud_hub.md` as the brief.
   Acceptance: a calm screen during a duel; mana readable at the wand tip; the hub walkable from spawn to the hall; every hub prop breaks and repairs.
2. Hub progression and menus come in stage 6.

### 7.9.2 Clothes that break (`body/clothes`)

DONE:
- `bd3bcd7`: design.
- `dc04e7e`: `docs/tech/clothes.md`.
- `955d9c4`: the build. A cloth layer; 16 pieces per wizard, 48 per arena. `NetMsg.CLOTH` is a lead contract change. 28 tests in 14 suites. GATE.min from 475 to 503.
- `1a09e67`, `0309b33`.

IN PROGRESS:
- Critics never ran (all errored in `wf_fc0f216c`).
- Dirty `tests/clothes.gd` in `/home/user/work/clothes`.
- Known bug from the voxel-loss verifier: the clothes hook runs too late in `apply_hit`. Section 05 has the voxel-loss context.

REMAINING:
1. Move the clothes hook earlier in `apply_hit`, so the robe tears before the voxel loss is computed.
   Acceptance: a test where a light hit tears the robe first and shows flesh under it (as the voxel-loss sheet describes).
2. Critics: tech, look, feel.
3. Confirm the `NetMsg.CLOTH` contract with the network design (stage 4).

### 7.9.3 Wizard detail (`look/wizard-detail`)

DONE (design only):
- `a4612de`: `docs/style/wizard_detail.md` with 20 audit findings, plus the far probe (`MODE=far`).
- `6b67625`: finding A20.
- Shots: `shots/wizard_detail_concept.png`, `shots/wizard_detail_audit.png`.
- Retry render script: `render_retry2.sh` in the scratchpad (machine-only).
- The lead's title-maker notes (donut sleeves, silhouettes, faces) are in section 06.

REMAINING: nothing is implemented. The build and the critics failed.
1. Implement the 20 findings in order of severity.
   Acceptance: far and near probes before and after; the foe still separates from the background (environment_bar gate 4); the voxel body is not hollow.
2. Critics: look, plus the 12 m read.
3. Coordinate with `ui/title-and-maker` (section 06). Don't build two wizard models.

### 7.9.4 Academy Ward look (`vfx/academy-ward`, `wf_7f5e7b24-e1e`)

Guy (17 Dec, 10:32): replace the honeycomb with something more wizardly, with texture and depth.

DONE: `bd6bcc4` adds three looks, selected with `ward.style` 0, 1 or 2:
- 0: woven light;
- 1: leaded veil;
- 2: aurora script.
Probe: `DR_SCENE=ward_concepts` with `WARD_STYLE=<n>`.

Fixed rules:
- The Ward colour is warm neutral white for every school. It flashes the attacker's school colour only at the hit point (decided 18 Dec).
- AcademyWard ΔE ≥ 20 (from everything breaks).

IN PROGRESS: the concept renders, the critic pick and the winner build all failed. **Guy has not chosen.**

REMAINING:
1. Render the 3 concepts side by side, in the courtyard, with one hit flash each.
2. Send them to Guy and ask which one he wants.
3. Build the winner and run the critic.
Note: Guy's 20 Dec "improve the magical walls" is the Wall spell (7.2.1), NOT this Ward.

---

## 7.10 Combinations (`design/combinations` at `b168763`, in integration)

DONE:
- Pass 1 (`wf_4a3d07d7`): all 784 pairs. Commits `5486765`, `77b80b4`.
- Pass 2 (`wf_d9da124d`): commits `3900165`, `ec48d62`. Counts:
  - 236 named mixed pairs, with 207 names;
  - 28 doubles;
  - 520 plain pairs;
  - 235 reaction names;
  - 448 control-tier pairs;
  - 49 MVP pairs.
- Charts:
  - `shots/combos2_matrix.png`
  - `shots/combos2_named_1.png` to `shots/combos2_named_14.png`
  - `shots/combos2_named_all.pdf`
- Rule 11 was approved by Guy on 18 Dec, 20:08:
  - cost = the dearest drawn school;
  - control-tier combos cost x1.15;
  - all surcharges are capped at x2 the base price.

Pending lead decisions that Guy has NOT seen. Tell him about them, or revert them.
- The Sound part is named "Resounding" instead of "Echo".
- "Balefire" was renamed "Emberhold".
- Charged, Pyre and Furnace now cover one order only.

IN PROGRESS: round 3 critics FAILED, with 10 physics findings and 21 uniqueness findings. The full text is in `_t/combos_r3.txt` in the handover scratch folder (machine-only). Themes:
1. Sound-shatter rows ignore the shared freeze rule.
2. 5 payload-blade sever exceptions contradict DESIGN. Guy approved only the five blades pairs that may finish a stage-one sever (`23c9da7`); check against that.
3. Freeze reaches the head too cheaply.
4. Beam forms re-apply controls every tick (stun-lock).
5. Disarm is not a control class, and `combo.disarm_max_m` is missing.
6. Wrong rule-11 tiers on some rows.
7. Legacy MVP rows lack impact clauses.
8. Snowblind and Gilding have no caps.
9. "Band of air" wording for TK breaks the air vs TK rule.
10. 18 pair plays are near duplicates.
11. Counters are generic.
12. Name clashes: Resounding vs Resonance; Charged; Brace (now Strut); Petrify (tied to Harry Potter, so rename it).

REMAINING:
1. Fix all 31 findings in the data and the DESIGN chapter.
   Acceptance: the combination tests pass (126 tests on the branch, per the lead on 18 Dec); no near-duplicates (the uniqueness check); every control row has a cap and a tier.
2. Critics: physics and uniqueness, both pass, 3 rounds.
3. Add Mark, Tether and Orbit to the matrix (7.3).
4. Balance gate (stage 5 and 8): no combo wins more than 60% in playtests.

---

## 7.11 The blades school (`design/blades`, `design/blades-names`, in integration)

DONE:
- `design/blades` `4826e47`: DESIGN chapter "אסכולת הלהבים".
- `d9d7869`: the data.
  - Barb glyph, colour `#fff096`, base cost 13.
  - The schools are now 28: 17 launch plus 11 academy, 7 of them MVP.
  - 31 `blades.*` tuning keys.
  - `test_blades.gd`.
- `design/blades-names` `d3d84e3`: Razor, Searing and Frostbite, in 16 languages.
- Guy approved the five blades pairs that may finish a stage-one sever (`23c9da7`).

IN PROGRESS: the cuts probe and the VFX lookdev failed. The blades VFX language is now inside the running `vfx/spell-look`.

REMAINING:
1. After spell-look lands, check that blades has a row in every form (the `TODO(blades)` in forms A).
2. The cut probe: blades sever is consistent with section 05 (sever anything).
   Acceptance: the five approved pairs finish a stage-one sever, and nothing else does.
3. Critic: the same VFX CRIT loop, with blades in the 28-school lineup.

---

## 7.12 Localisation (16 languages)

Languages: `en`, `zh_CN`, `ru`, `es`, `es_419`, `pt_BR`, `de`, `ja`, `fr`, `pl`, `ko`, `zh_TW`, `tr`, `it`, `uk`, `th`.
**No Hebrew.** Guy: "I said don't add Hebrew".

Files:
- `i18n/catalog.json` plus 15 language files.
- `i18n/spells/`.
- `i18n/creatures/`.
Tests: `tests/data/test_loc.gd`, `tests/casting/test_spell_names.gd`.

Counts:

| Branch | UI keys | Spell catalog | Creatures |
|---|---|---|---|
| main | (none) | 53 | (none) |
| integration and duel-core | 37 | 279 (278 in each language) | 109 |
| ui/title-and-maker | 95 | 53 | (none) |

Note: 279 vs 278. One spell key has no translation in any language. Find it and translate it.

REMAINING:
1. When `ui/title-and-maker` merges into integration, merge its 95 UI keys with integration's 37 UI keys.
   Acceptance: `test_loc.gd` passes with all keys in all 16 languages.
2. Every new line of text (forms, combos, blades, HUD, hub, creatures) in 16 languages, in the same commit (CLAUDE.md rule).
3. Pipeline: Wrecksmith's i18n workflow (01 §4.5).

---

## 7.13 Steam and build

State:
- `project.godot`: name "Ordan", version 0.1, main scene `res://scenes/main.tscn`.
- No `export_presets.cfg`.
- No Steam integration (no GodotSteam, no app id).
- No CI.

Guy's decision (20 Dec, 10:16-10:18): the lead offered to put the bot duel first and to make a Windows download build of the creature trials. Guy said "not for now".

REMAINING (agent 17), only when Guy asks:
1. A Windows and Linux export preset plus a one-command build script.
   Acceptance: the build runs on a clean machine.
2. CI: the gate on every push, plus the build on main.
3. Steam: GodotSteam, the app id, depots and the network transport for stage 4 (1v1 over Steam, best of 3, host-authoritative).
4. Publishing: **only with Guy's explicit approval.**

---

## 7.14 Knockback, voxel loss and the other physics

Out of scope here. See section 05 for their state and open critic findings:
- knockback: fix r2, verify r3 and critic r3 are queued to resume;
- voxel loss: resumes at fix, then r2 and r3;
- solid matter, spell physics, gore.
