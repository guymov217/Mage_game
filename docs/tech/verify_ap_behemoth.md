# Behemoth · independent cloud check

Tested size+necromancy at fe73910364d5eeb4f9692b27783c384c2349ba98. No game or probe edits.
Godot 4.7.2 stable ed1daf0bf, Mesa 25.0.7 llvmpipe GL 4.5. Xvfb absent.
Used private authenticated Xorg dummy screens (1600×900, TCP disabled).
Discarded two shared-display attempts (NO GRAB on Ray and extra distance sample).
Fresh HOME, XDG data/config/cache, APPDATA, LOCALAPPDATA and TMPDIR per run.
Wall times overlap. Import 22.643 s. From project root, with out set to each private output directory and DISPLAY/XAUTHORITY for its screen:

```bash
export LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1 PAIR=size+necromancy SCALE3D=0.6
unset CAST SECOND FILM_ENDINGS GAP AT STILLS ONLY
godot --headless --path . --import
ORDAN_TEST_TRACE=1 godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --test test_pairs_behemoth.gd
ONLY=behemoth godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound
film() {
  godot --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --write-movie "$out/out.avi" -- --probe film_pairs
}
PAIR_SCENE=ap_standard STILLS="$out" AT=0.10,0.40,0.47,1.10,1.53 film
PAIR_SCENE=ap_ray STILLS="$out" AT=0.10,0.20,0.77,1.40,1.53 film
```

Physics 10/10 (136.038 s), including eight forms in duel and moving toad, other seat, Ward, stock, Life, dodge and protected stomp. Paid sound 6/6 (44.515 s). Bolt contacts at ticks 21/47/20 and Ray 0/0/2 (duel/Ward/toad). Ward crack on both blocks. Ray fade 49, stop 59.

## Diagnostic stills

All four AP_LENS verified in stills profile at 120 Hz. Standard 202.277 s, 15 PNG, wide/close/cross hits 3/3/2, effect samples 1/0/0. Ray 132.876 s, five PNG, three hits, two effect samples. Sparse sampling misses events. VSync and screen AA unavailable.
Wide and cross start at 9.83 m, close at 4.18 m, Ray at 9.83 m. Wide orange carrier is tiny against the dark caster and easy to lose near the pillar. Tall ivory skeleton stands out but overlaps the victim. Close shows gold-ended shaft, loose bones converging, violet wrists and red robe shifting away. Cross shows a rising toothed fence, the walker reaching across and the defender bending back. Entry true, approach 0.966 m. Overhead amber Ray segments remain distinct across the paving, with some overlap at the target during the stomp.

ffprobe and ffmpeg astats (overall, reset=0) found stereo 48 kHz PCM16 in both diagnostic AVIs. Standard peak/RMS −7.18/−28.12 dBFS, Ray −10.50/−28.28. ORDAN_SCORE courtyard_a_own at 0 each take, courtyard_b_own at 7.5 on cross and Ray. Mixed peaks cannot isolate score gain or establish listening quality.

Prior evidence only, see [AP batch](ap_cloud_results.md) for A/B hashes and allocation of 153 physics methods, 528 logic, 144 first draws and 36 games. These totals were not rerun here. No gate or certification claim.

Additional generic sample with PAIR_SCENE="" CAST=0 GAP=12 STILLS="$out" AT=0.10,0.30,0.47,0.53,0.60,1.10 film (107.885 s, six PNG). Initial x gap 12 m and z offset 0.90 m give 12.034 m planar separation, not measured camera range. The market planter crowds the target. Flight catches the light at 0.30 s but no clear giant forms. Generic staging does not supply the AP stock fixture or verify a landing.

## Extra distance sample and continuous speed

The same generic setup in ARENA=courtyard (87.700 s, eight PNG) has a fountain and masonry in the lane. For a clear sample I copied the imported project outside git, changed only the fixture's AP far gap in tests/film_pairs.gd:1529 from 9.83 to 12.0 and printed planar torso separation on entry to _ap_release using slide(UP). No game logic or check changes.

