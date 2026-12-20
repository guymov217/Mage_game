# ORDAN: handover from Claude to ChatGPT. START HERE

- **Where:** branch `docs/handover` of https://github.com/guymov217/Mage_game.git, directory `docs/handover/`. This file
  is self-contained. The companion script is `tools/handover_status.sh` on the same branch.
- **State as of:** 20 Dec 2026, 16:20 UTC (heads re-checked with the status script at 16:18 UTC; origin and the
  machine-only work re-checked at 16:24 UTC).
- **Lead's pre-handover checklist (`A_lead_prehandover.md` A.1-A.4): NOT RUN at 16:24 UTC.** When the lead runs it, it
  replaces this line with "run at <time>; saved: <branch @ hash, ...>; scheduled task deleted at <time>". If this line
  still says NOT RUN, trust only `git ls-remote origin` and the 0.6 table.
- **Who wrote it, and for whom:** Claude ("the lead", the orchestrating session) wrote it for ChatGPT, who continues while
  Claude's weekly usage is exhausted (reset quoted as "Dec 23, 7pm UTC"). Guy, the owner, will come back to Claude later,
  so leave everything in a state that either assistant can pick up (`10_refreshing.md`).

## 0.0 How to use these files (do not load them all)

Read this file whole. Then load ONLY the part for the workstream you are working on. Each part is a full, standalone
chapter with a **chapter card** (goal, branch, design docs, DONE, IN PROGRESS, REMAINING, OPEN DEFECTS, deliverables)
followed by the detail and the critic findings.

| File | Load it when you work on |
|---|---|
| `01_orientation.md` | anything for the first time: DESIGN summary, Guy's decisions log (§2), the rules checklist (§3), code architecture (§4), run/test/render recipes (§5), branch policy (§6), the critic process (§7), working with Guy (§8) |
| `02_branches.md` | merges and promotions: every branch, lineage, merge order with predicted conflicts (2.5), stale branches (2.6) |
| `03_integration_and_duel.md` | the integration branch (3A) or the duel vs bot (3B) |
| `04_looks_and_runes.md` | runes behaviour (§2), rune sigils + spell-look audit (§3), the spell-look upgrade (§4), non-MVP school VFX (§5) |
| `05_hit_path.md` | knockback (A), voxel loss (B), solid spell matter (C), spell physics (D), gore / sever / bisection (E) |
| `06_creatures_and_title.md` | ChatGPT's creatures (A), the deep bestiary (B), title screen + wizard maker + robing room (C) |
| `07_backlog.md` | anything not started or paused; 7.0 = the machine-only work table |
| `08_how_claude_worked.md` | the build → independent critic → fix loop, and how to run it as ChatGPT; script index (8.3); Claude's tracker (8.4) |
| `09_glossary.md`, `10_refreshing.md` | terms; how to keep these files current |
| `P_stage_prompts.md` | the exact stage prompts of three workflows that REMAINING steps tell you to run |
| `D_uncommitted_diffs.md` | the changes that were only on Claude's machine and can be pasted as text: D.1-D.5 (fallback if the lead did not push them) |
| `A_lead_prehandover.md` | Claude's own checklist, run before the handover. You only verify its result (0.6) |

Conventions: "Part 3A.7" = `03_integration_and_duel.md`, section 3A.7; section numbers are local to each part. Hebrew in
quotes ("צייר, ואז כוון") is a heading of `docs/DESIGN.md`; search for it verbatim. `$G` is the Godot binary (0.4.0).
Paths under `/home/user/...`, `/tmp/claude-0/...` and `/root/.claude/...` exist only on Claude's machine; they are named
only so Claude can find them again. Every fact that matters from them is copied into these files.

## 0.1 What the project is

**Ordan** is a physics game of wizard duels in voxels: Godot 4.7.2, GDScript, Jolt physics at 120 Hz. The wand stroke is
the spell: the player draws a symbol with the mouse; a $Q point-cloud recognizer reads the symbol, its ending and its
motion; a grammar composes them into a `SpellSpec`; the spell is a physical object acting on voxel wizards built on the
physics layer of Guy's earlier game Wrecksmith (real flesh, bone and organs; parts can be severed; everything breaks).

