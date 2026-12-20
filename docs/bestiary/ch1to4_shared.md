# Chapter 1-4 creatures: shared rules (revision 1)

The six chapter 1-4 designs (ink_drops, foldling, root_lurker, mirror_shard, rune_snake, star_grain) answer the adversarial
critique of 20 Dec here and in each doc's section 11. This page holds the rules they share. Each rule's numbers are in every
creature's data (`knock`, `hit_read`, the attacks' `push`, `view`, `disrupts`, `class`, `vfx_beats`) and the pure suite
tests/data/test_bestiary_ch1to4.gd recomputes them. Hebrew summary: DESIGN.md "התכנון המפורט של יצורי פרקים 1 עד 4".

Guy's complaint behind half of this (20 Dec): monsters do not look affected by the spells that hit them. The answer is
section 1 (every spell moves them by a calibrated amount, never nothing and never a throw that skips the puzzle) and
section 2 (every hit reads within 0.1 s: push, voxel loss, flinch, sound, school state).

## 1. Knockback on creatures: calibrated against real spell momentum

The creature is a Fighter and goes through the same KnockbackModel as a wizard (origin/combat/knockback: gain_hit 2.0,
gain_blast 7.0, school push factor 1 + 1.5 x |element.push|, soft cap dv_soft [5.5, 0.35, 7.0]), with one per-creature number:

    dv = soft_cap( take_k x gain_hit x J x school_k / M )          (a blast: gain_blast and the falloff instead of gain_hit)

`knock.take_k` is the share of the spell's push this body takes. It follows the global spell-physics rule (EVERY SPELL IS
PHYSICAL: a spell is changed by what it hits and goes on with what it did not give up): a small or yielding body stops only
part of a Bolt. Ink splashes round it, paper tears and lets the Bolt through, a 0.3 m sun is mostly glanced past, a chain
gives at its links; a rooted stalk passes part of the push into its anchor. A massive rigid body (the mirror shard) takes it
all. Telekinesis grips the whole body (take_k 1 for its own grip and throw, on every creature: it has its own terms).

Targets every creature meets (checked by `test_knock_calibrated` from the J table below):

- a **small fire Bolt rocks** it (flinch, never a stagger), so a chapter-1 hit always shows and never cancels by accident;
- a **medium fire Bolt staggers** it (its telegraph is lost) unless the body is heavy (the shard only rocks);
- **no medium Bolt of any MVP school throws it** (fly), except the pushes DESIGN made into answers (air on ink and paper:
  `push_mult` 3);
- only **great (charged) Bolts and close blasts throw** it;
- its **impact speed** (the speed at which meeting a wall kills, splats, crumples or shatters it: `knock.impact_mps`) is
  above every medium Bolt's dv, except the designed answers listed in `knock.designed_impact`.

