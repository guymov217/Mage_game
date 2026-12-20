#!/bin/sh
# The physics gate: runs the suites named in tests/GATE.txt (or the comma list given as $1) through tests/runner.gd,
# with one worker thread and --fixed-fps 120 (deterministic). FAILS when Godot exits non-zero, when any test FAILs,
# when a listed suite did not run at all (tests/runner.gd passes a filter that matches nothing), or when the ok count
# is below the expected minimum ($GATE_MIN_OK, default: tests/GATE.min when it exists).
#   sh tools/gate.sh                        # the full gate
#   sh tools/gate.sh test_breakable,test_torn_off
#   QUICK=1 sh tools/gate.sh                # the 5-suite quick gate
#   CHUNKS=4 sh tools/gate.sh               # in 4 Godot processes (the full gate's default is 3)
# A shared machine (many worktrees, one memory): one gate at a time machine-wide (flock on $GATE_LOCK), and each Godot
# process waits while free -m's "available" is under $GATE_MEM_MB (checked every 60 s, up to $GATE_MEM_WAIT_S; then it
# runs anyway and says so). GATE_LOCK=none skips the lock (a caller that already holds it).
G=${GODOT:-/opt/godot/Godot_v4.7.2-stable_linux.x86_64}
lock=${GATE_LOCK:-/tmp/ordan_gate.lock}
if [ "$lock" != "none" ] && [ -z "$GATE_LOCK_HELD" ] && command -v flock >/dev/null 2>&1; then
	export GATE_LOCK_HELD=1
	exec flock -w "${GATE_LOCK_WAIT_S:-3600}" "$lock" sh "$0" "$@"
fi
mem_wait() {
	need=${GATE_MEM_MB:-2500}
	waited=0
	while :; do
		avail=$(free -m 2>/dev/null | awk '/^Mem:/ {print $7}')
		[ -z "$avail" ] && return 0
		[ "$avail" -ge "$need" ] && return 0
		if [ "$waited" -ge "${GATE_MEM_WAIT_S:-1200}" ]; then
			echo "gate: only ${avail} MB available after ${waited} s of waiting; running anyway"
			return 0
		fi
		echo "gate: ${avail} MB available (< ${need}); waiting 60 s"
		sleep 60
		waited=$((waited + 60))
	done
}
cd "$(dirname "$0")/.." || exit 1
if [ -n "$1" ]; then
	list="$1"
elif [ -n "$QUICK" ]; then
	list="test_arm_cracks,test_breakable,test_destructible,test_inner_flesh,test_torn_off"
else
	list=$(grep -vE '^\s*(#|$)' tests/GATE.txt | paste -sd, -)
fi
min=${GATE_MIN_OK:-0}
if [ -z "$1" ] && [ -z "$QUICK" ] && [ -z "$GATE_MIN_OK" ] && [ -f tests/GATE.min ]; then min=$(cat tests/GATE.min); fi
log=${GATE_LOG:-$(mktemp)}
mark="; tools/gate.sh: one worker thread while the gate runs (removed after it)"
ours=0
if [ ! -f override.cfg ] || head -n 1 override.cfg | grep -qF "$mark"; then
	printf '%s\n[threading]\n\nworker_pool/max_threads=1\n' "$mark" > override.cfg
	ours=1
	trap 'rm -f override.cfg' EXIT
	trap 'rm -f override.cfg; exit 130' INT TERM
fi
# The suites run in $CHUNKS Godot processes one after another (default 3 for the full gate, 1 for a named list): one
# process over the whole gate grows past 2 GB and a shared container's memory limit killed it (exit 137) half way.
# Every test has its own physics world and seed (tests/runner.gd), so the split does not change a result.
chunks=${CHUNKS:-1}
if [ -z "$1" ] && [ -z "$QUICK" ] && [ -z "$CHUNKS" ]; then chunks=3; fi
n=$(echo "$list" | tr ',' '\n' | grep -c .)
per=$(( (n + chunks - 1) / chunks ))
: > "$log"
code=0
i=0
while [ $i -lt $n ]; do
	part=$(echo "$list" | tr ',' '\n' | sed -n "$((i + 1)),$((i + per))p" | paste -sd, -)
	mem_wait
	timeout ${GATE_TIMEOUT:-2400} "$G" --headless --fixed-fps 120 --path . -- --test "$part" >> "$log" 2>&1
	c=$?
	[ $c -ne 0 ] && code=$c
	i=$((i + per))
done
fail=0
[ $code -ne 0 ] && { echo "gate: godot exited $code"; fail=1; }
# The runner matches substrings. With several chunks a longer suite name can run
# twice, and its timing can differ. Count a suite.method only once.
okn=$(awk '/^ok  / {seen[$2]=1} END {print length(seen)+0}' "$log")
badn=$(grep -cE '^FAIL ' "$log")
if grep -q '^SCRIPT ERROR:' "$log"; then echo "gate: script errors"; grep '^SCRIPT ERROR:' "$log" | sort -u; fail=1; fi
if [ "$badn" -gt 0 ]; then echo "gate: $badn FAIL"; grep -E '^FAIL |^   - ' "$log"; fail=1; fi
for s in $(echo "$list" | tr ',' ' '); do
	if ! grep -qE "^(ok  |FAIL) $s\." "$log"; then echo "gate: suite $s did not run"; fail=1; fi
done
if [ "$okn" -lt "$min" ]; then echo "gate: only $okn ok, expected at least $min"; fail=1; fi
nsum=$(grep -cE '^[0-9]+ passed, [0-9]+ failed' "$log")
summary=$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$log" | paste -sd'+' -)
runs=$(( (n + per - 1) / per ))
[ "$nsum" -lt "$runs" ] && { echo "gate: $nsum summary lines for $runs runs (crash or timeout?)"; tail -20 "$log"; fail=1; }
echo "gate: $okn ok, $badn failed ($summary) [log: $log]"
[ $fail -eq 0 ] && echo "gate: PASS" || echo "gate: FAIL"
exit $fail
