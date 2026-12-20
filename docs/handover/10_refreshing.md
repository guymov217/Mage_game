<!-- Ordan handover, part 10. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 10. Refreshing this handover

This document is only useful while it matches the repo. Whoever works (ChatGPT now, Claude when Guy returns) keeps it current.

## 10.1 When to refresh
- After every finished stage: a build, a critic round, a fix round or a render sent to Guy.
- After every promotion to main and every new integration branch.
- Before you stop for the day, and before handing back to Claude or another assistant.

## 10.2 How to refresh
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
```

## 10.4 Provenance of this version
- Drafts: Part 1 (orientation), Part 2 (branches), Part 3 (integration, duel), Part 4 (looks, runes), Part 5 (physics, body), Part 6 (beasts, title) and Part 7 (backlog). All were written read-only on Claude's machine between 15:30 and 15:57 UTC, 20 Dec 2026, from the clones, the branches on origin, the workflow scripts and journals, the lead's notes (`lead_followups.md`) and the final runes findings (`runes_r3_findings.md`). Nothing was re-run for them: Godot and the gate were not run, because the machine was short of memory.
- Assembled at 16:00 UTC. The heads, GATE.min values, containment, `tests/runner.gd` matching and the duel journal were re-checked against the repo.
- Fix round 1 of the handover (16:15-16:45 UTC): split into `docs/handover/*.md`; the 16:00 corrections applied in place; GATE.min counting made canonical (unique count; integration 754); the duel priority reconciled; the render decision for integration recheck r1; machine-only work moved into the lead's pre-handover checklist with a verification table; stage prompts (Appendix P) and small uncommitted diffs (Appendix D) pasted; environment setup added (`00_START.md` §0.4.0); facts refreshed with `tools/handover_status.sh` at 16:13 UTC.
- The workflows listed as running in `00_START.md` §0.2 were still running at that time. Their later pushes are not in this handover. Run the status script first.
