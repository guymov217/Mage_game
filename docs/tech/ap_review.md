# AP integration review, 29 December 2026

Render `76787fc9` (camera `585a7ab9`, Behemoth `70c981e9`) with merges of
[hooks](ap_hooks.md) `2fd87573`, [sound](ap_live_sound.md) `17cc8370` and
[book](ap_book.md) `952e553b`. The book adds 15 translated hints, keeps discoveries
and saved observations authoritative and adds two gated methods. Wall fix
`ce3400dd` adds one more. These three take GATE.min from 5026 to 5029.

## Checked integration, 29 December

Merge `4becbe9a` preserves review `5be26e2d` and [batch](ap_cloud_results.md)
`bb862dfd`. The batch reverted its palette change and moved reduced-motion
lookup to the enclosing court. GATE.min is 5036 (5026 + three review methods
+ five remaining-order checks + one catalog guard + one motion check).

Runner `58838215` registers CompileWatch in `_init`, switches Save to memory
before its ready callback, and defers discovery until the autoloads are ready.
Use the official runner directly in the imported project, with fresh HOME and
XDG data/config/cache directories per process.

```bash
godot --headless --path . --script res://tests/run_suites.gd
godot --headless --path . --script res://tests/run_suites.gd -- vfx_toolkit
g=(godot --headless --single-threaded-scene --fixed-fps 120 --path .)
"${g[@]}" -- --test test_spell_wall.gd,test_necromancy_pose.gd,test_ordan_music_catalog.gd,test_grimoire.gd
"${g[@]}" -- --test test_playtest_profile.gd,test_local_demo.gd
"${g[@]}" -- --test test_pairs_ap_remaining.gd
```

Godot 4.7.2 on cloud Linux, wall times including startup, concurrent runs.

- Official logic 528/528 in 316 s (including the toolkit, 4306 → 4306).
  One NaN-to-null warning came from the malformed-input test in test_look_data.
  This direct command exceeded the 300 s timeout used in run_tests.sh.
  The wrapper was neither changed nor run.
- Official toolkit 24/24 in 87 s, 2738 → 2738. Walls, motion, catalog and
  book 21/21 in 20 s, including the detached collision ID regression.
  Profile and demo 5/5 in 34 s. Remaining orders 5/5 in 198 s, including
  a controlled bot offer check. No bot games or full gate in this pass.
- Private copy with the same runner, four consecutive 200-play passes in
  137 s. Every pass ended at 2611 objects, four children, zero registered
  bodies, caches 110/7/28. Compare within each process, since fixtures differ.
- Private negative checks each exited 1. A malformed suite failed loading.
  A bad dependency, an error during autoload ready, and a malformed autoload
  all failed despite otherwise passing methods. An unmatched filter ran zero
  methods and exited 1. Two fresh runs of two methods each started every
  method at 435017838 after seed(1234), despite extra draws. Save used defaults
  with an empty path. Synthetic profile checksums stayed unchanged.

## Why ObjectDB grew

On the renderer baseline the deferred toolkit failed 1 of 24 methods in 68 s.
The identical two passes of 200 plays gave 2864 → 2990. With just the director,
four passes ended at 2732, 2858, 2984, 3110 objects and 46, 88, 130, 172 children.
The process, draw and decal caches stayed at 110, 7 and 28 entries.

Each pass left 24 stone and 18 ice Breakables queued, each with a CollisionShape3D
and BoxShape3D. That accounts for all 126 objects. Pumping the tree cleared all
42 bodies. This is unbounded retention during uninterrupted manual stepping.
The trace provides no evidence of persistent growth across normal game frames.

WallFx releases detached segments synchronously after collapse callbacks, ice
shatter or early disposal. Early disposal must unregister them because a detached
body never gets an exit-tree callback. In-tree bodies still use deferred deletion.
The new test captures actual body, collider and shape IDs and checks the registry
and director before the next frame. It failed on the old code for both materials
on expiry and interruption. The existing exact ObjectDB assertion is unchanged.

## Original review reproduction (5be26e2d)

Godot 4.7.2 ed1daf0bf, Linux, imported checkout. Use separate temporary XDG
data, cache and config directories for concurrent commands. For the diagnostic,
only defer the private runner so Sfx is present and WallFx builds real segments.

```bash
out=$(mktemp -d)
export XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache"
g=(godot --headless --path . --fixed-fps 120)
sed '/^func _init() -> void:/a\	call_deferred("_run")\n\nfunc _run() -> void:' tests/run_suites.gd > "$out/deferred.gd"
"${g[@]}" --script "$out/deferred.gd" -- vfx_toolkit
"${g[@]}" --script res://tests/run_suites.gd -- vfx_toolkit
"${g[@]}" --script res://tests/run_suites.gd
"${g[@]}" --single-threaded-scene -- --test test_spell_wall.gd,test_grimoire.gd
"${g[@]}" --single-threaded-scene -- --test test_book_flow.gd,test_cast_record.gd,test_field_notes.gd,test_spell_lab.gd
"${g[@]}" --single-threaded-scene -- --probe ap_hooks
"${g[@]}" --single-threaded-scene -- --probe pair_first_draw bone_porter,behemoth,waxing,felled_tree,spark_fork,hanging_lens 3
"${g[@]}" -- --probe ap_live_sound
```

For headless rehearsals use [the two film commands](ap_film_cloud.md).
Times below are elapsed seconds including startup under concurrent load.

## Original review results (5be26e2d)

- Deferred toolkit 24/24 in 81 s, 2738 → 2738. The official startup path
  lacked Sfx while loading suites and cannot by itself exercise detached cover.
- Physical wall 4/4 and grimoire 12/12 in 21 s together.
- Hooks 30/30 paid launches and 30/30 reversed projections rejected in 65 s.
  Preview 29/30, with the same Behemoth seed 36 discrepancy.
- Standard rehearsal 18/18 in 72 s (six wide, six close, six cross).
  Ray rehearsal 6/6 in 47 s. Each was a paid beam, held for 195 samples
  with 187–195 contacts, then released and stopped. These headless checks
  cannot establish visual framing or perceived audio quality.
- Four standalone 200-play passes in 138 s held at 2606 objects and four
  children each, with the same cache sizes as before.
- First draw 144/144 in 270 s (six orders × eight forms × three seeds).
  Live sound 36/36 in 112 s, 28 matched impacts and 12 Ward cracks.
- Book flow, cast record, field notes and spell lab 33/33 in 93 s.

**Both official runs exited 1.** The full run printed 528 successful methods
in 344 s and the toolkit printed 24 in 77 s (2170 → 2170). Each counted one
additional compilation failure. The first error in both was unresolved
`Save` at `courtyard.gd:243` before autoload initialization, with seven
diagnostics in the full run and eleven in the toolkit. No batch branch was
published at review time. The checked integration below supersedes that startup result.