The plan is `docs/DESIGN.md` (Hebrew, the source of truth). `CLAUDE.md` on `main` holds Guy's standing rules. Code,
commits, docs and game text are in English; player text ships in Steam's 16 most played languages, never in Hebrew. Talk
to Guy in Hebrew. MVP: 1v1 duels in the Duelling Courtyard over Steam plus a training bot; schools fire, water, earth,
air, ice, telekinesis and blades; forms Burst, Bolt, Beam, Wall, Rune. `main` holds design phases 0-2. Phase 3 and parts
of phases 4, 6, 7 and 8 are built on about 35 branches, most combined on the integration branch. Guy's order of 20 Dec:
"continue the rest of the plan and merge stage by stage".

## 0.2 The state (16:20 UTC, 20 Dec 2026)

1. **`main` @ `9814e7a`, GATE.min 542**: phases 0-2 plus CLAUDE.md rules. Nothing from phase 3 is promoted yet. Promotion
   order, one at a time, each green on integration: `combat/knockback` → `body/voxel-loss` → `vfx/solid-matter` →
   `body/sever-anything` (after the gore showcase) → `combat/runes` (after its follow-up) → `beasts/chapter1`.
2. **`integration/2026-12-19-a` @ `88ecebd`**, 121 suites, 0 failed. Committed GATE.min is 765, but that is a SUM of 16
   chunk logs: the true unique count is **754** (11 repeats from substring matching). Correcting it is Part 3A.7 step 0.
   Critic r1 failed (3 major, 5 minor); fix round 1 is committed and pushed. Still to do: the render (court try 1 was
   OOM-killed at 16:11), recheck r1. It lacks `vfx/solid-matter` `faa3d87` and every newer branch.
3. **The hit path is built, no critic has passed it**: knockback (round-3 critics never ran), voxel loss (round-2 critics
   never ran), solid matter (fix round 1 re-rendering), gore showcase (rendering), runes (round 8 built, critics not run).
   Parts 05 and 04 §2.
4. **Spell physics** `vfx/spell-physics` @ `271eca9`: built, film rendering; verify and critics not started; 18 commits not
   in integration (Part 5D).
5. **Spell looks** (Part 04): audit DONE (`vfx/spell-look-audit`); rune sigils built, film takes rendering, critics not run;
   `vfx/spell-look` stage 1 "wire the VFX toolkit into play" done in code, film rendering; its 5 upgrade groups not
   started. **Walls go first** (Guy, 20 Dec).
6. **Duel core vs bot** (Part 3B): plan rev 2 done (`docs/tech/duel_core.md` on `game/duel-core` @ `3b4c8c3`). Package A
   (`game/duel-core-A` @ `b4646aa`) and B (`game/duel-core-B` @ `097360a`) built and pushed. Package C started 15:57 on a
   local branch `game/duel-core-C` (36 uncommitted files, base `3b4c8c3`, no upstream; **NOT on origin at 16:24**, its
   agent still writing). A.2 pushes it as WIP; the 0.6 row says whether that happened. A's check
   clip probe was pushed at 16:11 (`b4646aa`; A is 16 commits ahead of integration, B 15). D not started. Plan step 0c (merge integration, then `vfx/spell-look`) was skipped and must be done.
7. **Creatures** (Part 06): ChatGPT's 12 creatures + 7 bosses (`beasts/chapter1` @ `1845061`) were fixed by Claude; no
   independent recheck has completed. Deep bestiary (`beasts/bestiary` @ `3660a1c`): 20 design docs, REACTIONS.md,
   FRAMEWORK.md; groups small_a (`6ad8f27`) and small_b (`e3af906`, 16:14) built, still building and rendering; boss groups A and B not built.
