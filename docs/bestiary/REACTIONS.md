# Creatures react to every spell

Guy, 20 Dec: "זה לא נראה שמפלצות מושפעות או מגיבות לקסמים שפוגעים בהם" (it does not look like the monsters are affected by or react
to the spells that hit them). CLAUDE.md, "CREATURES REACT TO EVERY SPELL": every creature and boss is hit by spells exactly as a wizard
is, through the same path (SpellHits / HitQueue / Knockback / HitChips / solid matter): pushed by the spell's momentum, voxels lost at
the point of impact in the element's own way, solid matter lodged, parts severed where the body allows, and a visible answer at once
(hurt flinch from the hit's direction, its own cry, the school's status on its own matter). A hit interrupts or delays its attack as its
design says; bosses resist by phase but never ignore. Nothing absorbs a spell without a visible answer.

This file is (1) the measured problem on the head of beasts/bestiary, (2) the shared reaction layer, (3) the MATTER x SCHOOL table,
(4) the per-creature and per-boss sheet, (5) the gate tests. It does not repeat the per-creature designs: each
`data/creatures/bestiary/<id>.json` already has `knock`, `schools` and (bosses) `poise` / `reaction` blocks, and
docs/bestiary/ch1to4_shared.md section 1 and docs/bestiary/boss_rules.md sections 1 and 3 hold the calibration. This file is the one
layer every one of them goes through, and where a creature file and this file disagree on the shared layer, this file wins; where
they disagree on a creature's own answer (its puzzle, its signature), the creature file wins.

Status: design. Nothing in scripts/contracts changes (HitEvent already carries school, kind, point, normal, velocity, mass, heat,
wet, charge, radius). The build is listed in 2.11.

## 1. Today (measured, beasts/bestiary da56fb6, 20 Dec)

### 1.1 The probe

