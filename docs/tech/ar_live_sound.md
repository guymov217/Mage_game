# AR live sound

Managed Linux, Godot 4.7.2 ed1daf0bf, AR integration `23e58e4dc6974489ff78c40e12e3ed07380e866c`. Reused the imported checkout. Run from the project root.

```sh
run_ar_sound() (
  d=$(mktemp -d)
  export HOME="$d" XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
  time godot --headless --single-threaded-scene --fixed-fps 120 --path . -- --probe ar_live_sound "$@"
)
run_ar_sound ar_seam,ar_bigfoot,ar_cushion,dusk_spire,hopvine,red_lens
```

Omit arguments for all six in book order. Optional selectors are comma-separated IDs, then `bolt|beam|all`, then `duel|ward|toad|all`. Each AR_SOUND row reports one scenario, including elapsed milliseconds and error labels. Any failing case makes the process exit 1.

## Observations

One fresh scene per case. The AP fixture draws with a practised controller, pays once, re-aims and fires manually. Size-first Ward Bolts use the AP 10.5 m lane and 0.36 stroke. Bigfoot and Seam Ward Bolts hold 0.25 s before the flick. The moving alchemy toad uses campaign draw-then-aim and a protected caster. The probe matches the exact trial, body, part, acceptance, lost cells and body response. Impact cues must match the payload, source slot, target slot or creature ID and receipt time. Players must be busy, playing on SFX and using the corresponding bank stream.

A Bolt must produce one owned first collision and no loop. Ray must stay held with the original looping player for 48 ticks, drain the appropriate resource, connect during the hold and fade to a stop. Geometry may start on the first physics step after the press. Ward requires a single strike crossing the first crack threshold, live crack playback and no body hit, hole, cell loss, impact sound or pair response.

## Run history

Wall times include startup and overlap. Each run exercised the same 36 unique combinations.

- Initial AP-style sampling, 618.978 s, 33/36. Bigfoot and Seam uncharged Bolts each took exactly 25 HP from 100. The first Ward crack requires HP strictly below 75. Both blocked cleanly. Seam Ray on the toad missed the two opening one-shots at the first frame sample.
- Charged Ward drawings and explicit projectile checks, 735.811 s, 35/36. Both charged Bolts registered ×1.3 and cost 42.25 Ward HP, with the crack playing. The same Seam Ray sampling failure remained.
- The final probe also samples the players synchronously at the press. In Seam Ray versus the toad, the Blood attack and Beam gesture were both playing with the loop. The next frame arrived 1448.433 ms later in wall time, longer than the 336 and 380 ms source files. Only the loop was still playing then. This cloud frame delay warrants separate performance investigation.

## Final run

36/36 in 601.393 s, exit 0. Each row passed six cases. Paired measurements give Bolt / Ray. Times sum the six scene observations per pair, excluding startup. Loss is the observed voxel count difference, not an expected constant.

| Pair | Seconds | Duel loss | Ward HP spent | Toad loss | Response on exposed targets |
|---|---:|---:|---:|---:|---|
| ar_seam | 148.917 | 11 / 42 | 42.25 / 37.50 | 739 / 571 | 3 lip cells on wizard, anchored pace 0.78 on toad |
| ar_bigfoot | 93.371 | 21 / 15 | 42.25 / 28.75 | 900 / 525 | Owned limb ×1.4 and increased mass |
| ar_cushion | 63.151 | 19 / 19 | 25.07 / 28.75 | 639 / 318 | Pod contains its midpoint with positive vertical extent |
| dusk_spire | 67.200 | 15 / 14 | 29.69 / 28.75 | 453 / 230 | Sight blocked across plume and clear above |
| hopvine | 69.013 | 14 / 14 | 29.69 / 28.75 | 446 / 212 | One limb in a valid movement binding |
| red_lens | 61.491 | 9 / 3 | 29.69 / 28.75 | 402 / 328 | 0.18 stagger, shallow bleeding on wizard |

- 18 owned Bolt collisions. All 18 Rays held the same live loop for 48 ticks, began fading at tick 49 and stopped at 59. Four showed geometry for 47 ticks and fourteen for 48.
- 152 live bank playbacks including 26 attributed impacts for 26 accepted receipts across 24 exposed cases. Red Lens Ray had two receipts per exposed target. All 12 moving trials displaced horizontally by at least 0.136 m before firing.
- 12 separate live Ward cracks and zero phantom injuries. Seam Ray versus the toad paid 7.5264 blood and drained another 3.01056 during the measured hold.

Headless observations cover player activity and stream identity. They do not assess speaker output, perceived mix, or realtime performance. The pod check covers volume, not a second projectile entering it. No full gate, bot, film or first-draw suites were run here.
