#!/bin/bash
# The loop for the rare native crash (docs/tech/engine_crash.md): every hand-over between threads, worked hard, in processes of its own.
#   GODOT=/path/to/godot tools/loop_threads.sh [times] [--old] [--only PART]
# --only PART: that part alone (files, halls or mixer).
# Each part runs `times` times (3); any death, hang or error makes it fail. --old runs without the mends: then it should fail.
# The sound's part runs on one core beside two idle loops and with freed memory overwritten: so the fault shows, when it is there.
cd "$(dirname "$0")/.." || exit 2
# The engine's own words for two threads in one of its tables (the heap may still hold: a run that lived with them in its log has failed).
TORN='Initializing already initialized RID|Parameter "m" is null'
GODOT=${GODOT:-godot}; N=3; OLD=; ONLY=
while [ $# -gt 0 ]; do case $1 in --old) OLD=--old ;; --only) ONLY=$2; shift ;; *) N=$1 ;; esac; shift; done
command -v "$GODOT" > /dev/null || { echo "loop_threads: no Godot at '$GODOT' (GODOT=...)"; exit 2; }
T=$(mktemp -d); bad=0; busy=
trap 'kill $busy 2>/dev/null; rm -rf "$T"' EXIT
one() { # part seconds extra...
	local part=$1 s=$2 r; shift 2
	[ -z "$ONLY" ] || [ "$ONLY" = "$part" ] || return 0
	for i in $(seq "$N"); do
		mkdir -p "$T/h"
		XDG_DATA_HOME=$T/h XDG_CONFIG_HOME=$T/h XDG_CACHE_HOME=$T/h MALLOC_PERTURB_=165 $PRE timeout $((s * 4 + 90)) "$GODOT" --headless --fixed-fps 120 --path . \
			-- --probe loop_threads --part "$part" --for "$s" "$@" $OLD > "$T/log" 2>&1
		r=$?
		if [ $r = 0 ] && grep -q "^LOOP" "$T/log" && ! grep -qE "SCRIPT ERROR|$TORN" "$T/log"; then echo "ok   $part $i: $(grep ^LOOP "$T/log")"
		else bad=$((bad + 1)); echo "FAIL $part $i: exit $r, two threads in one table $(grep -cE "$TORN" "$T/log") times"
			grep -E "SCRIPT ERROR|signal 11|corrupt|caller thread|double free|$TORN" "$T/log" | sort | uniq -c | sort -rn | head -4; fi
		rm -rf "$T/h"
	done
}
PRE= one files 10
PRE= one halls 30
for i in 1 2; do taskset -c 1 sh -c 'while :; do :; done' & busy="$busy $!"; done
PRE="taskset -c 1" one mixer 25 --voices 250
echo "loop_threads: $bad failed"
[ $bad = 0 ]