A temporary probe (`tests/reaction_probe.gd`, removed after the run; run headless `--fixed-fps 120 -- --probe reaction_probe`) drew
the six castable MVP glyphs (fire M, water wave, earth square, air spiral, ice triangle, telekinesis C) as **Bolt** and **Burst**
through the real wand path (StrokeSynth -> CasterInput -> recognizer -> grammar, medium stroke 0.25, standing x1.15), kept each
CastEvent, and replayed it at a fresh creature through `CreatureDirector._cast` (the trial's own dispatch, flight, sweep and contact):
the Bolt from 3 m, the Burst from the creature's radius + 0.8 m, both aimed at its centre. **Blades has no glyph on this branch**
(data/schools.json has no `blades`): it went through `CreatureDirector.impact(a, "blades", "bolt", 1.0, ...)`, the director's own
blades branch (kind "cut"). Each shot opened a new room; the AI was held with `stagger = 600` (the trial suites' hold) so the body
was still before the hit, and a tell was forced in progress (`telegraph = 0.9`, it never counts down while held) to see whether the
hit cancels it. Per hit: dv = the change of the centre-of-mass velocity across the hit step, peak = the largest within 0.3 s,
moved = displacement after 0.3 s, lost = cells lost, flash = the visual's hit flash, tele/next = the tell and the next attack time,
status = what `Matter` holds on the struck body, mem = what the creature's own state machine changed, cry = whether a hit sound exists
in art/creatures/trial_audio.res and the director cues it.

Spell momenta as drawn (`spec.mass_kg x spec.speed_mps x power`): fire Bolt 26.2 N s, water 52.4, earth 73.3, air 20.9, ice 41.9,
telekinesis 20.9. Every Burst reaches the creature as a point hit of `balance.spell_impulse x power` = 12 x 1.15 = **13.8 N s**,
whatever its school or size (its own mass and radius are not used). Air, water and telekinesis get `push_multiplier` x1.6.

### 1.2 The numbers

Runtime masses are encounters.json's `stats.mass`: foldling 1.8 kg, ink drop 1.2, mirror shard 9, living bell 80, open tome 200.

| creature | hit | dv (m/s) | moved 0.3 s (m) | turn (deg) | cells lost | tell cancelled | status (Matter) | own state changed | cry |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| foldling | fire Bolt / Burst | 5.97 / 5.97 | 1.77 / 1.76 | 1 | 17 / 123 of 1200 | yes / yes | heat 0.95 | burn_until, refolds to box | none |
| foldling | water Bolt / Burst | 5.97 / 5.97 | 1.76 | 1 | 12 / 114 | yes / yes | wet 0.98 | wet 6 s, unfolds to sheet | none |
| foldling | earth Bolt / Burst | 5.98 / 5.97 | 1.76 | 2 | 15 / 114 | **no** / **no** | - | load 0.34 / 0.08 kg | none |
| foldling | air Bolt / Burst | 5.97 / 5.97 | 1.76 | 1 | 9 / 114 | yes / yes | - | unfolds to sheet | none |
| foldling | ice Bolt / Burst | 5.98 / 5.94 | 1.77 | 1 | 15 / 117 | yes / yes | cold 0.95 | locked 4 s | none |
| foldling | telekinesis Bolt / Burst | 5.97 / 5.97 | 1.76 | 1 | 9 / 114 | yes / yes | - | crumpled 3 s | none |
| foldling | blades | 5.98 | 1.72 | 1 | 72 | **no** | - | - | none |
| ink drop | fire / water / earth / air / ice / tk **Bolt** | - | - | - | - | - | - | - | - |
| ink drop | fire / earth / air / ice / tk Burst | 5.98 (all) | 1.45 | 59-133 | 14 / 8 / 21 / 4 / 8 of 84 | yes | heat / - / - / cold / - | dried / regather / regather / frozen / held | none |
| ink drop | blades | 5.99 | 1.51 | 42 | 14, then dead | yes | - | regather | none |
| mirror shard | fire / water / air / ice / tk Bolt | 0.03-0.04 | 0.02 | 2 | 3793-4229 of 9560 (a facet split off) | yes, next +0.8 s | - | (split) | generic |
| mirror shard | fire / water / air / ice / tk Burst | 0.09-0.15 | 0.03-0.08 | 2-158 | 3793-3826 (split) | yes, next +0.66 s | - | (split) | generic |
| mirror shard | earth Bolt / Burst | 6.11 / 1.31 | 1.87 / 0.56 | 6 | 3793 / 564, **dead** | - | - | defeated | generic |
| mirror shard | blades | 0.17 | 0.05 | 1 | 3793 (split) | yes | - | (split) | generic |
| living bell | fire Bolt / Burst | 0.28 / 0.12 | 0.11 / 0.04 | 1 / 0 | 287 / 371 of 10617 | **no** | heat 0.95 | - | generic |
| living bell | water Bolt / Burst | 0.91 / 0.21 | 0.30 / 0.06 | 4 / 1 | 310 / 294 | **no** | wet 0.98 | - | generic |
| living bell | earth Bolt / Burst | 0.79 / 0.13 | 0.26 / 0.04 | 4 / 0 | 437 / 306 | **no** | - | load 0.34 kg | generic |
| living bell | air Bolt / Burst | 0.36 / 0.22 | 0.13 / 0.07 | 1 | 190 / 306 | **no** | - | - | generic |
| living bell | ice Bolt / Burst | 0.45 / 0.12 | 0.15 / 0.04 | 2 / 0 | 501 / 225 | **no** | cold 0.95 | - | generic |
| living bell | telekinesis Bolt / Burst | 0.36 / 0.22 | 0.13 / 0.07 | 1 | 190 / 306 | **no** | - | - | generic |
| living bell | blades | 0.15 | 0.04 | 0 | 44 | **no** | - | - | generic |
| open tome (boss) | fire Bolt / Burst | 0.11 / 0.05 | 0.19 / 0.15 * | 1 | 2473 / 440 of 71329 | **no** | heat 0.95 | - | generic |
| open tome | water Bolt / Burst | 0.36 / 0.08 | 0.25 / 0.15 * | 1 | 1769 / 368 | **no** | wet 0.98 | - | generic |
| open tome | earth Bolt / Burst | 0.31 / 0.05 | 0.25 / 0.15 * | 1 | 6256 / 373 | **no** | - | load 0.34 kg | generic |
| open tome | air Bolt / Burst | 0.14 / 0.07 | 0.19 / 0.15 * | 1 | 689 / 777 | **no** | - | - | generic |
| open tome | ice Bolt / Burst | 0.17 / 0.05 | 0.21 / 0.15 * | 1 | **9333** / 826 | **no** | cold 0.95 | - | generic |
| open tome | telekinesis Bolt / Burst | 0.14 / 0.07 | 0.19 / 0.15 * | 1 | 833 / 743 | **no** | - | - | generic |
| open tome | blades | 0.06 | 0.14 * | 1 | 808 | **no** | - | - | generic |

(* the tome drifts 0.14 m in 0.3 s on its hover with no hit at all.) The visual's hit flash was 0.28-0.32 on every hit that took
cells (it is set by `CreatureVisual.remove_keys` and fades at 2.6/s: gone in 0.12 s). No row severed a part except the shard's facet
split (its puzzle rule) and the drop that died. Ink drop Bolts: none of the six Bolts aimed from 3 m at a drop's centre made a contact
with it within 1.25 s (they passed it or struck the floor first: a 0.24 x 0.16 m body under a Bolt launched 5 cm above its centre);
to be found in the build, it is a "hit passes through" failure for test 5.6.

### 1.3 What the numbers say

1. **The push is not the knockback model.** A creature is pushed by `Creature.chip()`: `kick(axis x min(J, M x max_hit_speed))`, the
   whole body at one velocity, plus a torque on the struck part. No gain, no school factor (only x1.6 for air, water, telekinesis), no
   tiers, no blast. So:
   - **every light creature is thrown at the 6 m/s cap by every hit**: the foldling took 5.94-5.98 m/s from all 13 hits (a fire Burst
     and an earth Bolt are the same), the ink drop 5.98 from all. A small fire Bolt and a great earth Bolt cannot be told apart, and
     the chapter-1-4 calibration (small fire = rock 0.56, medium fire = stagger 1.39 on the foldling) is not what runs;
   - **every heavy creature hardly moves**: the bell 0.12-0.91 m/s, the tome 0.05-0.36 m/s (a 200 kg book under a 73 N s stone);
   - **a Burst is a 13.8 N s point hit** whatever its school, size or charge, sampled at one contact: it never throws from its centre.
2. **The masses that run are not the designed masses**: mirror shard 9 kg (design 138), living bell 80 (542), open tome 200 (640),
   ink whale 400 (1600), heart of the pot 300 (1800). Every poise line in the boss files is computed for a body the game does not have.
3. **There is no flinch.** No creature has a hurt pose, a recoil or a turn-away. The rig's only reaction is a 0.06 rad sine wobble
   while `stagger > 0`, and `stagger` is set only by the per-creature puzzle answers (`_break_attack`). What a player sees on a heavy
   creature is a 0.12 s flash and a hole: on the bell and the tome the body does not answer at all.
4. **Statuses are invisible.** `Matter` gets heat 0.95 / wet 0.98 / cold 0.95 on the struck body, and **no creature visual reads it**.
   A visible status exists only where a creature's own state machine draws one (the foldling burns, soaks, locks and crumples; the ink
   dries, freezes and is held). The bell is never hot, wet or frosted; the tome's pages never curl, run or stiffen.
5. **Cries**: the foldling and the ink drops have no hit sound at all (no `<cid>_hit` in the bank, and the director skips the cue for
   them). Every other creature plays one generic hit sample, the same for a fire Bolt and an earth Bolt, for a graze and a crater.
6. **Interrupts are accidents of the puzzle code, not a rule.** The foldling's tell was cancelled by fire, water, air, ice and
   telekinesis (each changes its fold), not by earth or blades. The shard's was cancelled by every non-earth hit because a facet
   splits off (`_divide` -> `_break_attack`). The bell and the tome: 0 of 13. A great earth Bolt into a boss's tell changes nothing.
7. **Voxel loss happens on every hit** (good), but its scale has no rule: the tome lost 9333 cells (13%) to a medium ice Bolt and 689
   to an air Bolt; the shard loses 40% to any hit (a facet split); burnt and frozen cells are only tinted (`erase_cells`), not shaped
   by HitChips' char / shatter / sand / squeeze.
8. **Solid matter**: earth lodges (`load_kg` 0.34 kg Bolt, 0.08 kg Burst); ice shards lodge as `_debris` boxes; both ride the body.
   Stones on bronze lodge too (the bell file says they bounce). Water splashes as drops. Telekinesis is a push like air everywhere
   except the foldling (crumple) and the ink (held): no grip on the bell, the shard or the tome.
9. **Severing**: no hit severed anything (blades included); parts come off only through `_separate` (a part below half its cells
   after two strikes) and the puzzle rules.

### 1.4 The clip

`shots/reactions_today_bell.mp4` (1600x900, 30 fps, 6 s; outside the repo, in the run's deliverables): the Living Bell room with
its AI live; the wizard draws a fire, an earth and an air Bolt at the bell through the real wand path (`RENDER=1` mode of the probe,
one room: the machine's shared memory killed every multi-room render at about 2 GB). Measured in that clip: fire took 287 cells,
moved the bell 0.00 m; earth 488 cells, 0.10 m; air 210 cells, 0.10 m; `stagger` stayed 0 after each.

### 1.5 Looking at it

Frame by frame around each impact (crops of the bell at 0.95-1.5 s, 3.0-3.7 s, 5.0-5.7 s):

- **Fire**: a bright pale-yellow square flash at the lip, then a few dark pits on the shell. The bell goes on with its own idle swing
  at the same phase and amplitude; no shudder, no ring, no heat glow, no smoke; nothing says "that hurt".
- **Earth**: a puff of tan grit at the shoulder and a dark crater with a stone glint; the swing does not change; a few bronze
  flecks fall. It reads as a hole appearing in a prop, not as a creature taking a blow.
- **Air**: small pits and a few flecks; no push visible against the idle swing (0.10 m over 1.25 s). The one big white frame at
  5.0 s is the bell's own ring tell while the air glyph was being drawn, not a reaction.
- In all three the bell's motion after the hit is indistinguishable from its motion before it. Guy's complaint is exactly what
  the clip shows: the only answer is the hole.

## 2. The shared reaction layer

One function receives every spell contact on a creature: `CreatureReact.receive(a: Creature, ev: HitEvent, part: VoxelPart,
J: float, blast: bool)`, called from `CreatureDirector.impact` (and from Bursts, Novas, Beams ticks, Runes, Walls, thrown props and
falling debris) **before** the creature's own `hit()` puzzle rule. The puzzle rule can add to the reaction (a heavier stagger, a
death) but can never remove it. Steps 2.1 to 2.10 run in this order in the same physics step.

### 2.1 Push (Knockback with the creature's own mass)

The same model as the wizard (docs/tech/knockback.md 2 and 9; `KnockbackModel`): `gain_hit` 2.0, `gain_blast` 7.0, the school factor
`1 + 1.5 x |element.push|` (air x2.5, water x1.75, earth x1.45, fire and ice x1.15, telekinesis on its own terms), the soft cap
`dv_soft` [5.5, 0.35, 7.0], with the creature's two numbers from its file:

    point:  dv = soft_cap( take_k x gain_hit  x J x school_k / M )
    blast:  dv = soft_cap( take_k x gain_blast x J_blast x school_k x (1 - d / r)^1 / M )     (d from the blast centre, r its radius)

- `M` is the **designed** mass (section 4), on the creature's real bodies (the runtime masses in encounters.json are brought to the
  design: 2.11). `take_k` is the share of the push the body takes (ch1to4_shared.md 1: paper 0.035, ink 0.12, chain 0.4, rooted
  stalk 0.8, rigid bodies 1). It is the spell-physics rule: what a body does not take, the spell keeps (it tears through, splashes
  round, glances) and the executor carries on with it.
- `J` is the HitEvent's momentum, **never** a constant: a Bolt's `spec.mass_kg x speed`, a Burst's own `spec.mass_kg x
  burst speed x power` from its centre, a Beam tick's share per tick, a Rune's school push (data/runes.json). The trial's
  `balance.spell_impulse` and `push_multiplier` retire.
- The struck part takes `point_share` (0.25; a rock 0.6) at the hit point (a turn, a nod, a swing of the struck limb), the rest goes
  to every body by mass. A blast pushes every body along its own way out of the centre (`blast_spread` 0.3), plus `blast_lift`.
- `max_hit_speed` stays as the solver's guard only (7 m/s, the soft cap's ceiling): it never decides a tier.

### 2.2 Tiers by size class

The tier is read from dv against the creature's `tier_dv` [a, b, c]: rock < a <= stagger < b <= knockdown < c <= fly (the wizard's
fairness rule applies: the tier is computed with fire's push factor, the school's extra push may lift it one step, never a stagger to
a knockdown). A creature with no `tier_dv` of its own takes its size class's:

| size class | mass | tier_dv [a, b, c] (m/s) | what the tiers look like |
| --- | --- | --- | --- |
| tiny | under 1 kg | 0.5 / 1.5 / 3.0 | rock: a twitch; stagger: knocked aside; knockdown: tumbles; fly: thrown, dies on a wall at its impact speed |
| small | 1 - 8 kg | 1.0 / 2.5 / 5.0 | rock: a recoil in place; stagger: skids back 0.3-0.8 m; knockdown: flips / smears / drops; fly: thrown 2-5 m |
| medium | 8 - 60 kg | 1.0 / 2.5 / 5.0 (a wizard's) | as a wizard: rock, a step, off its feet, thrown |
| large | 60 - 300 kg | 0.6 / 2.0 / 4.5 | rock: sways; stagger: rocks back, a part swings; knockdown: falls or drops from its hover |
| huge | over 300 kg | 0.3 / 0.9 / 2.0 | rock: the struck part swings; stagger: the whole body leans and settles; knockdown: only its design's openings (beaching, a dropped bell) |

What every creature meets (ch1to4_shared.md 1 and boss_rules.md 3, now for all): a small fire Bolt rocks it; a medium fire Bolt
staggers a tiny, small or medium body and rocks a large or huge one; no medium Bolt throws it except the answers its design names
(air on ink and paper); a great charged earth Bolt staggers even a boss; its impact speed (`knock.impact_mps`) is above every
medium Bolt's dv except those named answers.

### 2.3 What each tier does (motion, not a canned clip)

All four tiers are real impulses on the creature's bodies plus a rig answer (2.5); nothing teleports.

| tier | body | rig and drawing | AI |
| --- | --- | --- | --- |
| rock | the impulse; it stays planted / hovering | the additive flinch (2.5) | no change (a tiny body: see its interrupt rule) |
| stagger | the impulse; its drive lets go for `reel_s` 0.5 s (no seek, gravity as it is), then steers back | flinch at full, the body leans back with the push, loose parts trail | its interrupt rule (2.7) |
| knockdown | `down_s` (file, default 1.0 s): drive off, axis locks off, it falls, flips, smears or drops from its hover by real physics; then the get-up (`getup_s`, its own motion: a crane refolds into the air, a frog flips back, a toad rolls, ink regathers, a bell's swing is damped and restarts) | flinch, then its knockdown pose track | tell cancelled, next attack after the get-up + half its interval |
| fly | the same, airborne with `tier_lift`; continuous CD on every body; what it meets at `impact_mps` or more it breaks, splats, crumples or shatters by its file | spin from the off-centre share | as knockdown |

`cc_immunity_s` (2 s, the wizard's "no juggling") holds a creature's tier at stagger for 2 s after it rises, so it cannot be kept on
the floor; bosses use their `knockdown_cooldown_s` (boss_rules.md 3).

### 2.4 Voxels (HitChips by matter)

Every harmful contact takes cells at the point of impact through **HitChips' shapes** on the creature's own matter, not a sphere with a
tint: the creature's `Core` exposes the HitChips interface (cells by depth from the open surface, the struck point, the normal), so
`char` (fire), `shatter` (ice), `sand` (air, OPEN scatter of single cells streaked downwind), `squeeze` (telekinesis, a CLOSED oval
dent, pieces hang then fall), `crater` (earth), `erode` (water), `slice` / `punch` (blades) apply unchanged. The count follows the
damage, as on a wizard: `chip.vox_per_dmg` with the matter's resistance from its file (bronze x0.3 to fire, chalk x0.5, wet hide
x0.7...), between `chip.vox_min` and a per-hit ceiling of `chip.creature_max_share` = 6% of the creature's whole cells (12% for a
designed answer, such as earth on the shard). The tome's 13% to an ice Bolt and the shard's 40% split are puzzle outcomes and stay
only where the file names them as the answer. Lost cells fall as real pieces of the matter (paper flakes, ink drops that stain,
glass shards, bronze flecks, chalk dust, soot, bark chips, hail) through `Creature._release` (local, capped, sleeping). Guarded
puzzle parts keep their floor (boss_rules.md 6); the reaction is never guarded.

### 2.5 The hurt flinch (additive, by direction and strength)

Every hit of every tier gives a visible flinch **within one physics step** (`hit_read.latency_s` 0.1 is the ceiling for the whole
read; the flinch itself starts the same step):

- **Rig impulse**: the struck section's joint gets an angular impulse turning it away from the hit (axis = normal x up, sign from the
  side of the hit), `flinch_rad` = `bend_rad_per_mps` x dv (file; default 0.25), at least `min_flinch_rad` 0.06 rad, after `lag_s`
  (file: 0.02 moth .. 0.12 bell). Its neighbours follow at half (the chain ripples, the wing trails, the cover swings).
- **Drawing layer**: an additive pose on `CreatureVisual.animate` for 0.25-0.4 s (by tier): squash along the hit direction
  (`squash` 8% rock, 15% stagger), a lean away (`lean_rad` 0.1 / 0.2), the struck part's local shake at 18 Hz decaying in 0.2 s,
  and `min_flinch_m` (file: 0.03-0.05 m) as the least visible travel of the struck point at 12 m. A creature that has no rig (ink,
  a cloud puff) does it all in the drawing (the dome dents in, the puff is blown out of its ring).
- The flinch is additive: it plays over any state, telegraph included (a tell that is not interrupted still visibly takes the hit).

### 2.6 Status on its own matter (visible)

The school's status is written on the creature's own matter **and drawn**: `CreatureVisual` reads `Matter.read(part)` for every body
each frame (heat, cold, wet, charge) plus the creature's own status keys, and shows them through the creature shader's `effects`
vector and a per-matter overlay: char front and ember edge (heat on paper, wood, soot), dull red glow (heat on bronze, glass, stone),
drips (wax), runs and pale streaks (water on ink, paper), darkened and heavy (water on cloth, paper, chalk), frost rim and white
rime (cold), crack web lines (glass, ice, slate), a violet rim and a squeeze (telekinesis grip), a cut line with the inside showing
(blades). The table of section 3 says which matter shows what, and section 4 which status keys each creature sets. A status that
changes behaviour (locked, held, frozen, soaked) has a timer in the creature's memory and the drawing fades with it.

### 2.7 Interrupt rules

Default (every creature unless its file says otherwise): a **stagger or more interrupts the telegraph in progress**: the attack is
lost and its cooldown restarts at half (`interrupt_rule` "chapter 1-4"); a rock **delays** a tell that has more than 0.15 s left by
`rock_delay_s` 0.1 (it visibly falters, never cancels). Tiny bodies: any hit cancels. Bosses: a stagger interrupts at most once per
`interrupt_cooldown_s` (3 s), a knockdown at most once per `knockdown_cooldown_s`; by phase, a boss's file may raise its `tier_dv`
(resist) but never above huge's numbers x2 and never to "ignore": the push, the flinch, the voxels, the status and the cry always
happen. Designed exceptions are listed per creature (section 4: the bell's ring follows the real swing; the echo's copies in
flight are not cancelled).

### 2.8 The hurt cry

Every creature has hit sounds of its own matter, never a human voice: `<cid>_hit_light`, `<cid>_hit_heavy` (tier >= stagger) and,
where its matter answers a school, `<cid>_hit_<school>` (paper rustle-tear, ink plop-splat, glass tick and crack, bronze ring
scaled by J, wax hiss, chalk puff, wood knock, star tick, soot whump). Built by tools/build_trial_audio.py from CC0 recordings and our
own synthesis at style L1 "game-crisp" (no ElevenLabs), with the source in art/CREDITS.md. The director cues it for **every**
creature (the ink drops and foldlings included); the pitch follows the size class and the gain the tier. A swarm hit in one step
plays one cry per creature kind (the existing 85 ms guard).

### 2.9 Hit flash and dust by school

The struck cells flash in the school's accent for 0.1 s (not the current near-white `_flash` for all): fire orange, water pale blue,
earth warm grey, air no glow (a pale dust puff only: AIR IS OPEN, unsaturated), ice white-cyan, telekinesis violet ring (CLOSED), blades a
thin white line along the cut. A puff of the creature's own matter dust leaves the hit point along the reflected direction (bible 6.4;
glowing-dust mode colours it by the school, CLAUDE.md 18 Dec). Hitstop: offline only, by tier (none in networked play).

### 2.10 Deaths by how it died

The death follows the last hit's school and tier, and leaves the matter (DESIGN "מה נשאר אחרי מוות"): burnt (char and ash flakes,
embers, the shape kept a moment then crumbling), frozen (shatters into its matter's shards), cut (falls in the pieces the cut made),
crushed (telekinesis: squeezed to a ball or a dent and dropped), blown (air: scattered pieces downwind), drowned or washed (water:
runs to a stain or goes limp), smashed (earth: cratered, pieces thrown from the hit), thrown into a wall at its impact speed
(splat, crumple, shatter). Each creature's `death` cue gets the same suffix set.

### 2.11 Build deltas (for the lead; nothing in scripts/contracts)

1. `CreatureReact` (scripts/creatures/creature_react.gd): 2.1-2.10 in one place; `Creature.chip()` keeps the cells and the cut plane,
   loses its `kick` (the push moves to 2.1).
2. `Creature.receive_push` over `Knockback._weights`-like shares on its own bodies (the wizard's `Knockback` stays untouched).
3. Masses: encounters.json `stats.mass` = the files' `body.mass_kg` (shard 138, bell 542, tome 640, whale 1600, pot 1800; the
   runtime limits `max_hit_speed`, `drive_response` re-checked against them).
4. Burst, Nova, Beam on creatures carry their own HitEvent momentum and radius (`_burst` passes `ev.radius_m` and the centre).
5. HitChips shapes on `Core` (2.4); `chip.creature_max_share` in data/creatures/body.json.
6. `CreatureVisual`: read Matter + status keys, the additive flinch (2.5), the school flash (2.9).
7. Audio bank: light/heavy/school hit sets for every creature (2.8).
8. Telekinesis on creatures grips (violet rim, tether, squeeze) on every body its file allows, not a push.
9. Blades: needs the school (design/blades); until it lands, the director's `blades` branch is the path.

## 3. MATTER x SCHOOL

What each of the 7 MVP schools and blades does to each matter: **look** (what the player sees, 12 m) / **mechanics** (what it changes).
Push factors are 2.1's; voxel shapes are HitChips' (2.4); a creature's own file can add to its matter's row (section 4).

### 3.1 The table

| matter (who) | fire | water | earth | air | ice | telekinesis | blades |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **paper** (foldling, tome pages) | catches in 0.15 s: a one-voxel ember edge creeps, the paper curls and blackens, ash flakes fall / burning: loses cells along the front, a crane cannot fly, folds stop | goes limp, darker and heavy, drips / soaked 6 s: cannot hold a fold (drops to a sheet), tears x1.5, does not burn | a pebble tears a hole and stays caught in the plies / pinned: the weight drags it down | blown open and far, flutters / unfolded, thrown x3 (the designed answer) | frosted white, stiff, brittle / locked 4 s, a blunt blow shatters it | crumpled into a ball with a violet rim / crumpled 3 s, a squeeze tears it | sliced clean in two, light torn edges / a wing, leg or page severs in one stage |
| **ink** (ink drops, ink whale) | boils and steams, dries to a matte cracked crust / dried: cannot move or merge, crumbles | runs, pales and spreads into a stain / diluted: units washed away, slower, under 40% melts | splits the drop, the stone carried inside / split into 2-4 drops | sprayed off in droplets, pushed far / pushed x3, a merge broken | frozen glossy dark with a frost rim / frozen to the floor 4 s, shatters to ink-ice | a quivering ball held with a violet rim / held, a squeeze sprays | cut along the plane: two drops / split (one stage) |
| **glass / mirror** (mirror shard, mirror double, moth mother's panes, wandering echo's trace-glass, alchemy toad's jar) | glows dull red at the hit, glances / hot: ice or water on hot glass cracks x2-x3 (thermal shock) | beads and runs in the cracks / wet: reflections scatter into a cone | a crack web of bright lines, shards fly / cracked then shattered (earth is the answer) | sand-blasts the silvering dull / reflections weaker x0.7; pushed by mass | frosts white-grey / frosted: no reflection 3-4 s, brittle x2 | gripped, a limb twisted until it cracks / two-stage crack then snap | a scratch line / x0.3-0.8, no sever except a cracked limb |
| **wax / lantern** (lantern eater's feet and wicks, moth mother's lantern) | softens, drips, glows / feet lose their grip (drops from a perch), exposed 2 s (fire is light) | hisses, the wick gutters, wax clumps / wet wicks 6 s: no snuff; slips | dents the cage, soot bursts / a lodged 1.5 kg stone pulls it off its perch | the flame gutters, soot blown off / a flare in its tell cancelled, pushed x2.5 | wax stiffens white / feet lose grip 3 s, a blunt hit shatters frozen legs | the cage gripped, squeezed / held 3 s, crumbles 4 cells/s | cuts soot clean, a leg or neck segment in two stages |
| **bronze / bell** (living bell, rune snake's links and head shell, moth mother's brass) | three hits in 4 s: dull red glow 6 s / hot: thermal shock x3 under water or ice | splash and steam off a hot shell / thermal shock if hot | dents; a hit of 40 N s or more **rings** it (its own sound, a visible shudder) / stones bounce off and fall (never lodge in bronze) | swings it / the swing and the countdown shift | frost rim on the shell / the next ring muffled; a frozen clapper shatters on the next hit | grips the clapper still / no ring 3 s; the strap breaks in two stages | bright scratches / x0.3; the strap or a link cut in two stages |
| **stone / slate / chalk** (rune snake's stones, forgotten lecturer's chalk and board, star grain's moons) | stone glows dull red / hot 6 s (thermal shock under water or ice); chalk does not burn (x0.5) | stone darkens wet; chalk turns to paste / chalk x1.5, no reform 6 s | chips and cracks, flakes fly / the best breaker: a stone cracks in two hits | grit and chalk dust blown / chalk dispersed (reforms), the chain slides | frost on stone, chalk skids / links frozen 4 s, brittle | a stone gripped, the chain hangs from it / swung into a wall | chips only (stone); cuts a brass link |
| **root / wood** (root lurker, heart of the pot) | catches after 0.3 s, char front, embers in cracks / burns by its front, the snare lets go | darkens; **feeds it** (sap wells, cracks close) / healing for 6 s (the trap) | notched, the stone lodges in the wood / weighs it, bends it | bends away and springs back 0.6 s, leaves stripped / a bent stalk cannot snare | frost whitens and splits bark / frozen 4 s, brittle to a blunt blow | gripped and pulled up / uproots with a held grip | cut clean: rings and sap show / severs a stalk segment, a root, a bough (two stages) |
| **flesh / leech / hide** (mana leech, alchemy toad's hide) | burns x1.5, it writhes / a latched leech lets go and flees; the toad's wet hide x0.7 | slick; it likes water / a latched leech slips; the toad heals | a stone through its girth cuts it in two / lodges, slows it | thrown / x2.5 | frozen rigid curl / falls off the arm, shatters on a blow | gripped off the arm / squeezed to a pop | cut through the girth / severs (leech one stage, toad's limbs two) |
| **light / star** (star grain) | flares brighter / +20% pull 4 s, still pitted | steams off the hot sun / splash, cells by blunt | cracks the shell, the hot core shows / the best wear | tumbles it / bent most by its pull, often missed | frost stills the orbits / moons drop as pebbles 4 s | gripped, moons wobble / thrown (the answer) | pits only / bent by its pull |
| **cloud / vapour** (devouring cloud) | thins the struck puff / feeds it (+1), vapour lost x1.5 | grows it (rain) / feeds it; with fire: steam break | caught in the vortex, returned hail-crusted / feeds it | puffs stripped, pushed x2 / a large air Burst disperses | freezes puffs into hail that falls / does not feed it | grips the kernel through the eye / drags the cloud | caught and returned crusted |
| **book / leather / oak** (open tome's covers, spine, ribbon) | leather scorches, page edges char black then grey ash / burns page by page; the bookmark burns (the key) | ink runs in streaks, pages swell / soaked: no fire 6 s, its next page cast half power | thuds into oak, pale oak shows / counts twice as a solving hit while jammed | loose pages flip, the ribbon swings / a leaf turns early | pages stiffen white / the leaf cannot turn 4 s | grips the ribbon / holds it out of the gutter 1.5 s | cuts the ribbon (a jam), slits leather and pages |
| **soot** (lantern eater's body) | smoulders, crumbles to ash x1.5 / exposed 2 s | clumps / slips, x0.6 speed | bursts in a cloud, stone lodges / crater 0.32 | blown off (crater x1.6) / knocked off its perch | stiff / drops | gripped / crumbles | cut clean |

### 3.2 The boss matters

| boss | matter | its row (fire / water / earth / air / ice / tk / blades) |
| --- | --- | --- |
| Heart of the Pot | bark over sapwood, leaf clumps, living glass jar, resin heart | wood row; the jar is glass (earth breaks it in the thirst window, frost freezes its sap veins); leaves burn out in 4 s and fall as ash |
| Devouring Cloud | vapour puffs, hail kernel, storm seed | cloud row; a kernel hit chips hail as real ice |
| The Open Tome | paper blocks, leather, oak, brass rod, silk ribbon | book row + paper row |
| Ink Whale | ink to the core, gilt script, the First Letter | ink row (liquid, never chunks; the cut closes with a gilt seam) |
| Moth Mother | brass lantern, glass panes, the flame, silk threads, moths | bronze row (brass), glass row (panes), wax row (flame); a blade cuts a thread in one hit |
| Mirror Double | glass body (65 kg) | glass row; telekinesis twists a limb (crack, then snap) |
| Forgotten Lecturer | chalk body, cloth gown, slate board | stone/chalk row; the gown is cloth (the clothes rule: fire burns it first) |
| Academy Rector (academy_head) | a wizard body | exactly the wizard's path (Knockback, HitChips, clothes, sever): no creature rule |

### 3.3 The other 21 schools

Each other school acts by its element in data/schools.json and the matter's row by its nearest MVP neighbour, then adds its own mark:

| school | acts as | its own mark on creature matter |
| --- | --- | --- |
| lightning | fire's heat 0.3 + charge | pits entry and exit; jumps along conductors (bronze, brass links, wet bodies, ink); stuns 0.4 s (a stagger-tier interrupt on anything charged) |
| metal, magnetism | earth (solid, lodges) | magnetism pulls bronze and brass parts toward the caster (the bell swings, the snake's links align) |
| levitation, gravity | telekinesis (lift) | lifts the body off its feet (a free knockdown with no damage); gravity presses it down (no hover 3 s) |
| psychic, illusion | none (no push) | a ripple from the hit; tells shown to the creature are confused: its next aimed attack picks a wrong mark |
| shadow | none | pools and clings: the struck part darkens, its tells dim (but stay readable: never under the 12 m read) |
| necromancy | earth (bone, lodges) | rot: grey decay spreads on organic matter (paper, wood, flesh), nothing on glass or bronze |
| life, nature | water's wet 0.2-0.3 + thorns (solid) | vines wrap a part (gripped 2 s), heal wood (the trap again on the lurker and the pot) |
| blood | water | splashes and stains; on flesh it drinks (a leech swells) |
| arcane | push 0.6 | unravels academy magic: dims runes and glyph-light on the body (the echo silenced 3 s, the grain's pull off) |
| time | none | slows the struck creature x0.5 for 2 s (its tells too: longer, never shorter); dust-grey crumble chips |
| space | none | a blink push: displaced 1 m along the hit (a knockdown-free relocation) |
| alchemy | whatever its mix became | turns the struck cells to the mix's matter (glass, stone, salt) |
| size | none | shrinks or grows the body x0.8 / x1.2 for 4 s (mass and tiers follow) |
| sound | push 0.6 | rings bronze and glass at their pitch; shatters glass (the mirror's answer) and stops an echo |
| light | heat 0.2 | glances and reflects off glass; exposes dark bodies (the lantern eater); scorches a tiny patch |
| animation | earth (the animated thing, solid) | the thrown object hits as matter |
| beasts | the beast's body (solid) | creature on creature: the impact rule |
| chaos | one of the above by seed | the seeded mark |

## 4. Per creature and boss

M = the designed mass (`body.mass_kg`; runtime in brackets where it differs today). Class from 2.2. `tier_dv` from the file (*
proposed here where the file has none). Sever = what its body lets come off (two stages unless said). Interrupt = 2.7 unless said.
Signature = the one reaction a player must see.

### 4.1 Creatures

| creature | M (kg) | class | take_k | tier_dv | sever | interrupt | signature reaction |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Ink drops (one / great x6) | 1.2 / 7.2 | small | 0.12 | 1.0 / 2.5 / 5.0 (knockdown = smear, fly = blob that splats at 5.5) | none (a cut splits it into two drops, one stage) | stagger+ cancels a coil; any hit in a merge breaks it and stuns both | the dome dents in the hit direction and spits droplets that stain where they land |
| Foldling (crane / frog / box / sheet) | 1.8 | small | 0.035 | 1.0 / 2.5 / 5.0 (crumples at 6.0, never dies of it) | wing, leg, head, tail as paper pieces (blades: one stage) | stagger+ cancels; fire, water, air, ice and telekinesis also change its form (a fold lost) | paper rocks and flaps; the struck ply curls, tears or catches |
| Glyph moth | 0.18 | tiny | 1 | 0.5 / 1.5 / 3.0 | a wing (one stage) | any hit cancels | knocked aside, wing dust puffs; dies on a wall at 4 m/s |
| Wandering echo | 3 | small | 1 | 1.5 / 4.0 / 8.0 | loops at their hinges | stagger+ cancels the lash; copies in flight are not cancelled | trace-glass cracks with a bright line, the loops shudder and re-draw |
| Mana leech | 0.7 | tiny | 1 | 1.5 / 3.0 / 6.0 | cut through the girth (one stage) | stagger+ cancels; a latched leech lets go at `latch_break_Ns` 4 N s | writhes and curls from the hit; latched, it shakes on the arm |
| Rune snake | 21 | medium | 0.4 | 1.0 / 2.5 / 5.0 | a link cut splits it into two snakes; a stone cracks off | stagger+ cancels; a hard middle hit kinks the chain | the struck stone swings, the chain ripples, the rune glow flickers through a crack |
| Alchemy toad | 31 | medium | 1 | 1.0 / 2.5 / 5.0 | legs, tongue (one stage) | stagger+ cancels (a swallowed potion stays); the overload cannot be interrupted | croaks and hops back; the jar stars with cracks; the potion sloshes |
| Mirror shard | 138 (9) | large | 1 | 0.6 / 2.0 / 4.5 (shatters at 6.0) | facets crack off (the split stays its puzzle answer) | stagger+ cancels | a crack web of bright lines and ringing chips; it rocks on its tip |
| Root lurker | 36 | medium (rooted) | 0.8 | 1.2 / 3.0 / never rooted; uprooted 0.8 / 2.0 / 4.0 | stalk segments, the snare vine (one stage) | stagger+ cancels the fling; fire or a cut releases the snare | the stalk bends away and springs back 0.6 s, leaves and bark chips fly, sap beads |
| Living bell | 542 (80) | huge | 1 | 0.5 / 1.5 / never; fallen 0.3 / 1.0 / never | the clapper strap (two stages), the yoke (breaks: the bell drops) | the ring is never cancelled: a stagger shifts the swing (the band recounts), a knockdown damps it and the countdown restarts | it swings and **rings** under a 40 N s hit, a shudder runs round the shell, dents shine |
| Lantern eater | 16 | medium | 1 | 1.0 / 2.5 / 5.0 | legs, neck segments, the chimney cap (telekinesis) | stagger+ cancels | soot bursts from the hit, the cage rattles, the flame inside gutters |
| Star grain | 2 | small | 0.036 | 1.0 / 2.5 / 5.0 (collapses at 6.5) | moons knocked out of orbit (they fall as pebbles) | stagger+ cancels | the sun flickers, the moons scatter wide and swing back |

### 4.2 Bosses

Bosses keep their file's `poise` lines (boss_rules.md 3): a medium fire Bolt rocks, a great charged earth Bolt at least staggers; a
stagger interrupts at most once per 3 s; resist by phase raises `tier_dv`, never removes the reaction (2.7).

| boss | M (kg) | class | tier_dv | sever | interrupt by phase | signature reaction |
| --- | --- | --- | --- | --- | --- | --- |
| Heart of the Pot | 1800 (300) | huge, anchored | 0.25 / 0.8 / 2.0 at the canopy (lever 6 m) | roots, boughs (two stages), a chain link (one: the jar falls), leaf clumps burn off | rooted phase: stagger only by a root torn; thirst window: x0.5 tiers | the struck bough swings (35% share), bark chips fly, sapwood shows, leaves shower |
| Devouring Cloud | 135 | large (vapour) | 1.5 / 3.5 / 6.0 (the kernel) | puffs stripped (re-merge in 4 s unless air or heat) | feeding: a stagger on the kernel only through the eye | the struck puff is blown out of the ring and swings back on its spring; the kernel rings with hail chips |
| The Open Tome | 640 (200) | huge, hovering | 0.8 / 2.0 / 4.0 | the ribbon (one stage), a turning leaf, covers' corners | jammed: x0.5 tiers (it is open); closed: x1.5 | the struck cover swings 0.3 rad per m/s, pages flutter out, the ribbon swings |
| Ink Whale | 1600 (400) | huge | 0.3 / 0.9 / 2.0 | fins (one stage), flukes (two); a body cut closes with a gilt seam | submerged: rock only (the dorsal); a knockdown only while spyhopping or breaching (beaching) | the head knocks back, a ripple runs down the chain, ink splashes and stains |
| Moth Mother | 85 | large | 0.6 / 1.8 / 4.0 * | threads (one stage), panes (break), moths | flare tell: a gust through an opening cancels it; otherwise 3 s cooldown | the lantern swings on its threads, a pane cracks, the flame gutters, moths scatter |
| Mirror Double | 65 | large (a wizard's size) | 1.0 / 2.5 / 5.0 * (as a wizard) | limbs (a cracked limb under a blade or a twist) | mirror law phase: x1.5 tiers on the mirrored side | glass cracks spread from the hit, it staggers like a wizard, the preview plane flickers |
| Forgotten Lecturer | 40 | medium | 1.0 / 2.5 / 5.0 * | the pointer (cut in two), chalk limbs that reform | lesson tell: a gust on the board restarts it; a chalk hit only delays (rock_delay) | chalk bursts in a dust cloud and reforms; the gown tears; the board cracks |
| Academy Rector | 59.3 | a wizard | the wizard's | the wizard's (every part, head included) | the wizard's | the wizard's: Knockback, HitChips, clothes, sever |

## 5. Gate tests (prove it)

A Jolt suite `tests/test_creature_reactions.gd` (in tests/GATE.txt; in two chunks of at most 8 suites with the other trial suites), and
a pure suite `tests/data/test_creature_reactions_data.gd`. Casting is by DRAWING (CLAUDE.md): one CastEvent per school and form is
drawn once per run through StrokeSynth and replayed through `CreatureDirector._cast` at each creature (as the probe of section 1);
blades through its glyph once design/blades lands (until then the director's blades branch). Seeded, fixed 120 Hz, compares numbers
and names.

1. **Every school x every creature x Bolt and Burst** (the 6 + blades x 12 creatures + 7 bosses; the Rector by the wizard suites):
   - the push is real: the centre-of-mass dv > 0, and within 15% of the formula of 2.1 with the file's M, take_k and the spell's J;
   - **its tier is right**: the tier from that dv against the creature's tier_dv equals the table's (small fire Bolt rock, medium fire
     Bolt stagger on tiny/small/medium and rock on large/huge, no medium Bolt flies except the named answers, a great charged earth
     Bolt staggers every boss); light creatures are **not** all at the cap (the foldling's small fire < 1.0 m/s);
   - voxels lost > 0 at the hit point (the nearest lost cell within 1.5 voxels + the crater radius of the contact), never above
     `chip.creature_max_share` unless the file names the answer;
   - a reaction state is set **within 1 physics step**: the flinch timer > 0 and the struck section's joint angular velocity points
     away from the hit (dot > 0), and the visual's additive pose is non-zero on the next frame;
   - the status is set where table 3.1 says (and drawn: the visual's status channel > 0) and not set where it says "-";
   - **no hit passes through**: the shot ends at the creature (contact recorded on it, the missile consumed, rebounded, lodged or
     splashed), never beyond it; the ink drop is hit by a Bolt aimed at its centre from 3 m.
2. **Interrupt**: a stagger-tier hit during a tell cancels it (telegraph 0, next attack >= now + interval / 2) on every creature whose
   rule says so; a rock delays it by 0.1 s; the bell's ring is shifted, never cancelled; a boss's second stagger inside 3 s does not
   cancel; resist by phase never yields dv = 0 or no flinch.
3. **Knockdown and get-up**: a knockdown-tier hit takes the drive off for down_s and the creature is up and steering by
   down_s + getup_s; `cc_immunity_s` holds the next tier at stagger.
4. **Solid matter**: earth and ice lodge (debris attached to the struck body, it moves with it) on every creature except those whose
   file says they bounce (bronze, glass: the stone falls at its feet); water splashes (drops exist, nothing lodged).
5. **Sever**: for each creature with a severable part, the blade (or the file's sever school) at the part takes it off in its stages
   (one stage: off; two: deep-cut then off), never more than one part per spell, never on a part the file guards.
6. **Cry**: every creature cues a hit sound on every hit (light below stagger, heavy at stagger+); the bank has the light and heavy
   sets for all 19 (and the school sets the file names); none is a human voice (art/CREDITS.md source check).
7. **Determinism**: the same seed twice gives the same dv, tier, cells lost and status for 20 hits (numbers compared, not nodes).
8. Data suite: every `data/creatures/bestiary/<id>.json` has M, class, tier_dv (or its class), take_k, sever list, interrupt rule,
   signature, and an answer for every MVP school and blades in its `schools`; encounters.json mass equals `body.mass_kg`.
