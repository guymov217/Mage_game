<!-- Ordan handover, part 10. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 10. Refreshing this handover

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

This document is only useful while it matches the repo. Whoever works (ChatGPT now, Claude when Guy returns) keeps it current.

## 10.1 When to refresh
- After every finished stage: a build, a critic round, a fix round or a render sent to Guy.
- After every promotion to main and every new integration branch.
- Before you stop for the day, and before handing back to Claude or another assistant.

## 10.2 How to refresh

**Current policy from Guy, 20 Dec.** Apply steps 1–3 and keep the dated decisions log in Part 1. Write updates on the new continuation documentation branch `docs/handover-gpt`. Preserve the source handover and main as read-only. Plan later work on new branches. Record exact tested revisions in [PROGRESS.md](PROGRESS.md), distinguishing a gate floor from a completed run and local heads from published refs. Treat the original write instructions in steps 4 and 5 as archived.

### Original refresh instructions
1. Run `sh tools/handover_status.sh` and paste its table over Part 2.1 (`02_branches.md`). Keep the "state" column, and update it by hand from the commit messages.
2. Update `00_START.md`: 0.2 (the state), 0.3 (add a changelog row), 0.4 (the next actions) and 0.6 (the verification table). Then correct the same values IN PLACE in the parts (search the old hash or number across `docs/handover/*.md`); never leave a stale value behind an override.
3. In the workstream chapter, update the **chapter card**:
   - move items from IN PROGRESS to DONE, with the commit hash;
   - strike REMAINING steps that are done;
   - paste new critic findings **verbatim** under OPEN DEFECTS, with the round and date;
   - add new deliverables.
4. Record every decision Guy makes in Part 1 §2 (date, his words translated, where it now lives). If it is a standing order, also add it to CLAUDE.md on main (`CLAUDE.md: <rule> (Guy): ...`) and merge main into the active branches.
5. Commit on `docs/handover` as `Handover: <what changed>` and push (never force-push). When main receives promotions, merge main into `docs/handover`. Guy may also want the document on main itself; that is a CLAUDE.md-style lead commit, so ask him.
6. Never write secrets, tokens or the owner's e-mail here. Never paste whole journals. Summarise, keeping every number, path, hash and test name.

## 10.3 `tools/handover_status.sh` (full text, also on branch `docs/handover`)

```sh
#!/bin/sh
# handover_status.sh - read-only status of every branch on origin (see docs/handover/00_START.md, section 0.7).
#
# Usage:  sh tools/handover_status.sh [path-to-a-clone]      (default: the current directory)
#         NOFETCH=1 sh tools/handover_status.sh                (skip "git fetch", use the refs you already have)
#
# For every remote branch it prints: head hash, head date (UTC), behind/ahead of origin/main, tests/GATE.min on that
# branch, whether the branch head is contained in the newest integration/* branch ("in-integ": yes, or the number of
# commits missing), and the head subject. Then it prints the newest integration branch.
# It only reads: it runs "git fetch" (which updates remote-tracking refs) and read-only git queries. It never checks
# out, merges, commits or pushes, and never runs Godot.

TZ=UTC; export TZ
repo=${1:-.}
cd "$repo" || { echo "handover_status: cannot cd to $repo" >&2; exit 1; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "handover_status: $repo is not a git clone" >&2; exit 1; }

if [ -z "$NOFETCH" ]; then
	git fetch -q --prune origin || echo "handover_status: WARNING git fetch failed; showing the refs you already have" >&2
fi

main=origin/main
git rev-parse -q --verify "$main" >/dev/null || { echo "handover_status: no $main" >&2; exit 1; }

# Newest integration branch: the dated names sort, so the last one by name is the newest.
integ=$(git for-each-ref --format='%(refname:short)' 'refs/remotes/origin/integration/*' | sort | tail -n 1)

echo "repo:   $(git config --get remote.origin.url)"
echo "main:   $(git log -1 --format='%h %cd %s' --date=format-local:'%Y-%m-%d %H:%M' "$main" | cut -c1-110)"
if [ -n "$integ" ]; then
	echo "newest integration branch: ${integ#origin/}  ($(git log -1 --format='%h %cd' --date=format-local:'%Y-%m-%d %H:%M' "$integ"))"
else
	echo "newest integration branch: (none)"
fi
echo
printf '%-30s %-8s %-16s %-11s %-8s %-8s %s\n' "branch" "head" "date (UTC)" "behind/ahd" "GATE.min" "in-integ" "subject"
printf '%-30s %-8s %-16s %-11s %-8s %-8s %s\n' "------" "----" "----------" "----------" "--------" "--------" "-------"

git for-each-ref --sort=-committerdate --format='%(refname:short)' refs/remotes/origin |
while read -r ref; do
	case "$ref" in
		origin/HEAD|origin) continue ;;
	esac
	name=${ref#origin/}
	head=$(git log -1 --format='%h' "$ref")
	date=$(git log -1 --format='%cd' --date=format-local:'%Y-%m-%d %H:%M' "$ref")
	subj=$(git log -1 --format='%s' "$ref" | cut -c1-90)
	counts=$(git rev-list --left-right --count "$main...$ref" 2>/dev/null | tr '\t' '/')
	gmin=$(git show "$ref:tests/GATE.min" 2>/dev/null | tr -d ' \r\n')
	[ -n "$gmin" ] || gmin="-"
	if [ -z "$integ" ]; then
		inint="-"
	elif [ "$ref" = "$integ" ]; then
		inint="(self)"
	else
		missing=$(git rev-list --count "$integ..$ref" 2>/dev/null)
		if [ "$missing" = "0" ]; then inint="yes"; else inint="no:$missing"; fi
	fi
	printf '%-30s %-8s %-16s %-11s %-8s %-8s %s\n' "$name" "$head" "$date" "$counts" "$gmin" "$inint" "$subj"
done

echo
echo "behind/ahd = commits on main not in the branch / commits on the branch not in main."
echo "in-integ   = yes if the branch head is an ancestor of ${integ#origin/}; no:N = N commits of the branch are missing there."
echo "GATE.min   = tests/GATE.min on that branch (each branch measures its own tree; never add these numbers up)."

# The machine-only work of 00_START.md section 0.6: is each branch on origin, does it contain the required commit, and
# which "WIP saved at handover" commit (if any) sits on top of it.
echo
echo "machine-only work (00_START.md 0.6):"
printf '%-26s %-8s %s\n' "branch" "needs" "result"
for row in "sound/first-pass a646889" "sound/voices a76e943" "vfx/form-raise 8297526" "vfx/form-new b636940" \
	"vfx/rune-sigils 492389c" "game/duel-core-C 3b4c8c3" "game/duel-core-A b4646aa" "ui/title-and-maker 5f23d40" \
	"beasts/chapter1 1845061" "body/sever-anything 45d8df4" "beasts/bestiary-small_a 6ad8f27" "chore/workflow-scripts -"; do
	set -- $row
	b=$1; need=$2; ref=origin/$b
	if ! git rev-parse -q --verify "$ref" >/dev/null; then
		res="ABSENT on origin"
	elif [ "$need" = "-" ]; then
		res="present ($(git log -1 --format=%h "$ref"))"
	elif ! git cat-file -e "$need^{commit}" 2>/dev/null; then
		res="present ($(git log -1 --format=%h "$ref")), but $need is not in this clone: MISSING"
	elif git merge-base --is-ancestor "$need" "$ref"; then
		wip=$(git log --format=%h --grep='^WIP saved at handover' "$need..$ref" | head -n 1)
		res="ok, contains $need${wip:+; WIP $wip}"
	else
		res="present ($(git log -1 --format=%h "$ref")), MISSING $need"
	fi
	printf '%-26s %-8s %s\n' "$b" "$need" "$res"
done
echo "Rows that need a WIP (form-raise, form-new, duel-core-C, title-and-maker, chapter1, bestiary-small_a) are complete"
echo "only with a 'WIP' hash shown; sound/first-pass and sound/voices are complete with or without one."
```

