# AP renderer check

Godot 4.7.2 ed1daf0bf on Debian 13.7, Mesa 25.0.7 llvmpipe, camera `585a7ab9` plus Behemoth `70c981e9`. Run the isolated import and both headless reels in [ap_film_cloud.md](ap_film_cloud.md) first. Keep the same private `$out` and XDG paths. Leave `SCALE3D` unset for the film default of 0.6.

The two GLES3 particle programs used GLSL 330. Both referenced an undefined `emit_subparticle` (673/715 and 677/719), even with `sub_mode=0`. Forcing Mesa GL 4.6 reproduced the failure. Compatibility now compiles a cached variant for mode zero only. Modes 1 and 2 still require a renderer with sub-emission support. Vulkan uses the original shader. The isolated 320×180 probe went from 0 to 892 red pixels on GL 4.5 and 4.6.

```bash
export LP_NUM_THREADS=2
xvfb-run -a godot --path . --display-driver x11 --rendering-method gl_compatibility \
  --rendering-driver opengl3 --audio-driver Dummy --resolution 320x180 --fixed-fps 30 \
  --script res://tests/probe_voxel_gl.gd

capture_ap() {
  mkdir "$out/$1"
  PAIR_SCENE="$2" PAIR="$3" CAST=0 STILLS="$out/$1" AT="$4" ORDAN_MUSIC_TRACE=1 \
    xvfb-run -a -s "-screen 0 1600x900x24 -nolisten tcp" timeout -k 5s "$7" \
    godot --display-driver x11 --rendering-method "$5" --rendering-driver "$6" \
    --single-threaded-scene --path . --resolution 1600x900 --fixed-fps 30 \
    --quit-after "$8" --write-movie "$out/$1.avi" -- --probe film_pairs >"$out/$1.log" 2>&1
}
capture_ap wide ap_standard "" 0.10,0.40,0.47,1.10,1.53 gl_compatibility opengl3 310s 2400
capture_ap rays ap_ray "" 0.10,0.20,0.77,1.40 gl_compatibility opengl3 400s 2400
# Mesa software Vulkan with the lavapipe ICD selected
LP_NUM_THREADS=3 GALLIVM_PERF=nopt capture_ap lightning ap_ray lightning+size 0.10,0.20,1.40 forward_plus vulkan 280s 320
```

Require exit 0, no errors, six verified `AP_LENS` and six `FILM take` per GL reel. Check `AP_STILL` after the firing frame for landed hits, effect and torso in view. For Rays, `samples.both` counts drawn contact spans with both heads and torsos in the frustum. Inspect the PNGs for occlusion. Stills draw 3D only at the requested times and cannot certify continuous coverage.

GL produced 30 wide and 24 Ray PNGs without shader errors. Xvfb GL warned about V-Sync and unsupported screen-space AA. Forward+ produced three lightning frames with no Godot warnings. The wider Ray lens keeps the caster in frame. The Behemoth can overlap the rival during a stomp. The blade is easiest to read in flight, with a small impact silhouette at distance.

Both GL runs of `size+lightning` measured 194 contact ticks versus 195 headless. All three held for 195 samples and landed seven hits. Separately, `run_suites.gd -- vfx_toolkit` loads before the Save autoload. Deferring suite startup outside the checkout reproduced the same object-count failure (2864 to 2990) before and after this change.