Spell momenta used (the grammar's, docs/tech/knockback.md 2.5; small and great of the schools that doc does not list are
scaled by fire's ratios 0.41 and 4.45):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small J (N s) | 12.6 | 25.2 | 35.3 | 10.1 | 20.2 |
| medium J | 31.0 | 62.1 | 86.9 | 24.8 | 49.7 |
| great charged J | 138.0 | 276.4 | 386.4 | 110.4 | 221.2 |
| school_k | 1.15 | 1.75 | 1.45 | 2.5 | 1.15 |

| creature | M (kg) | take_k | tier_dv (rock < a <= stagger < b <= knockdown < c <= fly) | small fire | medium fire | medium earth | great fire | impact_mps |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ink great drop (6 units) | 7.2 | 0.12 | 1.0 / 2.5 / 5.0 | 0.48 rock | 1.19 stagger | 4.20 knockdown (smear) | 5.29 fly | 5.5 (splat) |
| foldling | 1.8 | 0.035 | 1.0 / 2.5 / 5.0 | 0.56 rock | 1.39 stagger | 4.90 knockdown | 5.74 fly | 6.0 (crumples, never kills) |
| root lurker (rooted) | 36 | 0.8 | 1.2 / 3.0 / never | 0.64 rock | 1.58 stagger | 5.54 knockdown (bent flat) | 6.04 knockdown | uprooted only |
| mirror shard | 138 | 1.0 | 0.6 / 2.0 / 4.5 | 0.21 rock | 0.52 rock | 1.83 stagger | 2.30 knockdown | 6.0 (shatters) |
| rune snake | 21 | 0.4 | 1.0 / 2.5 / 5.0 | 0.55 rock | 1.36 stagger | 4.80 knockdown | 5.69 fly | none (the chain splits at a link instead) |
| star grain | 2.0 | 0.036 | 1.0 / 2.5 / 5.0 | 0.52 rock | 1.28 stagger | 4.54 knockdown | 5.57 fly | 6.5 (collapses there) |

Each doc's section 11.1 has the full table (small, medium, great x five schools) for its body.

Blows a creature gives a wizard are computed the same way the other way round (CLAUDE: momentum is mass x speed): every
contact names its moving mass, its closing speed and the share it gives up (1 for a body that stops on him; less for a
glancing cut or a splash, with the reason), and `J = mass x speed x share`, `dv = 2 J / 59.3`, the tier from [1.0, 2.5, 5.0].
A held push from an anchored body (the lurker's fling and erupt) is a force over a time, and says so. Where DESIGN asked for
a tier the momentum cannot give (the frog's pounce, the box's snap: a 1.8 kg page cannot stagger a 59 kg wizard), the
physics wins, the gameplay DESIGN wanted (the line shake) stays as a stroke tremor, and the doc flags the change for Guy.
No `creature_contact_k` is introduced.

## 2. Every hit reads (Guy, 20 Dec: "monsters do not look affected")

Within 0.1 s of any hit (`hit_read.latency_s`), from the 12 m duel camera:

1. **the push of its tier** (section 1): even a rock moves the struck part at least `hit_read.min_flinch_m` (5 cm) or turns it
   `hit_read.min_flinch_rad` (0.14 rad, 8 degrees), whichever the body reads by (the mirror shard 4 cm, a single ink unit 3 cm:
   a 0.13 m drop that moves 3 cm and splashes 6+ droplets reads as well as a 5 cm move of a bigger body); a stagger loses
   the telegraph visibly;
2. **voxel loss at the point** in the creature's own matter (ink droplets and stains, paper scraps and torn fibres, bark
   chips and sap, glass chips and a crack web, slate chips and a flickering rune, star sparks and a pit), at least
   `hit_read.min_chips` cells for a small Bolt, more by damage; the pieces are real (local, capped, sleeping);
3. **its matter's flash** (one frame, the struck cells brighten toward white by 30%, never the school's colour on the body
   unless the school's state takes it);
4. **a hurt sound** by tier (CC0, L1 game-crisp);
5. **the school's state** (dried, soaked, frozen, burning, cracked...) starting where it hit.

Gate test to build per creature: `test_hit_reads` (a small fire Bolt on the body: the struck part moves >= min_flinch_m or turns
>= 8 degrees, >= min_chips cells leave as pieces, a hurt cue fires, all within 0.1 s).

## 3. Attacks from outside the frozen drawing camera (DESIGN "צייר, ואז כוון")

While the wizard draws, his camera is frozen behind and above him. Its view: a cone of about 50 degrees half-angle round his
facing, plus the floor round his feet in front and to the sides (within 1.5 m: his feet are in the lower third). Behind him
is off-screen. Every attack says in its data `view`:

- `in_view_only`: the AI starts it only when its source is inside that view while the target draws (when he is not drawing
  his camera is free and he can look), or
- an off-camera compliance: an **in-world tell at the victim** (on screen), **directional audio**, and **+0.2 s** added to its
  telegraph (`extra_telegraph_s`). An attack that cannot give both may not start from off-camera while the target draws.

The ink drop's ceiling drip (ink thread and drips landing in front of his feet 0.4 s before the drop) and the lurker's lash
from behind (leaves shaken loose by the coil fall round him, a directional creak) are the two the critique named. Shots
from the player's own camera (`pov_*`) are added to every creature's list beside the 12 m shots.

## 4. Disruption budget per wizard

Creature effects on the stroke do not stack without a limit. Each attack's data names what it disrupts (`disrupts.kind`):

| kind | examples | rule |
| --- | --- | --- |
| tremor | crane dive flinch 0.02, snare drag 0.015, lodged burrs 0.006 each, edge-rake flinch 0.02, lodged splinter 0.004 | the active tremors are summed and scaled so the sum never passes `budget.tremor_raw_max` 0.06 screen height (0.03 after the recognizer's half filter) |
| pull | star grain's tug drift 0.03, the snare's drag on the body | at most one pull at a time; after one ends, 1.5 s immune to pulls |
| view | mirror shard's glint dazzle | at most one view effect at a time; 3 s immune to dazzle after one (shard doc 11); after any view effect ends 1.5 s immune to view effects |
| accuracy | ink on the wand -0.1 | never stacks with itself; with another accuracy penalty (the leech) only the strongest applies |
| cancel | a stagger or knockdown, the snake's bite on the wand forearm | not budgeted: it is the knockback tier, telegraphed >= 0.3 s |

The budget lives on the wizard (a DisruptionBudget node beside the knockback guard), so it holds across every group of the
bestiary. Numbers: `budget.*` in each creature's data repeat these (impl: true) until the lead moves them into tuning.json.

## 5. Waves: one table, within the caps

From this group alone wave 6 on hard was 19 bodies, and the other groups add more from wave 6, over the arena's cap of 24
(every drop, piece and summon counts). The lead owns one cross-bestiary wave table; until it exists this group keeps to a
share of it:

- waves 1-4: at most 12 bodies from this group (on hard), 10 on normal, 7 on easy;
- waves 6-10: at most 10 on hard, 8 on normal, 6 on easy, leaving at least 14 slots for the other groups and for splits
  (ink splits, snake pieces, shard splinter actors count when they appear: a split that would pass the arena cap merges the
  smallest piece back into stains, rubble or a dark stone instead);
- a great drop counts as one body however many units it holds.

| wave | ink | foldling | lurker | shard | snake | grain | hard total |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8 | 2 | - | - | - | - | 10 |
| 2 | 6 | 2 | 2 | - | - | - | 10 |
| 3 | 8 | - | 2 | 2 | - | - | 12 |
| 4 | - | 3 | 2 | 2 | 1 | 2 | 10 |
| 6 | 3 (great) | 2 | 2 | 1 | 1 | 1 | 10 |
| 7 | 6 | - | 2 | - | 2 | - | 10 |
| 8 | - | 2 | - | 2 | 1 | 2 | 7 |
| 9 | - | - | - | 2 | 2 | 2 | 6 |
| 10 | - | - | - | - | - | 2 | 2 |

(Easy / normal counts are in each doc's section 7.)

## 6. One attack grammar, one accent each

In a mixed wave the player must tell who is attacking and how. Every attack has a `class` with a fixed tell grammar:

| class | the tell | examples |
| --- | --- | --- |
| melee | the body coils (a visible gather of its own shape) plus a sound | ink coil, frog crouch, lurker lash coil, shard spin-up, snake rear |
| ranged | a point or an aim line pointing at the target | snake's lifted stone and its sigil, shard's dish point, grain's whirling moon, lurker's pod and talon |
| area | a mark on the floor at the area's true size | lurker's heaving ring, ink wave's spread, grain's collapse dust ring |

"Gold brightens" is no longer anyone's wind-up. Each creature has its own accent, at least 15 Delta E (CIE76) from the
others' and at least 10 from every school colour and the Ward:

| creature | accent | where |
| --- | --- | --- |
| ink drops | gilded stroke `#ead9a0` (DESIGN, kept) | the letter-stroke |
| foldling | seal-red knot `#b5475a` | the printed knot rune and the crease tell |
| root lurker | growth-tonic green sap `#9fd36a` (talon amber `#c88d3a`) | sap channel, cut faces, the tonic glow |
| mirror shard | cold edge glint `#d0e4f0` | facet edges and the align line |
| rune snake | verdigris brass `#6f9e8c` (its runes are school colours) | beads and links |
| star grain | starlight blue-white `#bcd4ff` | the sun and the moons' glow |

Movement apart: ink hops (0.5-0.8 s), the frog hops (0.7 s), the shard no longer hops: it pivot-walks on its facet tips
(no airborne phase), the snake crawls, the lurker burrows, the grain and crane fly.

## 7. Trial lessons use only what the chapter has taught

DESIGN 540-550: chapter 1 teaches fire, earth, Bolt, Burst; 2 water, air, Wall; 3 ice, lightning, Beam; 4 telekinesis,
levitation, Rune; 5 necromancy, life, Raise; 6 psychic, shadow, Imbue; 7 arcane, blood, time; 8 the advanced schools. A
trial's lesson and its kill may use only schools and forms taught up to its chapter (`modes.trials.counter_schools`, checked
by `test_trial_counters_taught`). Waves and deathmatch keep the full designs (players there have every school). The Ward
and movement (step, jump) are taught from chapter 1.

## 8. Mass from matter

A body's mass is its cells x voxel volume x density. The mirror shard was 9 kg for 1.3 m of solid glass; it is now 138 kg
(4000 cells of 2.4 cm glass at 2.5 g/cm3 after the facets are re-voxeled as plates, shard doc 11). The other five keep their
masses (DESIGN's ink unit and page, the lurker, snake and grain designs), but their chapter-1 voxel models are filled lumps
whose cell counts give 3-30 times those masses (the lurker 7192 cells of 4 cm, the snake 16068 of 3.3 cm). Open for the
build: re-voxel the lurker's root fan and the snake's stones to the design masses (thinner stones, a lighter fan) or raise
the masses and redo the calibration; the lead decides before the rigs are built.

## 9. Read and visual bar

Every tell in this group carries the 18 Dec read rule: a symbol a creature shows that the player must read (the snake's
school sigil, the gem's counter glyph) is at least 15% of the screen height at 12 m (its presentation scales; the body does
not). Every attack has four VFX beats (anticipation, release, impact, dissipation) with timings and the greyscale,
colour-blind (deuteranopia, protanopia, tritanopia) and 12 m checks in each doc's section 11.4; each creature's tells go
through the independent effects critics (docs/style/effects_bar.md) before they ship.

## 10. Sound

Creatures make non-human sound from CC0 recordings stylized to L1 game-crisp, or our own synthesis of non-tuned noise; no
tuned resonator stands in for matter (the shard's idle glint and the grain's comb shimmer are now CC0 recordings), no
ElevenLabs.
