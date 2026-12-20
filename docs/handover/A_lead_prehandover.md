# Appendix A. The lead's pre-handover checklist (Claude runs this on its own machine BEFORE Guy hands over)

**Historical checklist, completed.** FINAL_STATE records the final save and disabled schedule. The verified heads are in Part 0 §0.6. The instructions and partial status below describe the original machine before the save. Do not rerun them.

Claude (the lead): run it in this order, one step at a time. Never `git add -A`: add the named files only. Never commit
`hitches.txt`, `tools/dev2_*.gd.uid` or `screens/*.png.import` junk. Every commit ends with the two trailer lines (these
are Claude's own commits, so its own attribution is correct here). A.1 and the rest of A.2 are for the moment of the
handover (when Guy's usage runs out), not before: while Guy still has usage, the workflows keep running.

Historical status at 16:33 UTC, 20 Dec 2026, before the final save at 16:35 UTC.
**A.1 not run (handover time only; correctly not run yet) · A.2 partly done (16:30-16:32 UTC: sound/first-pass `a646889`,
sound/voices `a76e943`, sound/sfx-voxel `544e809`, vfx/form-raise WIP `4e45615`, vfx/form-new WIP `197beab`,
backup/env-courtyard-wip `13b9eae`, backup/maps-library-wip `0a3bd20`; vfx/rune-sigils `492389c` pushed by its own agent,
head `b75c1cd`); still to do at handover time: title, creatures, bestiary small_a, duel package C · A.3 done
(`chore/workflow-scripts` @ `887381d`) · A.4 pending (this refresh records A.2/A.3; run it again after A.1 and the rest of A.2).**

Why three sound branches were missing before: the clones `/home/user/work/sound`, `/home/user/work/voices` (origin =
the local mirror `/home/user/mage_game`) and `/home/user/work/sfxvox` (origin = `/home/user/work/sfx`) did not point at
GitHub, so their earlier "pushes" never reached it. They were pushed to the GitHub URL at 16:30. Always push to
`https://github.com/guymov217/Mage_game.git` and check with `git ls-remote` on that URL, never on a local mirror.

## A.1 Stop the concurrency sources (FIRST step at handover time; not run yet, on purpose)

1. Delete the scheduled task **`trig_0193dA2mpEsszjD2Smn17yzr`** ("Integration check every 6 hours", `run_once_at`
   2026-12-20T18:41Z, bound to this session; it promotes critic-passed branches to main, runs a fresh integration on a new
   dated branch, resumes stopped workflows and starts the queued ones). Still enabled at 16:33 UTC (deliberately: Guy
   still has usage). Delete it with the
   scheduled-task delete tool (`delete_trigger`, id above), then list the scheduled tasks and check none is left. Write
   the deletion time into `00_START.md` §0.2 item 11 ("scheduled task deleted at <time>").
2. For each running workflow (integration `wf_a1910444-d29`, title `wf_a18322d3-081`, solid `wf_c5c9e6b9-e93`, creatures
   `wf_7f5a3b7f-861`, spell physics `wf_c3e5db93-792`, gore `wf_6d699947-104`, rune sigils `wf_71fbf798-26d`, runes
   `wf_63eea826-4ad`, duel `wf_ea645fbc-030`, spell look `wf_25221d15-0fd`, bestiary `wf_3619b2be-2a9`): either let the
   current stage finish and push, or stop it. Do not start the queued knockback, voxel-loss or forms A workflows.
3. Record in `00_START.md` §0.2 item 11 which of these happened (per workflow: "finished stage X and pushed <hash>" or
   "stopped at stage X").

## A.2 Save every machine-only change (WIP commits, then push)

### A.2 done (16:30-16:32 UTC, 20 Dec; on GitHub, checked with `git ls-remote` on the GitHub URL)

| Branch on GitHub | Hash | What |
|---|---|---|
| `sound/first-pass` | `a646889` | sound system first pass, whole branch (first time on GitHub) |
| `sound/voices` | `a76e943` | wordless wizard voices, whole branch (first time on GitHub) |
| `sound/sfx-voxel` | `544e809` | the rejected voxel SFX restyle, archive only (first time on GitHub; never merge it) |
| `vfx/form-raise` | WIP `4e45615` on `8297526` | "WIP saved: form-raise tuning" (`data/vfx_raise.json`, `tests/vfx_raise.gd`) |
| `vfx/form-new` | WIP `197beab` on `b636940` | "WIP saved: form-new Mark/Tether/Orbit fx, not yet critiqued" (15 files) |
| `backup/env-courtyard-wip` | WIP `13b9eae` on `8b5fcc3` | the 9 uncommitted courtyard files of the idle `env/courtyard` clone (tuning keys, courtyard.gd, 3 art `.glb`, gen_ordan_art.py, GATE.txt/GATE.min, a test). Probably superseded by `maps/alive`: diff it against `maps/alive` before using any of it |
| `backup/maps-library-wip` | WIP `0a3bd20` on `5a6b9c7` | `tests/env_library_probe.gd` (3 lines) of the idle `maps/library` clone |
| `vfx/rune-sigils` | `b75c1cd` (contains `492389c`) | pushed by its own running agent at about 16:30 (the lean film stage + the film) |

Already contained in `origin/beasts/bestiary`, no push needed (local-only branch names whose heads are on GitHub
inside other branches): `look/conducting-arm`, `casting/grammar`, `maps/library` (base `5a6b9c7`), `phase3/foundations`,
`phase1/body-and-world`, `casting/recognizer`, `casting/recognizer-v2`, `sound/sfx`, `env/courtyard` (base `8b5fcc3`).

### A.2 still to do (at handover time, after A.1: a running agent is writing in each of these)

Not saved yet on purpose: committing under a running agent would race it. Re-run `git status --short` in each clone right
before the commit (the file lists below are from 16:18 UTC and were unchanged at 16:33).

```sh
W=/home/user/work
GH=https://github.com/guymov217/Mage_game.git
# title: 3 files
git -C $W/title add scripts/ordan/look/look_maker.gd tests/data/test_loc.gd tests/title_shots.gd
git -C $W/title commit -m "WIP saved at handover: title probe changes (look_maker fixed_seeds, test_loc, title_shots)"
git -C $W/title push $GH ui/title-and-maker
# creatures: 1 file
git -C $W/creatures add tests/creature_shots.gd
git -C $W/creatures commit -m "WIP saved at handover: creature_shots tour windows"
git -C $W/creatures push $GH beasts/chapter1
# bestiary small_a: 1 file (worktree of the bestiary workflow)
D=$W/duel/.claude/worktrees
git -C $D/wf_3619b2be-2a9-18 add tests/bestiary_small_a_shots.gd
git -C $D/wf_3619b2be-2a9-18 commit -m "WIP saved at handover: small_a shots probe"
git -C $D/wf_3619b2be-2a9-18 push $GH beasts/bestiary-small_a
# duel package C: 36 files on a branch with no upstream (base 3b4c8c3)
git -C $D/wf_ea645fbc-030-6 add data/tuning.json i18n tests/GATE.txt scripts/duel scripts/main.gd \
    scripts/ordan/courtyard.gd scripts/ordan/ordan_hud.gd scripts/ordan/round_rules.gd scripts/ordan/spell_label.gd \
    tests/duel_c_kit.gd tests/duel_c_kit.gd.uid tests/test_duel_round.gd tests/test_duel_round.gd.uid \
    tests/test_duel_match.gd tests/test_duel_match.gd.uid tests/test_duel_hud.gd tests/test_duel_hud.gd.uid
git -C $D/wf_ea645fbc-030-6 status --short                                  # check nothing else is staged
git -C $D/wf_ea645fbc-030-6 commit -m "WIP saved at handover: duel package C (DuelMatch, HUD, replay, round tests), unreviewed"
git -C $D/wf_ea645fbc-030-6 push $GH game/duel-core-C
git ls-remote $GH | grep -E 'title-and-maker|chapter1|small_a|duel-core-C'      # each must show the new WIP hash
```

If an agent finishes its stage and commits these files itself, skip that row (its push is the save). Check every clone
that pushes with `git remote get-url origin`: it must be the GitHub URL, not `/home/user/mage_game` or another clone.

## A.3 Commit the workflow scripts (so the prompts survive): DONE

Done at 16:31 UTC: `chore/workflow-scripts` @ `887381d` (on `main` `9814e7a`) holds all 50 scripts under
`tools/workflows/` (the 48 workflow scripts + `forms_wf.js`, `forms_wfA.js`). Model names and session links are redacted
to `<model>` / `<session link>`; the only address in them is the commit-trailer `noreply@anthropic.com`; no key (the music
script names the `xi-api-key` header the proxy fills, never a value). Check:
`git grep -nE 'Opus|Sonnet|Haiku|claude\.ai/code/session_' origin/chore/workflow-scripts -- tools/workflows` prints nothing.

## A.4 Refresh and push the handover

1. `sh tools/handover_status.sh` in `/home/user/work/handover`; then update, with the real hashes from `git ls-remote
   https://github.com/guymov217/Mage_game.git` (16:33: done for A.2's first part and A.3; still to do for A.1 and the
   rest of A.2):
   - `00_START.md` header: the "Lead's pre-handover checklist" line → "run at <time>; saved: <branch @ hash, ...>;
     scheduled task deleted at <time>";
   - §0.2 items 6, 10 and 11 from "not yet saved / still enabled" to fact ("saved: `game/duel-core-C` @ `<hash>`", ...);
   - §0.3 (a changelog row); §0.6 and `07_backlog.md` 7.0: replace every remaining `<WIP hash>` (title, creatures,
     small_a, duel C) with the real hash and its "On GitHub at 16:33" cell with "saved <time>";
   - `02_branches.md` 2.1 and `03_integration_and_duel.md` 3A.7 step 4 (the C row); correct moved values in place.
2. `git -C /home/user/work/handover add docs tools && git commit -m "Handover: <what changed>" && git push origin docs/handover`.
3. `git ls-remote https://github.com/guymov217/Mage_game.git` must list every branch of §0.6 at (or after) the hash in its "Must show" column, and
   `grep -n '<WIP hash>' docs/handover/00_START.md docs/handover/07_backlog.md` must print nothing. Then update the status line at the top of this file.
