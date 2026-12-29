# Hanging Lens · independent AP check

Only `levitation+size`. Checked source `fe73910364d5eeb4f9692b27783c384c2349ba98` from
`game/cloud-ap-checked-2026-12-29`. Managed Linux, Godot 4.7.2.stable.official.ed1daf0bf,
imported cache reused. No gameplay, fixture, project or asset edits. The logs and media stay
outside Git. Wall times include startup and overlap under CPU contention.

## Independent checks at 120 Hz

Each invocation had a fresh temporary HOME and separate XDG data, config and cache.

```bash
godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --test test_pairs_hanging_lens.gd
ONLY=hanging_lens godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound
```

- Physics passed 10/10 in 239 s, exit 0. Includes eight forms, moving toad, other seat,
  Ward, coat attribution, bot offers, shots from both sides through three apertures,
  Waxing, reverse and Size cancellation, Gravity drop and same-step cover priority.
  The Gravity test dispatches the contact to a live lens. Cover uses a real static body.
- Sound passed 6/6 in 114 s, exit 0. Paid Bolt 28.8512, Ray 11.54048 plus 4.616192
  held drain. Duel / Ward / toad first contact frames were 55/55/52 and 0/0/2.
  Duel loss 14/19 voxels and toad loss 548/304 cells for Bolt/Ray. Four receiver-specific
  Size impact samples. Both Wards lost 28.75 HP, played the crack and took zero body hits.
  The three Ray loops ran through release at frame 48, faded from 49 and stopped at 59.
  This checks playing streams on SFX separately from the movie mix.

SHA-256 for the local inputs and captured logs

```
fbaf16ee781131c6ae174d38dd82a4a4ed805f7ea1910fd859dd16ab9bdd974c  hanging_lens.gd
64d6b106818c011c5f48e7236bdc9b9fa53a122b34d0b53164145ba864604e50  hanging_lens_art.gd
e248c36f99122a65aff1c149130bf3e2e29761720559a300394a18cd22221035  film_pairs.gd
3f77912b0e0b1fd471d4dfb8781f124a44f570a7d28119ba17d2224ff13a6b5d  test_pairs_hanging_lens.gd
1638edbb5c5cc0aeed35efac3eafc881d6671129b890f996b29aa3569e21b6d2  ap_live_sound.gd
a9d8e6e71e1fcd3603e00e76be0edc6be609b687c127f2b4756bc7efd37e6076  physics.log
5e7bffdf8b2d3325e870f6b379915a29fefa5977d22813f180e5dd060e8883cf  sound.log
```

[Published batch](ap_cloud_results.md) supplies the scoped 153 physics, 528 logic,
144 first releases and 36 bot games on its documented A/B revisions. In the AP-only
pool Hanging Lens had five launches and zero hit events. These totals were not rerun here.
See also [integration review](ap_review.md).

## Capture setup

Xvfb was absent. Automatic review rejected the external package download. Used installed
Xorg with its dummy video driver on separate private displays, depth 24, 1600×900, TCP
disabled. Two early attempts sharing a display reported X11 NO GRAB and were stopped.
Mesa 25.0.7 llvmpipe OpenGL 4.5 Compatibility warned about V-Sync and screen-space AA.

```bash
unset CAST SECOND FILM_ENDINGS SCALE3D GAP STILLS AT
export LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1 PAIR=levitation+size
# DISPLAY points at one private server. Each name has its own fresh save.
film() {
  PAIR_SCENE="$1" godot --display-driver x11 --rendering-method gl_compatibility \
    --rendering-driver opengl3 --single-threaded-scene --path . --resolution 1600x900 \
    --fixed-fps 30 --write-movie "$out/$2.avi" -- --probe film_pairs
}
mkdir -p "$out"/{standard,ray2,distant2}
STILLS="$out/standard" AT=0.10,0.40,0.47,0.77,1.10,1.53,2.2,2.9 film ap_standard standard
STILLS="$out/ray2" AT=0.10,0.20,0.47,0.77,1.10,1.40,1.70 film ap_ray ray2
GAP=12 CAST=0 STILLS="$out/distant2" AT=0.1,0.4,0.77,1.10,1.53,2.2 film "" distant2
```

Default 3D scale 0.6. AP sets initial X separations to 9.83 m (wide, cross, Ray)
and 4.18 m (close). The extra generic player view starts at 12 m along X and 0.9 m
offset along Z, about 12.034 m planar. Movement changes the range. These are spawn
distances, not measured camera-to-skin distances at impact.

## Sampled pixels

The stills profile renders selected PNGs. Its AVI supplies audio, with sparse or blank
video between samples. Read the PNGs separately. Per-take observations follow.

