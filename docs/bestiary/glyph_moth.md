# Glyph Moth (`glyph_moth`): detailed design

**The story's fight (25 Dec, [living_fights.md](living_fights.md)):** after the first right answer the fight goes on: the flock writes figures round him.

DESIGN: "הבסטיארי הקסום" (table row and "עש סמלים: העיצוב המפורט"). Data: `data/creatures/bestiary/glyph_moth.json` (every number). Trial chapter 6. Disrupts: **the drawing (a stroke's length in time)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The grimoires' margins are full of half-drawn glyphs; moths hatched there and learned to eat light. They are drawn to the line a wand draws and they bite it: a symbol that takes longer than a second comes out cut. The eyespots on their wings are fragments of strokes they have eaten, printed in gilt.

## 1. Concept, silhouette, matter, readability, colour

Small and pale: wing scale in dusty mauve and fawn with dark veins, nothing saturated, so a swarm reads as pale flecks against the night and the gilt eyespots carry the read. The fed glow (after a bite) marks the moths that have just eaten.

- **Silhouette:** a moth with long-tailed hind wings, a fluffy pale ruff and two big eyespots on the forewings; in flight a fluttering pale diamond, in a swarm a cloud of pale flecks
- **Original:** not a fairy, pixie or butterfly: an insect born in book margins; its eyespots are fragments of the glyph strokes it has eaten, printed in gilt
- **Size:** 0.365 x 0.23 x 0.11 m (voxel 0.005 m). From the foe camera at 12 m: 17.7 x 11.2 x 5.3 px (minimum 10 px).
- **Accent:** `eyespot`, `fed_glow` cover at least 0.1 of the silhouette at L* >= 82. Accent family: gilt lime (eaten wand light), used by no other creature.
- **The tell reads (critique H4):** the bite's tell is the pose with the wings opened flat on the line (span 0.365 m = 17.7 px at 12 m) and the eyespots flaring into a 0.22 m glow pair (10.7 px), the line under it glowing brighter; never the edge-on V (5-11 px).

| key | colour | role |
| --- | --- | --- |
| wing | `#8f7690` | dusty mauve wing scale |
| wing_pale | `#cdbca6` | pale wing bands |
| vein | `#4a3a4c` | wing veins and edges |
| ruff | `#bfae98` | the furred ruff |
| abdomen | `#7c6a70` | the segmented abdomen |
| eyes | `#3a2a20` | the moth's own eyes |
| eyespot | `#c7db70` | gilt-lime glyph-fragment eyespots (accent; was #ddcc99, 9.7 from time) |
| fed_glow | `#bade6f` | the abdomen's lime glow after it bit a line (accent; was #ffddcc, 12 from the Ward) |

## 2. Body plan and rig

**Inside:** never hollow: the wings are two layers of thin vellum-scale that tear and hole, the thorax a furred ruff over flight muscle, the abdomen packed with pale light-dust (what it digests from eaten lines) that puffs out when it is cut

Three parts and four hinged wings. Wings hole and tear; a lost forewing sends it spiralling down to crawl. Its abdomen of light-dust puffs when pierced. It dies to almost anything, which is fine: its danger is the swarm and the timing, not its health.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| ruff (root, thorax) | 0.06 | fur over flight muscle | root | root |
| head | 0.01 | chitin, eyes, feelers | fixed on `ruff`, axis -, limit 0 rad, kp 0 / kd 0 | a cut or a pierce takes it: dead |
| abdomen | 0.05 | light-dust in segments | fixed on `ruff`, axis -, limit 0 rad, kp 0 / kd 0 | pierced: the dust leaks and it dies in 3 s |
| forewings (2) | 0.03 | two vellum-scale layers | hinge on `ruff`, axis y, limit 1.1 rad, kp 6 / kd 0.1 (holds a glide pose; the flap is visual) | torn off by any cut or at 50% holed: one gone = it spirals down and crawls |
| hindwings (2) | 0.03 | two vellum-scale layers | hinge on `ruff`, axis y, limit 1.1 rad, kp 6 / kd 0.1 | torn off: it flies lopsided (turn rate halved) |

- **Flight (critique H4):** lift is a force on the ruff (weight x 1.0 while it has two forewings), not the product of flapping PD bodies at 120 Hz; the wing bodies only hold the glide, swept, flat or folded pose for physics (hits, tears, lift area), and the visible wingbeat is a visual-only bone layer on the wing meshes.
- **Total mass:** 0.18 kg. **Wear rule:** dies at 35% of its cells lost (existing), a head or abdomen pierce, both forewings off, or any hit of 2 N s or more on its body (it is tiny)
- **Poise (pushes on it):** 0.18 kg: every push throws it (capped at knockback.part_dv_max 12 m/s); a moth thrown into a wall or a prop at 4 m/s or more dies

| how it died | what it leaves |
| --- | --- |
| burned | a flare and a curl of ash; burning, it falls trailing sparks that light cloth it lands on |
| cut | torn wing pieces that flutter down slowly (light pieces, capped) and a puff of dust |
| frozen | it drops and shatters into frosted flakes |
| blown into a wall | a pale dust smudge (decal 20 s) and the body |
| in the trials | one gilt eyespot flies to the book |

## 3. Animation set

The wingbeat is a visual-only bone layer: four poses held two frames each at 30 fps (15 poses/s = 3.75 visible flaps/s, the same number in the data), so it never strobes; lift is a force. The path gets a seeded jitter so moths never fly straight. The bite's readable pose is the flat landing on the line with the eyespots flaring (17.7 px wide at 12 m), reached by a 7 m/s dart.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| flutter | 2.8 | 0.267 | lift and thrust from the wingbeat; a seeded jitter of 0.15 m at 3 Hz on the path (moths never fly straight) |
| glide | 1.5 | 1 | wings held out, drifting down 0.3 m/s between flutter bursts |
| dart | 7 | 0.25 | wings swept back, a straight burst at 7 m/s for at most 0.25 s (1.75 m): how it reaches the line's newest segment; it is the start of the bite's tell |
| hover | 0 | 0.267 | at an orb: small flaps, feelers forward; on a line it lands flat (wings open) |
| crawl | 0.1 | 0.4 | grounded (wet, a wing lost): six legs, wings dragging |
| spiral | 1 | 0.5 | one forewing gone: a falling spiral to the floor |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 0.5 / 1.5 | 0.1 | keyed + seeded jitter | variants: circling a light, settling on a prop with wings opening and shutting slowly (0.5 Hz), cleaning its feelers |
| locomotion | 0 / 0.067 / 0.133 / 0.2 / 0.267 | 0.05 | visual-only wingbeat bone layer (4 poses on twos) + lift force + seeded jitter | flutter (3.75 visible flaps/s), dart (wings swept back), glide, hover, crawl, spiral |
| turn | 0 / 0.1 | 0.05 | procedural (bank) | it banks into turns, wings asymmetric; up to 8 rad/s |
| alert | 0 / 0.15 | 0.05 | keyed | feelers snap forward toward a new light, a single big flap |
| attack_anticipation | 0 / 0.25 / 0.38 / 0.42 | 0.05 | keyed (pose track) | bite: it darts to the newest segment (<= 0.25 s), lands flat on it with the wings opened, the eyespots flare and the line under it glows brighter |
| attack_active | 0 / 0.08 | 0 | keyed | a dart into the line; the line goes dark where it bites |
| attack_recovery | 0 / 0.3 | 0.05 | keyed | it tumbles away chewing, its abdomen glowing (fed) |
| perched | 0 / 0.5 | 0.08 | keyed + IK feet on the orb or wand | on the wand tip or the orb, wings slowly fanning, the orb shrinking a step every 0.5 s |
| hurt_flinch | 0 / 0.1 | 0 | physics | any touch throws it; it tumbles and recovers its flight in 0.3 s if alive |
| stagger | 0 / 0.3 | 0 | physics | blown sideways, wings flailing |
| knockdown_getup | 0 / 0.6 / 1 | 0 | physics + keyed | knocked to the floor, it flutters on its back, rights itself and takes off in 1.0 s |
| death | 0 / 0.3 / 1.5 | 0 | physics + keyed by cause | burned: wings flare and curl to ash in 0.3 s; cut: wing pieces drift down; frozen: drops and shatters; crushed or blown: a dust puff, the body falls |

### Attack pose tracks (critique C2)

Every attack has its own track in `attacks.<id>.anim` (data). Joint targets are radians on the rig channels below (a slider is in metres), root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the telegraph; active and recovery keys are seconds from the end of the anticipation. **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose telegraph is longer or shorter, the hold grows or shrinks by the difference and every key after it moves with it. The gate test checks that the last anticipation key equals the telegraph and that the hold survives on every tier.

Rig channels (limit, rad): `forewing_l` 1.1, `forewing_r` 1.1, `hindwing_l` 1.1, `hindwing_r` 1.1. the physics wing pose (glide, swept, flat, folded) is keyed; the flap is visual only.

**Line bite** (telegraph 0.42 s; hold 0.25-0.38 s; strike frame +0 s, contact frame +0 s; follow-through 0.2 rad overshoot, settles in 0.1 s). the dart (0-0.25 s, root z is the distance to the segment), the flat landing and flare (the hold), the bite at the stroke's 1.0 s; it tumbles away chewing

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | forewing_l -0.9, forewing_r -0.9, hindwing_l -0.9, hindwing_r -0.9 | - |
| anticipation | 0.25 | all 0 (rest) | [0, 0, 1.75] |
| anticipation | 0.38 | all 0 (rest) | [0, -0.02, 1.75] |
| anticipation | 0.42 | forewing_l 0.15, forewing_r 0.15 | [0, -0.02, 1.75] |
| active | 0 | forewing_l 0.15, forewing_r 0.15 | [0, -0.03, 1.75] |
| active | 0.08 | forewing_l 0.4, forewing_r 0.4, hindwing_l 0.2, hindwing_r 0.2 | [0, 0.02, 1.7] |
| recovery | 0 | forewing_l 0.6, forewing_r 0.6, hindwing_l 0.4, hindwing_r 0.4 | [0.1, 0.15, 1.5] |
| recovery | 0.3 | all 0 (rest) | [0.3, 0.3, 1.2] |

**Orb perch** (telegraph 0.4 s; hold 0.1-0.3 s; strike frame +0 s, contact frame +0.05 s; follow-through 0.1 rad overshoot, settles in 0.1 s). hover with feelers forward (the hold), then it lands on the orb with its wings folding up; it fans them slowly while perched

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | - |
| anticipation | 0.1 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | [0, 0, 0.1] |
| anticipation | 0.3 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | [0, 0, 0.1] |
| anticipation | 0.4 | forewing_l 0.6, forewing_r 0.6, hindwing_l 0.6, hindwing_r 0.6 | [0, -0.05, 0.15] |
| active | 0 | forewing_l 0.6, forewing_r 0.6, hindwing_l 0.6, hindwing_r 0.6 | [0, -0.05, 0.15] |
| active | 0.05 | forewing_l 0.8, forewing_r 0.8, hindwing_l 0.8, hindwing_r 0.8 | [0, -0.07, 0.15] |
| recovery | 0 | all 0 (rest) | - |
| recovery | 0.2 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | - |

**Swarm flutter** (telegraph 0.4 s; hold 0.1-0.3 s; strike frame +0 s, contact frame +0.1 s; follow-through 0.15 rad overshoot, settles in 0.1 s). per moth: the ring forms over the head (the hold), then they mob the head and wand hand in seeded order

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.1 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | [0, 0.4, 0] |
| anticipation | 0.3 | forewing_l 0.3, forewing_r 0.3, hindwing_l 0.3, hindwing_r 0.3 | [0, 0.4, 0] |
| anticipation | 0.4 | forewing_l -0.3, forewing_r -0.3, hindwing_l -0.3, hindwing_r -0.3 | [0, 0.3, 0] |
| active | 0 | forewing_l -0.3, forewing_r -0.3, hindwing_l -0.3, hindwing_r -0.3 | [0, 0.3, 0] |
| active | 0.1 | forewing_l 0.4, forewing_r 0.4, hindwing_l 0.4, hindwing_r 0.4 | [0, 0.1, 0] |
| recovery | 0 | all 0 (rest) | [0, 0.5, 0] |
| recovery | 0.5 | all 0 (rest) | - |

### Hit reactions and interrupts (the chapter 1-4 convention, critique C3)

- **Knock tiers** (`knock.tier_dv`, dv of its centre of mass): stagger from 0.5 m/s, knockdown from 1.5, fly from 3; below the first it rocks. [stagger, knockdown, fly]: it is 0.18 kg, so almost any touch throws it.
- **Interrupts:** any hit cancels a tell (a stagger is its smallest tier worth naming); a moth thrown into a wall at 4 m/s dies.
- **Hurt flinch:** the struck part bends away by 0.15 rad per m/s of dv (capped at its joint limit), the parts beyond it follow as a lag chain (0.02 s each), and it sheds by tier (rock / stagger / knockdown / fly: 1 / 3 / 6 / 10; puffs of wing scale per tier).
- **Per attack:** Line bite: any hit on the committed moth kills or throws it: the bite is lost (a second moth may commit only on the next stroke); Orb perch: any hit kills or throws it; firing the orb carries it off and it burns; Swarm flutter: a Nova or an air Burst scatters the ring (each moth is thrown).

## 4. Attacks

Three moves, all on the wand's light: bite a stroke at 1.0 s, sip a waiting orb, and mob the head when there is nothing to bite. None of them reads a glyph: they react to time and light only.

### A1. Line bite

- **Telegraph:** 0.42 s. at 0.58 s into a stroke the nearest moth within dart reach darts (7 m/s, wings swept back) to the newest segment, lands flat on it with its wings opened (17.7 px at 12 m), its eyespots flare and the line under it glows brighter; it bites at 1.0 s
- **Range / area:** 0 / 4 m (drawn to the light); the bite needs a moth within dart reach (1.75 m) of the newest segment, on it by commit + 0.25 s; the stroke being drawn
- **Timing:** active 0.08 s, recovery 0.3 s, cooldown 2.2 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none (it bites light, not the body)
- **Effect:** the stroke ends at the bite as if released there: the recognizer judges what was drawn up to the bite, so a long glyph comes out cut (likely a crumble or a misfire); one bite per stroke (the first moth wins). Chains: a comma pause (a stop of 0.4 s or more, the line flashes) resets the moth clock, exactly as for the Mother of Moths (DESIGN), so a chained glyph is judged link by link; a dot (under 0.3 s) does not reset it. Dwell: the end-of-stroke dwell (DESIGN, up to 1.2 s, the charge) counts; a bite during the dwell does not cut the finished glyph: it releases it at the charge reached so far (it caps the charge)
- **Counter / dodge:** finish under 1.0 s (short glyphs), break a long chain into links with comma pauses (each link under 1.0 s), use Echo (no drawing) or a learned shortcut (half the line), lure them away with light, scatter them with air, kill them
- **Draw-then-aim:** it reacts only to how long the stroke has lasted, never to which glyph it is; a released, charged orb cannot be bitten (see the perch)

### A2. Orb perch

- **Telegraph:** 0.4 s. a moth hovers at the waiting orb with its feelers forward for 0.4 s, then lands on it
- **Range / area:** 0 / 4 m; a charged orb waiting at a wand tip
- **Timing:** active 1.5 s, recovery 0.2 s, cooldown 2.2 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none
- **Effect:** every 0.5 s perched, the orb's charge falls a step; at x1 the next step drops its size class (great -> medium -> small); the orb still fires and the moth on it burns
- **Counter / dodge:** fire at once (the moth rides the orb and dies), swap hands, the Ward
- **Draw-then-aim:** the attack on holding a charge: a waiting orb is light, and light is food

### A3. Swarm flutter

- **Telegraph:** 0.4 s. three or more moths gather into a visible ring above the wizard's head; the ring's shadow and the falling wing scales show on the floor round his feet
- **Range / area:** 0 / 0.5 m; one wizard's head and wand hand
- **Timing:** active 2 s, recovery 0.5 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `push`, 0.18 kg at 2 m/s, wing touches; can_sever false.
- **Push:** 0.36 N s -> dv 0.01 m/s: **rock**.
- **Voxels:** none (touches below the voxel-loss threshold; not a harmful hit)
- **Effect:** the line shakes by 0.01 screen height while they mob him; wings flick across his view
- **Counter / dodge:** any Nova, an air Burst (and the walls kill them), a light lure
- **Draw-then-aim:** it shakes the drawing, not the aim

## 5. Mechanic and the 28 schools

**It disrupts the drawing.** Any stroke still being drawn at 1.0 s with a moth near is cut there. **How the player beats it:** short glyphs (under a second), chains whose links each stay under a second (a comma pause resets the clock, as for the Mother of Moths), Echo (no drawing at all), learned shortcuts (half the line), a light spell to lure them for 5 s, shadow (in a shadow cloud they cannot see light), air to scatter them into walls, fire (they fly into it). Chapter 6 teaches shadow, so the chapter's own school is a counter.

| school | what happens to it |
| --- | --- |
| fire | fatal: a moth within 1.5 m of fire flies into it and burns in 0.3 s; a fire Burst kills all in the cone; a burning moth that lands on cloth lights it |
| water | wet wings: grounded 6 s, crawling; a water Burst kills |
| earth | any stone kills; a Burst's grit shreds wings |
| air | scatters: pushed x2.5, thrown; dies on a wall or prop at 4 m/s; an air Wall stops them |
| ice | frozen in the air: drops and shatters |
| lightning | kills and arcs from moth to moth within 1.0 m, up to 4 moths |
| telekinesis | a grip crushes one or throws it; a telekinesis Nova gathers a swarm into a held ball |
| levitation | nothing (they fly) |
| metal | a metal shot kills; magnetism nothing |
| psychic | mental drives beasts off: they scatter and flee 5 s; a psychic hit dispels a summoned swarm |
| shadow | inside a shadow cloud they cannot see light: no bites for 3 s (a counter) |
| necromancy | dead moths raised bite the raiser's foes' lines |
| life | heals a moth's wings; no special |
| blood | a blood cut kills |
| arcane | a raw arcane hit kills the moth; an arcane Nova kills every moth in its radius |
| time | rewinds 2 s: a committed bite is broken off and they are back where they were |
| gravity | pulled to the floor: grounded 3 s |
| space | a portal moves them; no special |
| alchemy | transmuted to paper or stone, they drop |
| size | shrunk: harder to hit, still bites; grown x2: an easy target |
| illusion | an illusory trace is a lure: they bite false lines |
| sound | a sound wave stuns every moth in its radius 2 s: they drop and flutter on the floor |
| nature | thorns kill on contact; no special |
| light | a lure: a light spell's glow holds them 5 s; a light Beam draws them in and they burn at its source |
| animation | nothing special |
| beasts | summoned moths bite only enemy lines and ignore wild moths; no special |
| chaos | acts as the rolled school |
| blades | a cut kills or takes a wing |

Plain matter (debris, thrown props, falls, a thrown wizard): any blunt touch of 2 N s kills; dust of a Burst kills; a falling prop kills.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | hard to hit (small, jittery); a released Bolt cannot be bitten |
| burst | the tool: an air or fire Burst kills a swarm (and is short: nothing to bite) |
| beam | a Beam is drawn with a stroke first (bitten if long); while held its light lures them into it |
| wall | an air Wall blocks them; a fire Wall kills those that cross |
| nova | a Nova clears a swarm ring round the head |
| rune | they fly over runes |
| raise | nothing special |
| imbue | a light imbue on the wand lures them onto the wand tip, where a fire orb then burns them |

## 6. AI

They go where light is brightest, circle the wand hand and share one bite token per stroke. In a group the swarm flutters a head when there is nothing to bite.

| state | enter when | leave when |
| --- | --- | --- |
| drift | no light within 4 m | a light (stroke, orb, fire, light spell) within 4 m |
| circle | a light; circles the wand hand at 1.35 m | a stroke reaches 0.58 s, an orb waits, or 3 moths are on one wizard |
| commit_bite | a stroke at bite_at - 0.42 s, a moth within dart reach (1.75 m) and the bite token free | bite at bite_at, or the stroke ended or a comma pause reset the clock first |
| perch | an orb waiting and no stroke | the orb fired, or swapped hands, or Ward |
| flutter | 3+ moths at one wizard and nothing to bite | 2 s |
| lured | a light spell's glow or an illusion trace within 6 m | 5 s |
| grounded | wet, gravity, a wing lost | 6 s or never |
| flee | psychic, sound | 5 s |
| dead | the wear rule | - |

- **Target choice:** the wizard whose wand light is brightest: drawing (+1.0, with the stroke's age), an orb (+0.7), a recent fire or light spell (+0.3), - distance / 10
- **Spacing:** circles the wand hand at 1.35 m radius (creature_ai.json circling) and keeps out of 1.5 m of fire
- **Cover and breakables:** none; they fly over cover and are drawn to light behind it; they do not break things
- **In a group:** one bite token per stroke (the first moth to commit owns it, the others keep circling); swarms flutter together; they split between wizards by light, never all on one if another is brighter

**Caps (critique M3).** summoned moths are owned: each counts in creature.cap_per_wizard (6) and a summon cast is a swarm of 3. Wild moths (trials, waves, deathmatch) are owned by no wizard: they count only in the arena cap (24); a wave swarm is 3-7 and hard is 5-7 (critique M3). Hard is harder through the count (5-7) and never through an earlier bite: DESIGN says a symbol longer than one second comes out cut (critique L5; was 0.9 s).

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 3 / 3 | 3 / 3 | 3 / 5 | 5 / 7 |
| bite_at_s | 1 | 1.2 | 1 | 1 |
| perch | False | False | True | True |
| flutter | False | True | True | True |

## 7. Where it appears

The summon is the PvP face of the moth: a beasts caster sends three moths at the foe's lines, and the foe answers with short glyphs, air or a psychic hit.

- **Trials:** chapter 6 (mental, shadow, Imbue): a reading room with open grimoires; three moths rise out of a book's margins. Lesson: draw short symbols or chain them with comma pauses, or scatter the moths with air; shadow, the chapter's school, blinds them. New lesson line for the build: "Draw short symbols, pause between links, or scatter the moths with air." (16 languages in the same change)
- **Waves:** from wave 3, swarms of 3-7 with any other creature (they make every other fight harder by cutting long glyphs)
- **Deathmatch:** a 60 s creature: a swarm of 5 rises from a book shelf and goes for the brightest wand
- **Summon:** YES (beasts school, DESIGN "אסכולות האקדמיה"): one summon cast is always a swarm of 3 moths out of the three-slash tear (the Academy Rector's summon too: one cast, three moths); each moth counts in creature.cap_per_wizard (6) and the swarm counts once in duel.max_summons (2); they bite only the lines of the summoner's foes, perch only on foes' orbs, last 20 s, vanish when the summoner falls, and a psychic hit drives them off. A summoned moth's brooch carries the summoner's sigil.

## 8. Sound and VFX cues

Paper and silk, tiny: the bite's snip is the cue that matters and it is crisp.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| flutter | dry paper-silk wing beats at the wingbeat rate (CC0 recordings of a riffled paper fan, shortened) |
| commit | a tiny rising buzz over the 0.42 s tell |
| bite | a crisp snip and the line's crackle cutting out |
| perch | a faint sipping hum while the orb shrinks a step |
| swarm | layered flutter, louder near the head |
| burn | a quick flare (fff) and a crackle |
| death | a soft papery drop |

| VFX cue | what it is |
| --- | --- |
| commit | the dart's short streak, then the eyespots flare into a 0.22 m glow pair and the line glows brighter where it lands |
| bite | the line goes dark at the bite and the rest of the stroke fades grey |
| fed | the abdomen glows for 3 s after a bite |
| perch | the orb shrinks a step every 0.5 s, gilt flecks drift off it |
| burn | the wings flare and curl to ash; sparks trail |
| summon | three moths unfold out of a three-slash tear |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_moth_bite (gate)`:
  - a stroke lasting 1.2 s with a moth within dart reach ends at 1.0 +- 1 tick
  - a 0.9 s stroke is never bitten
  - only one bite per stroke with three moths
  - the bite never depends on the glyph's identity (same timing for every template)
  - a chain of two 0.8 s links joined by a 0.4 s comma pause is never bitten; the same with a 0.2 s dot is bitten at 1.0 s
  - a 0.7 s glyph dwelt 0.6 s: bitten at 1.0 s, it releases whole at the charge reached at the bite (x1 + 0.3/1.2 x 1.5)
  - hard bites at 1.0 s too
- `test_moth_telegraph (gate)`:
  - commit to bite >= 0.3 s on every difficulty
  - the moth is on the line's newest segment by commit + 0.25 s (dart 7 m/s)
  - the commit pose is >= 10 px at 12 m (wings flat 17.7 px, eyespot flare 10.7 px)
- `test_moth_perch (gate)`:
  - an orb at x2.5 drops to x2.0 after 0.5 s perched; the orb still fires
- `test_moth_physics (gate)`:
  - an air Burst throws every moth in the cone, wall impacts over 4 m/s kill
  - any 2 N s hit kills
  - fire within 1.5 m draws a moth in and burns it in 0.3 s
- `test_moth_summon (gate)`:
  - one beasts summon makes 3 moths counted in the caps; they ignore the summoner's own strokes; they vanish when he falls
- `test_moth_determinism (gate)`:
  - the same seed gives the same jittered paths
- `test_moth_net (gate)`:
  - the same input recording and seed on host and client give the same bite tick
- `test_moth_anim (gate)`:
  - every attack's pose track: the last anticipation key equals its telegraph; the wingbeat is on twos at 3.75 Hz

**Text (i18n):** the page name "Glyph Moth" is in i18n/creatures (16 languages); the new lesson line ships with its 16 translations in the build change.

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- three moths at 12 m: size and eyespots readable
- the bite: a moth landing flat on a long stroke, the flare, then the cut line (12 m)
- a chain with a comma pause surviving a moth
- a moth perched on a charged orb
- a swarm ring over a wizard's head
- an air Burst scattering a swarm into a wall
- moths burning in a fire Burst

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:193-210, 448-452): circles the wand hand, settles while drawing, cancels a stroke over 1.0 s (warning at 0.58 s), lured by light, killed by air, a short glyph or 35% loss. Changes: the bite cuts the stroke (the drawn part is judged) instead of cancelling it outright; the perch and the flutter are new; the 28-school table; the summon path (spawn, owner, caps, vanish); the dart gait; the visual-only wingbeat layer on twos (the wing PD drops to kp 6); the comma reset and the dwell rule on the stroke clock; the shared network rule for the bite.

## 11. Answers to the critique of 80f0414

The adversarial review of this group (hand group, 80f0414) and what changed. Every number is in the data file.

| finding | answer |
| --- | --- |
| C2 animation is times only | section 3 "Attack pose tracks": per-attack keys on the four wing channels with root offsets (the dart is the root's z), hold, strike and contact frames, follow-through, recovery |
| C3 commas: the moth bit chains, the Mother of Moths does not | a comma pause (>= 0.4 s) resets the moth clock too; chains are in the counters, the lesson and `test_moth_bite`; a dot (< 0.3 s) does not reset it |
| C3 summon count (Rector: two moths; here: a swarm of 3) | one number: a beasts summon cast is always a swarm of three; academy_head.md/json and DESIGN now say the Rector summons one swarm (three moths) |
| C3 knock tiers | `knock.tier_dv` [0.5, 1.5, 3.0]; any hit cancels a tell; bend and lag chain on the wings, wing scale shed by tier |
| C3 eyespot 9.7 from time | eyespot #c7db70 and fed glow #bade6f (gilt lime, its own family): >= 10 from every school, >= 15 from the Ward, CIE76 >= 10 |
| H4 13-40 m/s to reach the segment in 0.1 s | a dart gait (7 m/s for <= 0.25 s, reach 1.75 m); the tell starts at departure; the test is "on the segment by commit + 0.25 s" |
| H4 6 Hz vs 8 Hz, strobing, PD wings at kp 84 | one frequency: a visual-only bone layer, four poses on twos at 30 fps (3.75 flaps/s); lift is a force; the wing bodies hold a pose at kp 6 |
| H4 the tell pose is under 10 px | the tell is the flat landing (17.7 px) with a 0.22 m eyespot flare (10.7 px) and the line glowing brighter under it; a gate shot and a data check |
| H4 the dwell | the dwell counts toward the clock; a bite during the dwell releases the finished glyph at the charge reached (it caps the charge, never cuts the glyph); tested |
| M3 swarm caps | summoned moths count in the per-wizard cap of 6 (a cast is 3); wild swarms (waves 3-7, hard 5-7) are owned by no one and count only in the arena cap of 24 |
| M5 the bite on the network | judged on the sim tick against the stroke's tick-stamped samples, server final, mismatch shown (Conventions); `test_moth_net` |
| L5 hard bites at 0.9 s | hard bites at 1.0 s like DESIGN; hard is harder through the count |
| L7 i18n | the new lesson line ("Draw short symbols, pause between links, or scatter the moths with air.") ships with 16 languages in the build change |

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/glyph_moth.json` as `{value, doc, impl}`; this file is rendered from the same source.
- **Push tiers** follow the wizard knockback model (`origin/combat/knockback`, docs/tech/knockback.md 2): a point hit gives
  `P = gain_hit (2.0) x J`, a blast `P = gain_blast (7.0) x J x (1 - d/r)`; `dv = P / 59.3 kg`; **rock** < 1.0 m/s <=
  **stagger** < 2.5 <= **knockdown** < 5.0 <= **fly**. The Ward lets half through (`defense.ward_push`). Every creature
  attack is a real `HitEvent` (kind, mass, velocity, radius) from a real collider or emitter, so the wizard's voxel loss,
  clothes, severing rules and knockback all apply with no creature-specific code.
- **Pushes on the creature** use the same model on the creature's own mass (`dv = 2 J / M`), so small creatures fly and
  big ones barely rock. Creature tier reactions are in the animation section.
- **Animation drive:** one state machine per creature (CreatureAnim) picks a keyed pose set per state; poses are hinge
  targets for the PD rig (creature_rig.gd) plus root offsets; states crossfade over `blend_in_s`; procedural layers
  (breathing, wobble, follow-through springs, IK) add on top. Hit reactions are physics first: the rig goes slack
  (`slack_kp`) for the reaction time and the impulse moves the bodies; the pose only steers the recovery. The root's
  angular X/Z lock (creature.gd:243-244) is released during knockdown and death so bodies can tip; a righting torque
  (`righting_nm`) does the get-up.
- **Telegraph:** every attack shows a tell of at least 0.3 s, readable from the 12 m duel camera (48.6 px per metre at
  900p). No creature reads the shape of a glyph faster than a human foe (it may react to a stroke's *duration*, light or
  position, never to the recognizer's answer before release).
- **Determinism:** every choice is seeded (`seed = hash(room_seed, creature serial, tick)`); no `randf()` in gameplay.
- **Damage to the creature:** every hit takes voxels at the point of impact by the hit's kind (chip() in creature.gd);
  no creature is immune. A creature's *puzzle* answer kills or opens it fast; plain damage wears it down by the wear rule
  in its body section (needed for waves and deathmatch).
- **Colours (one rule for the whole bestiary, critique C3/M6):** school colours and the Ward's #f3ead2 are reserved. Every colour keeps
  CIE76 >= 10 from every school colour and the Ward (`reserved_min_de76`, the chapter 1-4 rule); matter keeps chroma C* <= the file's
  `matter_chroma_max`; bright accents reach L* >= `accent_lstar_min`, sit at least 10 (CIEDE2000, `reserved_de_min`) from every school
  colour and the Ward and at least 15 from the Ward (`ward_de_min`), and each creature has its own accent hue family (at least 10 from
  every other creature's accents in this group). Only magic is saturated.
- **Contact momentum (critique M3/H2):** a creature blow is a real HitEvent from a real collider. For a light striking body (under 6 kg)
  `J = m v`. A heavier body uses the shared effective-mass rule `J = (1 + e) mu v`, `mu = M x 59.3 / (M + 59.3)`, `e` the restitution of
  the pair (0.1 flesh, 0.2 bronze): a 480 kg bell cannot pass on more momentum than a 59 kg wizard can take. A crush that would pass the
  knockback model is capped and the file says why (`effective_rule: capped`). Pulls are forces over time, never a hit's J.
- **Pose tracks and deformation (critique C2/M4):** every attack has a pose track (section 3); difficulty stretches only the hold, never
  the strike or the physics. Deformation is never a free scale on a rigid voxel part: it is a sub-body on a slider or hinge, a splay of
  existing hinged parts, voxel removal, or a visual-only mesh scale with the collider unchanged (each use says which).
- **Network (critique M5):** One rule for every creature effect on a stroke (the moth's bite, the bell's erase, the leech's tremor): it is judged on the shared simulation clock against the stroke's own tick-stamped samples (StrokeSample.tick), never against local frame time. The drawing client predicts it with the same seeded sim; the server's result is final. On a mismatch the client shows the server's truth within 0.1 s: a stroke the server cut snaps back to the cut point and the trimmed tail fades grey (the same fade as a cancel); a cut the client predicted but the server did not re-lights the tail. Test: the same input recording and seed on host and client give the same tick for the bite or the erase.
- **Text (critique L7):** every line a player reads (the bestiary page name, lesson lines, page text) ships with its 16 translations
  in the same change (i18n/creatures); section 9 of each file says which lines are new.