8. **Title screen, first-run wizard maker, robing room** (`ui/title-and-maker` @ `5f23d40`, Part 6C): built, stills sent
   to Guy; verifier and critic never ran; five look defects open, the "donut" sleeve cuffs first.
9. **In integration but not on main**: VFX bible and toolkit, forms Burst/Beam/Wall/Rune/Nova, blades school, the design of
   Mark/Tether/Orbit, the 784 combinations, maps alive, everything breaks, clothes break, wizard detail, HUD and hub,
   music first pass, SFX L1 "game-crisp".
10. **Machine-only work, NOT YET SAVED at 16:24 UTC** (checked with `git ls-remote origin` and `git status` in each
    clone): `sound/first-pass`, `sound/voices`, `vfx/form-raise`, `vfx/form-new`, `game/duel-core-C` and
    `chore/workflow-scripts` are absent from origin; `vfx/rune-sigils` is still `270fc9e` (without `492389c`);
    `ui/title-and-maker` (`5f23d40`), `beasts/chapter1` (`1845061`) and `beasts/bestiary-small_a` (`6ad8f27`) have no WIP
    commit, their clones are still dirty. Saving them is the lead's checklist A.2-A.3, which had not been run at 16:24.
    **Verify the outcome with the table in 0.6 (its "On origin at 16:24" column is the state before the checklist).**
    Whatever is still missing is lost, except the diffs pasted in `D_uncommitted_diffs.md` (D.1-D.3 probe changes,
    D.4 form-raise tuning, D.5 rune-sigils `492389c`). Lost for good if missing: the sound system, the voices,
    form-new, duel package C and the Raise form itself (`8297526` was never pushed; D.4 keeps only its tuning diff).
11. **Claude's scheduled task `trig_0193dA2mpEsszjD2Smn17yzr`** ("Integration check every 6 hours", one run at
    2026-12-20T18:41Z: promote critic-passed branches, run a fresh integration on a new dated branch, resume stopped
    workflows, start the queued ones) was **still enabled at 16:24 UTC**, and the eleven workflows were still running.
    A.1 deletes the task and stops or finishes the workflows. If the task fired anyway, a branch named
    `integration/2026-12-20-*` and new heads on the promoted branches or `main` appear on origin after 18:41Z: read their
    messages and follow the concurrency rule in 0.4. Either way, follow that rule for any branch that moves.
12. **Not started at all:** networked play (DESIGN step 9), the grimoire and lab (step 11), the 20-duel playtest (step 12),
    modes, ranking and Steam.

## 0.3 Changelog (the values in the parts are already corrected in place)

| When | What changed |
|---|---|
| 16:00 | integration `6f87f43` → `88ecebd` (fix round 1 pushed: `8a964ba`, `72d7b7a`, `88ecebd`; styled chips; issue 6 records in the message; issue 8 fixed by runes `3712e1c` + test in `0d86dbd`) |
| 16:00 | `vfx/spell-physics` `01f6936` → `271eca9` (film captions); 18 commits not in integration |
| 16:00 | duel package B builder finished (report in Part 3B.8: 14 gate tests + 7 pure tests); package C started on a local branch |
| 16:00 | gate runner matching is a SUBSTRING match (`tests/runner.gd` line 17, `f.contains(o)`), not a prefix match |
| 16:00 | "no model names in repo files" is Claude's practice, not a CLAUDE.md rule; keep it |
| 16:00 | integration GATE.txt has 121 suites (not 122/125) |
| 16:15 | GATE.min counting made canonical: the UNIQUE count (0.4 action 4). Integration's 765 is a sum → 754; runes' 569 is a sum too |
| 16:15 | `beasts/bestiary-small_b` `5e1215d` → `a9bf02a` (the check reel probe), 1/330, 61 not in integration |
| 16:15 | integration court render try 1 OOM-killed at 16:11; decision: drop the lab act for recheck r1 (Part 3A.7 step 1) |
| 16:15 | duel priority reconciled (0.4); C/A/B old-base rule (Part 3B.6 step 3) |
| 16:24 | origin re-checked: the lead's checklist not yet run (0.2 items 10-11, 0.6 column "On origin at 16:24"); scheduled task `trig_0193dA2mpEsszjD2Smn17yzr` still enabled; `GODOT` export added (0.4.0); the gate chunk loop made re-runnable (0.4 action 4); 3A.7 step 4 made the complete merge list; D.4 (form-raise) and D.5 (rune-sigils `492389c`) pasted |
| 16:18 | `body/sever-anything` `0bfa8c4` → `45d8df4` (Fx.ground_only + 2 `.uid`, was uncommitted); `game/duel-core-A` `7f59309` → `b4646aa` (check-clip probe, was uncommitted); `beasts/bestiary-small_b` → `e3af906` (GATE.min 767) |

