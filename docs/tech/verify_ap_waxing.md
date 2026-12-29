# Waxing · independent cloud check

Only `size+blades`, checked base `fe73910364d5eeb4f9692b27783c384c2349ba98`.
Godot 4.7.2 ed1daf0bf, Xvfb, Mesa 25.0.7 llvmpipe GL 4.5 Compatibility.
Private output outside Git, separate XDG data/config/cache paths per process.
[Published batch](ap_cloud_results.md) supplies the combined 153 physics methods,
528 logic tests, 144 first draws and 36 games. Those totals were not rerun here.

```bash
godot --headless --single-threaded-scene --path . --fixed-fps 120 -- --test test_pairs_waxing.gd
ONLY=waxing godot --headless --path . --fixed-fps 120 -- --probe ap_live_sound
unset CAST SECOND FILM_ENDINGS SCALE3D GAP STILLS AT
export PAIR=size+blades LP_NUM_THREADS=2 ORDAN_MUSIC_TRACE=1
# Set PAIR_SCENE and unique output name n per run. Export STILLS and AT only for samples.
export PAIR_SCENE
xvfb-run -a -s '-screen 0 1600x900x24 -nolisten tcp' godot --display-driver x11 \
  --rendering-method gl_compatibility --rendering-driver opengl3 --single-threaded-scene \
  --path . --resolution 1600x900 --fixed-fps 30 --write-movie "$out/$n.avi" -- --probe film_pairs
```

## Samples

Default 0.6 scale, 120 Hz physics. All four AP_LENS rows verified under
`stills`. Times below are AT in seconds with STILLS set to the PNG directory.
Elapsed times include concurrent jobs. Only sampled frames establish visibility.

- ap_standard (205 s), 0.10,0.20,0.30,0.40,0.47,0.60,1.10,1.53 per take.
  Wide, close and cross each hit once, first response frames 72/238/461,
  depth peaks 0.270/0.1722/0.23656. Bright curved white edge, orange underside
  and block trail stand out against the dark aisle. Wide impact is fleeting.
  Close shows the blade beside the wand hand, torso leaning back then recovering.
  Cross shows orange teeth arming white/red and a turn on entry (0.982 m approach).
  The body and column obscure part of the row. This is a trap crossing, not a cover test.
- ap_ray (136 s), 0.10,0.20,0.47,0.77,1.10,1.40,1.53,1.75.
  Seven visible spans with contact, then clear. Growing crescents read distinctly
  overhead, the last partly masks the robe. 195/195 contact ticks, released and stopped.
- Stock placement gaps 9.83 m and 3 m are not camera distances. Supplementary
  wide only (81 s, CAST=0, standard times through 1.10), external scene extending
  film_pairs via --scene. In frame_pre_draw set RenderingServer.camera_set_transform
  on the active RID along the original victim torso sightline, restore post-draw.
  Seven camera-to-torso distances 12.000 ±0.000002 m, torso separation 10.03–10.67 m.
  Frame 72 originally 13.448 m. Flight clear at 12 m, fine wound detail unresolved.
  Rejected a first node-only adjustment whose first PNG matched stock byte for byte.
  The RID sample changed framing. Neither camera experiment is a continuous run.

Paid sound 6/6 in 66 s (Bolt and Ray × duel, Ward, toad). Both Wards cracked
with no victim impact event or loss. ffprobe found stereo 48 kHz PCM16 in both
MJPEG AVIs. ffmpeg astats overall peak/RMS dBFS standard −9.23/−27.83,
Ray −14.03/−28.37. ORDAN_SCORE logged courtyard_a_own in both and B at 7.5
on Ray. Compared the first 3 s of A from the project to each decoded mono 8 kHz
mix at maximum cross-correlation, Pearson r 0.895/0.828 respectively.
No listening test. B checked separately in the continuous Ray below.

SHA-256, PNG rows computed with `sha256sum "$n"/*.png | sha256sum` from output root.

```
e1a4f59e6e5e5266235ba02235514def6389a4b2fafca50395997257c128841a  stillstd (24)
dfc76321d8b806a9b74544cf68bb859b606b629b798d51e6e74bc7aaf562a358  stillray (8)
992e1a1bda946b9c37f84e94d453fe5f7236422b92ce3bfd2065dc6fcad294aa  stillcam (7)
c1406a5d7491668af06f2fc9da08182ed70d28c33ea5d257a45c59a02f6b5f31  stillstd.avi
4133944b89ef0ba3d5c47b2c3664dfab6c418f51a64dc9bd38d11ec0e2ce98dd  stillray.avi
3941d9e40e99b7a8d8a828c3308027f8732062b469a943bfb50e5e81646e5342  sound.log
```

