<!-- Ordan handover, part 8. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 8. How Claude worked, and how to emulate it with ChatGPT

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

## 8.1 The loop

Every piece of work, from a rule fix to a whole system, ran as a scripted pipeline. Claude calls these "workflows". There are 48 scripts on Claude's machine, at `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/*.js`. Each run left a journal of what every agent returned. The shape was always the same:

```
Audit / Plan ─► (Design critic ─► Revise) ─► Build ─► Render ─► [ Verifier ∥ Critic(s) ] ─► pass? ─► done
                                                                       │ no
                                                                       └─► Fix (one agent, all issues) ─► re-render ─► same critics again
                                                                           (2 rounds usually; 3 for Guy's explicit asks; runes took 8)
```

1. **Audit or plan.** An agent reads what exists, with file:line, and writes a design doc with numbers:
   - `docs/tech/*.md` (knockback, spell_physics, duel_core, destruction, clothes);
   - `docs/style/*.md` (spell_vfx_bible, rune_sigils, title_and_maker, hud_hub, ...);
   - `docs/bestiary/*.md`.

   Every number goes to `data/tuning.json` or `data/*.json` with a `doc` pointer. A design critic attacks the plan against DESIGN.md before anything is built. The revision answers every finding and maps each one to its fix (for example `duel_core.md` §11, `rune_sigils.md` §9).
2. **Build.** The build happens on the workstream branch. Parallel packages each get their own branch and worktree, with disjoint file ownership. Shared files are append-only under per-package marker lines: `"_duel_a": ...` in tuning.json, and marker pairs in GATE.txt. A package that must touch another owner's file makes a minimal, default-off change in a separate `HOOK (Rn): ...` commit and reports it.

   Tests come in the same change, and the gate stays green. The builder **renders a deliverable** and **looks at its own frames** before reporting:
   - an mp4, in a real map or the VFX lab, from the caster's view and the foe's 12 m view, real time and then slowed;
   - a labelled contact-sheet png.
3. **Judge.** Independent agents judge in parallel. They never built the thing, never commit, and do not trust the builder's report:
   - **Verifier.** Runs the import, the pure suites and the gate. Writes its own throwaway probes and break attempts, and measures against the rules: never hollow, nothing passes through a body, one blow per piece, determinism, budgets, no placeholder left. Output: "NO FAILURES", or concrete failures with evidence.
   - **Visual / feel critic(s).** Extract frames from the deliverable and judge pixels, not code, against `docs/style/effects_bar.md`, `docs/style/spell_vfx_bible.md` (checklist 8.5) and the CLAUDE.md rules. For effects the standard panel has three critics: READ, MOTION/TIMING and CRAFT/MATERIAL (Part 1 §7). Others used: in-play look, film, game-feel, HUD, gore readability, animation and combat, an audio engineer for music, and Guy's own A/B for SFX.
   - Output: JSON `{pass: bool, summary, issues: [{problem, evidence, fix}]}`. Every issue names the spell or creature, the second or frame, what is wrong, and a concrete fix. In effects_bar scoring, anything under 4/5 is an issue.
4. **Fix.** One agent takes ALL issues from all judges of the round. It fixes them, re-runs the tests and gate, re-renders, commits and pushes, and reports each issue as fixed or not, with measurements. The same kinds of judges then re-judge, fresh.
5. **Pass.** Every judge of the same round returns pass. If the rounds run out, the leftovers are written down as "OPEN AFTER N ROUNDS" and told to Guy honestly. Nothing is hidden.
6. **Integrate, then promote** (Part 1 §6, Part 2.5), and **send Guy the deliverables in Hebrew** as soon as each one is ready.

Two practical habits kept this working:
- **Interrupted agents commit a safety WIP:** `WIP saved when the usage limit stopped the agent (resume continues from here)`. Every restart continues from the pushed commits.
- **The saved heads are listed in Part 0 §0.6.** Regenerate scratch renders with the probe headers. The seven-school sigil film and sheet are already on `vfx/rune-sigils`.

## 8.2 Emulating it with ChatGPT (one conversation or several)

**Current operating procedure.** The new six-hour check is local to Guy's device. Fetch active changes, compare their heads against the last run, and integrate only when they changed. Keep new work on new branches. Review actual game frames independently, record the tested commit and report missing checks. Leave the original scheduled job disabled.

**Historical implementation**

ChatGPT cannot spawn independent agents the way Claude's workflows did. Emulate independence with **separate conversations** (or separate passes with a fresh context) that see only the brief, the repo state and the rendered frames, never the builder's reasoning.

1. **Write the build brief.** Put these in a file under `docs/briefs/<task>.md` if you want to keep it:
   - Guy's words;
   - the CLAUDE.md rules that apply;
   - the branch and files owned;
   - the numbers and where they live;
   - the tests to add;
   - the deliverable: exact probe, duration, views, captions;
   - the acceptance criteria. Copy them from this handover's REMAINING lists.