## 0.4.0 Environment (a fresh machine)

```sh
# Godot 4.7.2-stable exactly (official build): https://godotengine.org/download/archive/4.7.2-stable/
#   Linux: Godot_v4.7.2-stable_linux.x86_64.zip -> unzip, chmod +x. Jolt is built in; project.godot selects it.
export G=/path/to/Godot_v4.7.2-stable_linux.x86_64
export GODOT="$G"   # tools/gate.sh, check.sh and run_tests.sh read $GODOT; without it they fall back to /opt/godot/...
                    # (gate.sh: every chunk fails "godot exited 127"; check.sh: "Godot not found", exit 2)
# Headless renders without a GPU (skip lavapipe and xvfb if you have a GPU and a display):
sudo apt-get install -y xvfb ffmpeg mesa-vulkan-drivers        # mesa-vulkan-drivers ships lavapipe
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.x86_64.json   # Claude's machine: /opt/lavapipe/lvp_icd.json
# Python tools (tools/*.py): numpy scipy pillow soundfile matplotlib numba; voices add pyworld praat-parselmouth
pip install numpy scipy pillow soundfile matplotlib numba pyworld praat-parselmouth
# (ffmpeg with the rubberband filter is needed for the voices tools only: Part 7.8)
```

Render recipe: `xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie
out.avi -- --probe <probe>`, then `ffmpeg -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 -an -r 30 out.mp4`. Each probe's
options are in its `##` header (Part 1 §5). The wizard body is generated: after editing `tools/gen_wizard_body.py` run
`python3 tools/gen_wizard_body.py data/wizard_body.json` from the repo root, then `$G --headless --path . --import`.

## 0.4 Priorities, the concurrency rule, and the first actions

**Duel priority (reconciled, Guy 20 Dec):** 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in
parallel with the promotions (promotions first when they compete).

**Concurrency rule.** Claude's agents may still push for a while (a workflow finishing its stage, or the scheduled task if
it was not cancelled, after the limit resets on 23 Dec). Before touching a branch: `git fetch origin`. If its head moved
in the last 2 hours (`git log -1 --format=%cr origin/<branch>`), assume a Claude agent is still on it: work on a sibling
branch `<branch>-gpt` and merge later. Never force-push. Never rebase a pushed branch.

Run everything from a clone root, with `G` and `GODOT` exported (0.4.0).

1. **Take stock.** `git clone https://github.com/guymov217/Mage_game.git && cd Mage_game && git fetch origin`, then
   `git show origin/docs/handover:tools/handover_status.sh > /tmp/hs.sh && sh /tmp/hs.sh .` Compare with
   `02_branches.md` 2.1. A newer head means an agent finished a stage: read that commit's message (Claude's agents write
   their results there).
2. **Read the rules.** `CLAUDE.md` and `docs/DESIGN.md` on `origin/main` (a translator is fine for the Hebrew), then
   `01_orientation.md` §2-§3 and §8. Nothing you build may break 0.5.
