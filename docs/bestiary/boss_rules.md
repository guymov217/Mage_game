# Boss rules (proposal for the lead)

Status: **proposal**. Written by boss group A (Heart of the Pot, Devouring Cloud, The Open Tome, Ink Whale) in round 2, as the
answer to finding 18 of the critique of 0ffb091 ("each boss invents its own rules for the same questions"). The four group-A
designs already follow every rule below (`docs/bestiary/<id>.md`, section "Shared rules added in round 2", and
`tests/data/test_bestiary_bosses_a.gd` checks them). Nothing here changes `scripts/contracts`; the build deltas are listed at the
end and need the lead's OK.

Every rule below is a rule for **every** boss, not only group A. Where another group's boss already answers the same question in
another way, the open question is listed under "To settle".

## 1. Creatures react to every spell (CLAUDE.md, 20 Dec)

A spell that touches a boss goes through the same path as one that touches a wizard (SpellHits / HitQueue / Knockback / HitChips /
solid matter) and gets a visible answer in the same frame:

| Answer | What the player sees |
|---|---|
| push | the struck part moves by the knockback model with the boss's real mass and lever (section 3 below) |
| voxels | cells leave at the impact point in the element's own way (char, shatter, splash, tear) |
| lodge | solid matter (stone, shards, blades, ice) stays in the body where it struck, never passes through |
| sever | a part past its sever threshold comes off as a real body |
| flinch | the struck part turns away from the hit (a rig impulse), even when the push is a rock-tier one |
| cry | the boss's own sound for that hit size: never a human voice (CC0 recordings of things or our synthesis) |
| status | the school's status on the boss's own matter (burning bark, frozen ink, charged vapour) |
| interrupt | only a stagger-tier hit, at most once per `interrupt_cooldown_s` (section 3) |

A guarded part (section 6) still reacts in full: only the puzzle progress is guarded, never the reaction. Each boss file has a
`reaction` block with one line per answer above.

## 2. Contact rule (boss body to wizard)

A boss body that strikes a wizard is a blunt, cut or stab `HitEvent` through `Knockback.on_hit`, like any blow:

- `J = (1 + e) mu v`, `mu = M x 59.3 / (M + 59.3)`: `M` the effective mass of the striking part at the contact point (`I / r^2` for a
  swinging part), `v` its speed there, `e` the restitution (`effective_rule: effective_mass`).
- A light body (6 kg or less) uses `J = m v` (`effective_rule: mv`), as in the hand group.
- A soft or yielding body (ink, paper, vapour, a book's page block) is **capped**: the file states the cap, below `m v`, and why
  (`effective_rule: capped`, `cap_note`).
- A body that lands on a wizard (slam, flop, breach) has two numbers: the **crush** `J` on the wizard directly under it (the
  contact) and the **blast** `J` of the shock round it. They are separate entries and never summed.
- A `point` push in the attack equals its contact `J`. The knockback model's caps (dv soft above 6 m/s, never above 8) apply on
  top. The solver pushes the wizard out of the body: no interpenetration.

## 3. Poise

Every hit pushes the boss with its real mass and lever. Each boss lists poise lines (`poise.examples`: spell, `J`, school factor,
`coef`, `dv = coef x J x k`, tier) and the tests recompute them. Targets for every boss:

- a medium bolt (fire, `J` 31 N s) only **rocks** it;
- a great charged earth bolt (`J` 386.4 N s) at least **staggers** it.

A stagger-tier hit interrupts the telegraph in progress **at most once per 3 s** (`interrupt_cooldown_s`); inside that time a
stagger still pushes, flinches, takes voxels and draws a cry but does not cancel the attack. A knockdown is at most once per
`knockdown_cooldown_s` (at least the interrupt cooldown). Four wizards cannot stun-lock a boss; one wizard can still break a single
telegraph.

## 4. Telegraphs, aim lock and holds

- Every attack is telegraphed for at least 0.3 s and readable from the 12 m duel camera (CLAUDE.md).
- **Aim lock.** Every aimed attack has `aim.kind`: `tracked` (follows the target until `lock_s` before the release, then frozen),
  `committed` (fixed when the windup starts: `lock_s` = the whole telegraph), `self_area` (round its own body) or `none`. A lock is
  a fixed time, never scaled by tier, at least 0.3 s, and never longer than the hard tier's telegraph.
- **Holds.** While a wizard is held by the boss (rooted, snared, dragged, pulled by an undertow) no windup of an attack that can
  reach him starts. The hold ends on its own timer or at the first windup that would reach him (released at that windup's first
  frame), and `ai.hold_rule.grace_s` (0.6 s) passes before such a windup may start.
- **Enrage never shortens a telegraph.** Enrage changes cooldowns, counts and the attack set; `enrage_k.telegraph_k` is 1.0. A
  second cast is a visible echo of at least 0.3 s.
- **Anticipation.** Every melee strike's rig shows a cock slower than the strike (`rig.anticipation`: the cock fits in the
  telegraph, the strike in the active time).