`PAIR_SCENE=ap_standard CAST=0 GAP=12 STILLS="$out" AT=0.10,0.27,0.40,0.47,0.53,0.60,1.10,1.53,1.90,2.65 film`

116.705 s, 10 PNG, exit 0. Measured **12.0391 m** at release. Diagnostic wide verified, carrier 3, victim 7, effect 3, hits 3, scale 2, prone true. At native pixel size the orange shaft turns in flight but reads mostly as a bright block head-on. At 1.10 s the ivory figure stands clear just right of a pillar. The red defender tips sideways between 1.53 and 1.90 after the 1.517 s stomp. This extra sample is excluded from default reel counts.

Original checkout, fresh displays per concurrent movie, STILLS/AT/CAST/SECOND/FILM_ENDINGS/GAP unset. Commands `PAIR_SCENE=ap_standard film` and `PAIR_SCENE=ap_ray film`. First timed interval f20–60 standard 57.066–171.405 s (2.86 s/frame), Ray 57.597–173.665 s (2.90 s/frame).

## Continuous Ray

Exit 0 in 685.750 s. AP_LENS profile=render verified=true, physics 120 Hz. Lens/victim 163/163, effect 126, three hits, prone. Held 195 ticks with 187 contacts, release and stop true. 48 spans, 46 contact frames with both fighters in view. Projected length 935.6–1056.3 px. Decoded AVI frames (zero-based) 103/114/123/143/152/176 show bone fragments crossing the endpoint, an unobstructed segmented centre, the falling opponent and the beam gone before the final swipe.

Pixel cross-check on decoded RGB24. Map AP_RAY_PX 103–150 to AVI 102–149 (FILM counter one ahead of drawn). Within ±24 px vertically of the central 60% of each projected segment, 177–208 columns per frame (median 194) contain R>170, G>85 and R−B>80. Zero columns in frames 160–169 against the first ten paths. Colour diagnostic only.

MJPEG 1600×900/30, 264 frames, 8.8 s, PCM16 stereo 48 kHz 422400 samples/channel. Mixed peak/RMS −10.50/−28.28 dBFS. ORDAN_SCORE courtyard_a_own 0.0, courtyard_b_own 7.5. Private AVI SHA-256 `e3b62cf9d5d6adda86074b779e36fd4fdb0e39fba01d3c56955f80c129646fb6`.

## Continuous standard

Exit 0 in 1234.014 s. All three AP_LENS profile=render verified=true at 120 Hz, including paid attribution, budget, queued receivers and drawn response. No early exit on either movie.

| Take | Lens | Victim | Carrier | Effect | Hits | Observed in decoded AVI (zero-based) |
|---|---:|---:|---:|---:|---:|---|
| Wide | 111 | 101 | 9 | 69 | 3 | 75/80/83/91/107/123. Gold flash, gathering bones, stamp, red body tips over. Pillar masks part of the skeleton's head and trunk. Prone true. |
| Close | 123 | 120 | 2 | 48 | 3 | 258/261/266/289/310/335. Short clear view of long bone with gold ends. Smaller walker, swat and recoil. Prone false. |
| Cross | 163 | 126 | 0 | 64 | 2 | 454/467/484/497/551/607. Armed row crossed, entry true, approach 0.966 m. Defender recoils by the post. Fence fades while walker remains. Prone false. |

Cross demonstrates a triggered Wall. Ward and Life counters were exercised in tests, with no separate rendered counter or cover-block claim. Frustum counts include partial occlusion.

MJPEG 1600×900/30, 616 frames, 20.533 s. PCM16 stereo 48 kHz 985600 samples/channel. Mixed peak/RMS −7.18/−28.12 dBFS. ORDAN_SCORE courtyard_a_own at 0.0 three times, courtyard_b_own 7.5 once. Private AVI SHA-256 `ed95102c61bd487d94e4e3f9b540a784c0fa4b7a65043b0b87978cec7257ec85`.

```bash
ffprobe -v error -show_streams "$out/out.avi"
ffmpeg -nostdin -hide_banner -i "$out/out.avi" -map 0:a:0 -af astats=metadata=0:reset=0 -f null -
```
