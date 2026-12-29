# Arcane + Size · Bigfoot

Base `fe73910364d5eeb4f9692b27783c384c2349ba98`. Only `arcane+size`. The paid hit binds one live part after HitQueue or the trial director confirms the receiver. One control window lasts at most 1.8 s on an opponent. A held Ray needs continued contact. Space and Size release it without erasing immunity. Imbue braces the free hand against a frontal direct hit and can answer the actual attacker within 3 m.

The wizard rig carries hands on forearms and boots on shins. Size changes that part's drawn flesh and clothing by ×1.4 or ×0.7, and its rigid mass by the cube of that factor. Joint anchors, collision hulls and the damage grid retain their rest dimensions to preserve cuts and severing. The arm motor trails or reaches short and a leg takes a shorter step. This replaces the matrix's stroke-speed penalty. Wand, cursor and recognition stay unchanged. The bank supplies cast-lock, carve and stone cues. Brass calipers replace the wrist ring.

## Cloud checks

Godot 4.7.2 ed1daf0bf, headless at 120 Hz, fresh XDG data directories per run. Wall timings include startup. Commands from the repository root.

```sh
export GODOT=/usr/local/bin/godot
XDG_DATA_HOME=$(mktemp -d) godot --headless --import
XDG_DATA_HOME=$(mktemp -d) sh tools/gate.sh test_ar_bigfoot_limb,test_pairs_ar_bigfoot,test_pairs_ar_bigfoot_boss
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --fixed-fps 120 --single-threaded-scene -- --probe pair_first_draw ar_bigfoot 3
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --fixed-fps 120 --single-threaded-scene -- --test test_pairs_pry.gd,test_pairs_tailoring.gd,test_pairs_wave3ap.gd,test_pair_bot.gd,test_torn_off.gd
```

- Import passed (incremental 13.907 s). First release 24/24 in 53.670 s, seeds 12, 24 and 36 per form with noise 0.16, 0.28 and 0.40. No redraw in this probe. The gameplay sweeps use the repository's practiced controller helpers.
- Focused regression during development passed 64/64 in 214.465 s, including Pry, Tailoring, the AP companion, bot choices and severing.
- Bigfoot gate 15/15 in 81.345 s. The additive floor goes from 5036 to 5051.
- Six ordinary wide-book duel forms plus School Lab duel Raise and Imbue. All eight on moving Alchemy Toad. The trial Imbue uses a director strike. Rival Bolt, Ward, sustained Ray, changed allegiance, refused target, immunity, absent hand and paid follow-up Space and reversed Size Bolts covered. The counter test selects the single glyph on the lab desk. Aiming at release fixed misses during stance settling. The loaded arm uses the script motor because the native fast path bypassed it.
- Moth Mother kept 93.5% stride with ×1.10 on one section for 0.9 s. Twelve-metre uncoloured wall mask IoU was 0.619 with Pry and 0.390 with Wand Pinch. Psychic + Size has no registered script on this base. No rendered review, listening pass, full gate or network run.