3. **Verify the machine-only work** with the table in 0.6. For each row that is missing, follow its "if missing" column.
4. **Baseline on the integration branch.**

   ```sh
   git checkout -B integration/2026-12-19-a origin/integration/2026-12-19-a
   $G --headless --path . --import
   sh check.sh                                                   # must print nothing
   $G --headless --path . --script res://tests/run_suites.gd     # expect 259 tests, 0 failed, 0 compile errors
   D=$(mktemp -d)                                                # a fresh directory every run: safe to re-run after an OOM
   grep -vE '^\s*(#|$)' tests/GATE.txt | split -l 8 - $D/c_
   for c in $D/c_??; do GATE_LOG=$c.log GATE_MIN_OK=0 sh tools/gate.sh "$(paste -sd, $c)" > $c.out 2>&1; tail -1 $c.out; done
   grep -h '^FAIL ' $D/*.log                                     # must print nothing
   ls $D/c_?? | wc -l; grep -l 'gate: PASS' $D/*.out | wc -l     # the two counts must be equal (every chunk PASSED)
   grep -hoE '^ok +[^ ]+' $D/*.log | sort -u | wc -l             # THE canonical GATE.min count: expect 754
   ```

   **GATE.min = the UNIQUE ok count, on every branch, always** (`tests/runner.gd` matches suites by substring, so a sum
   over chunks repeats tests). A plain `sh tools/gate.sh` prints about 754 and FAILS against the committed 765 until Part
   3A.7 step 0 commits 754; that is the known error, not a lost test. If your unique count differs from 754, stop and
   find out why before you merge anything.
5. **Close integration fix round 1** (Part 3A.7 steps 0-2): commit GATE.min 754; merge `origin/vfx/solid-matter`
   (`faa3d87`); render `integration_play.mp4` + `integration_sheet.png` from the **court** (`--probe integration_court`)
   and **creature** (`ACT=creature --probe integration_show`) acts only; the lab act is dropped and issue 5's remainder is
   "open, accepted" for r1. Then recheck r1 yourself as an independent critic, checks (a)-(d). Acceptance: no blocker or
   major; unique ok ≥ GATE.min; clip frames show no missing parts, floating stones or stale captions.
6. **Finish and judge knockback, then promote it** (Part 5A.4, then `02_branches.md` 2.5 Step B row 1): merge main;
   re-render `knockback.mp4` (`--probe knockback_film`); run the round-3 verifier and feel critic (briefs in 5A.4 step 3);
   fix; then on `main`: `git merge --no-ff origin/combat/knockback`, import, pure suites, full gate, set `tests/GATE.min`
   to the unique count, commit "Promote combat/knockback to main", push. Send Guy the film, in Hebrew.
7. **The rest of the promotion queue, same loop each** (finish → independent verify + visual critic → fix → green on
   integration → promote → gate on main → merge main back into the active branches): voxel loss (5B.3); solid matter
   (5C.5); sever with the gore showcase (5E.5); runes round-8 critics (Part 4 §2.6; keep `blades.rune_leg_k` = 0.5;
   GATE.min = the unique count, not 569); creatures chapter 1 recheck (6A.5), **last**. Take conflict resolutions from
   the integration branch (`git show origin/integration/2026-12-19-a:<file>`); 2.5 lists the predicted conflicts.
8. **In parallel, the duel core** (Part 3B.6): step 0c on `game/duel-core` (merge the finished integration branch, then
   `origin/vfx/spell-look`; expect 10 conflicts; keep both sides; spell-look's tuning keys go ABOVE the `_duel_a`
   marker); full gate; then merge `origin/game/duel-core` into `-A`, `-B` and `-C` (all three are on the old base
   `3b4c8c3`; never rebase them), re-run their suites; merge B, A, C into `game/duel-core`; wire R8, R3, R1, R2, R5; build
   D; bot-vs-bot headless; `duel_vs_bot.mp4` in the courtyard; the 3 critics (rules, feel, HUD).
9. **In parallel, the look work** (Part 4 §4.6): finish `spell_look_wired.mp4`; the wire check (verifier + in-play look
   critic); then the **walls** upgrade group first (`vfx/spell-look-walls`, 3 critic rounds), then blades, boltburst, nova
   and beam; then the rune sigils critics (4 §3.5).
