# Spell readability in the Godot lab

Part 7.2.1 lists two measurable problems with the six-school showcase. The Burst colour test had failed on engine frames and Frost Ray was above its allowed range. These checks cover the six implemented effects on the lab stage. Blades, a separate wall pass and rune trigger review remain open.

## Measure the images

Use Godot 4.7.2, Forward+, with a display. Import the project before running the commands. From the project root, use an empty directory for each shot set. The capture probes expect a 30 fps clock at half speed for the stills. The game runs 60 effect steps per simulated second.

~~~sh
mkdir -p ../shots/burst ../shots/beam
export CAP_W=1600 CAP_H=900 SLOWMO=0.5
SHOT_DIR="$PWD/../shots/burst" VFX_SCENE=burst_matrix godot --path . --fixed-fps 30 -- --probe vfx_burst
python tools/vfx_burst_gate.py ../shots/burst ../shots/spell_burst_cvd.png ../shots/burst.json
python tools/vfx_burst_sheet.py matrix ../shots/burst ../shots/spell_burst_matrix.png
SHOT_DIR="$PWD/../shots/beam" VFX_SCENE=matrix godot --path . --fixed-fps 30 -- --probe vfx_beam
python tools/vfx_beam_ladder.py ../shots/beam
python tools/vfx_beam_sheets.py ../shots/beam ../shots
~~~

For the smaller capture set CAP_W to 960 and CAP_H to 540 and use fresh folders. For reels use SLOWMO=1, 30 fps and `--resolution 1600x900 --write-movie <path>.avi`. Use `VFX_SCENE=burst_reel` for Burst and `VFX_SCENE=reel` for Beam. Use the CUT markers for the edit. The beam reel includes the wood and stone contact shots. The quiet interval after some Burst shots lets loose objects settle. Trim that interval before comparing timing. Keep only the game effects and Ordan music in the review copies.

## What counts

* Burst pools the release and body pixels for each school. A second camera records the matching silhouette, including pieces drawn through SolidDraw. No camera interpolation, ground decals or glow enter the mask. The colour sample itself keeps the display lighting and bloom. A missing beat with an empty mask fails the run. Leftover solid pieces clear at every cut.
* Beam uses the fixed-camera sustain shot and the matching empty reference. The moving recipient's camera shows incoming shapes and cannot provide a stationary background. The cropped Frost sustain tile is a separate check. Use its matching reference resampled to 400×225 with Lanczos.
* The targets allow a deviation of four CIELAB lightness units. The greyscale gap between adjacent schools must reach eight. The lowest pairwise CIEDE2000 distance must reach ten in each vision mode. The percentages below are from the sampled frames. A single frame cannot certify an entire animation.

## Windows capture results

| School | Target L* | Burst 900p | Burst 540p | Beam 900p | Beam 540p |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fire | 84 | 84.4 | 84.1 | 82.2 | 80.7 |
| Ice | 74 | 75.5 | 75.2 | 73.6 | 72.1 |
| Air | 64 | 65.1 | 62.8 | 64.7 | 63.8 |
| Telekinesis | 54 | 55.5 | 54.3 | 56.6 | 55.7 |
| Water | 42 | 39.0 | 39.4 | 38.9 | 38.9 |
| Earth | 32 | 29.4 | 30.1 | 30.3 | 30.7 |

| Test | Smallest grey gap | Normal | Deutan | Protan | Tritan |
| --- | ---: | ---: | ---: | ---: | ---: |
| Burst, 900p | 8.9 | 19.2 | 14.0 | 13.4 | 20.1 |
| Burst, 540p | 8.5 | 19.9 | 14.7 | 11.9 | 20.9 |
| Beam, 900p | 8.05 | 16.75 | 14.82 | 11.90 | 18.41 |
| Beam, 540p | 8.09 | 16.65 | 14.51 | 10.32 | 18.24 |

Frost Ray measured 70.17 in the 400×225 contact sheet crop of its sustained beam (500 selected pixels). In the native Burst body frames, the highest share over L* 95 was 3.44% for ice. Fire fell to 1.36%. Water and stone had 18.02% and 10.02% of their selected pixels at or above L* 85. Stone Ray's bright accent covered 9.50% of the sustained beam at 900p and 8.49% at 540p. Both samples reached the 8% floor.

These measurements close the two numeric checks in Part 7.2.1 for this capture setup. A player still needs to identify unlabelled effects in motion from 12 m under real match lighting. The lab's staged hits, proxy props and controlled camera do not measure reaction time or competitive readability. Check follow-up aim during the [light-hit pose](knockback.md#106-light-hit-at-duel-range-and-remaining-checks) in that pass.

## Mixed Bolts at 12 m

In a duel, the first school launches one physical missile per copy. The second supplies a trail and impact detail. Perfect keeps its ring and pin-line as well as the second school. The projectile's first physical contact triggers the picture. The trials still run their own collision checks and use a draw-only effect. Earth can shed physical fragments on contact.

Run `godot --headless --path . --fixed-fps 120 -- --test test_spell_look_wired,test_spell_cover,test_spell_through,test_spell_vs_spell` after import. The mixed regression draws Fire then Water and Water then Fire through the input controller with a synthetic hand. In the open each registered one hit. With a stone screen two metres before the target, the stone lost health and the wizard took no hit. The test covers an ordinary cast and a Perfect one.

A separate diagnostic supplied clean medium two-glyph recognition results to Grammar and DuelSpells, aiming at a stationary torso 12 m away with a fresh yard for every ordered pair. All 42 mixed pairs and seven doubles created a physical projectile and registered contact. Earth-first casts reported three hit events including fragments. Every other cast reported one. This isolates execution after recognition. It does not measure a human player's success drawing the sequence.

The 49 pairs produced 41 English spell names and 36 distinct primary and secondary visual school assignments. Blades shares Ice's look. In the side-view lab, Fire with Water and Fire with Air both read as an orange missile at full speed. The blue flecks become clearer at impact. Air with Fire has a much clearer pale core. The lab stages its own contacts. Judge gameplay contact in the courtyard. A named combination does not imply a distinct reaction on impact. The primary still controls the Bolt's collision response. Review unlabelled shots at match speed before approving visual separation.
