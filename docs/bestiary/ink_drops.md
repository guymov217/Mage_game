# Ink Drops (chapter 1)

Detailed, buildable design on top of DESIGN "טיפות דיו: העיצוב המלא" (DESIGN.md 656-748) and its data
(`data/creatures/ink_drops.json`), which stay the source for what they already fixed. New data:
`data/creatures/bestiary/ink_drops.json` (entries marked `same_as` repeat a chapter-1 number and are checked equal). Hebrew
summary in DESIGN.md: "טיפות דיו: התכנון המפורט".


**Shared terms (the same in all six chapter 1-4 designs).**

- **Knockback on creatures.** A creature is a Fighter, so a hit pushes it through the same KnockbackModel as a wizard
  (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast 7.0, school push factor, blast falloff), with the creature's own
  mass. The push's speed of its centre of mass `dv` picks the tier from the creature's `knock.tier_dv` = [stagger, knockdown,
  fly] (m/s). Below the first it **rocks** (flinch only). A stagger or more **interrupts any telegraph** (the attack is
  lost, its cooldown restarts at half). Knockdown and fly release the root's angular X/Z lock (creature.gd:243-244) so the
  body really topples, tumbles and hits things; get-up is a PD righting torque on the root plus the creature's own get-up
  pose. A thrown creature that meets a wall, a prop or a wizard at `knockback.impact_min_mps` or more strikes it as a body
  (`knockback.impact_J_k` x mass x speed): everything breaks.
- **Push tiers of attacks** are the tier the blow gives a 59 kg wizard at normal difficulty (rock, stagger, knockdown,
  fly, or none); `as_spell` means the creature casts or reflects a real spell, which pushes by that spell's own momentum.