10. **The next integration run, then the queues.** Cut `integration/2026-12-2x-a` from the new `main` and merge everything
    in the complete list of Part 3A.7 step 4 (that list is the single source; do not merge from memory); add the drawn-cast sever and rune beats to `tests/integration_court.gd` (closes issue 5). Then
    spell physics critics (5D.7), the title/maker cuffs (6C.5), the bestiary bosses (6B.8), the backlog (7.1.3 order).
    After every finished step, send Guy the video and stills with 1-3 Hebrew lines, and refresh these files (Part 10).

## 0.5 Rules you must never break

The full checklist is `01_orientation.md` §3; CLAUDE.md on main is the original.

1. **`docs/DESIGN.md` is the source of truth.** Change a number in `data/tuning.json` (`{value, doc, impl?}`) and the doc
   together. No magic numbers in code. A missing tuning key is an error.
2. **Never push to `main`** except (a) a promotion of a finished, critic-passed branch that is green on integration, and
   (b) a CLAUDE.md rule Guy dictated. Never force-push a shared branch. Never resolve a merge by dropping one side.
3. **Never lower `tests/GATE.min` to hide a loss.** Never weaken or delete a test to make it pass. A test change states its
   reason in the commit message. GATE.min is the measured UNIQUE ok count of the full gate on that tree; never a sum of
   chunks or of branches. (Correcting a summed value down to the unique count, with the repeats named in the message, is
   not hiding a loss.)
4. **Contracts in `scripts/contracts/` change only through the lead** (now you), with Guy's OK for anything networked, in a
   separate `CONTRACT:` commit, new fields defaulted so old behaviour is unchanged.
5. **Bots and tests cast by drawing strokes through the recognizer**, never by building a SpellSpec, except in grammar unit
   tests. Everything is deterministic: seeded RNG; compare numbers and names.
6. **Bodies are never hollow.** Every cut, burn or shatter opens onto flesh, bone and organs. Every part, including the
   head, can be severed from any angle; severing takes two stages; one spell severs at most one part; traps never sever.
   The body can be cut in two. Every hit takes voxels at the impact point and knocks the victim back. Spell matter is
   solid and never passes through a body. Every spell is physical. Clothes break, but a cloth tear never reads as a
   wound. Everything in the maps breaks.
7. **Effects:** never a flat ring, blob, box or puff; rich layered matter, voxel-stepped. Air and telekinesis never look
   or act alike. The Ward is always neutral warm white `#f3ead2`. No hitstop in networked duels. Every effect, film and
   screen gets an **independent critic** who did not build it, judging rendered frames against
   `docs/style/effects_bar.md` and `docs/style/spell_vfx_bible.md`.
8. **Language:** no Hebrew in the game; every player string through i18n in all 16 languages (`test_loc` green); German
   must fit; no Harry Potter names or symbols; creatures are original (no mythology, no Wrecksmith beast in a new skin).
9. **Sound:** no AI or TTS human voices; ElevenLabs only on a paid plan and never for voices; nothing chip- or beep-like;
   Guy picks SFX by ear (A/B), measurements alone cannot pass a sound.
10. **Guy alone decides** core design changes, the name, price and Steam publishing, paid assets and licences, and
    anything that leaves the project. Ask him with 2-3 options, the recommended one marked "(מומלץ)", and continue with
    the recommended default meanwhile.
11. **Machine discipline on small machines:** one Godot process at a time; ≤ 8 suites per `tools/gate.sh <list>` call;
    never kill a process you did not start; never commit `override.cfg`, `.godot/`, `.avi`, `hitches.txt` or stray probe
    `.uid`/`.import` files; do commit the `.uid` and `.import` files of the scripts and assets you add.
12. **Never put secrets or the owner's e-mail in any file or commit.** No AI model names inside committed files, and no
    commit signed as another assistant: Claude's commits ended with a `Co-Authored-By: <Claude model>` line and a
    `Claude-Session:` link; yours must not (use your own attribution line only if Guy wants one; `01_orientation.md`
    6.1). The archived prompts (`P_stage_prompts.md`, `chore/workflow-scripts`) have the model name redacted to
    `<model>`; drop their trailer lines when you use them.