- Wide Bolt f64 release. At +0.10 the hat partly masks the white segmented shutter.
  The orange and violet edge stays distinct against the dark column. At +0.77 the
  shutter crosses the body. At +1.10 it has opened around the red robe. Body detail
  is hard to separate through the bright rim. Park and hit at 1.008 s.
- Close Bolt f241 release. Park and hit at 0.325 s. At +0.40 and +0.47 the near
  iris overlaps the wand side and clips at the bottom. The widened shoulders,
  backward tilt, departing hat, foot debris and return to upright read much better
  here. The lens moves out of the left edge while the body returns to normal size.
- Ray f93 release, 7 PNGs, verified stills. Bright undulating orange and white
  strand through the vertical iris to the chest. Both players visible. At +1.70
  the strand is gone and the gate remains. 195 held ticks, 187 contacts, one hit,
  released and stopped. Six sampled spans, five with contact and both bodies in view.
- Extra market shot, 5 PNGs, 176 s elapsed. The shutter is still distinct at +1.10
  against the striped stall and open at +1.53. The rim hides part of the small
  silhouette. The stock take ends at f115 after release f64, before +2.20.
  Generic probe reported parked, measured, scale_hit, pressure and paid_off.
  This angle has no AP verifier.

Checked audio via ffprobe and ffmpeg. All AVIs below have MJPEG 1600×900 at 30 fps
and stereo PCM signed 16-bit 48 kHz. Decoded float amplitude and computed sample peak
and RMS across channels in dBFS. Zero rail samples. To verify the actual score, decoded
the mix and local Ordan OGGs to mono 8 kHz and maximized normalized cross-correlation
of each opening 750 ms across the mix. A/B refer to courtyard_a_own and courtyard_b_own.
The Ray trace switches at 7.5 s, so a three-second B window would exceed the recording.
No subjective listening or true-peak test.

| Stills run | Frames | Wall s | Peak | RMS | Score match (offset s) |
|---|---:|---:|---:|---:|---|
| Ray | 257 | 218 | -13.56 | -28.21 | A .935 (.003), B .985 (7.513) |
| Standard | 594 | 490 | -9.75 | -28.14 | A .935 (.003), .919 (5.913), .930 (12.174) |
| Market | 117 | 176 | -13.15 | -28.11 | A .936 (.003) |

Standard traces B near the end with too little time for that window. No B match claimed.
All three runs exited 0 without logged errors. Standard had 24 PNGs and three verified
stills records. Cross Wall f429 release shows diamonds becoming interlocking irises,
partly obscured by a pillar on the right. Landed at 0.567 s, clear approach and entry,
first pressure at 1.367 s. Hat comes off and defender pitches back. This crossing
does not demonstrate a blocked cast. See the separate cover and Ward checks above.

SHA-256 in order of AVI, log and PNG manifest (from the private output directory,
`sha256sum "$id"/*.png | sha256sum`)

```
standard
95e7914769ea4aca606a67365b5229c55f37b1c6fddc69d90801354581cd805f
30be33693a9b6b3bb785c3451bd277632c4ece2883bd87493686c14f632f6847
ec94a0befee4fb35d5221723848678281b987c38cfd94a05d8702aecc7adad3d
ray2
346dd614cbb5316b30ce25f1f44cd42bdcdf7872e912df61124550c46b5e434c
fd2ce4d29c60e07663abda3a39dde5a375b23e0597b7db3b6758cfa01ff575f9
637043ddd009506a3bea26e19d1a55d25057748b007a22fa1b58eb7b6f9088b5
distant2
df3462e94894acb63a8cddb4f3dd6db72639592a59a794e04a7571ad75b9e6a4
3f908988d41e177677db6d348d26954fc3b587cfd6fa6bc266460a276159ded5
a98f30dbb6e8e7ce625d769cf16cfe1874bb9caf9c7ed2b7c2372ad4bc293f72
```

Continuous verification pending at this checkpoint.

## Continuous capture timing

```bash
unset STILLS AT CAST SECOND FILM_ENDINGS SCALE3D GAP
# Parallel runs on separate displays and fresh HOME/XDG roots.
# Each reuses its corresponding stills Mesa shader cache.
MESA_SHADER_CACHE_DIR="$standard_cache" film ap_standard fullstandard
MESA_SHADER_CACHE_DIR="$ray_cache" film ap_ray fullray
```

No time or frame limit. First speed check from the probe's FILM clock in seconds

| Run | f20 | f40 | f60 | Throughput f20–60 |
|---|---:|---:|---:|---:|
| Standard | 84.390 | 167.602 | 259.059 | 0.229 fps |
| Ray | 81.200 | 167.640 | 251.846 | 0.234 fps |

