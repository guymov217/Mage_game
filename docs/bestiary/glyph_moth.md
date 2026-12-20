# Glyph Moth (`glyph_moth`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "עש סמלים: העיצוב המפורט"). Data: `data/creatures/bestiary/glyph_moth.json` (every number). Trial chapter 6. Disrupts: **the drawing (a stroke's length in time)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The grimoires' margins are full of half-drawn glyphs; moths hatched there and learned to eat light. They are drawn to the line a wand draws and they bite it: a symbol that takes longer than a second comes out cut. The eyespots on their wings are fragments of strokes they have eaten, printed in gilt.

## 1. Concept, silhouette, matter, readability, colour

Small and pale: wing scale in dusty mauve and fawn with dark veins, nothing saturated, so a swarm reads as pale flecks against the night and the gilt eyespots carry the read. The fed glow (after a bite) marks the moths that have just eaten.

- **Silhouette:** a moth with long-tailed hind wings, a fluffy pale ruff and two big eyespots on the forewings; in flight a fluttering pale diamond, in a swarm a cloud of pale flecks
- **Original:** not a fairy, pixie or butterfly: an insect born in book margins; its eyespots are fragments of the glyph strokes it has eaten, printed in gilt
- **Size:** 0.365 x 0.23 x 0.11 m (voxel 0.005 m). From the foe camera at 12 m: 17.7 x 11.2 x 5.3 px (minimum 10 px).
- **Accent:** `eyespot`, `fed_glow` cover at least 0.1 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| wing | `#8f7690` | dusty mauve wing scale |
| wing_pale | `#cdbca6` | pale wing bands |
| vein | `#4a3a4c` | wing veins and edges |
| ruff | `#bfae98` | the furred ruff |
| abdomen | `#7c6a70` | the segmented abdomen |
| eyes | `#3a2a20` | the moth's own eyes |
| eyespot | `#ddcc99` | gilt glyph-fragment eyespots (accent) |
| fed_glow | `#ffddcc` | the abdomen's glow after it bit a line (accent) |

## 2. Body plan and rig

**Inside:** never hollow: the wings are two layers of thin vellum-scale that tear and hole, the thorax a furred ruff over flight muscle, the abdomen packed with pale light-dust (what it digests from eaten lines) that puffs out when it is cut

Three parts and four hinged wings. Wings hole and tear; a lost forewing sends it spiralling down to crawl. Its abdomen of light-dust puffs when pierced. It dies to almost anything, which is fine: its danger is the swarm and the timing, not its health.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| ruff (root, thorax) | 0.06 | fur over flight muscle | root | root |
| head | 0.01 | chitin, eyes, feelers | fixed on `ruff`, axis -, limit 0 rad, kp 0 / kd 0 | a cut or a pierce takes it: dead |
| abdomen | 0.05 | light-dust in segments | fixed on `ruff`, axis -, limit 0 rad, kp 0 / kd 0 | pierced: the dust leaks and it dies in 3 s |
| forewings (2) | 0.03 | two vellum-scale layers | hinge on `ruff`, axis y, limit 1.1 rad, kp 84 / kd 2 | torn off by any cut or at 50% holed: one gone = it spirals down and crawls |
| hindwings (2) | 0.03 | two vellum-scale layers | hinge on `ruff`, axis y, limit 1.1 rad, kp 84 / kd 2 | torn off: it flies lopsided (turn rate halved) |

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

The wingbeat is four stepped keyed poses at 6 Hz (no blur, crisp at 30 fps) on top of a physics lift; the path gets a seeded jitter so moths never fly straight. The bite's hover is the readable pose: wings in a tight V on the line.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| flutter | 2.8 | 0.167 | lift and thrust from the wingbeat; a seeded jitter of 0.15 m at 3 Hz on the path (moths never fly straight) |
| glide | 1.5 | 1 | wings held out, drifting down 0.3 m/s between flutter bursts |
| hover | 0 | 0.125 | at a line or an orb, wings in a tight V |
| crawl | 0.1 | 0.4 | grounded (wet, a wing lost): six legs, wings dragging |
| spiral | 1 | 0.5 | one forewing gone: a falling spiral to the floor |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 0.5 / 1.5 | 0.1 | keyed + seeded jitter | variants: circling a light, settling on a prop with wings opening and shutting slowly (0.5 Hz), cleaning its feelers |
| locomotion | 0 / 0.042 / 0.083 / 0.125 | 0.05 | keyed wingbeat (4 stepped keys) + physics lift | flutter, glide, hover, crawl, spiral |
| turn | 0 / 0.1 | 0.05 | procedural (bank) | it banks into turns, wings asymmetric; up to 8 rad/s |
| alert | 0 / 0.15 | 0.05 | keyed | feelers snap forward toward a new light, a single big flap |
| attack_anticipation | 0 / 0.2 / 0.42 | 0.05 | keyed | bite: hovers at the newest segment of the line, wings in a tight V, abdomen curled toward the line, the eyespots flash once |
| attack_active | 0 / 0.08 | 0 | keyed | a dart into the line; the line goes dark where it bites |
| attack_recovery | 0 / 0.3 | 0.05 | keyed | it tumbles away chewing, its abdomen glowing (fed) |
| perched | 0 / 0.5 | 0.08 | keyed + IK feet on the orb or wand | on the wand tip or the orb, wings slowly fanning, the orb shrinking a step every 0.5 s |
| hurt_flinch | 0 / 0.1 | 0 | physics | any touch throws it; it tumbles and recovers its flight in 0.3 s if alive |
| stagger | 0 / 0.3 | 0 | physics | blown sideways, wings flailing |
| knockdown_getup | 0 / 0.6 / 1 | 0 | physics + keyed | knocked to the floor, it flutters on its back, rights itself and takes off in 1.0 s |
| death | 0 / 0.3 / 1.5 | 0 | physics + keyed by cause | burned: wings flare and curl to ash in 0.3 s; cut: wing pieces drift down; frozen: drops and shatters; crushed or blown: a dust puff, the body falls |