2. **Build and render.** Use the recipe in Part 1 §5.5. Extract frames:

   ```sh
   ffmpeg -i clip.mp4 -vf fps=8 frames/%04d.png
   ```

   Go denser around casts and impacts (`fps=30` over the contact window). Make a contact sheet, 2× crops, a greyscale version and deutan/protan/tritan versions. `tools/palette_check.py` and `tools/value_check.py` help; `tools/av_sync_check.py` checks sound sync.
3. **Write the critic brief** in a NEW conversation. Template:

   ```
   You are an INDEPENDENT <verifier | visual critic | feel critic> for Ordan. You did not build this and you do not trust the
   builder's report. Rules that bind (verbatim): <paste the relevant CLAUDE.md rules and bible sections>.
   What Guy asked: "<Guy's words>". What the build claims: <builder report>.
   Evidence: <frames / sheet / gate output / probe logs>. Judge ONLY what you can see or measure.
   Check list: <copy the chapter's acceptance list, e.g. Part 5 C.5 step 4>.
   Return JSON {pass: bool, summary, issues: [{problem: "<what / where / second>", evidence: "<frame or number>", fix: "<concrete fix>"}]}.
   pass=true only if there is no blocker or major issue and Guy would be satisfied.
   ```

4. **Fix every issue**, re-render, and judge again in a fresh critic conversation. Do at most 3 rounds, then report what is still open.
5. **A verifier is a person or conversation that runs the code.** It must actually run the import, the suites and the gate, and write probes that try to break the claim (more angles, speeds, seeds, orders). A critic that only reads code cannot pass a visual. A critic that only measures cannot pass a sound: Guy decides sounds by ear.
6. Keep the **critic briefs from this handover**. They are the acceptance criteria Claude was holding the work to:
   - integration: 3A.7;
   - duel: 3B.6 step 7;
   - runes: 4 §2.6;
   - sigils: 4 §3.5;
   - spell look: 4 §4.6;
   - knockback: 5 A.4;
   - voxel loss: B.3;
   - solid matter: C.5;
   - spell physics: D.7;
   - gore: E.4 and E.5;
   - creatures: 6 A.5;
   - bestiary: B.8;
   - title: C.5.

## 8.3 Workflow script index

The 50 archived scripts are in `chore/workflow-scripts:tools/workflows/` at `887381d`. Appendix P preserves the three detailed review briefs.

