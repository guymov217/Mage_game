# Appendix A. The lead's pre-handover checklist (Claude runs this on its own machine BEFORE Guy hands over)

ChatGPT: you cannot run this (the paths are on Claude's machine). It is here so you know what was done; check the result
with the table in `00_START.md` §0.6.

Claude (the lead): run it when usage nears the limit, in this order, one step at a time. Never `git add -A`: add the named
files only. Never commit `hitches.txt`, `tools/dev2_*.gd.uid` or `screens/*.png.import` junk. Every commit ends with the
two trailer lines (these are Claude's own commits, so its own attribution is correct here). State at 16:24 UTC, 20 Dec
2026: **none of A.1-A.4 has been run yet** (origin re-checked with `git ls-remote origin`).

Status line (the lead updates it as each step finishes): A.1 not run · A.2 not run · A.3 not run · A.4 not run.

## A.1 Stop the concurrency sources

1. Delete the scheduled task **`trig_0193dA2mpEsszjD2Smn17yzr`** ("Integration check every 6 hours", `run_once_at`
   2026-12-20T18:41Z, bound to this session; it promotes critic-passed branches to main, runs a fresh integration on a new
   dated branch, resumes stopped workflows and starts the queued ones). Still enabled at 16:24 UTC. Delete it with the
   scheduled-task delete tool (`delete_trigger`, id above), then list the scheduled tasks and check none is left. Write
   the deletion time into `00_START.md` §0.2 item 11 ("scheduled task deleted at <time>").
2. For each running workflow (integration `wf_a1910444-d29`, title `wf_a18322d3-081`, solid `wf_c5c9e6b9-e93`, creatures
   `wf_7f5a3b7f-861`, spell physics `wf_c3e5db93-792`, gore `wf_6d699947-104`, rune sigils `wf_71fbf798-26d`, runes
   `wf_63eea826-4ad`, duel `wf_ea645fbc-030`, spell look `wf_25221d15-0fd`, bestiary `wf_3619b2be-2a9`): either let the
   current stage finish and push, or stop it. Do not start the queued knockback, voxel-loss or forms A workflows.
3. Record in `00_START.md` §0.2 item 11 which of these happened (per workflow: "finished stage X and pushed <hash>" or
   "stopped at stage X").

## A.2 Save every machine-only change (WIP commits, then push)

```sh
W=/home/user/work
# rune sigils: one commit ahead
git -C $W/runelook push origin vfx/rune-sigils                              # must carry 492389c
# title: 3 files
git -C $W/title add scripts/ordan/look/look_maker.gd tests/data/test_loc.gd tests/title_shots.gd
git -C $W/title commit -m "WIP saved at handover: title probe changes (look_maker fixed_seeds, test_loc, title_shots)"
git -C $W/title push origin ui/title-and-maker
# creatures: 1 file
git -C $W/creatures add tests/creature_shots.gd
git -C $W/creatures commit -m "WIP saved at handover: creature_shots tour windows"
git -C $W/creatures push origin beasts/chapter1
# bestiary small_a: 1 file (worktree of the bestiary workflow)
D=$W/duel/.claude/worktrees
git -C $D/wf_3619b2be-2a9-18 add tests/bestiary_small_a_shots.gd
git -C $D/wf_3619b2be-2a9-18 commit -m "WIP saved at handover: small_a shots probe"
git -C $D/wf_3619b2be-2a9-18 push origin beasts/bestiary-small_a
# duel package C: 36 files on a branch with no upstream (base 3b4c8c3)
git -C $D/wf_ea645fbc-030-6 add data/tuning.json i18n tests/GATE.txt scripts/duel scripts/main.gd \
    scripts/ordan/courtyard.gd scripts/ordan/ordan_hud.gd scripts/ordan/round_rules.gd scripts/ordan/spell_label.gd \
    tests/duel_c_kit.gd tests/duel_c_kit.gd.uid tests/test_duel_round.gd tests/test_duel_round.gd.uid \
    tests/test_duel_match.gd tests/test_duel_match.gd.uid tests/test_duel_hud.gd tests/test_duel_hud.gd.uid
git -C $D/wf_ea645fbc-030-6 status --short                                  # check nothing else is staged
git -C $D/wf_ea645fbc-030-6 commit -m "WIP saved at handover: duel package C (DuelMatch, HUD, replay, round tests), unreviewed"
git -C $D/wf_ea645fbc-030-6 push -u origin game/duel-core-C
# form-raise: 2 real files on top of 8297526, branch never pushed (the other 4 dirty paths are junk: hitches.txt, tools/dev2_*.gd.uid)
git -C $W/vfxf_raise add data/vfx_raise.json tests/vfx_raise.gd
git -C $W/vfxf_raise commit -m "WIP saved at handover: form-raise tuning"
git -C $W/vfxf_raise push -u origin vfx/form-raise
# form-new: Mark/Tether/Orbit VFX on base b636940, never committed
git -C $W/vfxf_newforms add data/vfx_new_forms.json docs/style/spell_vfx_bible.md scripts/ordan/vfx/mark_fx.gd \
    scripts/ordan/vfx/mark_fx.gd.uid scripts/ordan/vfx/nf_data.gd scripts/ordan/vfx/nf_data.gd.uid \
    scripts/ordan/vfx/orbit_fx.gd scripts/ordan/vfx/orbit_fx.gd.uid scripts/ordan/vfx/spell_fx.gd \
    scripts/ordan/vfx/tether_fx.gd scripts/ordan/vfx/tether_fx.gd.uid tests/data/test_vfx_new_forms.gd \
    tests/data/test_vfx_new_forms.gd.uid tests/vfx_new_forms.gd tests/vfx_new_forms.gd.uid tools/vfx_new_forms_edit.py
git -C $W/vfxf_newforms commit -m "WIP saved at handover: form-new Mark/Tether/Orbit fx, uncritiqued"
git -C $W/vfxf_newforms push -u origin vfx/form-new
# sound system and voices: whole branches, never pushed (their dirty files are junk only)
git -C $W/sound push -u origin sound/first-pass                             # a646889
git -C $W/voices push -u origin sound/voices                                # a76e943
```

If a running agent is still writing in a clone, wait for its stage to end or stop it first (A.1); do not commit under it.
Re-run `git status --short` in each clone right before the commit: the file lists above are from 16:18 UTC.

## A.3 Commit the workflow scripts (so the prompts survive)

```sh
S=/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts
git -C /home/user/mage_game fetch -q origin
git -C /home/user/mage_game worktree add -b chore/workflow-scripts /tmp/wfs origin/main
mkdir -p /tmp/wfs/tools/workflows
cp $S/*.js /tmp/claude-0/s/000975821764/scratchpad/forms_wf.js /tmp/claude-0/s/000975821764/scratchpad/forms_wfA.js /tmp/wfs/tools/workflows/
# no AI model names or session links in committed files (00_START 0.5 rule 12): redact the trailer lines inside the prompts
sed -i 's/Claude Opus [0-9.]*/<model>/g; s#https://claude\.ai/code/session_[A-Za-z0-9]*#<session link>#g' /tmp/wfs/tools/workflows/*.js
grep -nE 'Opus|Sonnet|Haiku|claude\.ai/code/session_' /tmp/wfs/tools/workflows/*.js                  # must print nothing
# secret and e-mail check: the only address allowed is the commit-trailer noreply
grep -ohE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}' /tmp/wfs/tools/workflows/*.js | sort -u
grep -nE 'sk-[A-Za-z0-9]{8}|ghp_|xi-api-key: *[A-Za-z0-9]' /tmp/wfs/tools/workflows/*.js       # must print nothing
git -C /tmp/wfs add tools/workflows
git -C /tmp/wfs commit -m "Workflow scripts from Claude's machine (briefs and acceptance criteria for every workstream; not run by the game)"
git -C /tmp/wfs push -u origin chore/workflow-scripts
git -C /home/user/mage_game worktree remove /tmp/wfs
```

Checked at 16:20 UTC: the 48 scripts and the two forms scripts contain no address but `noreply@anthropic.com` and no key
(the music script names the `xi-api-key` header the proxy fills, never a value).

## A.4 Refresh and push the handover

1. `sh tools/handover_status.sh` in `/home/user/work/handover`; then update, with the real hashes from `git ls-remote
   origin`:
   - `00_START.md` header: the "Lead's pre-handover checklist" line → "run at <time>; saved: <branch @ hash, ...>;
     scheduled task deleted at <time>";
   - §0.2 items 6, 10 and 11 from "not yet saved / still enabled" to fact ("saved: `game/duel-core-C` @ `<hash>`", ...);
   - §0.3 (a changelog row); §0.6 and `07_backlog.md` 7.0: replace every `<WIP hash>` with the real hash and the
     "On origin at 16:24" column with "saved <time>";
   - `02_branches.md` 2.1 and `03_integration_and_duel.md` 3A.7 step 4 (the C row); correct moved values in place.
2. `git -C /home/user/work/handover add docs tools && git commit -m "Handover: <what changed>" && git push origin docs/handover`.
3. `git ls-remote origin` must list every branch of §0.6 at (or after) the hash in its "Must show" column, and
   `grep -n '<WIP hash>' docs/handover/00_START.md docs/handover/07_backlog.md` must print nothing. Then update the status line at the top of this file.
