# Felled Tree independent cloud check

Only `lightning+size` at `fe73910364d5eeb4f9692b27783c384c2349ba98`.
Godot 4.7.2 ed1daf0bf, Xvfb, Mesa 25.0.7 llvmpipe GL 4.5 Compatibility.
Default 0.6 scale, 1600×900 at 30 fps, 120 Hz physics. Private output.
[Combined AP evidence](ap_cloud_results.md) supplies the prior 153 physics
methods, 528 logic cases, 144 first draws and 36 games. Its AP-only games
recorded four Felled Tree releases and two hit events. Those totals are not
new runs here.

**Final result.** All four continuous takes completed with verified
render-profile checks. Physics passed 10/10. Live sound varied across
three direct runs (5/6, 5/6, 6/6). No code changes or roster update.

## Reproduction

After headless import, run from the repo root. Each call uses fresh user data.
The ordinary distance sample used the same film with an external SceneTree
observer logging distances from torso and player camera to rival torso on
frame_post_draw. No observer is used for AP.

```bash
out=$(mktemp -d)
isolate() {
  export XDG_DATA_HOME="$out/$1/data" XDG_CONFIG_HOME="$out/$1/config" XDG_CACHE_HOME="$out/$1/cache"
}
unset CAST SECOND FILM_ENDINGS STILLS AT SCALE3D GAP ONLY PAIR_SCENE
export LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1 PAIR=lightning+size
isolate physics
godot --headless --fixed-fps 120 --path . -- --test test_pairs_felled_tree
isolate sound
ONLY=felled_tree godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound
film() (
  isolate "$1"
  mkdir -p "$out/$1"
  export PAIR_SCENE="$2"
  if [ -n "$3" ]; then export STILLS="$out/$1" AT="$3"; fi
  xvfb-run -a -s "-screen 0 1600x900x24 -nolisten tcp" godot \
    --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --write-movie "$out/$1.avi" -- --probe film_pairs
)
film stillStd ap_standard 0.03,0.10,0.40,0.47,1.10,1.53,2.1
film stillRay ap_ray 0.10,0.20,0.77,1.40,1.9
GAP=12 CAST=0 film far "" 0.03,0.10,0.4,0.9,1.5
```

## Pixel review

AP stages horizontal gaps of 9.83 m (wide, cross, Ray) and 4.18 m (close).
The Bolt is an instantaneous gold zigzag from the wand. At wide angle
the pillar sits left of its path. The dark robe and brief scale change
are harder to read than the electricity. Close shows a bright chest contact,
a white side branch, seven orange floor marks between pale dotted edges
and the red opponent tipping sideways. The arc partly obscures the chest.
Ray's overhead shot separates both bodies and the yellow connection against
dark paving. The 1.90 s sample shows the connection gone.

The separate player-camera run in the market measured 12.036 m torso
separation and 15.544 m camera distance at the first event. At the first
PNG these were 12.026 and 15.498 m. The gold path reads, but the target
is small and moves behind market props. This demonstrates distance
readability of the discharge only. A fall at that range is unconfirmed.

## Focused checks

- Physics passed 10/10 in 494 s, including the paid moving target, reversed
  crumple, restored mass, Size cancellation, late cover clipping both the
  painted strip and the hazard, and a bystander behind cover. The AP Wall
  take is a crossing trap. It does not demonstrate a counter or an obstacle.
- Live sound returned **5/6, exit 1** twice (216 s and 160 s). The first
  paid duel Bolt logged `form.bolt` at 2.05 s but failed `sample form.bolt`
  both times. Lightning cast, Size cast and Size impact were live and 20
  voxels were lost. No diagnosis of audibility follows from an event log.
  In the repeat both Wards lost 28.75 HP with a crack and zero body hits.
  Ray drained 4.616192 additional mana, faded at 49 and stopped at 59
  after release at frame 48. The duel and toad took two Ray hits each.
  See the later repeat below and the [batch result](ap_live_sound.md).
- AVI measurements use ffprobe and decoded stereo PCM sample peaks in
  dBFS. Score checks compare mono 8 kHz mix and local OGG openings by
  normalized cross-correlation, 2 s for A and 0.65 s for B. These check
  presence, not subjective balance or the identity of every SFX.

SHA-256 of private logs

```
physics  5ac5829f1170fd53aa1a13b415c8efc0ad96dfacbe2108dc69cff1d4e9371696
sound    f18132d0a01ce5cde22f7624c5d61aa75240bc7630ac227b168da9b9311c10d0
repeat   469b43649838efe1f8a13cfd2f7871e30f6dea93ee1f988c3c4d21e20032ef32
far      1b66ddc7d29d9382e0e6fa5e9ff706cd389ac40ee28fbfcdf87e7b9fdf785220
stillRay be7da55977c773b7589da0406d4adf7a086856fce84850377b881edd6952de73
stillStd 14c05d3758874185024708ac56ec96aceb509e1dcc7201eac92c6e51edfb3184
```

## Stills checkpoint

Both runs exited 0. All four AP_LENS records were verified with profile
`stills`, 21 standard PNGs in 581 s and five Ray PNGs in 363 s. Each
standard take landed once. Wide and close logged mass landing at 0.325 s
and restoration at 0.525 s. Cross shows orange branching posts going
white, then a gold path and marked strip at the feet. The pillar hides
part of the row. Entry came after 0.982 m approach. Mass landed at 1.575 s.
Ray recorded 195/195 controller contacts, five pulses, six hits, release
and shutdown. Four rendered samples showed contact. These are sparse frames.

