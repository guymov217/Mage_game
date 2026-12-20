<!-- Ordan handover, part 6. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 6. Creatures (ChatGPT's chapter 1), the deep bestiary, title screen + wizard maker

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:45 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Snapshot taken 20 Dec 2026, about 15:45 UTC, by reading the repository, the clones and the workflow journals. Nothing was run to take it.
This section covers three workstreams:

- **A.** Verifying and fixing the 12 creatures and 7 bosses that ChatGPT built (branch `beasts/chapter1`).
- **B.** The deep bestiary: a design for every creature and boss, the shared animation and combat framework, the spell-reaction layer, and the per-group builds (branches `beasts/bestiary`, `beasts/bestiary-small_a` and `beasts/bestiary-small_b`, plus the boss groups that have not been built yet).
- **C.** The title screen, the first-run wizard maker and the robing room (branch `ui/title-and-maker`).

Repo: https://github.com/guymov217/Mage_game.git. Run `git fetch origin` before anything else. Every hash below is on origin unless marked "local only".

Machine rules, run/render commands and the CLAUDE.md rules for this area: Part 1 §3-§5 and Part 0.5 (one Godot at a time; >= 2000 MB free before a launch; gate <= 8 suites per run; import first). Rules that drive creatures in particular: CREATURES REACT TO EVERY SPELL (6c2e364); creatures are original (no mythology, no Wrecksmith beast in new skin; `tests/test_ordan_no_wrecksmith.gd` guards it); every telegraph >= 0.3 s and readable from the 12 m camera; creature sounds are non-human, from CC0 recordings or organic synthesis, never ElevenLabs, never chip/beep-like; creature numbers in `data/tuning.json` or `data/creatures/*`.

Guy's standing order of 20 Dec (from the lead's notes): "continue the rest of the plan and merge stage by stage".
- Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).
- When a branch's workflow and its critics are done AND it is green on the latest integration run, merge it to main from the integration resolution, then push. Then do the next one.
- Promotion order once `integration/2026-12-19-a` ends green: knockback, voxel-loss, solid-matter, sever (after gore), runes (after the follow-up), then **creatures `beasts/chapter1`, last**.
- `beasts/bestiary` and `ui/title-and-maker` are not in that order yet. They come after their own workflows finish (see B.8 step 10 and C.5 step 9).

---

## A. Verifying ChatGPT's creatures: `beasts/chapter1` (workflow wf_7f5a3b7f-861, "ordan-creatures-verify")

> **Chapter card**
>
> **20 Dec continuation** · `51a36d6b` brings the saved shot probe into the combined branch. The court and toad video passed integration recheck r1. Review the whole creature set separately.
>
> **Original branch record**
>
> - **Goal:** Guy, 18 Dec 21:34: "I gave ChatGPT the creatures to build; saved in BEASTS/CHAPTER1. Check it works, send pictures, continue the rest."
> - **Branch** `beasts/chapter1` at `9f5368a` (GATE.min 619). Integration includes the gameplay through `1845061`. The one later change is the shots probe. Workflow `wf_7f5a3b7f-861`.
> - **Design docs:** DESIGN's bestiary sections; `docs/CREATURE_TRIALS.md` (Hebrew); `data/creatures/*`.
> - **DONE:** The Check stage (A.2) and the fix commits (Part 6 §D).
> - **PAUSED** after saving `tests/creature_shots.gd` at `9f5368a`. Resume the tour render.
> - **REMAINING:** A.5: finish the renders; the independent recheck; the visual critic; the minor list (do it on `beasts/bestiary`); promote LAST.
> - **OPEN DEFECTS:** A.2 has the major findings and their status. A.4 has the minor list, not yet addressed.
> - **Deliverables to show Guy:** `creatures_trials.mp4` (all 19 encounters), plus `creatures_lineup.png`, `creatures_bosses.png` and `creatures_action.png` (the stills were sent at 11:36).

### A.1 Where things are