| Script (`.js`) | Branch(es) produced | State |
|---|---|---|
| map-wrecksmith-physics-layer-wf_fcc2418f-340 | (analysis) → phase 1 | done, on main |
| ordan-casting-core-wf_290c529b-1bf, ordan-recognizer-v2-wf_b75d064e-dcf | casting/recognizer, casting/grammar | done, on main |
| ordan-phase1-body-and-world-wf_4dd77729-dfe | phase1/body-and-world | done, on main |
| ordan-phase2-casting-wf_c0b1f570-6ca, ordan-conducting-wand-arm-wf_07f17abf-be9 | phase2/casting, look/conducting-arm | done, on main |
| ordan-p3-1-foundations-wf_ec891e93-d51, ordan-phase3-plan-wf_28eabc32-91e | phase3/foundations | done, on main |
| ordan-effects-critique-1-wf_061f2b9c-2c9 | (critique) | done |
| ordan-spell-vfx-language-wf_392d6d94-e68 | vfx/language (+ toolkit) | stopped after critic r1-r3; in integration |
| (forms A) scratchpad `forms_wfA.js` = wf_17285e8b-ace; (forms B) `forms_wf.js` = wf_35df39a6-199 | vfx/form-burst, -beam, -wall, -rune; vfx/form-nova, form-raise (4e45615) | paused (Part 7.2) |
| ordan-academy-ward-look-wf_7f5e7b24-e1e | vfx/academy-ward | finished; in integration |
| ordan-everything-breaks-wf_16f6c0d8-6ed, ordan-environment-and-maps-wf_f53b02cc-1fd, ordan-maps-alive-wf_162ba5be-42d | maps/everything-breaks, backup/env-courtyard-wip, backup/maps-library-wip, maps/alive | finished; in integration |
| ordan-clothes-break-wf_fc0f216c-532 | body/clothes | finished; in integration |
| ordan-wizard-detail-wf_ce42b7d1-2a7 | look/wizard-detail | spec and audit; in integration |
| ordan-hud-and-hub-wf_6ef41692-be0 | ui/hud-and-hub | finished; in integration |
| ordan-blades-school-wf_7800e205-14a | design/blades, design/blades-names | finished; in integration |
| ordan-school-combinations-wf_4a3d07d7-ad1, ordan-combinations-pass2-unique-wf_d9da124d-f7e | design/combinations | finished; in integration |
| ordan-new-forms-mark-tether-orbit-wf_637b0224-bc9 | design/new-forms; vfx/form-new (197beab) | design done; VFX unfinished |
| ordan-music-first-pass-wf_1bbf15b4-4d5, ordan-music-quality-wf_7979e02a-c8c, ordan-music-round5-horns-wf_dd6e100b-d40 | music/first-pass | 5 rounds; in integration (Part 7.6) |
| ordan-sound-first-pass-wf_0831ad63-1a7 | sound/first-pass, sound/voices | saved on origin (Part 7.0, 7.8) |
| ordan-sound-voxel-style-wf_1fb03041-33a | sound/sfx-voxel (archive) | rejected by Guy |
| ordan-sfx-style-ladder-wf_f499ee4f-8be, ordan-sfx-grounded-wf_5766fc87-483, ordan-sfx-grounded-full-wf_10945768-9bd, ordan-sfx-l1-full-wf_b7484ead-ed0 | sound/sfx-grounded | Guy picked L1; in integration |
| ordan-knockback-wf_f9446fff-a72 | combat/knockback | queued (round 3) |
| ordan-voxel-loss-every-hit-wf_f1d62d8a-583 | body/voxel-loss | queued (round 2) |
| ordan-sever-anything-wf_3306415e-e8d, ordan-gore-showcase-wf_6d699947-104 | body/sever-anything | gore build paused |
| ordan-runes-unique-wf_59ff1a55-6e8, ordan-runes-fix-followup-wf_63eea826-4ad | combat/runes | follow-up `fix:r1` paused |
| ordan-solid-spell-matter-wf_c5c9e6b9-e93 | vfx/solid-matter | `fix:r1` paused |
| ordan-spell-physics-wf_c3e5db93-792 | vfx/spell-physics | build paused |
| ordan-rune-sigils-and-spell-look-wf_71fbf798-26d | vfx/rune-sigils, vfx/spell-look-audit | film complete at b75c1cd, critics pending |
| ordan-spell-look-upgrade-wf_25221d15-0fd | vfx/spell-look | `wire` paused |
| ordan-creatures-ch1-wf_c28d0740-55d | (design only, commit bad1fd9) | done |
| ordan-creatures-verify-wf_7f5a3b7f-861 | beasts/chapter1 | `fix:r1` paused |
| ordan-bestiary-deep-wf_3619b2be-2a9 | beasts/bestiary, -small_a, -small_b | group builds paused |
| ordan-title-screen-wf_62237f23-c4a, ordan-title-and-wizard-maker-wf_a18322d3-081 | ui/title-screen (local, superseded), ui/title-and-maker | `build` paused |
| ordan-integrate-all-wf_a1910444-d29 | integration/2026-12-19-a | `fix:r1` paused |
| ordan-duel-core-wf_ea645fbc-030 | game/duel-core, -A, -B, -C | C saved at d43f425, D pending |
| ordan-handover-wf_a23cadcd-806 | docs/handover (this handover) | - |

All workflows stopped at handover. The original six-hour check (`trig_0193dA2mpEsszjD2Smn17yzr`), scheduled for 18:41 UTC, was disabled per FINAL_STATE. Continue the promotion and integration plan manually.

## 8.4 Claude's task tracker at handover (labels lag the branches; the chapters are authoritative)

| Tracker state | Item | Where in this handover |
|---|---|---|
| completed | Wrecksmith physics map; phase 0 (skeleton, contracts, harness, style guide); phase 1 (wizard, courtyard, camera, wand trail); phase 2 casting (mana, focus, failure, hold, cancel, translated names); conducting wand arm | on `main` (Part 1 §1.15) |
| in progress | Phase 3 spells | Parts 4 and 5 |
| in progress | Sound (voices, effects, system) | Parts 7.7 and 7.8; voices and system saved at a76e943 and a646889 |
| in progress | Effects critique loop | Part 8; every chapter |
| in progress | Maps alive | Part 7.5 |
| in progress | Step 7 combat systems | Part 3B (package B) |
| in progress | Draw-then-aim | Part 3B (package A) |
| in progress | Music | Part 7.6 |
| in progress | Creatures | Part 6A |
| in progress | Periodic integration | Part 3A |
| in progress | Title and wizard maker | Part 6C |
| in progress | Rune sigils and spell look | Part 4 §3 |
| in progress | Creature reactions | Part 6B (REACTIONS) |
| in progress | Spell look upgrade | Part 4 §4 |
| in progress | Solid matter | Part 5C |
| pending in the tracker but BUILT on branches (critics pending) | Everything breaks, spell VFX language panel, HUD and hub, blades school, clothes break, wizard detail, forms showcase, voxel loss per hit, knockback, gore showcase | Parts 7.5, 7.2, 7.9, 7.11, 5B, 5A, 5E |
| pending | Air vs telekinesis distinct in every form | a standing rule checked by every critic (Part 1 §3.3); no dedicated branch |
| pending | New forms Mark/Tether/Orbit (VFX) | Part 7.3; the design is on `design/new-forms`; the VFX are saved at 197beab |