Both AVIs carry 48 kHz stereo PCM with no full-scale samples. Standard
peaked at −10.56 dBFS. Three courtyard_a_own starts matched at 0.874–0.890.
The final courtyard_b_own trace is too near the cut for the 0.65 s window.
Ray peaked at −13.41 dBFS, A matched at 0.890 and B at 0.985 at 7.513 s.
Only V-Sync and screen-space AA warnings appeared on GL. No certification.

## Continuous render

Ran `film ray ap_ray ""` and `film std ap_standard ""` with the XDG cache
from stillStd reused. Fresh user data per run. No STILLS, AT, CAST, SECOND,
FILM_ENDINGS, time limit or early exit. Ray frames 20–40 took 75.488 s
before starting standard. Software rendering slowed further under load.

- Standard wide, frames 18 / 65 / 177 (begin / fire / end), passed
  AP_LENS with `profile=render`, `verified=true`. One hit, 112/112 victim
  samples and eight effect frames (68–75). Decoded MJPEG frames 62, 66,
  69, 73, 77 and 84 show the short wand glyph, immediate target connection,
  offset floor warning, then the opponent going over to screen right.
- Ray contact spans ran from frame 96 through 144 inclusive,
  projected lengths 953–1011 px. I decoded the AVI images with frame
  numbers starting at 1. All 49 had gold pixels (R>210, G>130, B<85)
  in all 800 columns x=400…1199 within y=300…639. This measures central
  coverage only. Frames 96, 108, 121 and 144 show unobscured caster and
  target silhouettes with brief overlap of a secondary branch at the
  target. A residual stroke was visible at 150 and gone at 151.

### Ray complete

Exit 0 in 1,759 s. Film take 18 / 94 / 256. AP_LENS `profile=render`,
`verified=true`, 162/162 victim samples, eight effect frames, 49 spans,
49 contacts and 49 with both heads and torsos in view. The live controller
held 195 ticks, contacted on all 195, released and stopped. Five pulses
plus the entry made six hits. Landing occurred at 0.325 s, restoration at
0.525 s. Frames 160, 182 and 255 show the dark lane after release.

258 MJPEG images, 8.600 s, PCM s16le stereo 48 kHz. Sample peak −13.41
and RMS −28.25 dBFS, zero full-scale samples. Trace A / B at 0 / 7.5 s,
mix correlations 0.890 / 0.985 at 0.003 / 7.513 s. No engine errors.
SHA-256 of private outputs

```
ray.avi 87e3f4786df467dfd8edd5da62d87f6157e84ae90734f7c4a2cc5baa794a8f2b
ray.log c8e6e4a7c3830019417eaa52ee4ff5972dfd271ab2c10b2672564c7b5ad1a3b5
```

### Close take and sound follow-up

Close passed AP_LENS `profile=render`, `verified=true`, frames 195 / 243 /
366, one hit, 123/123 victim samples and eight effect frames (246–253).
Frames 244, 247, 251, 254, 258 and 264 confirm the torso contact, branching
arc, disappearing warning and sideways fall. The pillar stays behind him.

The original six-case command **passed 6/6 on a third fresh save**, exit 0
in 116 s after the Ray movie finished. Duel Bolt captured `form_bolt_1.wav`
on SFX. Bolt / Ray removed 20 / 27 duel voxels and 579 / 472 toad cells.
Both Wards played the crack, lost 28.75 HP and took zero body hits. Ray
fade and stop were frames 49 and 59 in all three cases.

Between the second and third attempts a separate 116 s diagnostic also
passed 6/6. An external SceneTree observer read the players on physics
frames without changing the probe. The 152 ms Bolt sample was playing
at 96 ms on first observation. Two ticks later it was no longer playing
while SoundDirector still considered it busy. The probe requires both.
This suggests wall-clock sensitivity. The cause of the two earlier misses
is unproven. The diagnostic is excluded from the three ordinary attempts.

```
observer log SHA-256 6853785e3419e58eb7fb2c802f6f5945726030c8e7599f78b7dc9c5e142f8171
third log SHA-256    acf96d07d0df79bc5ba334cddfeef182bdf1419f48fb78199bb02793cdf784a6
```

### Standard complete

Exit 0 in 2,852 s. All three AP_LENS records had `profile=render` and
`verified=true`. No FILM BAD or engine errors. Cross 385 / 432 / 595
recorded one hit after entry, 163 lens samples, 125 victim samples and
nine effect frames (471–479). The victim counter requires a struck limb
and begins at contact. Its first 38 frames precede the hit. Frames 435,
458, 469 and 471 show the orange row arming white, the approach and then
contact. A pillar masks part of the right side. The strip and recoil stay
readable. At 510 the row has vanished and the rival is down. At 540 and
588 the rival stands again. The counter and late solid cover were tested
in physics only.

597 MJPEG images, 19.900 s, PCM s16le stereo 48 kHz. Sample peak −10.56
and RMS −28.14 dBFS, zero full-scale samples. A matched at 0.003, 5.945
and 12.238 s (0.874–0.890). The last B transition was traced only.
SHA-256 of private outputs

```
std.avi 622817b7c30de1448e79f363aa2cdb9b3e27ba391287b7a91b2eda8fba961fff
std.log c5253a9364701f0bc764ed9c7cb15e33e322a680484b1eb1b5e4686600eb3f5d
```
