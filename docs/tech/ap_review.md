# AP integration review, 29 December 2026

Render `76787fc9` (camera `585a7ab9`, Behemoth `70c981e9`) with merges of
[hooks](ap_hooks.md) `2fd87573`, [sound](ap_live_sound.md) `17cc8370` and
[book](ap_book.md) `952e553b`. The book adds 15 translated hints, keeps discoveries
and saved observations authoritative and adds two gated methods. Wall fix
`ce3400dd` adds one more. These three take GATE.min from 5026 to 5029.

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

## Reproduction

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

## Integrated results

- Deferred toolkit 24/24 in 81 s, 2738 → 2738. The official startup path
  lacks Sfx while loading suites and cannot by itself exercise detached cover.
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
published at review time. Its Save and bot work and the full gate remain open.
