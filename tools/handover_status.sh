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
