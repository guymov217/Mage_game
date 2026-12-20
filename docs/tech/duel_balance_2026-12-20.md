# Duel bot balance • 20 December 2026

Student won 12 out of 20 against the scripted beginner. This meets the target of 50% ± 20 percentage points. Each higher rank won more rounds than it lost against the next lower rank. All 100 rounds finished. Keep the current tuning for human playtesting. A sample of 20 against a scripted opponent cannot establish the win rate against new players.

| Player | Opponent | Wins | Losses | Draws | Time limit | Win rate | Mean duration |
|---|---|---:|---:|---:|---:|---:|---:|
| Student | scripted beginner | 12 | 8 | 0 | 11 | 60% | 73.7 s |
| Student | Initiate | 16 | 4 | 0 | 11 | 80% | 73.2 s |
| Scholar | Student | 15 | 5 | 0 | 8 | 75% | 77.3 s |
| Magister | Scholar | 13 | 7 | 0 | 2 | 65% | 54.2 s |
| Archmage | Magister | 18 | 2 | 0 | 0 | 90% | 48.0 s |

The player is slot 0. The win rate uses all 20 rounds. Time-limit verdicts also count in wins, losses and draws. Of the 12 wins against the beginner, six were decided before the clock ran out. Eleven of the 20 beginner fights reached the time limit. During a live match, check whether a new player understands the damage verdict when both wizards are still standing.

[All 100 rounds, tab-separated](duel_balance_2026-12-20.tsv) include seed, game seconds, winner, cause, hits taken and voxels lost by slot. A winner of −1 is a draw. Hit counts come from each fighter's hit_taken signal.

## Method

The measured [game snapshot](https://github.com/guymov217/Mage_game/commit/f70e678bbce3ef7d410d6c295d52acbbee93e076) predates the live score. The headless duel skips audio. Each pairing ran seeds 1–20 in blocks of four with the same controllers and 90-second cap as Duel.measure in tests/duel_bot_kit.gd. Godot 4.7.2 ran at 120 physics ticks per second with one worker per process and isolated saves. Long-round outcomes can vary with the order of physics work. Compare the distribution when repeating the experiment.

The original ungated probes run all seeds in order. Run from the imported project root.

~~~sh
godot --headless --path . --fixed-fps 120 -- --probe duel_bot_beginner
godot --headless --path . --fixed-fps 120 -- --probe duel_bot_ladder
~~~

To repeat the measurement in the same block order, run the included batch probe in a fresh process for each pair of arguments. Use tier 0 for the default against the scripted beginner and tiers 2 to 5 against the preceding rank. The second argument is the first seed. Each call should emit four RESULT lines. Exit code 1 means an unfinished round and 2 means invalid arguments. Apply the win-rate checks across the full set of 20 for each pairing.

~~~sh
for tier in 0 2 3 4 5
do
  for first in 1 5 9 13 17
  do
    godot --headless --path . --fixed-fps 120 -- --probe duel_bot_batch "$tier" "$first" || exit 1
  done
done
~~~