## Physics

Initial default-worker run stalled after Wall and was terminated after 373 s.
Reran the exact suite in a private copy of the imported checkout with the
ap_cloud.py threading setting (override.cfg, [threading] worker_pool/max_threads=1)
and single-threaded scene as above. **9 passed, 0 failed** in 129 s. Includes
eight forms on duel and moving toad, other seat, Ward and reverse contraction.
Earth intercept uses a scripted Earth touch on a real projectile. Only the longer
Bolt finished the staged prior shin fracture (10.74 vs 4.75 m setup gaps).
These counter and fracture results are physics evidence, not movie shots.
Log SHA-256 `dad095abde4ce197b6e4f944cd6e59c3d5a89bee0215eeac66d8704c8b51429f`.

## Continuous capture

Same launch, STILLS and AT unset, no frame limit. Frames 40–80 took 121.3 s
standard and 117.3 s Ray in parallel. Frame indices for decoded AVI samples
below are zero-based. AP_LENS numbers use the engine log.

Wide passed (render, verified=true). Take 18/59/171 (start/fire/end),
112 lens samples, carrier 10, victim 100, one hit, effect 72–86, peak 0.270.
AVI frames 59/62/66/69/70/71/73/85 show the crescent clearing the pillar
on its right, spanning the red figure then disappearing between 70 and 71.
Recoil is subtler than the bright flight.

### ap_ray complete

Exit 0 in 879 s. AP_LENS render verified=true, take 18/88/250, one paid hit,
peak 0.165, 195/195 contacts, 1.675 s, released and stopped. 162 lens samples,
49 spans with contact and both endpoints, projected length 964–1024 px from
AP_RAY_PX frames 90–138. AVI 86/90/98/112/130/136/138/145 show the change
to overhead, clear gaps between successive crescents and the far edge overlapping
the figure. The pillars do not break the path. Clear at 138, slight movement
and particles at the feet, no knockdown.

252 MJPEG frames (1600×900, 30 fps, 8.40 s), stereo PCM16 48 kHz, 403200 frames.
Peak/RMS −14.03/−28.37 dBFS. Trace A at 0 and B at 7.5. A r=0.828.
Only 0.9 s remained for courtyard_b_own, so compared three 350 ms windows
starting at 0/200/400 ms in B. All aligned at the same mix offset 7.512625 s,
r=0.984–0.985. File SHA-256 below.

```
9ff31c62f58ee7110f2fe7618e90fd54677343ca103932f230839bb6d12aea8f  movieRay.avi
57ebd46d4957ec17480da6bbe441b012565045bf873d499bf237478a0c89a585  movieRay.log
```

### ap_standard close

AP_LENS render verified=true, take 189/231/354, 123 lens samples, carrier 3,
victim 120, effect 235–248, one hit, peak 0.1722. AVI frames
231/233/234/236/237/244/258/285 show the edge reaching the wand-side
sleeve, brief local illumination, a backward lean, scattered debris by the
feet and recovery. Large trail blocks stay mostly left of the body.

### ap_standard cross and completed file

Exit 0 in 1514 s. Cross AP_LENS render verified=true, take 373/414/577,
162 lens samples, victim 125, entry=true after 0.982 m approach, one hit,
effect 453–467, peak 0.23656. AVI 416/434/446/454/459/463/479/522 show
orange placement changing to white/red before entry, recoil, a tumbling hat,
then the row clearing. The body and pillar partly hide the nearest contact.
No rendered Earth or Ward interception in these takes.

579 MJPEG frames (1600×900, 30 fps, 19.30 s), stereo PCM16 48 kHz,
926400 frames. Peak/RMS −9.23/−27.83 dBFS. Three A starts in the trace,
matched in the mix at 0.003/5.742/11.843 s (r=0.848/0.772/0.895).
Both continuous files decoded fully with `ffmpeg -v error -xerror -i "$avi" -f null -`.
All four continuous rows passed the original render checks. Driver warnings
for unavailable V-Sync control and screen-space AA. No gameplay changes.

```
af78b0b0e2f45c0e4d0430628abba90c9f3b57a8cdb013614eb2b4fa7f1da4c5  movieStd.avi
b91a6cd81775dbfd57635334b9866291fd578fc21ca6eed9d9bd99c798e72eb1  movieStd.log
```
