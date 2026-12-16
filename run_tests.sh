#!/bin/sh
# Ordan's checks: every script parses (check.sh), the physics gate (tools/gate.sh: tests/GATE.txt through
# tests/runner.gd, one worker thread, --fixed-fps 120), then the pure-logic suites (tests/run_suites.gd).
# Exit status 0 when all pass. Godot: $GODOT, else the Linux build in /opt.
G=${GODOT:-/opt/godot/Godot_v4.7.2-stable_linux.x86_64}
export GODOT="$G"
cd "$(dirname "$0")" || exit 1
fail=0
errs=$(sh ./check.sh)
if [ -n "$errs" ]; then echo "$errs"; fail=1; else echo "parse: ok"; fi
sh tools/gate.sh || fail=1
if timeout 300 "$G" --headless --path . --script res://tests/run_suites.gd > /tmp/ordan_suites.log 2>&1; then
	echo "suites: ok ($(tail -1 /tmp/ordan_suites.log))"
else
	echo "suites: FAIL"; grep -E "FAIL|tests," /tmp/ordan_suites.log; fail=1
fi
exit $fail
