# Bone Porter verification · necromancy + size

Checked game tree `fe73910364d5eeb4f9692b27783c384c2349ba98`. Godot 4.7.2 ed1daf0bf, Xvfb 1600×900×24, Mesa 25.0.7 llvmpipe GL 4.5, Compatibility, default 0.6 3D scale. No game or harness edits. Private captures and logs under `/workspace/verify-bp`. Wall seconds include startup and concurrent load.

## Reproduction

From the imported project in Bash, use a fresh HOME and XDG data/config directories per run, warm XDG cache. Start a fresh Xvfb with `-screen 0 1600x900x24 -nolisten tcp` and set DISPLAY for each render.

```bash
godot --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_pairs_bone_porter
ONLY=bone_porter godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound
unset CAST SECOND STILLS FILM_ENDINGS SCALE3D AT GAP
export LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1 PAIR=necromancy+size
capture_bp() {
  PAIR_SCENE="$2" godot --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --write-movie "$out/$1.avi" -- --probe film_pairs
}
# Create std, ray and twelve directories under an absolute private $out first.
STILLS="$out/std" AT=0.10,0.40,0.47,1.10,1.53 capture_bp std ap_standard
STILLS="$out/ray" AT=0.10,0.20,0.47,0.77,1.10,1.40,1.80 capture_bp ray ap_ray
GAP=12 CAST=0 STILLS="$out/twelve" AT=0.10,0.40,0.53,0.60,0.70,1.10 capture_bp twelve ""
```

## Checkpoint

Physics 9/9 in 105 s including the projectile that breaks the reversed carrier's grip. Live sound 6/6 in 52 s. Bolt and Ray removed 12/17 duel voxels and 499/248 toad cells. Ward lost 25.0704/28.75 HP with zero body impacts. Both unshielded forms had matched SFX. All three Ray loops faded at frame 49 and stopped by 59. [Published batch](ap_cloud_results.md) supplies 153 physics methods, 528 logic tests, 144 first draws and 36 bot games. Those totals were not rerun here.

Standard 115 s, Ray 70 s. All four stills-profile AP_LENS verified with one hit each, four FILM takes, exits 0. Inspected 15 + 7 PNGs. AP starting gaps are 9.83 m and 4.18 m close. The pale hand and turquoise trail are small at range. Close shows articulated fingers, recoil, a rising skeleton and a bright brace across the robe. The crossed row of hands is readable around the defender, who hides its center. Entry 0.966 m, bind at 1.25 s. Last sample at 1.53 s caught contact but zero fully grown effect samples on cross. Wide/close had 2/3. The overhead Ray reads as separated ivory and teal bars between pillars. Skeleton and defender overlap at the endpoint. 190/195 contact ticks, 5/6 sampled spans in contact, stopped after release. No rendered Ward in these takes.

AVIs contain 48 kHz stereo PCM16. Sample peaks −7.56/−10.68 dBFS, zero rails. Trace courtyard_a_own then courtyard_b_own at 7.5 s of scene time. Best normalized correlation of 2 s mono 8 kHz windows against the local A Ogg was 0.980/0.960. B has only a short tail here. GL warned about V-Sync and screen-space AA. Xvfb warned about socket directory ownership. No Godot errors.

SHA-256, PNGs concatenated in filename order

```
std PNG fcdd1962e1d57071fa3f953a56251c57cf33dc3cc3c7217df58e3e514cb76ac4
ray PNG 64c2e50d9e06cab9da1859918e980716bbe7435f74b066766b82ed3eb6c12663
std AVI 268fda2ec6f4f10c7d18f2b0a4afc81d6765feb5e4aaa40c5a87cb5590a080e9
ray AVI bc12b972f6c9d46973e8e41a50be85fae104c0ecf0129cee77cb3c47ca966bd2
```

Extra player-camera Bell Market sample, 59 s, exit 0. GAP=12 sets 12 m of horizontal X separation plus 0.9 m Z offset (12.034 m initially, before walking). Six PNGs SHA-256 `3edc394ff1b44a0aeb6566faab20d413e3253ba211bd3de404fcbbaf784a2608`. The green projectile stands out over the paving. At the far planter it merges with the foliage. Clean Bolt logged, no AP hit instrumentation in this supplemental view.

## Continuous GL

Same setup, fresh saves and X displays. `unset STILLS AT CAST SECOND FILM_ENDINGS GAP`, then `capture_bp movieStd ap_standard` and `capture_bp movieRay ap_ray` in separate shells. No quit timer. Initial standard frames 20–40 took 37.400 s (0.535 fps wall speed). Recording runs at fixed 30 fps with 120 Hz physics. Counts below are post-draw, with one accepted hit each.

| Take | AP_LENS profile | Verified | Lens | Victim | Carrier | Effect | Bound → free (s) |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| Wide | render | true | 111 | 101 | 9 | 37 | 0.375 → 1.908 |
| Close | render | true | 123 | 120 | 2 | 37 | 0.142 → 1.675 |
| Ray | render | true | 163 | 163 | 0 | 37 | 0.008 → 1.542 |
| Cross | render | true | 163 | 126 | 0 | 37 | 1.250 → 2.783 |

Wide FILM take 1 ended on frame 183. Decoded AVI frames 74, 79, 82, 87, 96 and 110 (zero based) show the green launch, approach and a pale skeleton bracing the opponent beside the pillar. Fingers are hard to distinguish here.

Close take 2 ended at 379. Frames 256–280 show the flying hand briefly overlapping the lower-left HUD, the open lane, recoil and the skeleton assembling. Only two carrier samples in close, so identification before impact is brief.

Ray exited 0 in 686 s. One take, 264 MJPEG frames (8.80 s). Held 1.675 s, 190/195 contact ticks, release and shutdown verified. 48 drawn spans of 970–999 px, 47 in contact with both heads and torsos in frame. Inspected frames 102–145 and 149/153/169. The column edges stay clear of the beam. The skeleton obscures part of the target at the far end. At 149 the beam remains as the skeleton breaks up, at 153 the beam is gone. All 163 release-to-end frames had spatial luma SD above 21 at 320×180 with no adjacent duplicates. Stereo PCM16 48 kHz, −10.68 dBFS peak, −28.25 RMS, zero rails. A matched 0.960 over 2 s and B matched 0.985 for its first second at 7.513 s. AVI SHA-256 `2138816a09bf96baa84a2c6c5ae7c85e7a600f3a39cfab68e4f4d25f44a54d48`.

Standard exited 0 in 1,276 s. Three takes, 615 MJPEG frames (20.50 s). Cross effect frames 498–534 begin one frame after the final sampled still. Decoded frames 454–526 show entry through the armed row, a stagger and turquoise restraint. The robe partly hides the central hands. At 530 the brace still holds, at 536 it breaks and by 580 the defender stands clear. All four render records show peak mass gain 10.91 and restoration. Across the three standard release windows, 399 frames had spatial luma SD above 18 at 320×180 with no adjacent duplicates. No FILM BAD or Godot errors in either movie. Same GL warnings as stills.

Standard PCM16 stereo 48 kHz, −7.56 dBFS peak, −27.95 RMS, zero rails. A matched 0.980 over 2 s. B starts near the end, with 0.986 over its first 0.2 s at 20.142 s. AVI SHA-256 `08676f5d99df9b4cb28926c0c8f06fa114f9fb897a828fa6aea140046d453a50`. Audio checks used ffprobe and decoded PCM against `data/music.json` streams. Loudness by ear and an on-camera counter remain unassessed.
