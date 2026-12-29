# Vertigo · Size + Psychic

Base `bb862dfdab5f855daec8ce7d7c561b6632a037fb`. The book key is `scale_vertigo` because Air + Psychic already uses `vertigo`. Only the first visible, accepted hostile wizard contact can claim range control. The shared immunity applies. Duration is 3 s, capped at 1.5 s for a rune. A later accepted hit, Light, expiry or retirement clears it.

At paid release the marked wizard's ground lock scales horizontally by 0.64 (reversed Size uses 1/0.64). Walls, raises, runes and ordered Gravity markers use the change if the new floor is visible. The view, wand, stroke and projectile direction stay untouched. Reduced motion freezes the lens oscillation. Creatures and bosses keep physical damage and their normal resistance to push. They have no placement hand to distort.

## Cloud reproduction

Godot 4.7.2 ed1daf0bf at 120 Hz. From the project root with a fresh private directory per concurrent process, run the import once and then the checks.

```sh
P=$(mktemp -d)
export HOME="$P" XDG_DATA_HOME="$P/data" XDG_CONFIG_HOME="$P/config" XDG_CACHE_HOME="$P/cache"
godot --headless --path . --import
check_pair() {
  godot --headless --single-threaded-scene --path . --fixed-fps 120 -- "$@"
}
ORDAN_TEST_FIRST=test_pairs_scale_vertigo.test_paid_gravity_marker_and_light,test_pairs_scale_vertigo.test_geometry_at_twelve_metres check_pair --test test_pairs_scale_vertigo.gd
check_pair --probe pair_first_draw scale_vertigo 3
check_pair --test test_pairs_waxing.gd,test_pairs_wave3r.gd
godot --headless --path . --fixed-fps 120 --script res://tests/run_suites.gd -- grammar,spell_physics_data,spell_contact_law
```

## Evidence

Wall times include startup and overlap with other checks. Regression passed 11/11 in 172.44 s and focused logic passed 76/76 in 13.79 s. The initial Burst missed the movement floor. Tuning its push to 1.56 m/s kept the existing test threshold. A second attack test now leaves the hand 24 ticks to recover and requires another paid impact.

Final pair suite passed 13/13 in 138.65 s. First draws passed 24/24 in 83.62 s, all eight forms at seeds 12, 24 and 36, no redraw. Gameplay checks include the moving trial toad, both seats, a held Ray, Ward, an aura without an incoming blow, a denied queue receipt, gaze, allies, counters, retirement and bot choices. The common coat sweep uses a fixture hit. The separate gaze test requires real aura contact and creature cell loss.

Paid rune distances in metres (intended → placed) were 6.58 → 6.58 baseline, 7.22 → 4.62 plain and 7.13 → 11.14 reversed. The Gravity marker went 5.23 → 3.35 and after Light 5.23 → 5.23. Light used the pair contact dispatcher. At 12 m the projected wall mask overlap was 0.110 with Waxing and 0.082 with Air + Psychic. This headless run did not assess rendered pixels, audible playback, a live boss or the full repository gate.
