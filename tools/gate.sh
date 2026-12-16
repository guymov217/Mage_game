#!/bin/sh
# The physics gate: runs the suites named in tests/GATE.txt (or the comma list given as $1) through tests/runner.gd,
# with one worker thread and --fixed-fps 120 (deterministic). FAILS when Godot exits non-zero, when any test FAILs,
# when a listed suite did not run at all (tests/runner.gd passes a filter that matches nothing), or when the ok count
# is below the expected minimum ($GATE_MIN_OK, default: tests/GATE.min when it exists).
#   sh tools/gate.sh                        # the full gate
#   sh tools/gate.sh test_breakable,test_torn_off
#   QUICK=1 sh tools/gate.sh                # the 5-suite quick gate
G=${GODOT:-/opt/godot/Godot_v4.7.2-stable_linux.x86_64}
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
timeout ${GATE_TIMEOUT:-2400} "$G" --headless --fixed-fps 120 --path . -- --test "$list" > "$log" 2>&1
code=$?
fail=0
[ $code -ne 0 ] && { echo "gate: godot exited $code"; fail=1; }
okn=$(grep -cE '^ok  ' "$log")
badn=$(grep -cE '^FAIL ' "$log")
if [ "$badn" -gt 0 ]; then echo "gate: $badn FAIL"; grep -E '^FAIL |^   - ' "$log"; fail=1; fi
for s in $(echo "$list" | tr ',' ' '); do
	if ! grep -qE "^(ok  |FAIL) $s\." "$log"; then echo "gate: suite $s did not run"; fail=1; fi
done
if [ "$okn" -lt "$min" ]; then echo "gate: only $okn ok, expected at least $min"; fail=1; fi
summary=$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$log" | tail -1)
[ -z "$summary" ] && { echo "gate: no summary line (crash or timeout?)"; tail -20 "$log"; fail=1; }
echo "gate: $okn ok, $badn failed ($summary) [log: $log]"
[ $fail -eq 0 ] && echo "gate: PASS" || echo "gate: FAIL"
exit $fail