Both logs showed 59 frames drawn at f60. These timings measure software rendering
on this host. Encoded cadence remains fixed at 30 fps.

## Continuous Ray

Exit 0, no logged errors, 1,408 s wall for 257 frames (8.567 s).
`AP_LENS profile=render verified=true` at 120 Hz. Take 18/93/255 (start/fire/end).
One attributed paid hit, peak body mass gain 10.9112 kg, 195 hold ticks, 187 contacts,
1.675 s, released and stopped, parked at 1.683 s. Lens/victim samples 162/162,
45 effect frames within f95–141. Of 49 spans, 47 registered contact and all 47
included both heads and torsos in the camera frustum.

Inspected decoded AVI frames (zero-based n). At n93, 95, 114, 120 and 142 the
bright corrugated strand runs through the tilted gate and reaches the rival.
The pillar behind the iris leaves the path clear. Both ends stay readable.
At n143 and 150 the gate hangs alone, with particles by the rival's feet.

Additional pixel check on the completed AVI using ffmpeg RGB24. For each AP_RAY_PX
line f95–143, sample AVI n=f−1. Projected endpoint separations 973–1052 px.
For each integer column from rounded start x up to but excluding rounded end x,
look within ±40 rows of the rounded linear interpolation for R ≥ 200 and G ≥ 70.
Across 49 frames the bright column fraction was 97.70% minimum and 99.90% median.
On n143 the same final corridor gave 10.76%. This descriptive check also counts
the bright rim and costume details. It does not change the probe's pass criteria.

PCM 411,200 stereo frames, peak −13.56, RMS −28.21 dBFS, no rails.
A .935 at 0.003 s, B .985 at 7.513 s. SHA-256

```
89ad6221ce90f5a6113b73e51ebc783e4d8fc16d5d125c3f1fb0729a2d1f2c52  fullray.avi
d4d08804c16ecabe38b17f900c6ed40aea68cc8b57e455f00ac3c072f12646ad  fullray.log
```

The two spans with no contact flag were f100 and f101. A drawn line can persist
between physics contacts.

## Continuous Standard

Exit 0, no logged errors, 2,442 s wall for 594 frames (19.800 s). ffprobe
`-count_frames` decoded all 594 Standard and all 257 Ray frames. All three
Standard takes returned `AP_LENS profile=render verified=true` at 120 Hz.
Each had one queued, paid, attributed hit and a 10.9112 kg peak body mass increase.

| Take | Start/fire/end | Lens/victim samples | Effect frames | Pressure / restored (s) |
|---|---|---|---|---|
| Wide | 18/64/176 | 112/82 | 48 (95–142) | 1.008 / 2.600 |
| Close | 194/241/364 | 123/114 | 47 (252–298) | 0.325 / 1.917 |
| Cross | 383/429/592 | 163/122 | 48 (471–518) | 1.367 / 2.958 |

Effect counts require the tracked focus and torso inside the frustum. The separate
carrier counter stayed zero. This pair flies its own iris. The probe applies the
close carrier gate only for the projectile path. The reported range field is unused
for this order. See the measured setup geometry above.

- Wide n66/77/91/95/97/111. The segmented disk travels right of the pillar,
  briefly covers most of the rival at n91 and opens by n95. The aperture is easier
  to identify than the change in torso size at this distance.
- Close n242/248/250/254/263/274/290/300. Separated pale blades and rim enter
  from the left. The rim briefly hides the wand arm. Shoulder enlargement, recoil,
  hat separation and recovery remain visible beyond it.
- Cross n432/447/464/469/472/489/515/540. The row fills out before entry.
  The pillar interrupts the far-right opening, leaving the defender and adjacent
  apertures readable. Armed crossing passed with approach 1.197 m. The hat comes
  loose after entry, the figure staggers and the row has cleared by n540.

PCM 950,400 stereo frames, peak −9.75, RMS −28.14 dBFS, no rails.
A .935/.919/.930 at 0.003/5.913/12.174 s. The final B trace has only about
0.13 s left. A separate 100 ms comparison in the last 250 ms gave .753 at
19.673 s, suggestive but too short for the 750 ms comparison. SHA-256

```
4a7a89c6d737e0c0a6b5ae389c88e995ad9fd858e5604c649a88fd765c40cd80  fullstandard.avi
eff617b0c4c0eb0a8e455447b5b3db04ca671e60c0cadb27e2dcc9643cb9a53a  fullstandard.log
```

Both continuous runs completed naturally on Xorg dummy. Xvfb remains untested.
Only the extra generic stills run covers the longer starting separation.
Gravity, blocked casts and same-step cover were checked separately from the movies.
