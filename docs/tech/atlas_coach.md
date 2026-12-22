# The rune snake in chapter four

The second encounter in the Atlas story uses the existing lesson line, glyph card and target pointer. Standalone trials, Expert, the lift puzzle and other rooms keep their own guidance. The HUD observes the fight. Aim, spell recognition, physics, damage, answer checks and enemy timing are unchanged. Creature rooms now reject practice-only Mark, Tether and Orbit endings on release. An unavailable ending costs no mana and leaves the previous Echo intact. A backfire still resolves normally. This also prevents an Earth Mark from spending mana without an effect in the Mirror Hall.

## Playing the encounter

- Aim a Water Bolt at the bronze head or jaw while Fire leads the chain. The attacking stone changes as the snake casts. The counter follows the **first surviving stone**.
- After two missed heads, try a small Ice Bolt to the head. Ice interrupts attacks and suppresses weaving for two seconds on the snake’s own clock. The rigid body can still drift. Draw the counter during that opening, aim at the bracketed head and click. The shrinking blue ring shows the remaining freeze.
- A cut can leave two snakes. The half without the jaw takes its counter on its own leading stone. A charged answer selects a matching head. Otherwise the coach favors a frozen half and keeps the same target while possible. On a split after Psychic, the new Ice head takes Fire.
- If the game keeps recognizing a mark or loop instead of a Bolt, finish with one quick straight stroke up and left and release.

## Boundaries

The observer counts completed single, clean, unmixed player Bolts. Misses include non-head body strikes. Enemy projectiles, Echoes, in-flight shots and multi-shot casts cannot trigger the suggestion. A hit to the head or an Ice hit clears the count. The Ice suggestion lasts at most seven seconds, once per fight, and retires after an observed freeze. Two consecutive unsupported Mark, Tether or Orbit endings on the relevant school or Ice can instead trigger one 4.5-second correction.

The marker follows the current pose. It checks sight from the casting hand at most every 0.1 seconds per stable target, trying the jaw if the head is hidden. A line to the head is only a guide. A moving target, cover or the projectile radius can still cause a miss. The normal pointer remains available when the marker is hidden or off screen. Drawing hides both so the hand stays clear.

## Verification

`tests/test_atlas_coach.gd` exercises the room guards, real projectile expiry, Ice knock and status timing, a real split with independent head counters and a repeated wrong-ending correction. The headless tests observe the same state consumed by the HUD. For visual verification, play story beat 12, shoot the floor twice, freeze the snake, then split it and charge each answer in turn. Check that the central aiming point stays clear, one glyph matches the displayed counter and no extra panel appears.