## 10.4 Provenance of this version
- Drafts: Part 1 (orientation), Part 2 (branches), Part 3 (integration, duel), Part 4 (looks, runes), Part 5 (physics, body), Part 6 (beasts, title) and Part 7 (backlog). All were written read-only on Claude's machine between 15:30 and 15:57 UTC, 20 Dec 2026, from the clones, the branches on origin, the workflow scripts and journals, the lead's notes (`lead_followups.md`) and the final runes findings (`runes_r3_findings.md`). Nothing was re-run for them: Godot and the gate were not run, because the machine was short of memory.
- Assembled at 16:00 UTC. The heads, GATE.min values, containment, `tests/runner.gd` matching and the duel journal were re-checked against the repo.
- Fix round 1 of the handover (16:15-16:45 UTC): split into `docs/handover/*.md`; the 16:00 corrections applied in place; GATE.min counting made canonical (unique count; integration 754); the duel priority reconciled; the render decision for integration recheck r1; machine-only work moved into the lead's pre-handover checklist with a verification table; stage prompts (Appendix P) and small uncommitted diffs (Appendix D) pasted; environment setup added (`00_START.md` §0.4.0); facts refreshed with `tools/handover_status.sh` at 16:13 UTC.
- Fix round 2 of the handover (16:24 UTC): origin re-checked (the lead's checklist A.1-A.4 not yet run; a column "On origin at 16:24" added to `00_START.md` §0.6 and 7.0, `<WIP hash>` placeholders for A.4); scheduled task id `trig_0193dA2mpEsszjD2Smn17yzr` named; `export GODOT="$G"` added (0.4.0, 01 §5, 05 §0); the gate chunk loop made re-runnable (`mktemp -d`, `c_??`); 3A.7 step 4 made the complete merge list; model name and session link redacted in Appendix P (and in A.3's copy); D.4 (form-raise) and D.5 (rune-sigils `492389c`) pasted; D.1-D.3 re-checked byte-for-byte.
- Final save on 20 Dec at 16:35 UTC (`e2c6e20`). The lead reported all workflows stopped and the scheduled check disabled in FINAL_STATE. Work in progress is saved on origin.
- Rechecked all 48 fetched heads against FINAL_STATE with the status script's Git queries (dates, ancestry, behind/ahead, gate files and integration distances). Corrected the branch table, chapter cards and recovery steps. The earlier clone-only diffs are preserved for reference. No game tests are claimed by this documentation refresh.

- Continuation on 20 Dec, documented on `docs/handover-gpt`. Added the new-branch restriction, the local six-hour check, the rechecked integration, the playable duel and the separate combined candidate. Earlier counts and findings retain their original revision labels.
