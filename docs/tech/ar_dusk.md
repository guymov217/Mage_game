# Dusk Spire · Size + Shadow

Cloud branch `game/cloud-ar-dusk-2026-12-29` from `fe73910364d5eeb4f9692b27783c384c2349ba98`. Only the Size-first row of `data/interactions.json`. The reverse **glyph** uses the existing Size polarity route. The Shadow-first order is untouched.

The carrier pays through the measured-hit queue. Creature effects require the matching director receipt and a still-hostile living receiver. One control claim per receiver, up to 180 ms on a wizard or 120 ms on a creature before room reductions. Bosses skip it. No body resize or blind timer. Each cast occupies one lasting slot. Up to 15 columns share a 0.59 m radius and use the same floor, roof and changing height for sight, pen concealment and opaque cores. Bodies and shots can cross. Light opens a window, Air disperses touched columns and Size contact contracts them.

Bolt blooms on arrival. Burst makes a short ring. Ray seeds a growing seam while held. Wall rises in a row, Nova surrounds the caster, Rune springs at a footfall, Raise stands for 5.2 s and Imbue follows behind the wearer until spent. Local dark voxels, amber flecks and existing bank cues only.

## Reproduction

Godot 4.7.2 stable, Linux headless. Use a fresh private HOME and XDG directories per process. Run from the project root after `godot --headless --import`.

```sh
run() {
    d=$(mktemp -d)
    HOME="$d" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" \
        godot --headless --single-threaded-scene --fixed-fps 120 --path . "$@"
}
run -- --test test_pairs_dusk_spire.gd
run -- --probe pair_first_draw dusk_spire 3
run -- --test test_pairs_spark_fork.gd
run -- --test test_pairs_dark_slit.gd
run --script res://tests/run_suites.gd
```

For sound, in a private copy only, set the ID array `AP` in `tests/ap_live_sound.gd` to `["dusk_spire"]` and run `run -- --probe ap_live_sound`. Same six cases and assertions. No changes to the shared probe.

## Measurements

Wall times in parallel processes include startup. Import took 18 s. Dusk Spire passed 16/16 in 106 s. All eight paid endings ran in duel and against a moving alchemy toad. The suite also covers rival Bolt, Ward, a 60-step held Ray, a changed summoner, a refused queue hit, ally, coat attribution, Pot Heart, bot choices, walking through, expiry and eviction. Added 16 routines to GATE (5036 to 5052).

* First draw passed 24/24 in 64 s. Each form launched and paid on one drawing at each seed 12, 24, 36 (noise 0.16, 0.28, 0.40). Other gameplay fixtures use the regular practised hand.
* Bolt rose to 1.10 m after 1.63 m travel and 6.40 m after 9.33 m. Reversed Size initially fell through the Lab dispatch list. After registration it rose to 0.87 m after 9.82 m. The core heights matched sight tests. A follow-up Iron Edge crossed the live screen while the rival lost the pen. Paid Thermal and Snuffer opened local gaps.
* At 12 m the colour-free warning silhouette at step 42 had intersection over union 0.051 with Dark Slit and 0.077 with Rolling Smoke. Dark Slit passed 10/10 in 63 s and Spark Fork 10/10 in 87 s.
* Live sound passed 6/6 in 37 s. Bolt and Ray reached duel, Ward and toad. Each Ray drained 4.616 mana during 48 ticks, faded at 49 and stopped at 59. Neither Ward allowed a body impact.
* Full logic passed 528/528 in 311 s, including the VFX 200-play check (4306 live objects before and after). The existing look-data garbage-input case emitted a JSON NaN warning and passed.

Headless measurements cover geometry, sight, events and SFX playback state. No human viewing or listening pass, full gameplay gate, film, network run or certification.