## 5. Rig units

Joints are given in `creature_rig.gd`'s own units: `kp` a velocity gain in 1/s, `kd` rate damping, `max_speed` rad/s, `accel`
rad/s^2 (the motor impulse cap is inertia x accel x dt). Global tuning: kp 42, kd 0.18, max_speed 36, accel 2800
(`data/creatures/joints.json`). Parts of 100 kg or more are capped at 3 rad/s and 40 rad/s^2 so they read heavy; a chain joint
that drives one segment at a time gives `segment_kg`.

## 6. Guard and wear

Bosses keep the guard of beasts/chapter1 (`creature.gd` `chip()`, balance `guarded_floor`; `boss.guard` in each file: floor
0.75, chip 0.3): a guarded puzzle part loses surface cells to any blow but keeps at least 75% of them unless the blow is the
solution that strikes it, so the puzzle stays readable and solvable. A wear path (players vs bots) must be reachable under the guard: its threshold share is at most
1 - floor, or the matter it counts is **exempt** from the guard and the file says why (`boss.wear_threshold.exempt_from_guard`,
`why`). Progress on the wear path is always visible on the body.

## 7. Camera and tells

- While a boss is the duel target the Magister camera's default pitch is the boss's `camera.pitch_deg` (the mouse still rules):
  every telegraph anchor at the AI's spacing is inside the 62 degree vertical frame with a 3 degree margin, and the wizard's hips
  stay in frame. A tell at the target's own feet has a part at least 1 m high or starts at least 2 m in front of him.
- Every floor tell has its own shape, matter, motion and sound, unique across every boss and the escorts in the same room, and says
  what it differs from (`tells.<id>.differs_from`). Colour is never the only cue: every telegraph is shot in the colour-blind modes.
- **Rich effects.** No telegraph ships as one flat ring or blob: each is written as anticipation, release, impact, dissipation
  with at least three layers of matter, gets an entry in `docs/style/spell_vfx_bible.md` and passes the effect critics.
- Glow colours keep a CIE76 distance of at least 20 from every school colour, the Ward and the blades.

## 8. Pacing

Each tier has a target fight length (`pacing.target_s`), and a seeded bot simulation (20 seeds) keeps the median inside it.
Group A's bands: easy 60-120 s, normal 90-150 s, hard 120-220 s, deathmatch wear 180-320 s (each boss file has its own).

## To settle (across groups)

1. **Guard floor vs resolve steps.** Group A uses the chapter-1 guard (75% floor). The late group (e.g. the Forgotten Lecturer)
   uses resolve steps. Proposal: resolve steps count as the puzzle progress and the guard applies only to cells; the lead picks one
   wording for the boss runtime.
2. **Wave roster and selection.** Bosses appear only in waves 5 and 10. Proposal: the map's biome tags filter the roster, a seeded
   pick chooses one, and wave 10 never repeats the wave-5 boss.
3. **Deathmatch.** No boss is a deathmatch creature. The Mirror Double's lesser Reflection variant is the one open case: the lead
   decides whether it may be a deathmatch creature.
4. **Build deltas (need the lead's OK):** per-joint `kp`, `kd`, `max_speed`, `accel` in `joints.json`; a boss-target pitch on the
   Magister camera; `interrupt_cooldown_s` / `knockdown_cooldown_s` in the creature AI; the aim-lock and hold rules in the boss AI.
