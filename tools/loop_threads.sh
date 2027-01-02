#!/bin/bash
# The loop for the rare native crash (docs/tech/engine_crash.md): every hand-over between threads, worked hard, in processes of its own.
#   GODOT=/path/to/godot tools/loop_threads.sh [times] [--old]
# Each part runs `times` times (3); any death, hang or error makes it fail. --old runs without the mends: then it should fail.
# The sound's part runs on one core beside two idle loops and with freed memory overwritten: so the fault shows, when it is there.
cd "$(dirname "$0")/.." || exit 2
GODOT=${GODOT:-godot}; N=${1:-3}; OLD=${2:-}; T=$(mktemp -d); bad=0; busy=
trap 'kill $busy 2>/dev/null; rm -rf "$T"' EXIT
one() { # part seconds extra...
	local part=$1 s=$2 r; shift 2
	for i in $(seq "$N"); do
		mkdir -p "$T/h"
		XDG_DATA_HOME=$T/h XDG_CONFIG_HOME=$T/h XDG_CACHE_HOME=$T/h MALLOC_PERTURB_=165 $PRE timeout $((s * 4 + 90)) "$GODOT" --headless --fixed-fps 120 --path . \
			-- --probe loop_threads --part "$part" --for "$s" "$@" $OLD > "$T/log" 2>&1
		r=$?
		if [ $r = 0 ] && grep -q "^LOOP" "$T/log" && ! grep -q "SCRIPT ERROR" "$T/log"; then echo "ok   $part $i: $(grep ^LOOP "$T/log")"
		else bad=$((bad + 1)); echo "FAIL $part $i: exit $r"; grep -E "SCRIPT ERROR|signal 11|corrupt|caller thread|double free" "$T/log" | head -3; fi
		rm -rf "$T/h"
	done
}
PRE= one files 10
PRE= one halls 30
for i in 1 2; do taskset -c 1 sh -c 'while :; do :; done' & busy="$busy $!"; done
PRE="taskset -c 1" one mixer 25 --voices 250
echo "loop_threads: $bad failed"
[ $bad = 0 ]
