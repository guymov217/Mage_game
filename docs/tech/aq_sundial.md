# Sundial · Shadow then Size

Based on public interactions.json at bb862dfdab5f855daec8ce7d7c561b6632a037fb. A visible source must reach the torso through cover and smoke. The dominant light projects the live pose onto nearby ground, capped at 4.6 m. At 1.15 body heights the step switches from 0.7 to 1.4. Moving the lamp after contact leaves the stored pose and direction intact. Without a projection only the physical blow remains.

A confirmed hit starts a 190 ms tell, then a single shared Size adjustment for up to 1.92 s. Imbue measures the caster directly. Ray takes one contact per target. Raise samples its own light as a smoke block with a scaled contact volume. Light can bend the wisp. Nearby Light or Size contact can undo a step regardless of glyph polarity. A wizard truly grows or shrinks (scripts/ordan/growing_wizard.gd, docs/tech/growing_wizard.md): bodies, reach, weight and hit surface. One who is another spell's giant already is left alone. Creatures use partial visual scaling. Bosses take 38% of the scale delta and room-adjusted duration. Shortened ordinary creatures also have a stride limit.

## Cloud Linux · Godot 4.7.2 ed1daf0bf

Run at the project root. Each game run used a separate temporary home and XDG directories. Wall times overlap.

```sh
HOME=/tmp/aqimport godot --headless --import
run_aq() {
  root="/tmp/aq$1"
  shift
  HOME="$root" XDG_DATA_HOME="$root/data" XDG_CONFIG_HOME="$root/config" XDG_CACHE_HOME="$root/cache" \
    godot --headless --single-threaded-scene --fixed-fps 120 --path . -- "$@"
}
ORDAN_TEST_TRACE=1 run_aq focus --test test_pairs_sundial.gd,test_pairs_sundial_read.gd
run_aq first --probe pair_first_draw sundial 3
ORDAN_TEST_FIRST=test_pairs_shadow_stake.test_shadow_stake_market_moon_reaches_the_lane,test_pairs_shadow_stake.test_shadow_stake_a_moving_fixture_sets_the_slack_then_frees_the_body,test_pairs_shadow_stake.test_shadow_stake_darkness_keeps_only_impact,test_pairs_hanging_lens.test_reverse_shrinks_the_recipient_and_the_returning_shot_then_size_cancels,test_pairs_drizzle.test_ward_and_light_answer_the_flying_wisp,test_pair_duel.test_where_the_pairs_live \
  run_aq comp --test test_pairs_shadow_stake.gd,test_pairs_hanging_lens.gd,test_pairs_drizzle.gd,test_pair_duel.gd --diag-cases-only
```

- Cold import took about 12 min. Early runs with missing courtyard assets and a stale preloaded helper were stopped and excluded. Follow-up import for script UIDs took 144.808 s.
- 8/8 new methods passed in 746.470 s. Practised controller drawings covered eight forms in duel/lab and eight in a moving alchemy toad room, including self Imbue. Also covered sustained Ray, rival Bolt, Ward, bot choices, lamp movement, cover, darkness, changed allegiance, opposing Surgical and Waxing, expiry and retirement. Gate minimum 5033 → 5041.
- At 12 m, low light produced a 4.60 m projection. Painted width grew from 5.16% to 23.69% of the camera viewport before resizing. Direct overhead produced 0 m extension and 4.21% width.
- **23/24** exact paid first launches in 573.821 s, exit 1. All eight forms at seeds 12 and 24 passed. At seed 36 (noise 0.40) Nova became shadow+air/burst before pair dispatch. No retry, recognizer change or threshold adjustment.
- 6/6 selected existing methods passed in 444.180 s. No full gate, dedicated boss run, rendered film, listening review or certification.
