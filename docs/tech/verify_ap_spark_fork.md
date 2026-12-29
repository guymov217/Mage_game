# Independent check · Size + Lightning · Spark Fork

Checked tree `fe73910364d5eeb4f9692b27783c384c2349ba98`, branch `game/verify-ap-spark_fork-2026-12-29`. Linux cloud, Godot 4.7.2 ed1daf0bf, Xvfb, OpenGL 4.5 Compatibility, Mesa 25.0.7 llvmpipe. No game edits. Private captures only. No roster credit.

## First checkpoint

* Focused physics 10/10 in 91 s, including all forms against wizard and moving toad, the other seat, Ward, moving interception, polarity, Earth contact, rejected hits, iron and wet relay.
* Live sound 6/6 in 39 s. Bolt/Ray removed 15/16 duel voxels and 461/298 toad cells. Ward lost 29.6904/28.75 HP, zero body hits. All three Rays drained 4.616192 during the 48-frame hold, faded at 49 and stopped at 59. Trial cell counts differ from [earlier measurements](ap_live_sound.md).
* Reused [batch evidence](ap_cloud_results.md) for 153 scoped physics methods, 144/144 paid first draws and 36 finished games. The AP-only sample had one Spark Fork release and zero hits. These are historical results, not independent repeats.
* AP stills passed 3/3 standard takes in 149 s and 1/1 Ray in 95 s. All four AP_LENS records verified under `stills` at 120 Hz. 27 + 9 PNGs. Both runs warned about V-Sync and screen-space AA. No shader failures.
* AP starting X gaps are 9.83 m wide/cross/Ray and 4.18 m close. The white-hot orange and blue voxel spark is distinct against the dark court. At 0.40 and 0.47 s a thin white fork reaches left toward the iron post. The tall stone pillar is nearby but the path remains visible. At close range the spark covers part of the wand arm, the rival folds forward and no relay appears. Wide/close reach was 3.000/1.642 m, one hit each.
* Cross shows blue posts charging to white and orange, then a lower-body hit at 1.258 s and a fall. The near fighter and column obscure the far right of the fence. Only one still sampled the active response. The overhead Ray widens from a thin blue zigzag to a thick arc, with a white branch at 0.10 s. 194/195 contact ticks, six pulses, seven hits, release and shutdown. Stills alone do not measure continuous visibility.
* Separate ordinary player view with `GAP=12 CAST=0` and PAIR_SCENE unset, 8 PNGs in 72 s. The market shot uses a 12 m X offset and 0.9 m lateral offset, not a 12 m camera. The travelling core reads against the stalls but fine blue tips are small and the lower target blends into the stand.
* Stills AVIs contain stereo 48 kHz PCM. Standard/Ray sample peaks −9.31/−10.63 dBFS, no rail samples. ORDAN_SCORE logged courtyard_a_own and courtyard_b_own. Normalized correlation against the manifest OGG openings at 12 kHz mono matched A at 0.003/5.945/12.238 s and 0.003 s (≥0.90 over 1.5 s). B matched at 19.737 s (only 0.10 s checked, 0.991) and 7.513 s (0.50 s, 0.988). These are signal checks, not a listening verdict.

## Commands

Run each command in a fresh private HOME with its own XDG_DATA_HOME, XDG_CONFIG_HOME and XDG_CACHE_HOME. Use a different private output directory per film.

```sh
godot --headless --path . --import
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --test test_pairs_spark_fork.gd
ONLY=spark_fork godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound
unset CAST SECOND FILM_ENDINGS SCALE3D GAP STILLS AT
export LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1 PAIR=size+lightning
film() {
  PAIR_SCENE="$1" xvfb-run -a -s '-screen 0 1600x900x24 -nolisten tcp' \
    godot --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --write-movie "$out/take.avi" -- --probe film_pairs
}
# Create the private png directory first. Default SCALE3D is 0.6.
STILLS="$out/png" AT=0.10,0.20,0.30,0.40,0.47,0.60,1.10,1.53,2.10 film ap_standard
STILLS="$out/png" AT=0.10,0.20,0.40,0.47,0.77,1.10,1.40,1.53,1.80 film ap_ray
ffprobe -v error -show_streams "$out/take.avi"
ffmpeg -i "$out/take.avi" -vn -af astats -f null -
```

SHA-256 of private evidence

```
e5ea837d8fdafd6fea21d1fe08c3d78d5ed7625c8a53d87db84a7227db6f0099  physics.log
d1d926cdc62fa924ae2d0ac02fc44a4c4ee4e7e8e4685dc342d6b935b17d2b51  sound.log
206a977c8398ed6ae01d8cdd3d65bc0eb4460787e340be6c4606a96543e0033e  standard-stills.avi
aacdf4b0ba3026ba8679453bc82c314da34678774a8a265239412f9046a74546  ray-stills.avi
```