## 4. Attacks

Three moves, all on the wand's light: bite a stroke at 1.0 s, sip a waiting orb, and mob the head when there is nothing to bite. None of them reads a glyph: they react to time and light only.

### A1. Line bite

- **Telegraph:** 0.42 s. at 0.58 s into a stroke, a moth within 4 m darts to the newest segment and hovers there, wings in a tight V, abdomen curled, eyespots flashing once
- **Range / area:** 0 / 4 m; the stroke being drawn
- **Timing:** active 0.08 s, recovery 0.3 s, cooldown 2.2 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none (it bites light, not the body)
- **Effect:** the stroke ends at the bite as if released there: the recognizer judges what was drawn up to the bite, so a long glyph comes out cut (likely a crumble or a misfire); a chained glyph (a comma) is one stroke and is bitten too; one bite per stroke (the first moth wins)
- **Counter / dodge:** finish under 1.0 s (short glyphs), use Echo (no drawing) or a learned shortcut (half the line), lure them away with light, scatter them with air, kill them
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

- **Telegraph:** 0.4 s. three or more moths gather into a visible ring above the wizard's head
- **Range / area:** 0 / 0.5 m; one wizard's head and wand hand
- **Timing:** active 2 s, recovery 0.5 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `push`, 0.18 kg at 2 m/s, wing touches; can_sever false.
- **Push:** 0.36 N s -> dv 0.01 m/s: **rock**.
- **Voxels:** none (touches below the voxel-loss threshold; not a harmful hit)
- **Effect:** the line shakes by 0.01 screen height while they mob him; wings flick across his view
- **Counter / dodge:** any Nova, an air Burst (and the walls kill them), a light lure
- **Draw-then-aim:** it shakes the drawing, not the aim

## 5. Mechanic and the 28 schools

**It disrupts the drawing.** Any stroke still being drawn at 1.0 s with a moth near is cut there. **How the player beats it:** short glyphs (under a second), Echo (no drawing at all), learned shortcuts (half the line), a light spell to lure them for 5 s, shadow (in a shadow cloud they cannot see light), air to scatter them into walls, fire (they fly into it). Chapter 6 teaches shadow, so the chapter's own school is a counter.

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
| commit_bite | a stroke at 0.58 s and the bite token free | bite at 1.0 s, or the stroke ended first |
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

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 3 / 3 | 3 / 3 | 3 / 5 | 5 / 7 |
| bite_at_s | 1 | 1.2 | 1 | 0.9 |
| perch | False | False | True | True |
| flutter | False | True | True | True |

## 7. Where it appears

The summon is the PvP face of the moth: a beasts caster sends three moths at the foe's lines, and the foe answers with short glyphs, air or a psychic hit.

- **Trials:** chapter 6 (mental, shadow, Imbue): a reading room with open grimoires; three moths rise out of a book's margins. Lesson (existing line): draw short symbols or scatter the moths with air; shadow, the chapter's school, blinds them.
- **Waves:** from wave 3, swarms of 3-7 with any other creature (they make every other fight harder by cutting long glyphs)
- **Deathmatch:** a 60 s creature: a swarm of 5 rises from a book shelf and goes for the brightest wand
- **Summon:** YES (beasts school, DESIGN "אסכולות האקדמיה"): one summon cast makes a swarm of 3 moths that come out of the three-slash tear; each counts in creature.cap_per_wizard (6) and the swarm counts once in duel.max_summons (2); they bite only the lines of the summoner's foes, perch only on foes' orbs, last 20 s, vanish when the summoner falls, and a psychic hit drives them off. A summoned moth's brooch carries the summoner's sigil.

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
| commit | the eyespots flash once; the line glows brighter where it hovers |
| bite | the line goes dark at the bite and the rest of the stroke fades grey |
| fed | the abdomen glows for 3 s after a bite |
| perch | the orb shrinks a step every 0.5 s, gilt flecks drift off it |
| burn | the wings flare and curl to ash; sparks trail |
| summon | three moths unfold out of a three-slash tear |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_moth_bite (gate)`:
  - a stroke lasting 1.2 s with a moth within 4 m ends at 1.0 +- 0.02 s
  - a 0.9 s stroke is never bitten
  - only one bite per stroke with three moths
  - the bite never depends on the glyph's identity (same timing for every template)
- `test_moth_telegraph (gate)`:
  - commit to bite >= 0.3 s on every difficulty
  - the moth is at the line's newest segment within 0.1 s of committing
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

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- three moths at 12 m: size and eyespots readable
- the bite: a moth hovering on a long stroke, then the cut line
- a moth perched on a charged orb
- a swarm ring over a wizard's head
- an air Burst scattering a swarm into a wall
- moths burning in a fire Burst

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:193-210, 448-452): circles the wand hand, settles while drawing, cancels a stroke over 1.0 s (warning at 0.58 s), lured by light, killed by air, a short glyph or 35% loss. Changes: the bite cuts the stroke (the drawn part is judged) instead of cancelling it outright; the perch and the flutter are new; the 28-school table; the summon path (spawn, owner, caps, vanish).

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
- **Colours:** school colours and the Ward's #f3ead2 are reserved. Matter colours keep chroma C* <= the file's
  `matter_chroma_max`; bright accents reach L* >= `accent_lstar_min` and sit at least `reserved_de_min` (CIEDE2000) away
  from every school colour and the Ward. Only magic is saturated.
