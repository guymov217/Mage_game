# AP film rehearsal on Linux

Use Godot 4.7.2 from the repo root. Base `09df1aa8`. Keep saves, logs and captures outside the checkout.

```bash
set -e
out=$(mktemp -d)
export XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache"
unset PAIR CAST SECOND STILLS FILM_ENDINGS AT
export ORDAN_MUSIC_TRACE=1
godot --headless --path . --import >"$out/import.log" 2>&1
for scene in ap_standard ap_ray; do
  PAIR_SCENE="$scene" godot --headless --single-threaded-scene --path . \
    --resolution 1600x900 --fixed-fps 30 --quit-after 10600 -- --probe film_pairs \
    >"$out/$scene.log" 2>&1
done
```

Require exit 0, no errors, `FILM BAD` or unearned casts. Check 18 verified `AP_LENS` records and 18 `FILM take` lines for standard (wide, close, cross per order), then six of each for Rays. Each needs a clean paid release, matching queued hits and the order's physical response.

`ap_ray` draws a beam and holds the wand through tick 200. The harness checks every sample from tick 6 through 200 at 120 Hz, at least 96 rival contacts, controller release and jet shutdown. Lightning pulses must match extra landed hits. Headless counts describe simulation only.

## Bounded stills with movie audio

For a diagnostic sample on Xvfb with Mesa, keep the same shell environment.

```bash
mkdir "$out/stills"
PAIR_SCENE=ap_ray PAIR=lightning+size CAST=0 STILLS="$out/stills" AT=0.10,0.20,0.80,1.33 \
  LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1600x900x24 -nolisten tcp" timeout -k 5s 90s \
  godot --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --quit-after 320 --write-movie "$out/sample.avi" -- --probe film_pairs \
    >"$out/sample.log" 2>&1
```

Inspect the PNGs and compare the AVI audio with `ORDAN_SCORE` and `data/music.json`. Stills enable 3D only at selected times. `AP_RAY_PX` records post-draw endpoint projections and contact. A continuous render requires at least 30 spans of 240 px or longer and 24 contact frames in addition to the AP lens checks. Projections cannot rule out occlusion.

OpenGL Compatibility on Mesa llvmpipe failed to compile particle shaders (`emit_subparticle`). Vulkan Mobile on software reached the 115 s limit before saving a still. Use GPU hardware for continuous review. Neither the rehearsal nor the sampled images certify an order.