## 0.6 Verification table: the machine-only work (the lead's checklist saves it before the handover)

Run `git fetch origin && git ls-remote origin` (or `sh tools/handover_status.sh`, whose last table checks these rows) and check each row. "WIP" = a commit titled "WIP saved at handover: <what>".
The column "On origin at 16:24" is the state measured BEFORE the lead's checklist ran; the lead's A.4 replaces each
`<WIP hash>` with the real hash. A row still "absent" in your own `git ls-remote origin` means the work was not saved.

| Branch on origin | Must show | On origin at 16:24 | What it holds | If missing |
|---|---|---|---|---|
| `docs/handover` | `2ee833a` or newer | `564228f` | these files and `tools/handover_status.sh` | (you are reading it) |
| `sound/first-pass` | `a646889` (or a WIP `<WIP hash>` on it) | **absent** | sound system: 64 events, SoundBank, SoundDirector, tests | lost; tell Guy (7.8) |
| `sound/voices` | `a76e943` (or a WIP `<WIP hash>` on it) | **absent** | wordless wizard voices from CC0 recordings | lost; tell Guy (7.8.2) |
| `vfx/form-raise` | WIP `<WIP hash>` on `8297526` | **absent** | Raise form (Rising + reversed Pit) + lab; the WIP adds 2 changed files (`data/vfx_raise.json`, `tests/vfx_raise.gd`) | rebuild (7.2); tuning diff in D.4 |
| `vfx/form-new` | WIP `<WIP hash>` on `b636940` | **absent** | Mark/Tether/Orbit VFX, 25 files, never critiqued | rebuild from 7.3 |
| `vfx/rune-sigils` | contains `492389c` | `270fc9e` (**without** `492389c`) | the lean film stage | apply D.5 |
| `game/duel-core-C` | WIP `<WIP hash>` on `3b4c8c3` | **absent** | package C: DuelMatch, HUD, replay, round tests (36 files) | rebuild (3B.4 Package C) |
| `game/duel-core-A` | `b4646aa` | `b4646aa` (pushed 16:11) | `tests/duel_a_clip.gd` + `.uid` | - |
| `ui/title-and-maker` | WIP `<WIP hash>` on `5f23d40` | `5f23d40` (no WIP) | look_maker fixed_seeds, test_loc, title_shots | `D_uncommitted_diffs.md` D.1 |
| `beasts/chapter1` | WIP `<WIP hash>` on `1845061` | `1845061` (no WIP) | `tests/creature_shots.gd` | D.2 |
| `body/sever-anything` | `45d8df4` | `45d8df4` (pushed 16:14) | `Fx.ground_only`, courtyard, 2 `.uid` | - |
| `beasts/bestiary-small_a` | WIP `<WIP hash>` on `6ad8f27` | `6ad8f27` (no WIP) | `tests/bestiary_small_a_shots.gd` | D.3 |
| `chore/workflow-scripts` | any head (`<WIP hash>`) | **absent** | `tools/workflows/*.js`: the 48 workflow scripts + `forms_wf.js`, `forms_wfA.js` (model name redacted) | `P_stage_prompts.md` holds the prompts you need |

A WIP commit was never reviewed: read its diff before building on it. A head that moved beyond these: read the messages
and apply the concurrency rule (0.4).

## 0.7 The status script

`tools/handover_status.sh` (branch `docs/handover`; full text in `10_refreshing.md` 10.3) is POSIX sh and read-only: it
runs `git fetch` and git queries. For every branch on origin it prints the head hash, date and subject; behind/ahead of
`origin/main`; `tests/GATE.min`; and whether the head is contained in the newest `integration/*` branch. Its last table checks the
machine-only rows of 0.6 (ABSENT / MISSING <commit> / ok, with the WIP hash if there is one).

```sh
sh tools/handover_status.sh [path-to-clone]      # NOFETCH=1 to skip the fetch
```