## Distance and counter

A second market diagnostic in a private copy added only defender input and measurements to the ordinary `GAP=12 CAST=0` shot. Before release, press the rival off hand, wait 22 physics steps and aim at the torso. Record Ward HP before firing and 90 steps later. This is separate from all AP_LENS runs.

The torso separation at launch was 12.0214 m and camera to rival torso was 15.5097 m. The real 28.8512-mana Bolt stopped on the raised pane. One strike took 100 HP to 74.9296. The amber core meets the right edge at 0.47 s, then a bright diagonal crack is visible from 0.50 s. The unbroken panel is faint against the stall. Eight stills, exit 0, 67 s. The private AVI SHA-256 is `c75e0dc9bb2edb781cfe1d342b881fcf9e3a54afd7014c20811f153744217f2d`.

Both continuous captures started with `unset STILLS AT CAST SECOND FILM_ENDINGS GAP SCALE3D` then `film ap_standard` and `film ap_ray` in parallel with separate outputs. No frame limit. Frames 20–40 cost 39.49 s and 40.72 s respectively, about 0.5 output frames per wall second per process. The encoded rate remains 30 fps.

## Continuous Ray

Exit 0 in 546 s. Decoded all 258 frames of the 8.60 s MJPEG AVI. One FILM take, AP_LENS `profile=render verified=true`. 162 lens samples, 162 victim samples, eight response frames, relay at harness frame 96. Held for 195 ticks with 194 contacts, 6 pulses, 7 hits and confirmed release/stop. 49 projected spans (911–970 px), 49 contacts and 49 with both players in view.

Direct inspection of decoded frames 94, 96, 113, 133, 140, 144, 159 and 186 (zero-based) shows a continuous blue zigzag widening toward the rival, clear of the pillars. Early impact briefly hides the chest and forks white toward the post. The arc stays legible as the rival buckles and vanishes by 144. As an independent pixel check, every frame 94–143 had at least ten blue pixels in each of 20 adjacent 40 px strips (x 390–1189, y 260–659, B ≥ 180, G ≥ 75, B−R > 80). No other frame did. Pixel counts include the release image and are separate from the 49 harness samples.

Stereo PCM 48 kHz, peak −10.63 dBFS, RMS −28.41, no rail samples. Both courtyard layers logged. Opening correlations over 0.50 s were 0.952 at 0.003 s and 0.988 at 7.513 s. AVI SHA-256 `db717d8bf17d5b697dc6c95b668c29d91a047e2e676dfd6cf852317c2669663d`, log `485b40904fb2a85b1ddc1a334b0e2236594b46423e0751e8b33cd35f3210a87e`.

## Continuous standard

Exit 0 in 965 s. Decoded all 597 frames of the 19.90 s MJPEG AVI. Three FILM takes, all AP_LENS `profile=render verified=true`, one paid queued hit each. Both continuous films preserved 1600×900, 30 fps and 120 Hz physics, with the same two GL warnings as the stills. No FILM BAD, script or shader errors.

| Angle | Lens | Victim | Carrier | Response | Reach | Relay |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Wide | 112 | 101 | 9 | 8 | 3.000 m | frame 78 |
| Close | 123 | 119 | 2 | 9 | 1.642 m | none |
| Cross | 162 | 125 | 0 | 9 | 3.000 m | none |

These are harness samples. Reach means electrical jump radius, not camera distance. In the decoded movie the wide spark crosses the dark lane at frame 71, a thin white fork is visible at 78 and the rival is down by 98. The close flight is brief. Around frames 244–248 the blue prongs and orange shell are distinct but the white core masks the hand at impact. The rival folds at 276 and starts to recover by 298. For the crossing, compare the blue fence at 436, armed orange/white nodes at 466, low discharge at 479 and falling rival at 498. The right edge is partly occluded but the crossing reads. The iron prop is a conductor, not a Ward.

Stereo PCM 48 kHz, peak −9.31 dBFS, RMS −28.22, no rail samples. The three courtyard A openings correlated at 0.907/0.904/0.910 over 1.5 s. Only the final fraction of B is present (0.991 over 0.10 s at 19.737 s). AVI SHA-256 `2e5802aee5bf56a20dcdad971ab5c9de014d60c91bbfe90a8f3c0209065e02aa`, log `c56790eb2faef17e6d7874ba314faf3ab5f9ca618ad635e03732ee55ec9f7960`.

Scope ends at this order and these fixtures. No human recognition panel, subjective audio mix review, full gate or certification.