| what | where |
| --- | --- |
| Branch | `beasts/chapter1`, head `9f5368a` (20 Dec 16:35 UTC) |
| Clone | `/home/user/work/creatures` (on `beasts/chapter1`) |
| WIP `9f5368a` | `tests/creature_shots.gd`: star_grain gets 4 earth casts instead of 2, glyph_moth 7 air casts instead of 4 (tour2 segments last until the creature is beaten). `hitches.txt` is untracked noise. |
| Workflow script | `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/ordan-creatures-verify-wf_7f5a3b7f-861.js`. Stages: Check (tests, review, renders, in parallel) → Critique → Fix (at most 2 rounds of fix + independent recheck) |
| Journal | `.../subagents/workflows/wf_7f5a3b7f-861/journal.jsonl` |
| ChatGPT's code | `scripts/creatures/*`, `art/creatures/*` (GLB and VOX models built by `art/creatures/source/*.py`, exported by `export_models.py`), `data/creatures/*` (encounters.json, creature_ai.json, boss_ai.json, creature_spells.json, joints.json, body.json, ink_drops.json, folding.json), `i18n/creatures/*`, `tests/test_trial_*.gd`, `tests/ordan_trials.gd`, `docs/CREATURE_TRIALS.md` (Hebrew: controls and encounter order) |
| Our design before ChatGPT | commit **bad1fd9**: DESIGN.md bestiary subsections for Ink Drops and the Foldling, plus `data/creatures/ink_drops.json` and `folding.json`. It came from the earlier workflow wf_c28d0740-55d (script `ordan-creatures-ch1-wf_c28d0740-55d.js`), which only designed and never built. |
| ChatGPT's last commit | **0ea8317** "Articulate Academy creatures..." (18 Dec). Base of the review: bad1fd9..0ea8317, 185 files, about 18k lines. |
| How to play | `--trials [id]` on main.gd (B toggles trials, Tab opens the bestiary, PgUp/PgDn/Home/Enter). The 19 ids are in `data/creatures/encounters.json`: ink_drops, foldling_crane, root_lurker, pot_heart, mirror_shard, devouring_cloud, rune_snake, star_grain, open_tome, mana_leech, lantern_eater, ink_whale, glyph_moth, moth_mother, wandering_echo, alchemy_toad, mirror_double, living_bell, forgotten_lecturer. `ink_and_paper` (the combined chapter-1 encounter) is also accepted. Headless probe: `--headless --fixed-fps 120 -- --probe ordan_trials`. |
| Render probe | `tests/creature_shots.gd` (committed 0694904): `SHOT_MODE=lineup\|bosses\|action\|tour\|tour2 SHOT_DIR=<dir> $G --path . --fixed-fps 30 -- --probe creature_shots`. `SHOT_ONLY=a,b`, `SHOT_FROM` / `SHOT_UNTIL` (film one window of a segment, because full renders get OOM-killed), `SHOT_SCALE3D` (render 3D at a fraction for low memory), `SHOT_STEPS` |
| Deliverables already sent to Guy (local only, not in git) | `/tmp/claude-0/s/000975821764/scratchpad/shots/creatures_lineup.png`, `creatures_bosses.png`, `creatures_action.png` (all re-rendered 20 Dec 11:36). The first `creatures_trials.mp4` (59 s, 11 encounters) is **no longer in shots/**. The critic's evidence frames are in `/tmp/claude-0/s/000975821764/scratchpad/creaturecrit2/`. Neither will exist for you. Re-render from the probe if you need them. |

### A.2 What the Check stage found on 0ea8317

**Tests (passed).**
- Import is clean.
- Pure suites: 115 tests, 0 failed. The recognizer benchmark misses its 1 ms budget (mean 1.86 ms) without failing.
- Full gate: 95 suites in 12 chunks, **623 ok / 0 failed**, against GATE.min 613. Some engine ERROR/WARNING lines come from older ported suites: save.gd JSON, net RPC peer 9, test_skin_shells format, missing Wrecksmith arena art. None of them is in ChatGPT's files.
- All 19 trial ids, plus ink_and_paper, ran headless with `--fixed-fps 30 --quit-after 300` and exited 0 with no SCRIPT ERROR. A plain 10 s wall-clock timeout proves nothing, because boot alone takes about 11 s.
- `test_ordan_no_wrecksmith`: 2 ok.
- glyph_moth is the slowest trial (49-151 s for 300 frames).

**Code review (verdict: real physical voxel bodies, not fakes).**
- Creature extends Fighter, and each body is a `Creature.Core` (extends VoxelPart) with a greedy-box Jolt compound.
- Rendering: a GLB shell with a shader that discards removed cells, plus MultiMesh caps for exposed inside cells.
- All 24 VOX files are solid. The only small voids are in forgotten_lecturer and open_tome, 28 cells at most.
- No contract changed.
- i18n is complete: 108 keys × 15 language files.
- Every windup is at least 0.42 s.
- The changes to main.gd, caster.gd, caster_input.gd, courtyard.gd, magister_cam.gd, wand_trace.gd, recognizer.gd (line 1322: `conf = max(0, conf*(1-leech) - ink)`), chunk.gd and voxel_art.gd do nothing outside `--trials`.

**Majors from the review, critic and renderer, and what happened to each.** All seven review majors are fixed. The renderer and critic majors are fixed except the half-roster video, whose render was interrupted, and nothing has been independently re-checked:

| # | finding (severity) | status and commit |
| --- | --- | --- |
| 1 | Creature attacks on the wizard always landed at his torso centre (`creature_director.gd:376-378`), with mass fixed at 1 kg and no sever (major) | FIXED **611eee5**: `strike_at` builds the HitEvent on the struck part at the swept contact point, with the spell's mass and speed, and may sever under HitQueue's guards |
| 2 | Creature solid matter vanished on the wizard; stray hostile shots vanished (major) | FIXED 611eee5: it lodges in the struck part; a great chunk or a Warded shot scatters; fluids splash; a stray shot hits the creature in its way |
| 3 | `Core._integrate_forces` did not call super, so no Combat contact reports (major) | FIXED 611eee5: contact_monitor on, and VoxelPart._integrate_forces is called |
| 4 | A parallel trial-only spell executor (`creature_spells.gd`) bypasses knockback, voxel-loss, solid-matter and runes (major) | DOCUMENTED as temporary scaffolding in `docs/CREATURE_TRIALS.md` (611eee5). The real fix is on `beasts/bestiary` (B.4): `CreatureDirector.impact` now goes through `SpellHits.apply`, but trial spells still fly the trial's own way |
| 5 | Boss puzzle parts were unbreakable to spells (major) | FIXED 611eee5: protected parts lose surface voxels (`balance.guarded_chip_share` / `guarded_floor`) down to a floor and never detach; only the solution breaks them |
| 6 | About 1,300 gameplay literals in code (major) | FIXED 611eee5 + **1845061**: `data/creatures/body.json` (solver, crater, contact), trial spell, boss and director numbers in their data files with `{value, doc, impl}`; UI and look constants named |
| 7 | The collection cue was a sine beep (major) | FIXED 611eee5: a page riffle of filtered noise on the SFX bus |
| 8 | The hit flash scaled the cast flash up to 2.3× into pale domes that hid the subject (major) | FIXED 611eee5 (a small creature flash, at most 0.4 m, gone in 0.18 s) and 47d62ee (dimmer, no per-burn-step bloom) |
| 9 | The Foldling showed no fire when burned: cream strips, and the burn stopped (major) | FIXED **aa3a98c** (scorch ring, flames and smoke from folding.json, a fallen page keeps burning), 47d62ee (char and ash), **2090f18** (puffs keep their 5-26 cm size, sRGB palettes read as sRGB so char is dark, ember stays orange) |
| 10 | Foldling frog and box looked like placeholders: the rune knot read as a QR code (major) | FIXED aa3a98c: the knot is one gold line on black ink; the box is a closed book of 12 plies with page edges and torn margins. Models re-exported |
| 11 | The "Clear" panel hid the payoff (major) | FIXED 611eee5 (waits 1.75 s, lower third), 47d62ee (moves to the top if remains lie low), **41f5792** (waits `panel_delay_s` of game time and picks the lower third or the top by how little of the remains it covers) |
| 12 | Half the roster (9 encounters) never shown in action (major) | IN PROGRESS: 47d62ee added `SHOT_MODE=tour2` (star_grain, mana_leech, lantern_eater, glyph_moth, wandering_echo, devouring_cloud, ink_whale, mirror_double, forgotten_lecturer). Rendering is under way (see A.3) |
| 13 | The Mirror Double was a fixed crystal wizard with a staff, not the player (major) | FIXED aa3a98c: the player's wizard in mirror glass (slate robe, pointed hat, wand, no staff); in play its glass leans to the player's robe colour |
| extra | The Mana Leech counter never landed (fire bolt left the wand tip, away from the leech) | FIXED 41f5792: fire cast while it clings to the wand hand scorches it off; tested in test_trial_ordinary. A parse error in that test (untyped `cell_count()`) was fixed in 1845061 |

Gate after the fixes: GATE.min went 613 → 618 (611eee5, with new `tests/test_trial_hits.gd`, 5 checks) → 619 (aa3a98c, a defeated page keeps burning). The branch is fully merged into `integration/2026-12-19-a` (merges 6523c19 and 0d23a3a there).

### A.3 In progress right now

The fix stage `fix:r1` is on its 6th attempt. Earlier attempts and every `recheck:r1` were stopped by the 5-hour and weekly usage limits. The last recheck message: "weekly limit, resets Dec 23, 7pm UTC". The current agent:
- ran gate chunk 1 (48 ok) after import;
- is now rendering the tour and tour2 segments window by window with `/tmp/claude-0/s/000975821764/scratchpad/cr9/render4.sh` and `winseg.sh` (3 passes over every segment; segments are OOM-killed often, rc=137);
- has cut `cr9/tour2/ink_whale.mp4` (10.4 s).

**No independent recheck has ever completed.**

### A.4 Open defects on `beasts/chapter1`: the minor list, not yet addressed

- **Saturated bodies** break "magic saturated, bodies muted": Mana Leech hot pink, Alchemy Toad bright green. Lower body chroma (C* below about 25-35) and keep the accent on the magic part.
- **Look problems:**
  - The Wandering Echo is an opaque cyan swirl. It should be translucent and ghostly with a flicker.
  - Star Grain reads as a spell effect. Give it small dense stone cores.
  - The Mirror Shard reads as amethyst or ice. Give it silver mirror faces.
  - The toad's jar belly is opaque gold (`art/creatures/source/wild.py:323`), so the swallowed-spell colour cannot be seen.
- **Ink Drops** are about 10 px at duel distance and the gold line reads as white. Raise the gold line's emission (#ead9a0 at 0.6), add a breathing glow, scale 1.3-1.5× or add a floor stain.
- **Counters that do not visibly land:**
  - Mother of Moths: the lantern stays lit after a Water hit.
  - Living Bell: freeze-then-strike not finished in the video.
  - Foldling crane: too high and far for drawn air (the probe log said "drawn air missed the crane").
  - Rune Snake hint "Counter with plus" names a glyph that is not on the glyph bar.
- **Originality risks:**
  - Heart of the Pot: angry-faced tree plus a pixel "health heart".
  - Lantern Eater: hooded shadow with yellow eyes. Redesigned on `beasts/bestiary-small_b` as a brass lantern cage on six wick-legs.
  - Mana Leech: sandworm maw.
  - Living Bell: white cross reads as religious. Use an academy rune.
  - Glyph Moths are butterflies. Make them real moths.
- **Boss length:** the Open Tome dies in about 4 s (one fire and one stone Bolt). It needs stages (page flips change the floor) per DESIGN.
- **Odd spell name:** the drawn fire M was named "Inverse Feral-Fire Burst" in the Foldling tour. Check recognition and naming in that trial.
- **Sound:** all 90 creature SFX are procedural synth (`tools/build_trial_audio.py`). The "glass" voice uses tuned sine partials; "flakes" has 0.7 ms attacks (click risk); "flutter" is near-periodic. They need the effects critic, Guy's A/B, and CC0 rebuilds for glass, bark, stone, paper and ink.
- **Duel HUD:** a permanent "B · Academy trials" label sits on the duel HUD (`main.gd:62-76`), and B tears down a running duel (`main.gd:85-87`). Move trial entry to the hub or behind a dev flag.
- **Data layout:** creature numbers are pooled (encounters.json is 1127 lines) instead of DESIGN's per-creature `data/creatures/<id>.json`. Either split them or bless the shared tables in DESIGN. `beasts/bestiary` adds per-creature `data/creatures/bestiary/<id>.json`.
- **Recognizer:** the opts keys `ink` and `leech` are undocumented in the recognizer header (`recognizer.gd:37-40`) and must be carried in networked read options later.
- **Merge conflicts** against other branches: GATE.min and GATE.txt (take the union, recount), and DESIGN.md against `design/combinations`.
- **Framing** in the grids: the Foldling box is cropped, the 3 Glyph Moths are tiny, the Ink Whale is shot from high and far. This is a shot-script change only.
- **Integration film** (lead note): the creature-trial captions overlap and are unreadable.

### A.5 Remaining steps for A, in order

1. **Finish the renders.**
   - Join the tour and tour2 windows into `shots/creatures_trials.mp4`: every encounter in play, chapter 1 first, about 60-120 s, 1600×900, H.264 yuv420p, English captions.
   - Re-make `creatures_lineup.png`, `creatures_bosses.png` and `creatures_action.png` if any visual changed.
   - Acceptance: every one of the 19 encounters appears in action, its disruption on the caster is visible, and its counter visibly lands with a state change.
2. Review the WIP at `9f5368a`. Appendix D.2 preserves the probe diff.
3. **Run the independent recheck**: the `recheck:r${r}` prompt of `ordan-creatures-verify` (verbatim in
   `docs/handover/P_stage_prompts.md`, P.1), run by a fresh agent that does not trust the fix report.
   - Import, pure suites, the full gate in chunks of 8 (ok ≥ GATE.min 619, 0 failed).
   - Every trial id headless with `--fixed-fps 30 --quit-after 300`, 0 errors.
   - Check each finding in A.2 against evidence.
   - Look at the re-rendered images.
   - Return ok/fail with the remaining failures. If any blocker or major remains, run fix round 2 and re-check again.
4. **Visual critic again** on the new stills and the full video, with the `critic` prompt of the "Critique" stage (verbatim in `docs/handover/P_stage_prompts.md`, P.1: originality, detail, silhouette at 12 m, DESIGN match, the action reads).
5. **Minor backlog (A.4).** Best done on `beasts/bestiary`, where the creatures are being rebuilt anyway. Say so in the commit so nobody fixes it twice.
6. **Promote to main** after integration is green, last in the order above:
   - merge from the integration resolution;
   - union GATE.txt and recount GATE.min;
   - hand-merge DESIGN.md sections.

---

## B. The deep bestiary: `beasts/bestiary` (workflow wf_3619b2be-2a9, "ordan-bestiary-deep")

> **Chapter card**
>
> **20 Dec continuation** · `2484390d`, `c0c9f20a` and `0a99e52b` bring the framework and both small groups into `integration/2026-12-20-b`. `180b4c0d` verifies a drawn fire strike on the new toad. Keep the boss builds and full group reviews on the backlog.
>
> **Original branch record**
>
> - **Goal:** Guy, 20 Dec 07:47: "create animations, mechanics, attacks and meticulous planning for all the monsters". Guy, 20 Dec 09:09: "the monsters don't look affected by or react to the spells that hit them" (CLAUDE.md "CREATURES REACT TO EVERY SPELL").
> - **Branch / clone:** `beasts/bestiary` @ `3660a1c` (GATE.min 739); `-small_a` at `8d175c9` (769), `-small_b` at `6e9742c` (768); `-boss_a` and `-boss_b` do not exist. Clone: `/home/user/work/bestiary`. Workflow `wf_3619b2be-2a9`.
> - **Design docs:** `docs/bestiary/<id>.md` for 20 bodies, plus `ch1to4_shared.md`, `boss_rules.md`, `REACTIONS.md` (rev 2) and `FRAMEWORK.md`. `data/creatures/bestiary/*.json`, `data/creatures/react.json`, `react_oracle.json`.
> - **DONE:** The audit; the designs of all 4 groups, 2 rounds each; the reactions design and its critic; the framework (B.2-B.6). The small_a and small_b builds are pushed (B.7).
> - **PAUSED** after both groups saved their progress. The films and critics are pending.
> - **REMAINING:** B.8 steps 1-10: finish the small groups; build boss_a and boss_b; merge; the reel and reaction renders; the every-school × every-creature verifier; the animation critic; fix rounds; close the framework deviations; promote after chapter 1.
> - **OPEN DEFECTS:** The audit ranking is in B.3. The framework deviations are in B.4. The design critics' findings and their answers are in B.5 and B.6.
> - **Deliverables to show Guy:** `bestiary_small_a.mp4` and `bestiary_small_b.mp4` with sheets; `bestiary_boss_a.mp4` and `boss_b.mp4`; `bestiary_reel.mp4`; `bestiary_reactions.mp4` and their sheets. `reactions_today_bell.mp4` was already sent (12:33).

Guy's words, in Hebrew, translated: "It's also important that you create animations, mechanics, attacks and meticulous planning for all the monsters in the game."

Then, 20 Dec: "it does not look like the monsters are affected by or react to the spells that hit them". That became the CLAUDE.md rule **CREATURES REACT TO EVERY SPELL**: every creature and boss is hit through the wizard's path (SpellHits, HitQueue, Knockback, HitChips, solid matter). That means:
- it is pushed by momentum, loses voxels at the impact point in the element's way, takes lodged solid matter, and is severed where the body allows;
- it answers within 0.1 s with a hurt flinch from the hit's direction, its own cry, and the school's status on its own matter;
- a hit interrupts or delays its attack as designed;
- bosses resist by phase but never ignore a hit;
- nothing absorbs a spell without a visible answer.

### B.1 Where things are

| what | where |
| --- | --- |
| Main branch | `beasts/bestiary` at `3660a1c`, 56 commits outside integration. Includes chapter1 through `1845061`, part of integration (`08b2818`) and the 20 Dec reaction rules. |
| Group branches | `beasts/bestiary-small_a` at `8d175c9` (4 beyond the framework) and `beasts/bestiary-small_b` at `6e9742c` (8 beyond it). The two boss branches are pending. |
| Clones | `/home/user/work/bestiary` (beasts/bestiary, clean); `/home/user/work/fw` (local branch `fw/framework` at 3660a1c, the framework agent's worktree, nothing extra); `/home/user/work/bossA` (detached at d34d5ca, the boss-A design agent's worktree, already in bestiary). The group builders work in isolated worktrees of their own. |
| Script | `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/ordan-bestiary-deep-wf_3619b2be-2a9.js`. A pre-"Reactions" backup is at `/tmp/claude-0/s/000975821764/scratchpad/bestiary_script_backup.js`. Stages: Audit → Design (4 groups) → Design critic → design fix → Reactions (probe and design → critic → revise) → Framework → Build groups (4, worktree isolation) → Merge → Verify (verifier + animation and combat critic, up to 3 rounds) → Fix |
| Journal | `.../subagents/workflows/wf_3619b2be-2a9/journal.jsonl` |
| Design docs | `docs/bestiary/<id>.md` for 20 bodies (10,164 lines in all): ink_drops, foldling, root_lurker, mirror_shard, rune_snake, star_grain, mana_leech, lantern_eater, glyph_moth, wandering_echo, alchemy_toad, living_bell, pot_heart, devouring_cloud, open_tome, ink_whale, moth_mother, mirror_double, forgotten_lecturer, academy_head (the Rector, encounter only). Plus `ch1to4_shared.md` (shared rules of the chapter 1-4 group), `boss_rules.md` (boss rules proposal for the lead), `REACTIONS.md` (748 lines), `FRAMEWORK.md` |
| Design data | `data/creatures/bestiary/<id>.json`, 20 files. Every number is `{value, doc}`. There are two schemas (the ch1-4 and boss-A groups vs the hand group and late bosses); `CreatureDef` reads both |
| Reaction data | `data/creatures/react.json` (shared numbers plus 21 creature rows) and `data/creatures/react_oracle.json` (expected results), both written by `python3 tools/react_oracle.py --write`. `--check` must report 0 ladder misses |
| Hebrew summaries | `docs/DESIGN.md`, creature section: one paragraph per creature and boss, plus revision paragraphs |
| Design generators (local only) | `/tmp/claude-0/s/000975821764/scratchpad/calc/` (ch1-4 group: apply.py, revlib.py, s_*.py, flyby.py), `scratchpad/bossgen2/` (boss A round 2: r2common.py, r2_*.py; the older `bossgen/` copy is stale), `scratchpad/bestiary_gen`, `bestiary_late`. They will not exist for you: edit the JSON and md directly |

### B.2 Stage status

| stage | status |
| --- | --- |
| Audit | DONE (see B.3) |
| Design, 4 groups | DONE, 2 rounds each (design → independent critic → revise). See B.5 |
| Reactions: probe, design, critic, revise | DONE. REACTIONS.md revision 2 (55e5e42) after the critic's FAIL on 35ec64b |
| Framework | DONE, commits 4604d48, 0271cf0, ad54205, 3660a1c (B.4) |
| Build groups | The original four-way attempt failed during worktree setup. Group builds small_a and small_b paused at `8d175c9` and `6e9742c`. Neither boss group has started. |
| Merge, Verify (3 rounds), Fix | NOT STARTED |

### B.3 The audit: what ChatGPT's creatures lacked, ranked

1. **Design depth.** Only Ink Drops and the Foldling had a full design.
2. **Animation.** No state machine for the other 17: everything was sine layers plus a generic orange glow.
   - The root's X/Z angular lock (`creature.gd:243-244`) prevented toppling.
   - Hits never interrupted the AI.
   - Death was a scripted spin.
3. **Attacks.** 13 of 19 attacked only with generic sphere bolts or instant `strike_at` rays: no body-contact attacks, combos or melee/ranged mix.
   - Moth, bell, star grain, leech and the moth mother's line-eat did no damage.
   - The jar burst had no telegraph.
4. **Physics on creatures.**
   - A trial-only spell executor.
   - A whole-assembly kick capped at 6 m/s that barely moved the 85-400 kg bosses.
   - Nothing was thrown, toppled or slammed.
5. **Locomotion.**
   - The lurker slid.
   - The whale teleported with colliders off.
   - The box tumbled by set_pose.
   - Hoppers were vertical kicks.
   - The bell floated with no rope.
   - Moths never swarmed.
6. **AI.** A timer plus range, `team=1` hard-coded. No target choice, line of sight, cover, groups or difficulty tiers.
7. **Bosses.** No readable phase transitions, intros or defeats. The tome stopped attacking in stage 1; the whale and the moth mother died to one answer.
8. **Missing modes.**
   - The players-vs-bots waves director (10 waves, a boss every 5th, 3 difficulties).
   - The deathmatch creature every 60 s.
   - Beasts-school summons (glyph moths, foldlings, rune snake): no spawn, owner, caps 6/24, or 2-summon limit.
   - No networking or replay.
   - **Boss cores**: DESIGN lines 429-442 still list Wrecksmith mythological cores (Dragon scale, Hydra tooth, Phoenix ash…), which breaks the no-mythology rule. They must be redesigned for the 7 Ordan bosses.
9. **Damage.** Ordinary creatures die only to their puzzle (bell, eater, echo, star grain, shard ignore plain damage). Waves and deathmatch need a wear rule.
10. **Sound.** The other 17 had only 4 synth cues, and the bell's ring was silent.
11. **Inner matter.** No designed core matter and no sever map. The trial "collect" effect is a 2D HUD mark, not the part flying to the book (DESIGN line 650).

### B.4 The shared framework (DONE on 3660a1c). Read `docs/bestiary/FRAMEWORK.md`

**Pieces.**

| file | class | role |
| --- | --- | --- |
| `scripts/creatures/creature_react_data.gd` | `CreatureReactData` | reads react.json; the GDScript oracle (`predict`, `ladder`, `take_for`, `tiers`, `phase_of`, `read_bar`, `j_ref` = the medium fire Bolt's J read from the grammar at run time) |
| `scripts/creatures/creature_knock.gd` | `CreatureKnock` | Knockback's creature branch (`Knockback._hit` and `_blast`: `f is Creature`) |
| `scripts/creatures/creature_react.gd` | `CreatureReact` | the visible answer, one per creature (`c.reactor()`) |
| `scripts/creatures/creature_animator.gd` | `CreatureAnimator` | keyed poses, tracks and easing, procedural layers, the hit bend, status bias, feet following the floor, squash and stretch; `post_visual` draws the flinch on every creature |
| `scripts/creatures/creature_moves.gd` | `CreatureMoves` | tell (≥ 0.3 s on every tier) → active (hit volume swept every step, one blow per fighter via `HitQueue.push`) → recover → cooldown; `interrupt()` |
| `scripts/creatures/creature_brain.gd` | `CreatureBrain` | the AI state machine base (idle, approach, strafe, attack, hurt, down, dead) with tiers trials / easy / normal / hard |
| `scripts/creatures/creature_def.gd` | `CreatureDef` | loads `data/creatures/bestiary/<id>.json` |

What `CreatureKnock` does:
- applies the take rule, the mount (free, hover, hung, lever, rooted, vapour, liquid, chain), the creature's tier ladder and boss phase, its named answers and its max tier;
- no juggling: a creature that is down, getting up or just risen takes at most a stagger;
- stagger turns its drive off; knockdown and fly release the upright lock, then it rights itself;
- telekinesis grips first, then throws;
- each push is recorded in `Knockback.record`, emits `Knockback.pushed` and sets `c.last_knock`.

What `CreatureReact` does:
- a 0.3 s window; a rock during a tell delays it by at most 0.2 s in total; a stagger cancels it;
- a boss can be interrupted once per cooldown;
- one cry per window;
- the flinch style follows the matter;
- the first frame is the school's flash (air: no flash, only grit and fluttering loose parts; telekinesis: a violet rim);
- the status shows as tint and glow (new shader uniforms `react`, `status`, `rim` in CreatureVisual), particles, and the rig (curl, sag, stiff).

**The hit path:** executor → `HitQueue.push` → `SpellHits.apply` → Knockback → CreatureKnock → `CreatureReact.answer` → HitChips on Core (`Core.remove_voxels` → `Creature.erase_cells`) → `Creature.apply_hit` (crater; sever by damage in two stages, one part per spell) → Matter.

Other rules:
- `Creature.chip(..., push=false)` on the spell path: Knockback does the push.
- Cells lost are capped at 6% per hit, 12% on parts the row lets sever.
- `CreatureDirector.impact` now goes through `SpellHits.apply`; the old flat push multiplier and the director's own kick are gone. `react()` is kept as a wrapper.

**Plugging in a creature:**
1. The model in `art/creatures/catalog.json` and its rig plan.
2. The data file: attacks, `ai.tiers`, `anim.poses` / `anim.states`. Poses named `<move>_tell`, `_strike`, `_recover` play on their own.
3. A row in `tools/react_oracle.py`, then `--check` and `--write`.
4. Wire it where it spawns: `a.def = CreatureDef.load_def(id); a.moves = CreatureMoves.new(a, a.def, difficulty); a.anim = CreatureAnimator.new(a, a.def); a.brain = MyBrain.new(...)`.
5. Cries `<cid>_hit_light`, `_hit_heavy`, `_hit_<school>`. They fall back to `<cid>_hit`.
6. Boss phases through `a.memory.react_phase`. `memory.no_interrupt` for the toad's overload; row `"interrupt": "shift"` for the bell.
7. Tests, following the pattern of `tests/test_creature_reactions.gd`.

**Tests.**
- Pure: `tests/data/test_creature_framework_data.gd`, 5 tests. Among them: the GDScript oracle equals the Python rows on 210 pairs; all 20 design files load; every move telegraphs ≥ 0.3 s on every tier.
- Gate: `tests/test_creature_reactions.gd` (7) and `tests/test_creature_framework.gd` (5). GATE.min 727 → **739**.
- Pure suites in all: 333 / 0 failed.

**Known failures and deviations to close later** (also in FRAMEWORK.md):
1. `test_ordan_runes`: 2 tests fail (`test_push_grows_with_size`, `test_every_rune_its_own_effect_and_push`: blades rune pieces exceed the 60-voxel cap). They fail on the merge base 08b2818 too, so they came from the integration branch.
2. `test_ordan_knockback` logs "previously freed instance" in `Knockback.blast_loose` (from integration).
3. Creatures are **not** in `Combat.current.fighters` (Combat's contacts would turn every creature contact into a blow). Trial spells still fly the trial's own way, but land through `SpellHits.apply`.
4. Status geometry is not built: rime cells, carved crack lines and char fronts. Statuses show only as tint, particles and rig.
5. The cry bank has only `<cid>_hit` for most creatures.
6. encounters.json masses still differ from the design masses: shard 9 vs 138, bell 80 vs 542, tome 200 vs 640, whale 400 vs 1600, pot 300 vs 1800. The push uses the design mass from react.json.
7. Death releases joints at once (trial remains) instead of going limp for `death_limp_s`.
8. No reaction clip was rendered: both attempts were OOM-killed. `tests/creature_shots.gd` has a new action `react` (drawn Bolts of five schools at the toad, captioned) for `--write-movie`.

### B.5 Per-creature and per-boss design digest

Every creature has a full doc and data file. Each doc has these sections:
1. Concept and readability at 12 m
2. Body plan and rig
3. Animation set
4. Attacks
5. Mechanic and the 28 schools
6. AI and tiers
7. Where it appears (trials, waves, deathmatch, summons)
8. Sound and VFX
9. Tests and shots
10. Build delta from chapter1
11. Revision: answers to the critic

Below: chapter, mass, what it disrupts in casting, its moves (telegraph in seconds, from the JSON), the key counter and the decisions from revision.

**Chapter 1-4 group, "small_a".** Shared rules are in `docs/bestiary/ch1to4_shared.md`:
- `knock.take_k` calibration: a small fire Bolt only rocks every creature.
- Every hit reads within 0.1 s: at least 5 cm or 0.14 rad flinch, at least 3-6 chips, a flash, a hurt sound and the status.
- Off-camera rule: an attack from outside the frozen drawing camera needs a tell at the victim, directional audio and +0.2 s.
- Disruption budget: tremor at most 0.06 raw, one pull and one view effect at a time, 1.5 s immunity, accuracy penalties never stack.
- Wave caps: easy/normal/hard 7/10/12 for waves 1-5, 6/8/10 for waves 6-10.
- Accents at least 15 ΔE76 apart: ink #ead9a0, foldling #b5475a, lurker #9fd36a, shard #d0e4f0, snake #6f9e8c, grain #bcd4ff.
- Trials use only schools already taught.
- Four VFX beats per attack.
- Blows from mass × speed.
- CC0 sounds replace the tuned synth.

| creature | ch | mass | disrupts | moves (tell s) | counter, and notes |
| --- | --- | --- | --- | --- | --- |
| Ink Drops | 1 | 1.2 kg per drop | accuracy: −0.1 for 5 s on the wand; ink on robe and boots | leap_splash (0.45 / 0.7), ink_wave 0.6, ceiling_drip 0.4 (off-camera: an ink thread and two drips at his feet, +0.2 s) | Burst before they merge, dry with fire, Bolt the great drop, keep glyphs short, water cleans the wand. take_k 0.12; small drop 7.2 N s (rock), great drop 43 N s (stagger, cancels the stroke). Trial uses fire and earth |
| Foldling (crane / frog / box / sheet) | 1 | 1.2 / 0.6 kg | form choice: it reads your glyph 0.35 s after the recognizer is sure (within 14 m) and folds into the form that withstands it | crane_dive 0.5, crane_slice 0.4, frog_pounce 0.4, frog_kick 0.35, box_snap 0.3, box_ram 0.4 | Bolt the crane, Burst the frog, air, fire or patience for the box; cast faster than 0.35 + 0.4 s. take_k 0.035 (all its pushes are rocks). **Open for Guy:** DESIGN wants a stagger on pounce and snap; raise mass or speed, or add a contact factor? **Open:** new palette (paper #c9b98e, edge #d2c094, knot #b5475a) is not yet in the live `data/creatures/folding.json`; `test_foldling_live_palette` reports EXPECTED-FAIL until it is |
| Root Lurker | 2 | 36 kg | positioning: a snared wizard cannot dodge and is dragged; burrs shake the wand arm | ankle_snare 0.7 (45 N s stagger, pull at most 1.5 m/s, 3 s immunity, struggle free in 0.5 s), thorn_cradle 0.5 (4 root-claws, 110 N s knockdown), thorn_lash 0.5 (1.8 m, 33 N s), burr_volley 0.6, erupt 0.8 (hard only) | Watch the floor, step out, jump, levitate or Ward; cut the thin neck (earth, ice, blades) or burn it gradually (0.25 / 0.35 / 0.6 of the body per Bolt size). Burrow by decals. Only one lurker may damage a snared wizard |
| Mirror Shard | 3 | 138 kg (from cells × glass density) | aiming and form: beams and light come back; its glint hides the foe's trail | reflect 0.3 (align ≥ 0.25 s; the facet fills with the caster's colour 0.3 s first), glint_flash 0.4 (45% peak, 3 s immunity per victim), splinter_spray 0.45 (6 splinters, 3 per volley), edge_rake 0.35 | Earth missiles or sound; flank; frost the facet. Bolts glance by the mirror law and crack it; only Beams and area light return. It pivot-walks tip to tip. Reads the form from the glyph's ending, never the orb |
| Rune Snake | 4 | 21 kg | school choice: read which school comes next, answer with its counter | link_cast 0.55 (a 2.1 m carved sigil per cast, 15% screen height at 12 m, built over 0.55 s), head_bite 0.4 (16.8 N s), tail_sweep 0.45 (32 N s stagger), litany 1.0 | Split it on a middle link, darken stones with counters, kill with the first link's counter on the head (the gem shows the glyph's shape). A knockdown flips it belly-up, so it cannot cast. Split pieces share one cast clock. Trial stones: fire, water, earth, air, ice, lightning, metal |
| Star Grain | 4 | 2 kg | aiming (slingshot bends the spell's path) and the stroke (tug) | bend 0.3 (always-on: pale dust motes plus a floor ring), moon_sling 0.45, tug 0.6 (15 N × 1.2 s = 18 N s), collapse 0.8 (position locked at windup) | Aim at the centre (the flyby table: a 14 m/s Bolt 0.3 m off is bent 19.9° / 30.2° / 15.6° at 0.5 / 1 / 2 m), kill it first, heavy matter or a point-blank Burst, telekinesis into a wall (dies at 6.5 m/s), arcane from ch7. take_k 0.036 |

**Hand group, "small_b".** Shared rules:
- Colours at least 10 CIE76 from the schools; accents at least 15 from the Ward #f3ead2. Accents: leech #bbccff; eater #fec6a1 / #fccdbf; moth #c7db70 / #bade6f; echo #c8eeff / #c4e8fb; toad #fdc1d7 / #fbc0e9; bell #a7deb4.
- Contact momentum J = (1+e)·μ·v for bodies over 6 kg (e 0.1 flesh, 0.2 bronze).
- Keyed pose tracks with hold, strike, contact, follow-through and recovery. Difficulty stretches only the hold, never below 0.05 s.
- 3 knock tiers per creature.
- Network: a stroke effect is judged on the sim tick against time-stamped samples; the client predicts and the server decides.

| creature | ch | mass | disrupts | moves (tell s) | counter, and notes |
| --- | --- | --- | --- | --- | --- |
| Mana Leech | 5 | 0.7 kg | mana and the wand arm (3 mana/s and −20%) | leap_latch 0.5, drain 0.5, ceiling_drop 0.4, swarm_cling 0.5 | Swap hands (the leech flops 0.6 s and cannot re-latch on the new arm for 3 s), Ward, fire (burns it off: 41f5792). A 4 N s hit breaks the latch. It swells as it drinks. Tiers [1.5, 3.0, 6.0]. It no longer targets an orb holder |
| Lantern Eater | 5 | 16 kg | sight and the aim phase (the charged orb) | snuff 0.8 (leaning-flame tell), orb_gulp 0.5 (held orbs only, never a stroke being drawn), soot_breath 0.6 (a blinding cloud; fire or light burns it off), cage_drop 0.55 (6.5 kg at 5.4 m/s, J 34.8 stagger, a dust ring falls first) | Fire the charge quickly, light, fire. **New body**: a squat brass lantern cage on six wick-legs with a 3-segment chimney neck, 1.7 × 0.85 × 1.45 m, walks walls and ceilings (the old hooded cloak read as a well-known shadow enemy). Model rebuilt on small_b (`art/creatures/source/spirits.py`, `lantern_eater.vox/.glb`). Tiers [1.0, 2.5, 5.0] |
| Glyph Moth | 6 | 0.18 kg | the drawing: a stroke's length in time | line_bite 0.42 (at 0.58 s into a stroke it darts at 7 m/s up to 1.75 m, lands on the newest segment, bites at 1.0 s; a comma pause of 0.4 s or more resets the clock, a dot does not), orb_perch 0.4, swarm_flutter 0.4 | Short symbols, Echo, air, a light lure. A beasts-school summon is one cast for a swarm of 3. Tiers [0.5, 1.5, 3.0] |
| Wandering Echo | 7 | 3 kg | the release: what is cast near it comes back | echo 0.6, unravel_lash 0.45, resonance 0.6 | Cancel near it, arcane, time, the counter glyph (sound in later chapters). A spell that hits it acts first, then is copied. An echoed Rune's spot is locked and shown. It gets up by re-forming loop by loop. Tiers [1.5, 4.0, 8.0] |
| Alchemy Toad | 7 | 31 kg | the school and the mix: what you cast comes back brewed with what it ate | swallow_spit 0.65 (only a spell entering the open mouth, a 0.42 × 0.28 m zone; time, arcane and psychic never swallowed), tongue_lash 0.5 (pull only, J 4.8 then 950 N × 0.5 s), belly_slam 0.6 (J 99.2 knockdown), overload_burst 0.8 (cannot be interrupted) | Order matters, rhythm (three spells fast), hit the back, not the jar. Jaw and throat sac are their own bodies. A glass hit cracks the jar. Tiers [1.0, 2.5, 5.0] |
| Living Bell | 8 | 542 kg | timing: the rhythm of drawing | ring 0.7 (a blast, J 8, radius 3 m, erases strokes within 8 m, ×0.6 off the swing plane; it rings after a whole number of half-swings, trials 4 / easy 5 / normal 4 / hard 3; a player-caused ring hums 0.3 s first), swing_slam 0.5 (J 122.9 knockdown), great_toll 1.2 (at 25% of the shell lost), fall 0.5 (capped J 120, traps a wizard under the mouth), roll_over 0.9 (J 34.8) | Cast between rings, short symbols, ice, break the mount. A real pendulum (period 2.0 s). Twelve hour marks are the countdown. **Every hit** gives a tick or hum and a shell shiver |

**Boss group A** (commits 753878d, 8683f5c, de0d998, 5de255a, 92198f8, d34d5ca). What every boss has:
- a `reaction` block (a guarded part still reacts in full; only puzzle progress is guarded);
- `poise` (a medium fire Bolt, J 31, only rocks every boss; a great charged earth Bolt, J 386.4, staggers each one; a stagger interrupts a telegraph at most once per 3 s);
- `rig` limits in `creature_rig.gd` units (kp ≤ 120, max_speed ≤ 36, accel ≤ 2800; parts of 100 kg or more capped at 3 rad/s and 40 rad/s²);
- an aim lock of at least 0.3 s;
- a hold rule (no windup that reaches a held wizard, plus 0.6 s grace);
- enrage never shortens a telegraph;
- guard floor 0.75 and chip 0.3;
- glow at least 20 ΔE from reserved colours;
- 4-phase VFX cues;
- `boss_rules.md`, a proposal that needs the lead's decision.

| boss | ch | mass | disrupts | moves (tell s) | puzzle and phases |
| --- | --- | --- | --- | --- | --- |
| Heart of the Pot | 2 | 1800 kg | the line of fire: grows screens across your line and drags you to its trunk | seed_lob 0.9, root_snare 0.75, bough_sweep 0.7 (J about 125), thorn_volley 0.6, sap_spit 0.5, root_stab 0.6 (J 58), root_heave 0.8, bough_slam 1.0 (crush 183), rear_swat 0.8 (J 133, new) | Tear a root's anchor (150 N s within 0.25 s, or a 900 N pull; a medium air Burst at the floor gives a 157 N s updraft), break the glass while it cannot heal, hit the bare heart (hoisted at 4.6 m; cutting the chain is an earned bypass). Sap glow #b0f000, eyes #90c810. Phases rooted ×1.25, thirst ×0.5, bare heart ×1. Originality fix still wanted: no cartoon scowl, an organic seed core instead of a pixel heart |
| Devouring Cloud | 3 | 135 kg | resources: every spell is food; the inhale bends a held charge's aim by up to 15° (no orb steal) | storm_bolt 0.8 (locks 0.3 s, 0.5 s if wet; jumps only to wet wizards), hail_return 0.6 (1.8 kg, J 30.2), downdraft 0.7, inhale 0.6, chain_storm 1.0 | Stop feeding it 3 s until it shrinks and its eye opens, then land one steam mixture (water + fire, either order; in co-op two spells within 0.25 s). Ice starves it. Hard is exactly 4 breaks. Phases feeding ×1, storm ×1.25 |
| The Open Tome | 4 | 640 kg | where you stand and which school answers: each page rewrites the floor and casts its school | page_cast 0.9, floor_page 0.8 (a carved layered sigil; the earth page's spike field reaches up to 8 m and always leaves 2 safe lanes), leaf_cut 0.5, cover_clap 0.7, page_storm 0.6, spine_slam 0.9 (crush 150, blast 46) | Burn the bookmark (fire on the ribbon) to jam it, then heavy hits on a cover or the spine. Protect = it closes on its ribbon. Tiers [0.8, 2.0, 4.0]. Phases reading ×1, jammed ×0.5, closed ×1.5. Must not die in 4 s again |
| Ink Whale | 5 | 1600 kg | timing and the aim phase: hittable only while up, so draw early, hold the charge (auto-fire 1.5 s), release at the breach | ink_spout 0.95, breach_strike 1.0, belly_flop 1.85 (6.5 m/s at 70°, 1.245 s flight, crush capped 160), tail_slap 0.7, ink_rain 0.6, undertow 0.6, splash_brood 0.95, plug_blast 1.0 (J 40, new), lid_ram 0.6 (J about 63, new) | Seal pools with ice or fire (earth plugs can be blown out; necromancy and life can seal) until one is left, read its wake, wait at the last pool. It swims in an ink volume on its own layer. Drained ink is exempt from guard; progress shows as shrinking and gilt seams. Phases surfaced ×1, submerged ×1.5, spyhop ×0.75 |

**Boss group B** (commits 5a20b03, 26caced, cbe7ef2, 9fb7eab, 8c13424, da56fb6). **Unverified:** `test_bestiary_late_bosses` was not re-run in Godot after the last fixes (a Python copy passes). Run `$G --headless --path . --script res://tests/run_suites.gd -- test_bestiary_late_bosses`.

| boss | ch | mass | disrupts | moves (tell s) | puzzle and phases |
| --- | --- | --- | --- | --- | --- |
| Mother of Moths | 6 | 85 kg in the data (lantern 65 + bearers) | stroke length (long lines are eaten) and the held charge (light is food) | line_feast 0.63, orb_sip 0.4, lantern_flare 0.9, wing_gale 0.6, ember_rain 0.7, moth_dive 0.5 (6 m at 12 m/s), lantern_fall 0.5 (390 N s) | Short glyphs, chains with comma pauses, shadow imbue, water through an opening, fire at once. Killing bearers no longer skips the puzzle: a Bolt under 60 N s only tears a wing; a hunter climbs a dead bearer's thread in 1.5 s; she falls only in the ember phase. Ember bite at 1.1 s (hard 1.0), a guess until recorded human strokes exist. Phases hanging ×1, blaze ×1.25, grounded ×0.75 |
| Mirror Double | 7 | 65 kg | habit: your own pattern comes back, and repeated schools stop working | reflection 0.72, mirror_pane 0.6, staff_strike 0.5, mirror_shove 0.4, mirror_step 0.5, shard_volley 0.6, shatter_burst 1.0, mirror_return 0.35 (the mirror law is now its FIRST verb: a known school is held 0.35 s and bounces by angle) | Change style, the counter glyph, arcane clears its copies, time and blood. Copy is its second move (5 s cooldown, each release copied once, mirrored in space). The preview glyph is traced into a mirror plane at read size 2.78 m. A school it knows still pushes it at 30%. Note: the move list still names a `staff_strike`, while the chapter1 model has no staff after aa3a98c. Reconcile |
| Forgotten Lecturer | 8 | 40 kg | recall under time pressure: draw what his board shows before he finishes | chalk_lesson 5.0, red_correction 0.45, pointer_rap 0.45, chalk_stub 0.4, eraser_clap 0.6, easel_ram 0.7, examination 3.5, lesson_from_memory 4.0 | Read a glyph as it is drawn, chains, fast clean drawing, every school so far. Only releases aimed at the board or at him (within 15°) are judged; a wrong copy is caught and returned. Board 3.2 × 3.0 m; he rises up to 1.5 m on his dust. Reforms 1%/s from a stored cell map. Chalk #f4d6d0, red chalk #fcbad8. Phases lesson ×1, examination ×1.25 |
| Academy Rector (`academy_head`) | 8 | 59.3 kg (a wizard) | the final duel of the trials (encounter design only) | signature | Reads the player's glyph from its drawn shape after the distinguishing stroke plus a reaction time, never from the recognizer; draws a counter in 0.5-0.6 s inside the 0.7 s window. A fast Bolt fired at once always gets through. Feints in round 3 only (normal and hard). Exactly 2 summon casts (a glyph-moth swarm = one cast of three). Voice: a woman's CC0 mumble, set **not found yet** |

**Open design items for the lead (you):**
- the cross-bestiary wave table;
- guard floor vs the late group's resolve steps;
- whether the Mirror Double's lesser Reflection may be a deathmatch creature;
- lurker and snake mass audit (filled lumps);
- the Foldling stagger question for Guy;
- the boss cores redesign;
- `boss_rules.md` adoption.

### B.6 Spell reactions: `docs/bestiary/REACTIONS.md` (design DONE, revision 2 on 55e5e42)

**Section 1, measured baseline** (beasts/bestiary da56fb6, 20 Dec, before the framework). The probe drew six MVP glyphs as Bolt and Burst through the real wand path and fired them at a foldling, an ink drop, a mirror shard, the living bell and the open tome. Blades went through `CreatureDirector.impact` because blades has no glyph on that branch.

Key numbers:
- Every light creature was thrown at the **6 m/s cap by every hit**: the foldling took 5.94-5.98 m/s from all 13 hits. Heavy ones hardly moved: bell 0.12-0.91 m/s, tome 0.05-0.36 m/s.
- Every Burst arrived as a **13.8 N s point hit**, whatever its school or size.
- Runtime masses differed from the design: shard 9 / 138, bell 80 / 542, tome 200 / 640, whale 400 / 1600, pot 300 / 1800.
- **No flinch at all.** The only "reaction" was a 0.12 s flash and a hole.
- Statuses were set in Matter (heat 0.95, wet 0.98, cold 0.95) but **no visual read them**.
- Foldling and ink drop had **no hit sound**; every other creature had one generic hit sample.
- Interrupts happened only by puzzle accident: bell 0/13, tome 0/13.
- Voxel loss had no scale rule: the tome lost 9,333 cells (13%) to one medium ice Bolt.
- No Bolt aimed at an ink drop's centre from 3 m ever touched it.
- Clip: `shots/reactions_today_bell.mp4` (local only). Fire, earth and air Bolts at the bell: the bell moved 0.00 / 0.10 / 0.10 m, `stagger` stayed 0, and the motion after each hit is indistinguishable from before.

The stopgap on `integration/2026-12-19-a` (cb595a2, `CreatureDirector.react`): wizard push numbers over the whole body mass plus a lean, with bosses at a flat 0.5. It is superseded by this design and is now a wrapper.

**Sections 2-6, the design.**

2.0 The path: the wizard's, with a creature receiver.

2.1 Push:
- the formula;
- `take_k` by the ladder, read as matter and cross-section;
- mounts;
- pass / lodge / bounce (stone passes paper, vellum, one ink drop and the leech above `pass_Ns`, with an exit hole);
- named answers (`push_mult`);
- telekinesis grips.

2.2 Tiers and the ladder:
- a medium fire Bolt rocks or staggers everything;
- a great charged earth Bolt staggers or more in every boss phase;
- `c` ≤ 6.8.

2.3 What each tier does.

2.4 Voxels via HitChips on Core.

2.5 The 12 m read: first motion within 0.03 s; at least max(6 px, 6% of height) by 0.1 s.

2.6 Status as geometry, not a tint: rime, cracks, char, curl, sag.

2.7 Interrupts: rocks delay a tell by at most 0.2 s in total; a stagger cancels; a boss resists by phase and never ignores (2.7.6).

2.8 The hurt cry.

2.9 The first-frame answer per school:
- air: no flash, a streak sheet and fluttering loose parts;
- telekinesis: a violet rim and a squeeze dent;
- fire on bronze: a heat bloom;
- the bell: a tick, hum or ring on every hit.

2.10 Sever by damage from any school.

2.11 Deaths by how it died.

2.12 One data file, `data/creatures/react.json`.

2.13 Build steps 0-8:
- step 0: merge integration (done);
- step 1: react.json, and encounters.json masses brought to the design;
- step 2: KnockbackModel tiers;
- step 3: CreatureKnock, the end of the `chip` kick, creatures join Combat and the spell layer, the trial spell flight retires;
- step 4: HitChips on Core, with pass / lodge / bounce told back to the executor;
- step 5: CreatureReact, with statuses as geometry;
- step 6: sever by damage;
- step 7: the audio bank (light, heavy and school sets for every creature; the bell's tick, hum and ring by J);
- step 8: clean the 19 files, tests.

3.1 The MATTER × SCHOOL table: paper, ink, glass and mirror, wax and lantern, bronze, stone, root and wood, flesh, light and star, cloud, book × fire, water, earth, air, ice, telekinesis, blades.

3.2 The boss matters.

3.3 The rule for the other 21 schools.

4.1 The predicted table, from `tools/react_oracle.py` (the test oracle).

4.2 and 4.3 The per-creature and per-boss sheet: mount, take_k, loose parts, sever stages and schools, interrupt rule, signature reaction. Examples:
- bell: every hit a tick or hum and a shell shiver; the ring is never cancelled, only shifted;
- tome: the struck cover swings at least 0.48 m;
- whale: knockdown only while spyhopping or breaching.

5 The gate tests to build:
- `tests/test_creature_reactions.gd` (Jolt) and `tests/data/test_creature_reactions_data.gd` (pure).
- 5.1: every school × every form (Bolt, Burst, Beam, Nova, Rune, Wall, thrown prop) × size (small, medium, great charged) × 20 bodies, DRAWN through StrokeSynth → CasterInput → recognizer → grammar and fired through the real executor:
  - J equals the CastEvent's;
  - push equals the oracle within 10%, and the tier is equal;
  - the screen read at 12 m;
  - voxels lost at the hit point;
  - status keys set with their geometry;
  - the first-frame answer within 0.1 s (school accent flash, never white);
  - no hit passes as if it were not there (the ink drop is hit by a Bolt aimed at its centre from 3 m).
- 5.2: the ladder and phases (`react_oracle.py --check` exits 0).
- 5.3: distinctness: 7 answer signatures, pairwise different.
- 5.4: interrupts (the rock-delay cap 0.2 s under a Bolt every 0.1 s for 3 s and under a Beam held 3 s; the bell is shifted only; a boss's second stagger inside 3 s does not cancel).
- 5.5: knockdown and get-up, `cc_immunity_s`.
- 5.6: solid matter lodges, except on bronze and glass.
- 5.7: sever stages.
- 5.8: cries (light and heavy for all 20; no human voice, checked against art/CREDITS.md).
- 5.9: determinism (same seed twice gives the same dv, tier, cells, status, cues for 20 hits).
- 5.10: data suite (react.json keys; encounters.json mass equals `body.mass_kg`).

A render for Guy after the build: the bell room again with the same three Bolts, then the moth, the foldling and the tome, each hit by small fire, medium earth and medium air from the 12 m camera. The effects critics judge it against 2.5 and 2.9.

Section 6 lists the critic's 13 findings on 35ec64b and where each is answered.

Momentum basis: docs/tech/knockback.md 2.5, the grammar on integration. Small fire Bolt 12.6 N s, medium fire 31.0, medium air 24.8, medium ice 49.7, medium water 62.1, medium earth 86.9, great charged earth 386.4, Burst M power 24 at radius 2.4.

### B.7 Group builds

**`beasts/bestiary-small_a`** includes `6ad8f27`, `54bbebb`, `bafe88d` and the saved shots probe `8d175c9`.
- `scripts/creatures/bestiary/small_a_brain.gd` (SmallABrain base), plus `ink_drops_brain.gd`, `foldling_brain.gd`, `root_lurker_brain.gd`, `mirror_shard_brain.gd`, `rune_snake_brain.gd`, `star_grain_brain.gd`.
- `data/creatures/small_a.json` (its build numbers).
- `creature_director.gd`: `const BRAIN_WIRES := ["res://scripts/creatures/bestiary/small_a_brain.gd"]`, a `var difficulty := "trials"`, and a loop in `spawn()` calling `load(w).wire(a, difficulty)`.
- `creature_visual.gd`: `memory.shape_k` (stretch, rot, rise) on top of the animation.
- 6 gate suites: `test_bestiary_ink_drops`, `_star_grain`, `_rune_snake`, `_mirror_shard`, `_root_lurker`, `_foldling` (30 tests). Kit `tests/bestiary_small_a_kit.gd`. GATE.min 769.
- Render probe `tests/bestiary_small_a_shots.gd`: `SA_ONLY=<cid> ... --write-movie f.avi -- --probe bestiary_small_a_shots`, `SA_SHEET=<dir>`. Each creature on its hard tier: idle, move, each attack real time and half speed, hurt, knockdown and get-up, a 12 m shot, death.
- The original attempt was rendering the rune_snake clip when interrupted.
- Expected deliverables: `shots/bestiary_small_a.mp4` and `bestiary_small_a_sheet.png`. Not made yet.

**`beasts/bestiary-small_b`** includes `fad77e5`, `b0ee082`, `b1dd015`, `5e1215d`, the reel probe `a9bf02a`, the psychic echo fix `e3af906` and leech ring severing `ec09d6e`. Inspect the WIP at `6e9742c` (toad and `tests/test_trial_ordinary.gd`).
- `scripts/creatures/bestiary/beast_kit_b.gd`, `beast_animator_b.gd` (track animator), and per-creature `alchemy_toad.gd`, `mana_leech.gd`, `glyph_moth.gd`, `wandering_echo.gd`, `living_bell.gd`, `lantern_eater.gd`.
- The Lantern Eater's new model.
- Edits to `joints.json`, `react.json` and `tools/react_oracle.py`.
- `creature_director.gd`:
  - its own `var difficulty`;
  - `_ai(a)` returns `a.brain` when it has `hit` and `cast`;
  - `spawn()` loads `res://scripts/creatures/bestiary/<cid>.gd` if it exists and calls `.wire(a, difficulty)`.
- 6 gate suites: `test_beast_toad`, `_leech`, `_moth`, `_echo`, `_bell`, `_eater`. Data suite `tests/data/test_bestiary_small_b_data.gd`. `tests/test_trial_ordinary.gd` rewritten to the framework creatures. Smoke `tests/beast_smoke_b.gd`. GATE.min 768 at `ec09d6e`.
- The six-creature film is pending.
- Expected deliverables: `shots/bestiary_small_b.mp4` and `_sheet.png`.

**Merge hazards between the two:**
- Both add `var difficulty` to `creature_director.gd`; keep one.
- Two wiring mechanisms (small_a's `BRAIN_WIRES` list over `*_brain.gd`; small_b's per-cid `<cid>.gd` lookup). Keep both, or unify into one documented hook in FRAMEWORK.md.
- Both edit `creature_visual.gd`.
- GATE.txt: take the union of the 12 new suites.
- GATE.min: recount by running the gate. Do not add 769 + 766.

**boss_a** (Heart of the Pot, Devouring Cloud, Open Tome, Ink Whale) and **boss_b** (Mother of Moths, Mirror Double, Forgotten Lecturer, plus the Rector encounter design) are NOT BUILT. Build them the same way, on branches `beasts/bestiary-boss_a` and `-boss_b` from origin/beasts/bestiary, following FRAMEWORK.md and their docs. Then render `shots/bestiary_boss_a.mp4` and `boss_b.mp4` with sheets.

### B.8 Remaining steps for B, in order, with acceptance criteria

1. **Finish small_a and small_b.**
   - Each group's gate suites are green; import and pure suites are clean.
   - Their videos show, per creature: idle, move, each attack with its tell in real time and ×0.5, hurt, knockdown and get-up, the 12 m shot, death.
   - Look at the frames yourself: anticipation, follow-through, weight, readability at 12 m, distinct motion.
2. **Build boss_a and boss_b** with the "Build groups" prompt of `ordan-bestiary-deep` (verbatim in `docs/handover/P_stage_prompts.md`, P.2; `${g.names}` = the group's creatures). Acceptance:
   - every move in each boss's data file is implemented;
   - every phase triggers;
   - the boss reacts per REACTIONS 4.3;
   - a great charged earth Bolt staggers it in every phase;
   - a medium fire Bolt rocks it;
   - nothing dies in a few seconds (the Open Tome!).
3. **Merge** (the "MERGE" prompt of `ordan-bestiary-deep`, verbatim in `docs/handover/P_stage_prompts.md`, P.2) in your clone of `beasts/bestiary`:
   - merge origin/beasts/chapter1 and the four group branches into beasts/bestiary, keeping both intents;
   - import, pure suites, then the full gate in runs of 8 (GATE.min = the measured count);
   - play every trial headless (`--trials <id> --fixed-fps 30 --quit-after 600`), 0 errors.
4. **Render, after the merge:**
   - `shots/bestiary_reel.mp4`: about 90 s, every creature's best attack and its counter, every boss's phase change; plus `bestiary_sheet.png`.
   - **`shots/bestiary_reactions.mp4`**: about 60 s, each of the 7 MVP schools and blades hitting creatures of different matter and two bosses, real time then ×0.4. The push, the voxels, the flinch and the matter's status must read clearly. Plus `bestiary_reactions_sheet.png`.
   - The REACTIONS 5 render: the bell room with the same three Bolts as 1.4, then the moth, the foldling and the tome under small fire, medium earth and medium air from 12 m.
   - Note: no reaction clip exists yet; both framework attempts were OOM-killed. Use one process per creature and small windowed segments (the `SHOT_FROM` / `SHOT_UNTIL` pattern).
5. **Verify every school × every creature.** An independent verifier, up to 3 rounds, at the head:
   - import, pure suites, the full gate;
   - every trial headless; a players-vs-bots wave set if one exists;
   - probe: every attack telegraphed ≥ 0.3 s; damage and push go through HitQueue and Knockback; spells hit creatures physically;
   - **every creature reacts visibly to every school as REACTIONS.md says**: push, voxels, a reaction state within 1 frame, status;
   - determinism (same seed, same fight); data drives the numbers; tiers differ as designed; boss phases trigger.
   - The output is "NO FAILURES" or concrete failures.
6. **Animation and combat critic** in parallel with step 5. It reads dense frames around each attack in the `bestiary_*.mp4` reels and judges anticipation, follow-through, weight, distinct silhouette and motion, readability from 12 m, and physical hurt, knockdown and death (nothing stiff, floaty, sliding, clipping, hollow or blown out). The output is "APPROVED" or ranked defects with creature and second.
7. **Fix rounds** until both pass: merge origin/beasts/chapter1 first, fix, re-run the gate, re-render, look.
8. **Close the framework deviations** (B.4 list) and the REACTIONS build steps not yet done:
   - status geometry (rime cells, carved cracks, char fronts);
   - creatures in `Combat.current.fighters` without turning every contact into a blow;
   - retire the trial spell flight;
   - encounters.json masses equal to `body.mass_kg`;
   - the CC0 / synth cry bank (light, heavy and school sets for all 20 bodies; the bell's tick, hum and ring);
   - the REACTIONS 5.1-5.10 tests in full;
   - fix the 2 `test_ordan_runes` failures inherited from integration (blades rune pieces over the 60-voxel cap) or confirm they are fixed there.
9. **Not started at all:**
   - the players-vs-bots waves director;
   - the deathmatch creature every 60 s;
   - beasts-school summons (owner, team, caps 6 / 24, 2 summons, vanish when the summoner falls);
   - boss cores for the 7 Ordan bosses (replace the mythological table in DESIGN);
   - networking and replay of creatures.
10. **Promote:** after chapter1 reaches main, and once this workflow and its critics pass and it is green on an integration run.

---

## C. Title screen, first-run wizard maker and robing room: `ui/title-and-maker` (workflow wf_a18322d3-081)

> **Chapter card**
>
> **20 Dec continuation** · `c4c53fc0` includes the first-run flow and maker in the combined build. `d75de043` connects the hall to the offline bot. Pause → Quit asks before leaving a duel and returns to the title. The combined hub, match and title tests passed 23/23. Check the original cuff defects in rendered frames before signing off on appearance.
>
> **Original branch record**
>
> - **Goal:** Guy, 19 Dec 10:34: a main menu; on the first launch the player designs his wizard, and he can change the look later in the lobby. Built as: title, then the first-run maker, then the academy court, with a robing room inside the academy.
> - **Branch** `ui/title-and-maker` at `43d5f0a` (GATE.min 589, outside integration). Three unreviewed probe files. Workflow `wf_a18322d3-081`.
> - **Design docs:** `docs/style/title_and_maker.md`; DESIGN "האקדמיה כתפריט" (commit `ce9619f`); `hud_hub.md`, `wizard_detail.md`, `clothes.md`.
> - **DONE:** C.2: the title, the maker, the robing room, the tests (7 + 8 + 7 plus a pure suite), and the stills.
> - **PAUSED** after saving probes at `43d5f0a`. Language stills and look fixes remain.
> - **REMAINING:** C.5 steps 1-9: commit the probes; fix the 5 open items (cuffs first); the deliverables; the gate; the verifier; the look critic; fix rounds; `NetMsg.LOOK` (a contract decision); merge main and integrate.
> - **OPEN DEFECTS:** C.3, from the lead's reviews: the donut sleeve cuffs, puffy shoulders, a stiff wand arm, the same silhouette for everyone, small faces, and faces 7/9/11 maybe too dark.
> - **Deliverables to show Guy:** `title_screen.png`, `wizard_maker.png` and `wizard_variety.png` (sent); `title_languages.png` and `title_and_maker.mp4` (not made).

Guy's decisions:
1. The game opens on a short title screen: the Ordan logo over the live night academy, with the main theme; items Continue (Start on first run), Settings, Quit. Then the player stands in the academy court, which is the menu (DESIGN "האקדמיה כתפריט").
2. On the FIRST run the player designs his wizard before entering. He can change his look later in a place inside the academy (the robing room), built as a place, not a flat menu, with a clear choice panel.

### C.1 Where things are

| what | where |
| --- | --- |
| Branch | `ui/title-and-maker` at `43d5f0a`. Based on `ui/hud-and-hub` (`af95689`), main through `fc79857`, body/clothes (`33cef8f`) and look/wizard-detail (`1ece2d1`). Fifteen commits outside integration. GATE.min 589 over 100 suites. |
| Clone | `/home/user/work/title` |
| WIP `43d5f0a` | `scripts/ordan/look/look_maker.gd`: `var fixed_seeds := false`, so a film drawn in windows gets the same Randomise looks. `tests/data/test_loc.gd`: adds "Aldric Venn" to NOT_LINES. `tests/title_shots.gd`: `FAST=1` (draw only near still times), `FILM_FROM` / `FILM_TO` (film one window), `shot_ts` |
| Script | `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/ordan-title-and-wizard-maker-wf_a18322d3-081.js`. Stages: spec → build → (independent verifier + look-and-feel critic in parallel) → fix, up to 3 rounds |
| Journal | `.../subagents/workflows/wf_a18322d3-081/journal.jsonl` |
| Older title workflow | wf_62237f23-c4a, script `ordan-title-screen-wf_62237f23-c4a.js`: title only, no maker. Superseded by this one; it returned no results |
| Spec | `docs/style/title_and_maker.md` (English, sections 0-10) plus a Hebrew paragraph in `docs/DESIGN.md` under "האקדמיה כתפריט" (commit ce9619f). `hud_hub.md`, `wizard_detail.md` and `clothes.md` updated in ae3c162 |
| Code | `scripts/ordan/title/` (`title_screen.gd`, `title_logo.gd`, `theme_player.gd`), `scripts/ordan/look/` (`look_data.gd`, `look_maker.gd`, `look_colour.gd`, `look_net.gd`), `scripts/ordan/maps/academy_hub.gd` (robing room), `scripts/main.gd` (flags), `tools/gen_wizard_body.py` (the body, robe and sleeve generator), `scripts/ordan/wizard_look.gd`, `data/tuning.json` (`look.*`, `title.*`) |
| Tests | `tests/test_title_screen.gd`, 7 tests: boot builds the title, first run language → title → maker → court, later runs skip, menu by keyboard and gamepad, pause Quit → title, three-way arrival, fits in every language. `tests/test_wizard_maker.gd`, 8 tests: every option changes the wizard and survives the save, Randomise valid, wire round-trip and rejection, robing room Apply, keyboard and gamepad, women's faces and names, a designed wizard still chips, tears cloth and severs, every line in every language. Plus `tests/test_ordan_wizard_look.gd` (7) and pure `tests/data/test_look_data.gd`. The spec's longer suite list (8.1-8.8: test_look_catalog, test_look_net with a 10,000-case fuzz, test_look_frames, test_look_clothes, test_robing_room, test_look_readability…) was folded into these. Check coverage against spec section 8 |
| Stills probe | `tests/title_shots.gd`: `SHOT_DIR=<dir> MODE=title\|maker\|langs\|variety\|film [LANGS=de,ru,...] [MAKER_ONLY=1] [FAST=1] [FILM_FROM= FILM_TO=] $G --path . ... -- --probe title_shots` |
| Dev flags (main.gd) | default = the boot flow; `--duel` (the old direct duel), `--hub`, `--title`, `--maker`, `--first-run` (a throwaway save), `--trials [id]`, `--probe <name>`, `--test` |
| Deliverables already sent to Guy (local only) | `/tmp/claude-0/s/000975821764/scratchpad/shots/title_screen.png` (14:32), `wizard_maker.png` (14:32), `wizard_variety.png` (15:33). `title_languages.png` and `title_and_maker.mp4` do NOT exist yet. Working dir of the current renders: `/tmp/claude-0/s/000975821764/scratchpad/tm5/` (`grid.py`, `sh/`, `stills.out`) |

### C.2 What is built (DONE, committed)

**Boot flow** (9f83528).
- A first run (the save has no `look` key) goes: language pick (16 languages, each in its own name) → title [Start] → the maker on the robing dais → arrival in the court.
- Later runs go: title [Continue] → the last place (one of 8 named arrival points; a place not built yet falls back to the court).
- Pause "Arrive in" has three choices: where I left (default), court, great hall.
- Pause → Quit returns to the title. In a duel it asks first and counts as a forfeit.
- A duel's end returns to the dais the player left from.
- Tests use a throwaway save per process (f3ed79c), because a shared `user://test_save.json` was corrupted by other clones.

**Title.**
- The real academy hub scene with a 3-shot, 42 s camera loop: hall doors, court lamps past the robing-room window, towers and stars.
- The "ORDAN" logo is carved stone with a groove of warm parchment light (`title_logo.gd`), revealed in 2 s. The mark under the word is a ring with a diamond at its heart (f95befd); a ring with a stroke read as a power button.
- Three centred menu words with the pause menu's brass-underline focus, in a soft radial shade (2f8e218). The menu sits above the end of the brass floor line (95531e9), because the line ran through Settings and Quit.
- Settings reuses the pause pages.
- The theme fades in over 4 s and carries into the hub. The track is `art/audio/music/menu.ogg`, inherited from Wrecksmith and Mediterranean in style, so off-tone. It sits behind the setting `title.theme`. **Guy has not chosen a theme.** Our `art/music/ours/theme_own.ogg` (loop start 118.4 s) is a one-value switch. Ask Guy plainly.

**Maker.**
- It drives the real wizard: FineBody palette, FineHead colours, WizardHat, the wand.
- **No height, size or weight option.** Every wizard keeps the same 1.83 m physics body, so hit, sever and knockback tuning holds. Drawn radii stay within 0.95-1.05 of the three identities.
- Choices:
  - 4 frames (adept, master, scholar, Fine) × 3 robe cuts, robe front, layer (hood, mantle or stole), house embroidery, boots, sash;
  - 8 faces, including 3 women's (4322c9d: young with long hair, braided, old and grey, with hair hanging below the brim);
  - noses, eyes, irises, brows, 9 hairstyles, 12 hair colours, grey steps, 8 beards, rectangular spectacles only, 10 skin tones;
  - 5 hat shapes plus 3 new ones (4322c9d) × droop, felt, band and ornament;
  - pouch, satchel or scroll case, amulet, rings;
  - 6 wand woods, 4 tips;
  - a name of 3-16 characters.
- Presets, including Witch (4322c9d), plus Randomise (which generates a new original name that follows the face; a typed name is kept) and Undo.
- **Colour guards:** curated swatches only; the look stores swatch ids.
  - Robe: L 24-58, C ≤ 25, ΔE ≥ 12 from all 27 school colours, ≥ 15 from water, shadow and gravity, ≥ 25 from the Ward #f3ead2.
  - Trim: C ≤ 35, ≥ 5 from schools, ≥ 20 from the Ward.
  - The adept slate changed from #4a4f63 to #50535f (`look.robe_a_hex`).
  - Harry-Potter house pairs are excluded.
- The preview turns off the wand's school light (it tinted every robe teal). The robing room has a warm fitting light by the door (2f8e218).
- The lip of a sleeve uses a darker lining (`look.lining_lip_k` 0.85 → 0.7 in `data/tuning.json`).
- The variety shot turns wizards three quarters so sleeves are not seen end-on. **This did not cure the donut cuffs (C.3).**

**Robing room.**
- A room off the court's east wall, door at plan (12.5, 0.5), 12.5 m from spawn.
- A three-leaf mirror, a turning dais, cloth bolts in the swatch colours, a hat stand, a wand rack, a cutting table.
- "[E] Change your look" opens the SAME maker panel (one implementation), with Apply / Cancel (Cancel restores exactly), free of cost.

**Save and network** (9f83528, 1d9613d).
- `look` is a versioned dictionary of ids (about 700 bytes), written atomically on Apply.
- `LookData.clean`: over 2 KB → default; unknown keys dropped; bad values defaulted; clamped; forbidden pairs fixed; the name cleaned.
- **Contract addition `NetMsg.LOOK = "look"` in `scripts/contracts/net_msg.gd`, waiting for the lead's confirmation (you). Decide: accept or rework.**
- The host takes a guest's look (cleaned), keeps it and passes it on with whose it is.

**i18n:** every new line is in 16 languages.

**Gate on the branch:** 589 ok in 13 runs of 8 (f3ed79c, 20 Dec 02:36). It has not been re-run since 4322c9d, 95531e9 and 5f23d40.

### C.3 Open lead follow-ups (from the lead's notes; these are what Guy will judge next)

From `wizard_variety.png`, first sheet (20 Dec about 09:00). FIXED in 4322c9d / 95531e9:
- no women;
- Randomise kept the name "Aldric Venn";
- the title's brass line ran through SETTINGS / QUIT.

Status unclear: faces 7, 9 and 11 too dark in the court light. Re-check on the new sheet.

Still OPEN from that review, and repeated on the 15:33 sheet:
1. **Donut sleeve cuffs — the strongest artefact.** On `wizard_maker.png` (after restart 2) and on all 12 wizards in `wizard_variety.png` (15:33), the sleeve cuffs read as huge hollow donut rings seen end-on, in the cuff trim colour. The hand pokes out of the hole and the dark inside shows.
   - **Fix:** the sleeves must taper and drape, with the lining shown as a shaded inner surface, never a black void.
   - Where (on `ui/title-and-maker` `5f23d40`): `tools/gen_wizard_body.py` constants `CUFF_LIP = 0.11` / `SLEEVE_FLARE = 1.15` / `INSIDE_K = 0.42` at lines 42-58; the sleeve geometry (`R["sleeve"]`, `elbow_sleeve_k`, `sleeve_droop`, `sleeve_cut`, the bell and lip) about lines 330-345; the hand mask about lines 600-645. Also `wizard_look.gd` `INSIDE_K` and the cloth layer.
   - Darkening the lip lining (0.7) and turning the wizards three quarters were NOT enough. Change the geometry: a smaller mouth radius, a hanging drape longer on the under side, the inside shaded rather than black.
   - Re-check with the clothes suites, `test_hit_match` (air ≤ 7%, sink ≤ 5%, miss ≤ 1%) and `test_ordan_wizard_look`.
2. **Puffy shoulders:** oversized and puffy. Bring them down to a natural shoulder line.
3. **Stiff wand arm:** it crosses the chest stiffly in the maker pose.
4. **Same silhouette for everyone:** every wizard has the same silhouette and pose; variety is mostly colour. Needs:
   - robe cut (fitted / layered / short cape / tabard);
   - sleeve style;
   - hat shapes that differ more;
   - posture per body type;
   - an idle pose that differs per preset.
   - Hair is barely visible under hats.
5. **Small faces:** faces are small at full-body framing. The maker should frame the head and torso when the Face or Hair tab is open.

Liked, keep: the UI panel (clean, uncluttered, house parchment style); skin tones, beards, the witch hat brim, names, captions.

### C.4 In progress right now

The `build` stage is on its 6th start (earlier attempts were stopped by usage limits; each restart continues from the commits). No verifier, look-critic or fix result has ever been recorded in the journal. The current agent:
- re-rendered `wizard_variety.png` (15:33);
- is rendering the language stills (`MODE=langs`) into `scratchpad/tm5/sh/` for `title_languages.png`;
- saved the probe changes listed in C.1 at `43d5f0a`.

As far as the transcript shows, it has not started on the cuffs, shoulders, arm, silhouettes or face framing.

### C.5 Remaining steps for C, in order, with acceptance criteria

1. Review `43d5f0a` for the `fixed_seeds` setting, `test_loc.gd` and `title_shots.gd`. Appendix D.1 preserves the original diff.
2. **Fix the five open items in C.3**, cuffs first. After editing `tools/gen_wizard_body.py`, regenerate the build with
   `python3 tools/gen_wizard_body.py data/wizard_body.json` (needs numpy; it imports `tools/gen_fine_body.py`, so run it from
   the repo root), then `$G --headless --path . --import`. Commit the script and the regenerated `data/wizard_body.json`
   together. Acceptance:
   - on a new `wizard_variety.png`, no cuff reads as a ring or hole from any angle, including straight on;
   - the lining is visibly a shaded cloth surface;
   - shoulders sit naturally;
   - the wand arm rests or moves naturally;
   - the 12 wizards differ in silhouette at thumbnail size (robe cut, sleeve, hat, posture), half of them women;
   - the Face and Hair tabs frame the head and torso;
   - faces 7, 9 and 11 are lit;
   - the body suites still pass (`test_hit_match`, the clothes suites, `test_ordan_wizard_look`, `test_wizard_maker`).
3. **Finish the deliverables** in `shots/`:
   - `title_screen.png`, `wizard_maker.png`, `wizard_variety.png`;
   - `title_languages.png`: the title menu and the maker panel in 6 languages, including de, ru, ja and zh;
   - `title_and_maker.mp4`, 40-60 s with audio: language pick, title camera and music, Start, designing a wizard step by step, Randomise twice, entering the court, walking to the robing room, changing robe and hat, Apply, Esc pause, Quit to title.
   - The film is drawn in 3 resumable runs (`FILM_FROM` / `FILM_TO`) because of OOM kills.
4. **Gate and suites:** import; pure suites; `test_title_screen`, `test_wizard_maker`, `test_ordan_wizard_look`, `test_ordan_hub` and the gate chunks touching main.gd, hub, wizard, cloth and net. Set GATE.min honestly (it was 589).
5. **Independent verifier** (the `verify` prompt of `ordan-title-and-wizard-maker`, verbatim in `docs/handover/P_stage_prompts.md`, P.3; no commits):
   - the above;
   - headless boot runs of 600 frames each: first run with an empty user dir, a later run, `--duel`, `--trials ink_drops`, `--hub`; 0 SCRIPT ERROR or push_error;
   - code review: one maker and one settings implementation only; no option the body or clothes cannot render; no change to hit, sever or knockback balance; save safety; validated net input; no focus traps; no hard-coded strings or Hebrew; no magic numbers.
   - pass = no blocker or major.
6. **Look-and-feel critic**, in parallel (the `look` prompt, verbatim in `docs/handover/P_stage_prompts.md`, P.3):
   - frames of the mp4 and the four stills, judged against `docs/style/hud_hub.md`, `wizard_detail.md` and `title_and_maker.md`;
   - the logo is Ordan's own, not a font; the academy shot is beautiful and alive; the maker is inviting with no wall of sliders; the 12 wizards are distinct, detailed and still Ordan wizards; school colours stay readable against every robe; text fits in every language; no pops or black frames;
   - music start and handover (ffmpeg volumedetect / astats);
   - the robing room is a place, not a pasted menu;
   - pass only if Guy would be impressed.
7. **Fix loop**, up to 3 rounds, then re-run steps 5 and 6.
8. **Decide `NetMsg.LOOK`** (contract). Ask Guy about the theme track.
9. **Merge origin/main** (the 20 Dec CLAUDE.md commits) into the branch, put it on the next integration branch, then promote after the integration is green.

---

## D. Quick reference: every hash and path in this section

- `beasts/chapter1` at `9f5368a`. Fix commits: 0694904, 611eee5, aa3a98c, 47d62ee, 2090f18, 41f5792, 1845061 (WIP saves c869530, 5015258). Base 0ea8317 (ChatGPT), bad1fd9 (our ch1 design).
- `beasts/bestiary` 3660a1c.
  - Framework: 4604d48, 0271cf0, ad54205, 3660a1c.
  - Integration merge: 08b2818.
  - REACTIONS: 620e7d5, 35ec64b, 55e5e42.
  - Designs: 84b85ba, 3bb5252, 8092c10, d9285bf, d186fdf, 1baa06c, d7359dd.
  - Revisions: a74a9c1..bab0045 (ch1-4), 5e830ab..45f73b4 (hand group), 753878d..d34d5ca (boss A), 5a20b03..da56fb6 (late bosses).
- `beasts/bestiary-small_a` at `8d175c9`. `beasts/bestiary-small_b` at `6e9742c`.
- `ui/title-and-maker` at `43d5f0a`, spec ce9619f; build 9f83528, ae3c162, 2f8e218, f3ed79c, f95befd, 1d9613d, 4322c9d, 95531e9, 5f23d40.
- Workflow journals: `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/subagents/workflows/{wf_7f5a3b7f-861,wf_3619b2be-2a9,wf_a18322d3-081}/journal.jsonl`. These exist only on the old machine; this section carries what matters from them.
