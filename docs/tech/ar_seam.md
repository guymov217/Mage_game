# Blood → Size · AR seam

Base `fe73910364d5eeb4f9692b27783c384c2349ba98`. Only `blood+size` (`drop`, `less_than`).

The wet edge opens a cut through the room's normal hit path. Calipers take shallow exposed, non-organ, non-bone cells only after a positive tissue and fresh flow receipt. A second site needs the pre-hit stamp of the nearest open cut on another attached part within 1.12 m. The engine tracks the latest opening per part. Two sites share one extra flow allowance for up to 2.4 s. The Blood premium is divided out of the Size step. Replacement, care and expiry release ownership. Lost tissue stays lost. Only a double opening can briefly slow a wizard through shared control immunity.

The public row omits Burst and the ground form Raise. Burst fans out in front. Raise plants an armed stand of rising jaws. Bolt flies, Ray uses held contact, Nova sweeps out, Wall catches crossings and Rune waits for grounded entry. Plain Imbue answers a nearby attacker once. Reversed Size targets friends only, closing part of the worst cut, gradually on self with Imbue. A victim's paid reversed Size Nova or Imbue releases the calipers. Life can seal the casting price. Grammar still converts the full ticket to Blood instead of splitting the payload premium into mana. No refund.

Trial creatures use director-confirmed cell loss and a moving cell anchor. Ordinary creatures may briefly slow. Guarded creatures and bosses keep their stride. No simulated wizard bleeding or extra director blow.

## Managed Cloud checks

Godot 4.7.2 ed1daf0bf, 120 Hz. Run from project root with fresh saves per process.

```sh
isolated_godot() {
    d=$(mktemp -d)
    HOME="$d" XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d" XDG_CACHE_HOME="$d" APPDATA="$d" LOCALAPPDATA="$d" \
      godot --headless --single-threaded-scene --fixed-fps 120 --path . --log-file "$d/engine.log" -- "$@"
}
HOME=/tmp/arimport godot --headless --import
isolated_godot --test test_pairs_ar_seam.gd
isolated_godot --test test_ar_seam_edges.gd
isolated_godot --probe pair_first_draw ar_seam 3
isolated_godot --test test_pairs_wring.gd
isolated_godot --test test_pairs_tailoring.gd,test_duel_controller.gd
```

| Run | Passed | Wall seconds |
|---|---:|---:|
| Cold / incremental import | 2 | 103.686 / 17.668 |
| Forms, seats, Ward, bot decisions, coat | 5 | 75.170 |
| Edges, armor, reversal, held Ray, cleanup, boss, outlines | 9 | 60.258 |
| First draws | 24/24 | 66.674 |
| Wring | 12 | 101.357 |
| Tailoring and controller | 21 | 122.301 |

Times overlap. One concurrent forms process stalled at startup and was stopped after 93 s. The table uses its separate rerun. Companion suites ran during development. The first-draw probe measured exact paid release on each ending at seeds 12/24/36 and noise 0.16/0.28/0.40 without retry. Contact sweeps use the existing practised controller harness, including School Lab for Raise and Imbue, and the moving alchemy toad. A separately drawn rival stone exercised close Imbue. The old wound uses a native wound fixture and friendly checks use local team flags. The protected shin test uses real greaves and Rune. Bot checks cover reasons only.

At 12 m the projected Wall mask overlapped Wring by 0.477 and Tailoring by 0.238. Geometry only. No rendered review, listening test, full gate, network or certification. Existing bank cues only.
