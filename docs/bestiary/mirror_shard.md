# Mirror Shard (chapter 3)

**The story's fight (25 Dec, [living_fights.md](living_fights.md)):** after the first right answer the fight goes on: the pair passes a turning ray between them.

Detailed, buildable design. Data: `data/creatures/bestiary/mirror_shard.json`. DESIGN.md: table row "רסיס מראה" ("a lump
of mirror voxels that moves in hops; reflects beams and light spells, and its splinters keep reflecting; earth and sound
shatter it") and the Hebrew summary "רסיס מראה: התכנון המפורט".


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

The academy's scrying mirrors cracked in the observatory's first storm; the shards kept looking and gathered into one restless
cluster round a core of thick glass. Six large facets and four splinters, each edged with a broken **gilt frame**, stand on
one point and hop. It is not a crystal golem and has no face: the big **face** facet is what it aims.

- **Size:** 1.27 x 1.3 x 0.84 m (voxel 2.4 cm), 62 px wide at 12 m.
- **Readability:** the glass is neutral silver-grey (C* under 12), so the gilt frame edges and the moving glints are the
  accent (11%). The only saturated colour on it is a **held reflection**: a facet reflecting your beam glows in your beam's
  colour. Frost (grey-white, matte) reads clearly different from clean glass.
- **Colour rules:** changed from the chapter1 model, whose painted sky bands were 12 from ice and close to metal; the frame
  `#c58b53` was 10.5 from animation.

| role | colour | kind |
| --- | --- | --- |
| glass_dark | `#2a3340` | body |
| glass_mid | `#4b5868` | body |
| glass_light | `#7d8a99` | body |
| glass_sheen | `#c9d0d6` | body |
| glint | `#d3dade` | body |
| core_glass | `#5f7a72` | body |
| frame | `#6e6a78` | body (dark pewter) |
| frame_light | `#d0e4f0` | body (the accent, cold edge glint) |
| crack | `#c9d0d6` | body |
| frost | `#b9c0c4` | body |
| soot | `#2a2420` | body |
| reflection | `the reflected spell's school colour, only while it reflects` | magic (reserved meaning) |

## 2. Body plan and rig

138 kg (revision 1, 11.5: cells x density; was 9 kg). The core is the root (it takes the pivot torques); six facets hang on stiff hinges (kp 90-140) and four splinters on soft
springs. Every facet has a silvered back layer and solid glass body; the core is thick green-grey glass.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **core** | 43.0 | root (was 'violet'); hop impulses act here | solid thick glass, green-grey edge colour inside (#5f7a72) | cracks (web) at 60% then shatters at 35%: death |
| **face** | 31.1 | hinge y +-0.5 to core, kp 90 (was 'blue'): the big mirror it aims | mirror: silvered back layer (1 voxel, #4b5868), glass body | cracks, then breaks off (a split facet becomes a splinter actor if over 120 cells) |
| **west** | 15.6 | hinge y +-0.5, kp 90 | as face | as face |
| **east** | 13.8 | hinge y +-0.5, kp 90 | as face | as face |
| **lower** | 13.1 | hinge y +-0.3, kp 140: the foot point | as face | losing it makes it hop lopsided (hop length x0.6) |
| **crown** | 9.0 | hinge y +-0.5, kp 90 | as face | as face |
| **rear_spike** | 11.4 | hinge y +-0.4, kp 90 | as face | as face |
| **splinters** | 1.2 | 4 small bodies (0.15 kg) on soft springs: the ammunition of the splinter spray | glass | spent by the spray; any hit knocks one off |

**Breaking:** glass cracks before it breaks: a hit leaves a crack web (1 / 2 / 3 rings by tier); a facet under 60% of its
cells is cracked, under 35% it breaks off. A kinetic hit that splits off a facet of 120 cells or more makes a **splinter
actor** (4.1 kg; reflects only; dies to any blunt hit); at most 4 actors come from one shard. **Remains:** real glass pieces
(cap 40, sleeping, glinting, ringing when stepped on), glittering dust after resonance, a slumped blob after melting.

## 3. Animation set

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 1.5 / 3 | keyed rest + procedural: the core turns +-0.2 rad as if looking around; facets breathe +-0.05 rad out of phase | 0 s rest; 1.2 s turn to the nearest light | a glint runs across one facet every 1.5-3 s (seeded); variation: 1 in 3 idles it 'preens', tilting each facet in turn |
| **pivot_step** (was hop) | 0.9 | physics: a torque topples it from its foot point onto the next facet tip (0.6 m) and a PD catch stands it on its point; always one floor contact, never airborne | 0 s rest; 0.15 s gather; 0.2 s impulse; 0.55 s splay; 0.75 s land: lower point contact; 1 s rest | glass clink at landing; splinters jiggle on their springs; IK: the lower point plants on the floor contact (it does not slide) |
| **turn** | 0.4 | a hop in place with yaw: tumbles about the lower point up to 1.57 rad |  | facets sweep reflections across the floor |
| **alert** | 0.3 | keyed | 0 s rest; 0.15 s face turns to the drawing wizard; 0.3 s a ring of glint runs round all facet edges | high clean ring |
| **align** | 0.25 | the face (or the facet nearest the threat line) rotates so its normal bisects the caster and the reflection target |  | the aligned facet's edge lights up bright (the 'it will reflect' tell) |
| **reflect** | while the beam lasts | physics of the beam: the facet's real normal reflects the beam; the facet shudders 0.02 rad at 12 Hz |  | the facet glows in the beam's colour; cracks spread if the beam lasts 2 s (1 crack ring per 2 s) |
| **glint_windup** | 0.4 | keyed dish | 0 s rest; 0.4 s dish | a white-gold point gathers at the focus 0.5 m in front (grows 0 -> 0.12 m) |
| **spray_windup** | 0.45 | keyed | 0 s rest; 0.2 s rears back 0.3 rad; 0.45 s splinters lift 3 cm and tremble | rising tick-tick of glass |
| **rake_windup** | 0.35 | keyed edge_out + spin-up 0 -> 6 rad/s yaw | 0 s rest; 0.35 s edge_out | rising ring tone, the edges flash |
| **rake** | 0.3 | physics: spinning lunge 1.5 m, facets' real colliders cut |  | glass shrieks on contact |
| **recover** | 0.5 | keyed back to rest |  | wobbles on its point (vulnerable) |
| **hurt** | 0.15 / 0.4 | physics impulse at the hit point + the struck facet snaps back 0.25 rad and rings |  | crack web at the point (1/2/3 rings by tier), glass chips fly away from the hit, a bright flash along the crack |
| **stagger** | 0.5 | physics: wobbles on its point, may hop sideways once |  | telegraph lost |
| **knockdown** | 0.8 | physics: root lock off, it topples onto its side, facets clatter (each contact cracks 1 ring if over 4 m/s) |  | glass ringing |
| **getup** | 0.6 | facets push against the floor (keyed splay against the contact) and a righting torque stands it on its point |  | clink |
| **frosted** | 4 | shader: the struck facets frost (grey-white, no reflection) |  | frost crackle |
| **resonating** | 0.4 | procedural: all facets vibrate 0.03 rad at 30 Hz, amplitude rising |  | the edges blur; rising whine; then bursts |
| **death** | 1 | physics |  | by cause: shattered (facets break into real pieces outward from the blow), resonance (bursts to glittering dust in a ring), melted (sags orange and slumps into a blob over 1.5 s), thrown (smashes on the wall) |

Key poses (facet hinge angles about y, positive = outward):

| pose (rad) | face.y | west.y | east.y | crown.y | rear_spike.y | lower.y |
| --- | --- | --- | --- | --- | --- | --- |
| **rest** | 0 | 0 | 0 | 0 | 0 | 0 |
| **gather** | -0.3 | 0.4 | -0.4 | 0.3 | -0.3 | 0 |
| **splay** | 0.2 | -0.45 | 0.45 | -0.4 | 0.35 | 0.1 |
| **dish** | 0 | 0.5 | -0.5 | 0.45 | -0.4 | 0 |
| **edge_out** | 0.5 | 0.5 | 0.5 | 0.5 | 0.4 | 0 |

**Hurt flinch:** the impulse lands at the hit point (the shard rocks on its foot) and the struck facet snaps back 0.25 rad and
rings; the crack web grows from the exact point. **Stagger** wobbles it on its point (telegraph lost). **Knockdown** releases
the root lock: it topples onto a side and every hard facet contact (over 4 m/s) cracks one ring; it **gets up** by pushing a
facet against the floor and a righting torque (0.6 s). A throw into a wall at 6 m/s shatters it.

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **reflect** | 0.3 s + the flood: the facet turns (align_s, at least 0.25 s) and its edge lights in a cold line; then it floods with YOUR beam's colour for 0.3 s before anything comes back | 30 m; the reflected beam along the mirror law (angle in = angle out) from the struck point | active as long as the beam is held after the flood, recover 0.3 s | only Beams and area light come back: the caster's beam at 70% along the mirror law after the 0.3 s flood, mid-hold while it is held; Bolts glance off by the mirror law and scatter (never aimed back) and crack the glass | as_spell | missiles instead of beams; come from the side (it turns at 0.25 s); fire while it is mid-hop (it cannot align in the air); frost the facet; a portal; earth or sound | 0 | it reads the charged spell at the wand tip like a human foe (colour and form) after read_delay_s, then turns; firing faster than read_delay_s + 0.25 s beats it | all |
| **glint_flash** | 0.4 s: the facets close into a dish and a white-gold point grows in front of it | 10 m; a 4 degree cone at the target's head | active 0.1 s, recover 0.5 s | dazzle: a 0.1 s ramp to a 45% white wash of his view (not the HUD), fading over 0.9 s; 3 s dazzle immunity per victim (no stacking from several shards); accessibility mode: a darkened vignette; needs a light within 6 m (break the lantern) | none | Ward; Wall; turn away; shadow on it (dull); fight it away from lights | 6 | the glyph in progress keeps going (the recognizer does not change); the dazzle hides the foe's trail for 1 s, so you read him worse | all |
| **splinter_spray** | 0.45 s: it rears back and three splinters lift off its body and tremble | 1.7 / 6 m; 3 glass splinters in an 8 degree fan at 16 m/s | active 0.1 s, recover 0.5 s | 3 glass splinters (0.21 kg each, 3.4 N s: rock) that cut and LODGE until they fall after 4 s; 6 splinter bodies, 3 per volley, refilled from a cracked facet | rock | sidestep; Ward; Wall; a hit during the rear (stagger) | 4 | a lodged splinter in the wand hand adds 0.004 tremor; a rock push does not cancel the stroke | all |
| **edge_rake** | 0.35 s: the facets turn edge-out and it spins up with a rising ring | 1.5 m; spinning lunge, 0.6 m radius of edges | active 0.3 s, recover 0.5 s | the face facet's edge sweeps him: 31 kg at 3 m/s, glancing (20%) = 18.7 N s, a rock; cut up to 1.5 cm (robe first) | rock | step back 1.5 m; Wall; an earth Bolt during the spin-up | 3 | a cut on the wand forearm makes the arm flinch: stroke tremor 0.02 for 0.3 s (as the crane's dive) | all |

## 5. Mechanic and school reactions

**What it disrupts:** aiming and form choice. A Beam or a light spell aimed at a facet that faces you comes back. It reads
the charged spell at your wand tip like a human foe (after `read_delay_s`) and needs 0.25 s more to turn, so a fast release,
a shot from the side or a shot while it hops beats it. Missiles are never reflected: matter hits and cracks it.
**How to beat it:** earth (shatters) and sound (resonance, within 4 m), frost the facet before you beam, or a portal.

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | hot | Energy: a fire Beam is REFLECTED by an aligned facet (see reflect). A fire Bolt is a missile: it hits, scorches the glass (soot film: that facet reflects at 50% for 6 s) and cracks it by heat. Fire held on it for 3 s heats the glass red: it sags and loses its facets' alignment (cannot reflect while hot, 5 s) (soot_s 6, melt_s 3, hot_s 5) | yes: 3 s held fire melts it (death: slumped glass) |
| **water** | wet | Water fills the cracks and beads on the glass: a wet facet scatters a reflected beam into a 25 degree cone (weaker, 3 beams at 30% each). Hot glass hit by water cracks at once (thermal shock: every cracked facet breaks) (wet_s 6, scatter_deg 25, scatter_share 0.3) | only with heat (thermal shock) |
| **earth** | cracked | DESIGN: earth shatters it. A stone is solid: the struck facet breaks (cracks if over 60% cells left, else shatters) and 40% of the force reaches the facets around it (crack web). A medium stone Bolt on the core shatters the whole shard; stone splinters lodge between facets (neighbour_share 0.4) | yes: a medium stone Bolt on the core, or two on facets |
| **air** | - | Heavy (138 kg): a medium air Bolt only rocks it (0.90 m/s), a great charged one knocks it down; mid-pivot a stagger-tier push topples it. Air blades only scratch glass | only by throwing it into a wall (impact 6 m/s shatters) |
| **ice** | frosted | Frost on glass: the struck facets frost white-grey for 4 s and do not reflect (frosted glass); the frost is the answer for beams. Frozen glass is more brittle: blunt hits break it x1.5 (frost_s 4, brittle_k 1.5) | no |
| **lightning** | - | Glass insulates: lightning neither chains into it nor is reflected unless it is a Beam (a lightning Beam reflects like any energy beam). It pits the surface (2 cells) | only by wear |
| **telekinesis** | gripped | Grips it whole (it cannot hop or turn facets: no reflect while held). A throw into a wall at 6 m/s or more shatters it; squeeze cracks the core in 1.2 s (squeeze_s 1.2) | yes: thrown or squeezed |
| **levitation** | floating | Lifted it cannot hop; it turns slowly (0.5 rad/s) and still reflects. A levitated shard dropped from 2 m cracks | no |
| **metal** | - | The gilt frame bits are brass (non-ferrous): no pull. Metal shards break glass like stone (solid) | as earth, x0.6 |
| **psychic** | - | A shard of an enchanted mirror has no mind; confusion does nothing. Psychic is not reflected (not a beam or light) | no |
| **shadow** | dulled | Shadow is darkness, not light: it is not reflected. Shadow on the shard dulls it 4 s (no light to gather: no glint flash) (dull_s 4) | no |
| **necromancy** | - | Nothing to raise; shattered glass is not a body | no |
| **life** | - | Glass is not alive: nothing | no |
| **blood** | - | A blood cut only scratches glass (blades rule); blood splashed on a facet darkens it: it reflects at 50% for 6 s | only by wear |
| **arcane** | - | An arcane Beam reflects (energy). An arcane Bolt is raw force: full blunt damage, cracks like a stone at 0.6 | as earth x0.6 |
| **time** | slowed | Slowed: hops and facet turns take 2x; rewind restores the shard's cracked cells (2 s back) - a mistake (slow_k 2) | no |
| **gravity** | heavy | Heavy: it cannot hop (it slides), and a facet's weight makes it settle face-down: aligned facets droop 0.4 rad (worse aim) (droop_rad 0.4) | no |
| **space** | - | A beam fired through a portal arrives from a direction the shard is not facing: the classic answer (it cannot turn in time) | no |
| **alchemy** | transmuted | Glass to sand: the struck facet pours down as sand (its cells become a sand pile), the cleanest kill on a facet; glass to metal: it stops reflecting light-school spells but reflects beams as a metal mirror (transmute_s 6) | yes: transmuting the core |
| **size** | resized | Shrink: facets half size (beams pass beside it more often). Grow: bigger mirror (a mistake) (shrink_k 0.5) | no |
| **illusion** | - | Decoys are light: it reflects a decoy's fake trail back (harmless) and wastes its glint on it | no |
| **sound** | resonating | DESIGN: sound shatters it. Resonance: a sound Bolt or Burst within 4 m sets the glass ringing (0.4 s of rising whine, the facets blur), then the whole shard bursts to glittering dust; a sound Nova shatters every shard within 4 m (resonance_m 4, resonance_s 0.4) | yes: one sound hit within 4 m |
| **nature** | bound | Vines bind it (cannot hop 3 s); thorns scratch (bind_s 3) | no |
| **light** | charged | A light Beam, Burst or Nova is returned by an aligned facet after the flood; a light Bolt glances by the mirror law and is not returned. Light that strikes an unaligned facet charges it: the next glint flash comes 50% sooner. The trap of chapter 3's light (charge_k 0.5) | no |
| **animation** | - | Animated objects are foes; it edge-rakes them | no |
| **beasts** | - | Summoned creatures are foes; a glyph moth that lands on it is reflected-burned by its glint | no |
| **chaos** | - | A random school at 150%: as that school; a chaos Beam is reflected if its school would be | as that school |
| **blades** | - | Blades only scratch glass (DESIGN: blades only chip stone and metal): 1-2 cells, no severing | only by wear |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | A missile is NOT reflected: it hits and cracks (by its matter). Earth and sound Bolts are the answer; a fire or light Bolt scorches/charges. |
| **burst** | A Burst at point blank (2 m cone) hits several facets at once: stone grit cracks the facing ones; it is the tool against a divided swarm of splinters. |
| **beam** | Every energy Beam (fire, lightning, light, arcane, shadow excluded) is reflected by an aligned facet at 70% power along the mirror law; a matter Beam (water, earth grit, ice shards) is not: it hits and cracks. |
| **wall** | A Wall blocks the splinter spray and the glint flash; a reflected beam hitting the caster's own wall stops there. |
| **nova** | A Nova from the caster: missiles of matter, cracks every facet facing him; a light Nova is reflected back from every aligned facet (dangerous). |
| **rune** | It hops onto runes (each landing is contact); an earth rune's spikes shatter it. |
| **raise** | Nothing to raise from glass. |
| **imbue** | A sound-imbued wand tip touching it (the wand as a stick) sets it resonating: shattered. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **idle** | hops slowly round the nearest light; -> engage when a wizard within 14 m draws or is within 8 m |
| **engage** | circle the target at 3-6 m on 1 s hops, keeping its face toward him; prefer to stand between the target and a light source (the glint needs light) |
| **align** | when it reads a charged Beam or a light spell aimed at it (read_delay_s), turn the nearest facet to reflect back at the caster (0.25 s); between hops only |
| **attack** | edge rake if within 1.5 m; splinter spray at 1.7-6 m while it has splinters; glint flash if a light is within 6 m and the target faces it |
| **divided** | a split facet becomes a splinter actor (1.2 kg): it only aligns and reflects, hops 0.6 m, and dies to any blunt hit |
| **flee** | after losing 50% of its cells it hops away to 8 m behind cover and aligns there |

- **Target:** the wizard who is drawing within 14 m, else the nearest; in deathmatch the nearest player; a reflected beam goes back toward its caster, never chosen.
- **Cover and breakables:** stands beside cover so only its face shows; uses lit braziers and lanterns as its light source and avoids dark corners; its edge rake breaks wooden props in its way.
- **Group:** two or more shards stand at angles so a beam reflected by one meets another (they chain the reflection: each bounce x0.7); they never stand in a line with the target.

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.3 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.5 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | reflect, spray | reflect, spray, rake | all | all; chains reflections |
| align_s | 0.4 | 0.35 | 0.3 | 0.25 |

## 7. Where it appears

- **Trials, chapter 3** (ice, lightning, Beam): two shards on the observatory steps by the braziers, then the Devouring
  Cloud. The lesson: a Beam comes back; frost the facet, use earth or sound, or come from the side.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 3 | 1 / 1 / 2 | anti-beam: punishes beam spam |
| 4 | 1 / 2 / 2 | with foldlings |
| 6 | 1 / 1 / 1 | with root lurkers (snared wizards cannot angle) |
| 8 | 2 / 2 / 2 | reflection chains round the star grains |
| 9 | 2 / 2 / 2 | screen for the rune snakes |

- **Deathmatch:** eligible (weight 1.0); hops out of a broken window or mirror. It reflects everyone's beams alike.
- **Beasts school:** not a summon.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **hop_land** | CC0 glass clink (wine glass tap) + small stone tick | short bright clink, one note per landing |
| **idle_glint** | CC0 glass tick recording, stylized L1 | a tiny dry tick under the visual glint (revision 1: no tuned partials) |
| **align** | CC0 glass slide on glass | a short rising squeak |
| **reflect** | the beam's own sound, band-passed and delayed 20 ms | the beam's voice coming back thinner |
| **glint** | CC0 glass ring (struck), stylized | a bright 'ting' on release |
| **spray** | CC0 glass shards scatter | three crisp ticks |
| **rake** | CC0 glass scrape + spin whoosh | rising ring, then a shriek on contact |
| **crack** | CC0 glass crack (ice crack as a substitute) | dry crack scaled by tier |
| **resonance** | CC0 wine glass rub (rising), stylized | a rising whine 0.4 s, then a burst |
| **shatter** | CC0 glass break | a chunky break with a few big real pieces and a short tinkle tail (L1: half tails) |

| cue | what it looks like |
| --- | --- |
| **reflect_tell** | the aligned facet's edge lights in a bright line (frame gold) 0.25 s before it can reflect: readable at 12 m |
| **reflected_beam** | the reflected beam keeps the caster's VFX at 70% width; a cracked facet splits it in three |
| **crack_web** | bright white crack lines through the glass, rings by tier; real glass chips |
| **glint** | a white-gold point grows in the dish focus, then a narrow flash cone and a screen wash on the victim |
| **frost** | grey-white frost over the facet, no reflection |
| **resonance** | facets blur and the edges vibrate; then glitter dust |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers, palette Delta E >= 10 |
| test_mirror_shard (gate, to build) | `test_mirror_law` | a fire Beam hitting an aligned facet at 30 degrees leaves at 30 degrees (+-2) on the other side of the facet's real normal, at 70% power |
| test_mirror_shard | `test_missiles_not_reflected` | a fire Bolt and an earth Bolt on the same facet are not reflected; the earth Bolt cracks it (cells lost > 0, crack rings >= 1) |
| test_mirror_shard | `test_align_read_delay` | a Beam released less than read_delay_s + align_s after the charge appears is not reflected; one released after is |
| test_mirror_shard | `test_frost_stops_reflection` | an ice hit frosts the facet: a Beam on it within 4 s is absorbed, after 4 s reflected |
| test_mirror_shard | `test_sound_resonance` | one sound Bolt within 4 m shatters it 0.4 s later; at 6 m it does not |
| test_mirror_shard | `test_divide` | a kinetic hit splitting a facet of 120+ cells spawns a splinter actor; one under 120 does not; at most 4 actors from one shard |
| test_mirror_shard | `test_hop_physical` | hops are impulses at the core with the lower point making floor contact; a stagger-tier hit in the air tips it over (knockdown, root lock released) and it gets up within 0.6 s of landing |
| test_mirror_shard | `test_rake_contact` | the edge rake's facet colliders touch the wizard and take voxels with a cut (cloth first) |
| test_mirror_shard | `test_determinism` | two runs with seed 7 give the same hop path and crack patterns |

| shot | what it must show |
| --- | --- |
| shard_reflect | a fire Beam reflected off the lit facet back at the caster; the tell line on the facet edge before it |
| shard_cracked_split | a cracked facet splitting a beam into three |
| shard_earth_shatter | a stone Bolt shattering it: real pieces, crack web flash |
| shard_resonance | sound Burst: the whine blur and the glitter burst |
| shard_hop_12m | the hop cycle from 12 m: gather, splay, landing on its point |
| shard_glint | the dish, the growing point and the flash |

## 10. Build delta from beasts/chapter1

- Hops become gather + impulse at the core with the lower point making real floor contact (today: an upward kick on a 1.0 s
  beat while circling).
- Reflection follows the real facet normal (mirror law), only for beams and light, after the read delay and the 0.25 s
  align; today it replays the cast from the struck facet.
- New attacks: glint_flash (light-dependent dazzle), splinter_spray (solid, lodging glass), edge_rake (body contact).
  The generic ice `strike` within 1.7 m goes.
- Cracks: crack-web rings by tier, cracked facets reflect weaker and scatter. Wear kills (35% core), not only earth/sound.
- Palette: neutral silver-grey glass; the only colour is a held reflection.

## 11. Revision 1: answers to the critique of 20 Dec

The shared rules are in [ch1to4_shared.md](ch1to4_shared.md); this section applies them to this body and answers every
finding (11.7). Where this section and sections 1-10 differ, this section wins.

### 11.1 Knockback calibrated against real spell momentum (finding 1)

The shard is now 138 kg of glass (11.5), so spells move it the way they move a heavy thing: a small or medium fire Bolt rocks it (and cracks it: missiles are never reflected), the heavy schools' medium Bolts stagger it, great Bolts knock it down, and only great charged water or earth Bolts can throw it hard enough to shatter on a wall. Earth still breaks it by its own reaction (cracks and shatters), so the lesson does not depend on walls.

Body M = 138.0 kg, take_k = 1.0. dv = soft_cap(take_k x push_mult x 2.0 x J x school_k / M) (shared 1).

| Bolt | J (N s) | school_k | push_mult | dv (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | 1.15 | 1.0 | 0.21 | rock |
| medium fire bolt | 31.0 | 1.15 | 1.0 | 0.52 | rock |
| great fire bolt | 138.0 | 1.15 | 1.0 | 2.3 | knockdown |
| small water bolt | 25.2 | 1.75 | 1.0 | 0.64 | stagger |
| medium water bolt | 62.1 | 1.75 | 1.0 | 1.58 | stagger |
| great water bolt | 276.4 | 1.75 | 1.0 | 6.03 | fly |
| small earth bolt | 35.3 | 1.45 | 1.0 | 0.74 | stagger |
| medium earth bolt | 86.9 | 1.45 | 1.0 | 1.83 | stagger |
| great earth bolt | 386.4 | 1.45 | 1.0 | 6.42 | fly |
| small air bolt | 10.1 | 2.5 | 1.0 | 0.37 | rock |
| medium air bolt | 24.8 | 2.5 | 1.0 | 0.9 | stagger |
| great air bolt | 110.4 | 2.5 | 1.0 | 4.0 | knockdown |
| small ice bolt | 20.2 | 1.15 | 1.0 | 0.34 | rock |
| medium ice bolt | 49.7 | 1.15 | 1.0 | 0.83 | stagger |
| great ice bolt | 221.2 | 1.15 | 1.0 | 3.69 | knockdown |

### 11.2 Every hit reads (Guy, 20 Dec)

Within 0.1 s: the tier's push, at least 6 cells lost at the point as real pieces, the matter flash, a hurt sound by
tier and the school's state. The smallest flinch that must read from 12 m: 0.04 m or 0.14 rad of the struck part.

| tier | what the player sees |
| --- | --- |
| rock | the whole cluster rocks 2-6 cm on its foot, the struck facet snaps back 0.25 rad and rings, a crack web (1 ring) at the exact point, 6+ glass chips fly away, a bright flash runs along the crack |
| stagger | it wobbles on its point and takes a stumbling pivot step; the telegraph is lost; 2 crack rings |
| knockdown | it topples onto its side, facets clatter (each contact over 4 m/s cracks one ring), it pushes up on a facet and stands (0.6 s) |
| fly | only from great charged pushes: it slides and tumbles; into a wall at 6 m/s it shatters |

### 11.3 Its blows on a wizard, from momentum (finding 13)

| attack | class | blow (moving mass x speed x share, or force x time) | J (N s) | dv on 59.3 kg (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| reflect | ranged | a real spell: the caster's own beam returned at 70%: it pushes by that beam's momentum x0.7 | - | - | as_spell |
| glint_flash | ranged | no contact: light only: no matter touches him | 0 | 0 | none |
| splinter_spray | ranged | 0.21 kg x 16.0 m/s x 1.0: one 6-cell glass splinter; it lodges | 3.36 | 0.11 | rock |
| edge_rake | melee | 31.1 kg x 3.0 m/s x 0.2: the face facet's edge, glancing: it cuts and slides past | 18.66 | 0.63 | rock |



### 11.4 Off-camera rule, disruption budget and the four VFX beats (findings 2, 3, 19)

| attack | from outside the frozen drawing camera | disrupts |
| --- | --- | --- |
| reflect | in view only: the AI starts it only from inside the target's view while he draws | none (it returns the caster's own spell) |
| glint_flash | in view only: the AI starts it only from inside the target's view while he draws | view (one view effect at a time; 3 s dazzle immunity) |
| splinter_spray | in view only: the AI starts it only from inside the target's view while he draws | tremor 0.004 |
| edge_rake | in view only: the AI starts it only from inside the target's view while he draws | tremor 0.02 |

| attack | anticipation | release | impact | dissipation | greyscale / colour-blind / 12 m |
| --- | --- | --- | --- | --- | --- |
| reflect | read + align (0.55-0.75 s): the facet turns to the caster, its edge lights in a cold #d0e4f0 line | flood 0.3 s: the facet fills with the caster's own beam colour from the struck point outward, the cracks glowing first | return: the reflected beam leaves along the mirror law at 70% width; a cracked facet fans it into three | cut +0.1 s: the facet drains to grey in 0.2 s, a little heat shimmer and a tick of cooling glass | the flood is the brightest thing on the shard / the flood is the caster's own colour: he knows it by the fill shape, not the hue / a 0.9 m facet filling from a point |
| glint_flash | 0-0.4 s: the facets close into a dish; a cold white point grows 0 -> 0.12 m at the focus, the lantern's light visibly bends into it | 0.4 s: a narrow cone of light (4 degrees) at his head | 0.4-0.5 s: the 0.1 s ramp to a 45% wash of his view (vignette in accessibility mode) | 0.5-1.4 s: the wash fades; the dish opens; the lantern flickers | the growing point is the brightest pixel in the yard / white: value only / a 0.12 m point growing in a dish silhouette |
| splinter_spray | 0-0.45 s: it rears back, three splinters lift off and tremble, pointing at him (aim lines of glint) | 0.45 s: three ticks: splinters fly in an 8 degree fan with thin glint streaks | 0.55 s: they bite cloth and skin: fibre puffs, a bead of blood, the splinter glinting in the robe | 0.55-4.5 s: lodged splinters glint as he moves, then drop and break into chips | glints are the lightest values / shape: three aimed points / three 1 px glints converging: weak at 12 m, so the rear-back silhouette carries it |
| edge_rake | 0-0.35 s: the facets turn edge-out and it spins up on its foot, a rising ring, the cold edge line flashing round | 0.35 s: the spin sweeps: a ring of edge glints | 0.4 s: a slit in the robe, a thin cut, glass shriek and a few glass chips | 0.4-0.9 s: it wobbles to a stop on its point (vulnerable) | edge glints against dark glass / motion: the spin / a 1.3 m cluster spinning |

### 11.5 Changes

- **Mass (finding 14):** 138 kg from its cells (4000 cells of 2.4 cm glass at 2.5 g/cm3 after the facets are re-voxeled as
  plates 3 cells thick with a solid core; the chapter-1 model's 9560 filled cells would be 331 kg). Parts: core 43.0, face
  31.1, west 15.6, east 13.8, lower 13.1, crown 9.0, rear spike 11.4, splinters 6 x 0.21. A splinter actor is 4.1 kg.
- **Calibration (finding 1):** take_k 1, tier_dv [0.6, 2.0, 4.5]; medium Bolts rock or stagger it; a wall shatters it only from
  a great charged throw (6 m/s). Earth's own reaction (cracks, shatter) stays the answer.
- **It no longer hops (finding 16):** it pivot-walks, toppling from its foot onto a facet tip and catching itself (0.6 m per
  0.9 s step), never airborne. The old counter "fire while it hops" becomes "shoot while it pivots": mid-step it cannot align.
  ("hop" in sections 2-10 now means one pivot step.)
- **Reflection (finding 8):** align_s at least 0.25 on every tier (0.4 / 0.35 / 0.3 / 0.25); after it aligns, the facet floods
  with the caster's colour for 0.3 s before anything returns, so the caster can cut his beam; a held beam is returned mid-hold
  from the end of the flood. With main's EVERY SPELL IS PHYSICAL: Bolts glance off the glass by the global mirror law and
  scatter, never aimed at the caster; the shard's own power is the coherent, aimed return of Beams and area light. The light
  school row no longer says "any form": a light Bolt glances and charges the facet.
- **Glint (finding 9):** 45% peak, 0.1 s ramp in, 3 s dazzle immunity per victim from any shard (no stacking or chaining with 4
  shards), an accessibility mode (a darkened vignette instead of white), and "break the lantern" as a counter.
- **Splinter ammo (finding 15):** 6 splinter bodies, 3 per volley, refilled from a cracked facet only.
- **Edge rake (finding 13):** a heavy body's glancing edge: 18.7 N s, a rock.
- **Reading the form (finding 22):** the charged orb at the wand tip shows only the school's colour and the size (DESIGN "צייר,
  ואז כוון"); a human foe reads the form from the drawn glyph's ending, shown to him at 15% of the screen at 12 m. The shard
  reads the same: the glyph's ending after read_delay_s, never the orb's hidden form. A visible form mark on the orb is
  proposed to the VFX owners, not assumed.
- **Sound (finding 18):** the idle glint is a CC0 glass tick recording (no tuned partials); the flood has its own CC0 squeal.
- **Trial (finding 4):** chapter 3 lesson uses ice and earth (sound is chapter 8).
- **Accent (finding 16):** cold edge glint `#d0e4f0`; the frame is dark pewter `#6e6a78` (no gold).

### 11.6 Where it appears (finding 3)

The section 7 wave table is the revised one (the group's share of the arena cap, shared 5).

### 11.7 Findings answered

| finding | answer |
| --- | --- |
| 1 light bodies | 138 kg, take_k 1, tier_dv [0.6, 2, 4.5], shatter at 6 m/s only from great charged throws |
| 3 waves and disruptions | w6 hard 1, w8/w9 hard 2; the glint is the one view effect, 3 s immunity |
| 4 trial schools | ice and earth only |
| 8 reflection | align_s >= 0.25, 0.3 s flood the caster can cut, held beams mid-hold, Bolts glance by the mirror law, light row fixed |
| 9 glint | 45%, 0.1 s ramp, 3 s immunity, vignette mode, break the lantern |
| 13 push tiers | rake 18.7 N s rock; splinters 3.4 N s rock |
| 14 mass | 138 kg from cells x density; hop impulses gone (pivot walk); tiers redone |
| 15 ammo | 6 bodies, 3 per volley, refill from a cracked facet |
| 16 sameness | pivot walk (no airborne phase); cold edge accent |
| 18 sound | CC0 glass tick instead of sine partials |
| 19 VFX | four beats per attack (11.4) |
| 22 reading the form | it reads the glyph's ending (as a human foe can), not a form the orb does not show |
| LOW | "active while the beam lasts s" fixed; trials differ from easy |
