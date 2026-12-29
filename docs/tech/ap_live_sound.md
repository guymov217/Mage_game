# AP live sound and Ray hold

Base `70c981e9e042703add34b29b3a2cc3198298db50`. Run in the imported project with Godot 4.7.2.stable.official.ed1daf0bf. The probe uses the per-process throwaway save from Save. It exits nonzero on a failed case, script error or empty selection.

```sh
cd /workspace/Ordan-AP
godot --version
time godot --headless --fixed-fps 120 --path . -- --probe ap_live_sound > /tmp/ap-live.log 2>&1
grep -E '^AP_TOTAL|ERROR|WARNING|errors=\["' /tmp/ap-live.log
```

For one order, prefix the Godot invocation with `ONLY=waxing`. Each AP line includes JSON with the school and form timestamps, sampled filenames, wizard name, impact keys, trial, costs, physical loss and observed frame indices. Check the total as well as the exit code.

## What the probe checks

- A fresh duel or live alchemy toad room per case. Strokes go through the virtual hand and recognizer. The campaign caster uses `draw_then_aim = true` as in AcademyCourse. One manual paid event must own the exact pair, form and source. Each trial maps back to that same event.
- The caster plays lead, delivery and delayed answer in order. A body impact may precede the answer. The probe matches the bank stream to a playing SFX player for each cue and counts distinct playbacks even on pooled players. The trial director rebuilds the AI hit with slot -1. Its trial and limb establish the receiver. Audio uses the original slot and creature instance ID. Duel impacts use the rival slot.
- Accepted body hits require target-specific contact, the cast's struck and affected evidence and actual cell loss. A raised Ward must pay one strike and play a live SFX crack, with no body hit, impact sound, cloth opening, voxel loss or paid rider. Physical Bolts can stop on the pane before reaching PairCast. Rays also mark the target blocked.
- Ray means `beam`. The same looping WAV must stay on the paid caster for 48 consecutive frames (0.400 s), with mana drain and contact before button release. The probe checks negative fade rate, decreasing envelope, channel removal and playback end or player reuse within the 120-frame observation. Headless routing cannot establish perceived loudness or listening quality.

## Fixture findings

The first full pass at 5 m with 0.23 strokes produced 35/36 in 101.614 s. Waxing Ray hit only cloth. Three size-first Bolts cost exactly 25 Ward HP, leaving 75. The first crack requires strictly less than 75. The final probe requires that sample too. A 10.5 m lane lets the Waxing Ray grow, and 0.36 strokes at 10.5 m give Behemoth, Waxing and Spark Fork Bolts enough momentum against the Ward. Those four checks passed together in 31.511 s. All other cases retain 5 m duel lanes or the creature room spawn and 0.23 strokes. No game thresholds or sound events changed.

## Final cloud run

`AP_TOTAL 36/36`, exit 0 in 100.623 s at 120 Hz. No script errors or warnings. The 24 damaging cases produced 28 accepted hits and 28 matching live impacts. Felled Tree and Spark Fork Rays each hit twice per unshielded target. All 12 blocked cases played `cast_ward_crack_1.wav` and produced zero body impacts. The 154 SoundDirector playbacks (108 release layers, 18 loops, 28 impacts) plus 12 Ward samples were observed on SFX.

In all 36 cases the payload answered 75 ms after the lead. In 14 the first body impact preceded that answer. For example, Felled Tree Bolt on the rival played lightning and form at 2.042 s, size impact at 2.042 s on `impact:0:1`, then size cast at 2.117 s. All 18 Rays made contact by frame 2. Release was frame 48, fade first observed at 49 and the loop ended by 59 (91.7 ms after release).

Frame 0 is the first observation after pressing fire. Triples give duel / Ward / toad. A single mana value applies to all three. Held drain is additional mana. Damage columns show losses. Toad m measures horizontal travel during drawing. Body samples give duel / toad.

| Order | Form | Mana | Held drain | Duel voxels | Ward HP | Toad cells | Toad m | Contact frames | Body samples |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| bone_porter | Bolt | 28.8512 | 0 | 12 | 25.0704 | 499 | 0.223 | 22/22/21 | 1/1 |
| bone_porter | Ray | 11.54048 | 4.616192 | 17 | 28.7500 | 248 | 0.368 | 0/0/2 | 1/1 |
| behemoth | Bolt | 28.8512/45.08/28.8512 | 0 | 10 | 29.6904 | 321 | 0.232 | 21/47/20 | 1/1 |
| behemoth | Ray | 11.54048 | 4.616192 | 11 | 28.7500 | 144 | 0.396 | 0/0/2 | 1/1 |
| waxing | Bolt | 25.088/39.2/25.088 | 0 | 8 | 29.6904 | 260 | 0.179 | 24/52/22 | 1/1 |
| waxing | Ray | 10.0352 | 4.01408 | 39 | 28.7500 | 223 | 0.243 | 0/0/2 | 1/1 |
| felled_tree | Bolt | 28.8512 | 0 | 20 | 28.7500 | 579 | 0.176 | 0/0/2 | 1/1 |
| felled_tree | Ray | 11.54048 | 4.616192 | 27 | 28.7500 | 462 | 0.247 | 0/0/2 | 2/2 |
| spark_fork | Bolt | 28.8512/45.08/28.8512 | 0 | 15 | 29.6904 | 486 | 0.186 | 23/49/21 | 1/1 |
| spark_fork | Ray | 11.54048 | 4.616192 | 16 | 28.7500 | 288 | 0.387 | 0/0/2 | 2/2 |
| hanging_lens | Bolt | 28.8512 | 0 | 14 | 28.7500 | 621 | 0.151 | 55/55/51 | 1/1 |
| hanging_lens | Ray | 11.54048 | 4.616192 | 19 | 28.7500 | 304 | 0.460 | 0/0/2 | 1/1 |

Probe SHA-256 `1638edbb5c5cc0aeed35efac3eafc881d6671129b890f996b29aa3569e21b6d2`. Cloud log `/tmp/ap-live.log` SHA-256 `ebde589707da30b6250cac941cf921d502cad3980a67946d4b78523692c753ae`. The log is temporary. Instance IDs and sample takes can vary.