- **Damage to a wizard** is never a bare number: every creature blow is a physical contact or a solid/liquid missile with a
  kind (cut, stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss,
  cloth damage, wounds and push. `J` here is at normal difficulty (x `damage_k` by tier).
- **Poses.** Keyed poses are hinge targets (rad) for the rig's PD motors (creature_rig.gd), blended by the state machine
  (cross-fade 0.08 s unless given); procedural secondary motion is added on top. Times are in seconds at 120 Hz physics,
  previews at 30 fps.
- **Reading the player.** A creature sees what a human foe sees: that a wizard is drawing (the light line is in the world)
  at once; the glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the
  wand tip (its school colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It
  never reads the grammar's result, mana or the player's input directly.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Numbers in this doc are at `normal` unless marked.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour
  (data/schools.json) and from the Ward #f3ead2; only `magic_palette` entries may use a school's colour, and only to mean
  that school.


## 1. Concept, silhouette and readability

DESIGN (kept): ink that ran out of the library's open books; a swarm of 6-8 drops that merge into a great drop; each drop
carries one gilded letter-stroke, and a great drop shows one stroke per drop merged (count the strokes, know the size). A
low glossy dome, no face, no eyes; it behaves like ink (beads, bridges, runs down walls, dries, stains).

- **Size:** small 0.24 x 0.16 x 0.24 m (12 px at 12 m), great of 6: 0.44 m (21 px).
- **Readability:** the dark body is the night; the gilded stroke (L* 87, 10% of the silhouette) is what separates it.
- **Colours:** kept; all at least 10 Delta E from every school colour and the Ward.

| role | colour | kind |
| --- | --- | --- |
| body | `#141936` | body |
| sheen | `#2c3a78` | body |
| heart | `#070914` | body |
| stain | `#1b2140` | body |
| dried | `#2a2622` | body |
| dried_crack | `#4a4038` | body |
| frozen | `#33476e` | body |
| diluted | `#2c3f78` | body |
| stroke | `#ead9a0` | body |

## 2. Body plan and rig

One rigid body per drop (a great drop is one body of n units, 1.2 kg each). Squash, stretch, dents and ripples are the
InkSurface shader only; the physics never deforms.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **body** | 1.2 | root: one rigid body per drop (a great drop is one body of n units) | ink to the core; a thick dark heart at the bottom centre (2x2x2, up to 4x3x4) | no limbs: a cut along a plane splits it into two drops by the units on each side (each at least 1 unit, else a stain); the heart under 50% = it loses cohesion: a great drop bursts into small drops, a small one dies |

**Sever map:** ink has no limbs, so a cut is a plane split: a blade (or a blood cut, a thorn) through a great drop splits it
into two drops by the units on each side (each at least 1 unit, else a stain). **The heart** (thick ink at the bottom
centre): under 50% of its cells the drop loses cohesion: a great drop bursts into small drops, a small one dies.

## 3. Animation set

All motion is real (hops are impulses, the leap is ballistic, the wave a rolling collider); the look of ink is the shader
(squash_y, stretch_xz, lean, dent, ripple, stroke_glow).

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **pooled** | until a wizard is within 8 m | shader: squash_y 0.5, stroke_glow 0.3 |  | a slow surface ripple 0.6 Hz; strokes breathe in 8 steps per 2.4 s (DESIGN); variation: 1 in 4 cycles a bubble rises and pops (seeded) |
| **idle** | 1 / 2 | shader: squash_y 1.0 +-0.04 at 1.2 Hz |  | the dome leans 5% toward the nearest light line |
| **hop** | 0.5 / 0.8 | physics impulse (real hop) + shader squash and stretch | 0 s anticipation: squash_y 0.75, stretch_xz 1.15; 0.12 s launch: squash_y 1.15, stretch_xz 0.92 (impulse); 0.2 s air: elongated along the arc; 0.4 s land: squash_y 0.7, stretch_xz 1.25; 0.5 s settle: 3 Hz jiggle 0.4 s | the stroke slides back on the skin in the air (drag) |
| **climb** | while climbing | physics: a wall-normal stick force and 0.4 m/s up; shader flattens against the wall |  | drips a thin trail behind (stain decal) |
| **turn** | 0.15 | no front: the lean bulge moves to the new heading |  | - |
| **alert** | 0.3 | shader: squash_y 1.0 -> 1.15 (it 'perks up'), stroke_glow 0.3 -> 0.6 |  | a soft rising suck |
| **bridge** | 0.3 | shader: a neck of ink stretches between two drops |  | DESIGN: the merge tell |
| **merge** | 0.5 | the two bodies are replaced by one of the summed units at the mass-weighted centre; shader rolls them together |  | strokes count up; the vulnerable moment |
| **coil** | 0.45 / 0.7 | shader: squash_y 0.6, the far side rises (lean -0.2), stroke_glow 1.0 climbing to the top |  | rising suck |
| **leap** | 0.4 | physics: ballistic at 6 m/s toward where the wand hand was when the coil began |  | stretched teardrop |
| **splash** | 0.2 | the drop is replaced by splash stains (radius 0.25 / 0.6 m) |  | spray of droplets (visual) and real stains |
| **wave_windup** | 0.6 | shader: a great drop spreads flat and wide (stretch_xz 1.6), strokes run to the front edge |  | a heavy slosh |
| **wave** | 0.75 | physics: a flat box collider 1.4 m wide rolls forward 3 m at 4 m/s, then re-beads |  | a curling lip |
| **drip_windup** | 0.4 | on a ledge or cover top: shader stretches the drop down as a teardrop 0.2 m, the stroke turns to point down |  | a thin tick-tick |
| **regather** | 1.2 / 1.5 | the stains within 0.6 m flow back into one body |  | a slurp |
| **hurt** | 0.1 / 0.3 | physics impulse + shader dent at the hit point (depth 0.02 / 0.04 / 0.06 m by tier) and a ripple ring; the dome shears away from the hit (10 / 18 / 25%) |  | ink droplets thrown away from the hit (stains) |
| **stagger** | 0.4 | shader: spills flat for 0.4 s (squash 0.5) |  | the coil in progress is lost |
| **knockdown** | 0.4 | smear: the body slides with the push as a puddle (friction 0.6) leaving a stain trail, then regathers |  | - |
| **dried** | 4 | matte crust shader, no motion |  | cracks spread; then crumbles |
| **frozen** | 4 | frost shader, pinned to the floor |  | frost rim emits |
| **death** | 0.8 | physics/remains |  | by cause: dried (crust cracks and crumbles to 6-10 crumbs), frozen-shattered (ink-ice shards melt to stains in 3 s), cut (two halves slump to stains), diluted (melts into a pale stain), squeezed (sprayed out of the grip), splatted (a wall splat star); the stroke rises 0.6 m and fades |

**Hurt flinch by direction and strength:** a dent at the hit point (2 / 4 / 6 cm by tier), a ripple ring from it, the dome
shears away from the hit (10 / 18 / 25%) and droplets fly the same way as stains. **Stagger** spills it flat (coil lost).
**Knockdown** for ink is a **smear**: the body slides with the push as a puddle, leaving a stain trail, then regathers.
**Fly** is an airborne blob that splats on what it meets (at 4 m/s or more half of it stays on the wall).

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **leap_splash** | 0.45 / 0.7 s: DESIGN (kept): it presses down, rises on the far side, and its gilded strokes climb to its top and brighten | 2.5 / 3.5 m; splash radius 0.25 m (small) / 0.6 m (great) at the wand hand as it was when the coil began | active 0.4 s, recover 1.2 / 1.5 s | a liquid splash: no harm; on the wand or wand hand: accuracy -0.1 for 5 s (refreshes, never stacks); elsewhere it stains the robe and pushes like a liquid splash (J = 1.2 kg x 6 m/s = 7.2 per unit: a rock); on the Ward costs 8 / 20 | rock | DESIGN: a 1 m sidestep, a jump, moving the wand hand during the coil, Ward in front, hitting it during the coil; water on the wand clears the stain | 2.2 | it is drawn by the light line: a long glyph near the swarm invites leaps; the penalty lowers the grammar's accuracy, never the recognizer | all |
| **ink_wave** | 0.6 s: a great drop of 4+ units spreads flat and wide and its strokes run to its front edge | 3 m; a 1.4 m wide low wave rolling 3 m at 4 m/s at shin height | active 0.75 s, recover 1 s | a liquid hit on the shins: stains the boots and hem (robe x0.5 darker), boots slick: walk speed -15% for 2 s; push J 8 (a rock); no accuracy loss | rock | jump; step aside 1 m; a Wall; fire dries the wave front (it stops) | 6 | does not touch the wand: it punishes standing still to draw | normal and hard (great drops of 4+) |
| **ceiling_drip** | 0.4 s: on a ledge or cover top above a wizard it stretches down into a hanging teardrop and its stroke points down | 1 m; the wand hand within 1 m horizontally below a perch at least 1.5 m high | active 0.3 s, recover 1.2 / 1.5 s | as leap_splash on the wand hand (accuracy -0.1 for 5 s) | none | step aside; look up: the teardrop is visible; Ward overhead; hit the perch (everything breaks: the cover top falls with it) | 4 | the drip happens while the wizard stands still to draw under cover: cover is not free | easy, normal, hard |

## 5. Mechanic and school reactions

DESIGN (kept): a splash on the wand or wand hand lowers accuracy by 0.1 for 5 s (refreshes, never stacks). The six MVP
schools and the five forms are DESIGN's; the rest are new here.

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | dried | DESIGN (kept): dries 2 / 3 / 5 units (S / M / L, charge doubles) into a matte cracked crust that cannot move or merge; it crumbles alone after 4 s or shatters on the next hit. A great drop dries in layers (the dried units flake off as crumbs, the rest lives) (units 2 / 3 / 5, crumble_s 4) | yes |
| **water** | diluted | DESIGN (kept): washes 1 / 1.5 / 2.5 units away as a pale stain; it pales and slows 10% per fifth lost; under 40% it melts. Water on the wand clears the ink penalty (units 1 / 1.5 / 2.5) | yes (dilution) |
| **earth** | split | DESIGN (kept): a stone splits a great drop into 2-4 drops flung 1.5-3 m; the stone stops inside the largest piece and is carried (solid matter). A small drop bursts round the stone and dies. Burst grit lodges: 0.3 unit smeared per grain, 10% less hop each (to 50%) (pieces 2 / 4, fling_m 1.5 / 3) | yes (small drops) |
| **air** | - | DESIGN (kept): pushes drops 3x (they are light), breaks a merge mid-way, sprays 0.2 unit off a small drop, deflects a drop mid-leap; kills only by throwing it into a wall (4 m/s splat takes half) (push_mult 3) | by wall splat |
| **ice** | frozen | DESIGN (kept): freezes 2 / 3 / 5 units to the floor for 4 s; a blunt blow shatters frozen ink into ink-ice shards that melt to stains; an ice shard lodges and freezes what is round it (units 2 / 3 / 5, thaw_s 4) | yes (frozen then struck) |
| **lightning** | spattered | Ink is wet and conducts: a lightning hit boils the struck unit into a spatter (0.5 unit lost as stains in a 1 m ring) and the charge jumps to every drop within 1 m (each loses 0.2 unit); a pool of ink stains under a wizard carries a lightning rune's shock (boil_units 0.5, chain_m 1, chain_units 0.2) | yes (small drops) |
| **telekinesis** | held | DESIGN (kept): holds a drop of up to 6 units as a quivering ball with a violet rim; squeezing sprays 1.6 units/s; a throw splatters it where it lands; thrown onto a foe's wand it stains it (not the thrower's in the first 0.5 s) (squeeze 1.6) | yes (squeezed) |
| **levitation** | floating | Lifted ink cannot hop: a floating drop drifts and its leap has no footing (no attack) for 3 s; it beads into a sphere (float_s 3) | no |
| **metal** | - | Ink is not metal: nothing; metal shards are solid and split it like small stones (a third of the effect) | as earth x0.33 |
| **psychic** | - | No mind: it is drawn to the light line, not thinking. Psychic does nothing (it would drive off a summoned drop if ever summonable) | no |
| **shadow** | lost | Shadow hides the light line from the ink: a wizard drawing inside his own shadow cloud does not pull drops (no 1.6x attraction) for its duration | no |
| **necromancy** | - | Ink is not a body: nothing to raise | no |
| **life** | - | Ink is not alive: no heal and no growth. A life vine grips a drop like nature's roots (no hop for 3 s) | no |
| **blood** | mixed | Blood mixes into ink: the drop darkens red-black and grows by the blood's volume (+0.5 unit per blood hit): a mistake; a blood cut through it splits it like a blade (grow_units 0.5) | no (it grows) |
| **arcane** | - | Raw force: splits a great drop like stone (without lodging) and kills a small one; ignores grit and the dried crust's hardness | yes |
| **time** | slowed | A slow zone halves its hops and coil; rewind on the wand removes the ink penalty (the wand returns to 2 s ago) (slow_k 2) | no |
| **gravity** | pooled | Heavy ink flattens into a pool (no hop, no leap) for 4 s; a gravity well gathers every drop within 3 m into one great drop (a mistake) (heavy_s 4, well_m 3) | no |
| **space** | - | A leaping drop that enters a portal comes out the other side still leaping (it can hit the portal's owner) | no |
| **alchemy** | transmuted | Ink to stone: the struck drop becomes a stone dome (it cannot move; a blunt hit breaks it, and the stone stays); ink to water: it is washed out (dies) (transmute_s 6) | yes |
| **size** | resized | Shrink: units x0.5 (a great drop of 6 counts as 3: its leap reach shrinks); grow: x1.5 (a mistake) (shrink_k 0.5) | no |
| **illusion** | - | A decoy that draws a fake trail pulls the drops 1.6x like a real light line (they leap at the decoy): a working lure | no |
| **sound** | rippled | A sound wave ripples the ink: a merge in progress breaks, drops within 3 m are stunned 0.6 s (they wobble flat) (stun_s 0.6, reach_m 3) | no |
| **nature** | - | Roots grip a drop (it cannot hop 3 s); thorns split it like a blade | as blades |
| **light** | lured | Light is the light line's kin: a light spell's glow pulls drops like a drawing wizard (1.6x toward it) for its duration: a lure | no |
| **animation** | - | An animated object is matter: drops leap at it if it carries a light (an animated lantern lures them) | no |
| **beasts** | - | Summoned foldlings and moths are foes; drops splash on them (a soaked foldling: see foldling water) | no |
| **chaos** | - | As the random school at 150% | as that school |
| **blades** | cut | A blade cuts a drop along its plane: a great drop splits into two drops with the units on each side (each at least 1 unit, else a stain); a small drop is cut in two stains | yes (small drops) |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | DESIGN (kept): one drop: a small one dies, a great one splits (earth), dries (fire), freezes (ice) or washes (water). The tool for the great drop. |
| **burst** | DESIGN (kept): every drop in the cone at once: the tool for scattering, best before they merge. |
| **beam** | DESIGN (kept): a held stream: fire dries 3 units/s along it, water washes, earth grinds; sweep it over the swarm before it merges. |
| **wall** | DESIGN (kept): stops leaps (a drop smears on it and runs down); they climb earth and ice Walls slowly; a fire Wall shuts them out; a water Wall washes. |
| **nova** | A Nova round the wizard flings every drop within its radius outward (3x push): a swarm on him is thrown off and splats on walls. |
| **rune** | DESIGN (kept): drops trigger runes: a fire rune dries the passing swarm, earth spikes fling them, an ice rune freezes them in a ring. |
| **raise** | Nothing to raise from ink. |
| **imbue** | A fire-imbued wand tip dries a drop it touches; a water-imbued wand clears its own stain at once. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **pooled** | a spill; -> seek when a wizard is within 8 m (DESIGN) |
| **seek** | toward the wizard drawing within 10 m (1.6x), else the nearest; spread in an arc of 120 degrees round him (normal) so one Burst cone cannot catch all |
| **gather** | two drops within 1.5 m pull together; bridge 0.3 s; merge 0.5 s (DESIGN) |
| **coil_leap** | within 2.5 m (great 3.5 m) of the wand hand: coil and leap |
| **perch** | if a ledge or cover top 1.5 m+ is within 3 m and the wizard stands still drawing under it: climb (0.4 m/s) and drip |
| **wave** | a great drop of 4+ units within 3 m of a wizard standing still: ink wave |
| **regather** | after a splash, split or smear: 1.2-1.5 s, stunned, no merge for 3 s after a split |
| **avoid** | keep 1.5 m from fire, burning spots, fire Walls and water pools (DESIGN) |

- **Target:** DESIGN (kept): the wizard drawing within 10 m, else the nearest; in deathmatch the nearest player unless someone draws within 10 m.
- **Cover:** climbs cover to perch and drip; flows round Walls; avoids fire; a dried crust on cover top falls when the cover breaks.
- **Group:** a swarm of 6-8 merges in pairs toward one great drop; on hard the great drop forms behind the small ones (they screen it).

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.2 | 1.15 | 1 | 0.85 |
| cooldown_k | 1.3 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | leap | leap, drip | leap, drip, wave | leap, drip, wave |
| merge_cooldown_s | 4 | 3.5 | 3 | 2.5 |

## 7. Where it appears

- **Trials, chapter 1:** DESIGN (kept): the library spill (6 drops), then 8 drops with two foldlings.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 1 | 4 / 6 / 8 | the opening swarm (one spill per gate) |
| 2 | 4 / 6 / 6 | with foldlings |
| 3 | 0 / 6 / 8 | fodder that pins players for root lurkers |
| 6 | 0 / 4 / 6 | pre-merged great drops (2-3 units) with mirror shards |
| 7 | 4 / 6 / 8 | noise round the rune snakes |

- **Deathmatch:** eligible (weight 1.0): an inkwell or open book spills and rises to 6 drops in 1.2 s; the swarm is one event.
- **Beasts school:** not a launch summon (DESIGN).

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **hop** | DESIGN: CC0 wet sounds, stylized | a soft dry-ish wet 'flip' |
| **merge** | CC0 thick liquid | a thick 'glorp' falling in pitch |
| **coil** | CC0 suction, stylized | a rising suck over the tell, cut sharp |
| **splash_wand** | CC0 splat + pen scratch | a sharp smear with a pen-scratch grain on top |
| **splash** | CC0 splat | the smear alone |
| **wave** | CC0 water slosh (thick), stylized | a heavy slosh and a rolling lap |
| **drip** | CC0 drip, pitched down | a fat drop 'plip' |
| **dry** | CC0 sizzle + crackle | a short hiss ending in a dry crackle |
| **crumble** | CC0 flaking | crisp flakes |
| **freeze** | CC0 ice tick | glassy ticking |
| **shatter** | CC0 ice break | a crisp break with a dull core |
| **regather** | CC0 slurp | a short slurp |

| cue | what it looks like |
| --- | --- |
| **stroke** | DESIGN (kept): the gilded stroke breathes in 8 steps per 2.4 s; it climbs and brightens in the coil (the tell) |
| **squash** | squash and stretch on the InkSurface shader (render only) |
| **stain** | decals 20 s, fading in the last 2 s; on robes: darkened cloth, drips |
| **wave** | a flat curling ink lip with strokes riding its front |
| **dried** | matte crust, cracks spreading, crumbs |
| **frozen** | dark glossy ink-ice with an emissive frost rim |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers, palette Delta E >= 10 |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_same_as_base` | every same_as number equals data/creatures/ink_drops.json at that path (no drift from DESIGN's chapter-1 numbers) |
| test_ink_drops (gate, to build) | `test_squash_cycle` | over one hop the shader's squash_y passes 0.75 -> 1.15 -> 0.7 -> 1.0 (+-0.05) at the keyed times while the body stays one rigid body |
| test_ink_drops | `test_cut_split_units` | a blade plane through a 4-unit drop gives two drops whose units sum to 4 minus the stains, each at least 1 |
| test_ink_drops | `test_knock_smear` | dv 3 m/s smears it into a sliding puddle that regathers in 1.2-1.5 s; dv 4.5 into a wall splats half of it |
| test_ink_drops | `test_wave_telegraph` | a great drop of 4+ units spreads 0.6 s before the wave; a jump over it takes no stain |
| test_ink_drops | `test_ceiling_drip` | a drop perched 1.8 m on a cover top over a still drawing wizard drips after 0.4 s; breaking the cover drops it without a splash on him |
| test_ink_drops | `test_death_by_cause` | fire leaves crumbs, ice+blunt leaves ink-ice shards, water leaves a pale stain, a blade leaves two stains |
| test_ink_drops | `test_determinism` | same seed, same merges and leaps for 20 s |

| shot | what it must show |
| --- | --- |
| ink_coil_vs_idle_12m | a coiled drop beside an idle one from 12 m: the climbing strokes read |
| ink_merge_bridge | the bridge and the merge, strokes counting up |
| ink_wave | a great drop spreading and rolling its wave, a wizard jumping it |
| ink_drip | a drop hanging from a cover top and dripping on the wand hand |
| ink_deaths | dried crumbs, ink-ice shatter, pale stain, cut halves side by side |

## 10. Build delta from beasts/chapter1

- Most of the chapter-1 design is built and stays (the most complete creature).
- New: the knockback tiers for ink (smear / splat), hurt dents and ripples by tier and direction, the cut-plane split rule,
  the heart rule (under 50% loses cohesion), two new attacks (ink_wave for great drops, ceiling_drip from perches), the
  non-MVP school reactions, waves and deathmatch entries, tiers.
