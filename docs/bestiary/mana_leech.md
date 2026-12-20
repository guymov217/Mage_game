# Mana Leech (`mana_leech`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "עלוקת מאנה: העיצוב המפורט"). Data: `data/creatures/bestiary/mana_leech.json` (every number). Trial chapter 5. Disrupts: **mana (the resource) and the wand arm (accuracy)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

Mana spilled in the laboratory cellars soaked into the old conduits under the floor and, over the years, learned to move. The Mana Leech is what crawls out: a soft ringed creature that smells mana in the air, leaps onto the arm that holds the wand, and drinks. It does not wound much; it takes the thing a wizard fights with. It teaches the hand: swap the wand to the other hand, raise the Ward with the free hand, or burn it before it lands.

## 1. Concept, silhouette, matter, readability, colour

The body is dark wet wine-coloured muscle with no saturated colour at all; the only bright things on it are what it stole (the mana in six dorsal sacs, in the HUD's own mana blue so the player instantly knows what is being taken) and the pale ring of teeth. Empty it is a dark C on the floor with a faint throat dot (L* 82 accent on 3% of the silhouette, plus the teeth); full it glows on 9%. Latched on a forearm it is no wider than the sleeve, so the sacs and the drain stream are what reads at 12 m.

- **Silhouette:** a crooked tube of 21 muscle rings, thick at the round sucker and tapering to a whip tail, read as a C; six dorsal sacs light one by one as it drinks, so its fullness reads from across the room
- **Original:** not a worm, slug or tick: a creature of spilled mana that soaked into the lab's floor conduits; its only bright parts are the mana it stole and the ring of pale teeth
- **Size:** 0.408 x 0.344 x 0.328 m (voxel 0.008 m). From the foe camera at 12 m: 19.8 x 16.7 x 15.9 px (minimum 10 px).
- **Accent:** `mana_glow` cover at least 0.09 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| skin | `#4a2635` | wet dorsal skin, shaded |
| skin_light | `#6a3646` | lit ring bevels |
| belly | `#8c5a5c` | the paler underside |
| crease | `#2a1620` | the grooves between rings |
| lip | `#a65a64` | the sucker's rim |
| teeth | `#d8c6a6` | 12 bone teeth around the throat |
| throat | `#160a12` | the deep throat |
| mana_sac | `#5b8cff` | a dorsal sac holding drained mana (the HUD's mana colour hud.mana_hex: it IS the player's mana) |
| mana_glow | `#bbccff` | the lit core of a full sac and the drain stream (accent) |

## 2. Body plan and rig

**Inside:** never hollow: a 2-cell wet skin over ringed muscle, a cartilage hoop in every ring, and down the middle a gut canal of drained mana (a glowing liquid that spurts and evaporates when cut); the sucker is muscle round a toothed throat

The 21 rings stay grouped into seven hinged bodies (joints.json) with the hinge axes alternating z and y so it can coil in three dimensions. A soft body cuts in one stage (the two-stage severing guard is for wizards). Cut in two, a front piece that keeps the sucker and at least three groups lives on for 12 s at half drain; anything else writhes and dies.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| sucker | 0.12 | lip muscle, 12 bone teeth, throat | hinge on `ring_03`, axis z, limit 0.7 rad, kp 30 / kd 1.2 | comes off with the front group (a cut through ring_02/03) |
| front (ring_00-02) | 0.1 | muscle, cartilage, mana gut | hinge on `ring_03`, axis z, limit 0.6 rad, kp 30 / kd 1.2 | one cut through the girth (soft body: one stage, DESIGN's two-stage rule is for wizards) |
| mid groups (ring_03-08) | 0.2 | muscle, cartilage, mana gut | hinge on `ring_09`, axis z then y, alternating, limit 0.6 rad, kp 30 / kd 1.2 | one cut; a front piece of 3+ groups lives on (below) |
| root (ring_09-11) | 0.1 | muscle, cartilage, mana gut | root | cut here = cut in two |
| tail groups (ring_12-20) | 0.18 | muscle, thin gut | hinge on `ring_09`, axis z then y, alternating, limit 0.6 rad, kp 24 / kd 1 | one cut; the tail piece writhes and dies |

- **Total mass:** 0.7 kg. **Wear rule:** dies at 40% of its cells lost (existing), at any cut in two that leaves no front piece of 3+ groups, or at 0 mana-gut cells. Every hit chips as usual; a soft body takes x1.0.
- **Poise (pushes on it):** 0.7 kg: any spell throws it (dv = 2 J / 0.7 is far over 5 m/s; capped by knockback.part_dv_max 12 m/s). A latched leech stays on until the push on it passes latch_break_Ns.

| how it died | what it leaves |
| --- | --- |
| burned | a black curled husk (one light Breakable), smoke for 1.5 s |
| frozen | frosted rings that shatter into ring chunks (real pieces, capped) |
| cut | two limp strips, mana spill that evaporates in 2 s with motes |
| crushed (Ward) | a flat smear decal (20 s) and the toothed sucker ring |
| arcane / drained | a deflated grey skin |
| in the trials | the sucker ring flies to the wizard's book (the bestiary page) |

## 3. Animation set

Everything rides the PD rig: the inchworm is not a sine but friction switching on the end groups while the hinges arch, so it really pulls itself along and slips on ice and oil. The latched wrap solves each hinge to the forearm's cylinder (a cheap wrap IK: the target angle per group is the angle that keeps its centre on a circle of the arm's radius), so it follows the arm through every pose of drawing and aiming.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| inchworm | 1.2 | 0.5 | tail anchors (friction 1.2), the body arches 0.12 m, the sucker reaches 0.25 m and anchors, the tail is pulled in: real friction switching on the end groups while the PD rig drives the arch |
| lunge_crawl | 2.4 | 0.25 | short 0.6 m hop-lunges along the floor when it has a target, sucker first |
| climb | 0.6 | 0.7 | the inchworm on walls and ceilings, holding by suction (a 9.81 m/s2 hold while a group is anchored) |
| leap | 4.5 | 0.5 | ballistic from a coil (A1); body straight as a spear in flight |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 0.6 / 1.25 | 0.2 | keyed + procedural | three variants, seeded: probe (front 3 groups rise and sway, sucker opens and shuts at 0.8 Hz), curl (a still C, a breathing pulse runs down the rings), taste (turns the sucker toward the nearest mana source in three jerks) |
| locomotion | 0 / 0.125 / 0.25 / 0.375 | 0.1 | physics (friction switching) + PD arch | the inchworm arch rolling front to back; lunge-crawl a quicker shallower arch; climbing the same on walls |
| turn | 0 / 0.15 | 0.1 | procedural | the sucker leads, the bend runs down the body like a wave; up to 4 rad/s on the floor |
| alert | 0 / 0.1 / 0.3 | 0.08 | keyed | rears 0.15 m, the 12 teeth splay, a 0.3 s freeze with the throat facing the wizard |
| attack_anticipation | 0 / 0.2 / 0.5 | 0.05 | keyed | A1 coil: the body winds into a tight S, the tail presses the floor, the sucker opens on the blue throat dot |
| attack_active | 0 / 0.1 | 0 | physics (ballistic) + keyed spear pose | straight as a spear, sucker first; on contact the wrap pose takes over |
| attack_recovery | 0 / 0.4 / 0.6 | 0.05 | physics + keyed | a miss: it lands, flops 0.4 s, rights itself 0.2 s |
| latched | 0 / 0.25 / 0.5 | 0.12 | wrap IK + procedural | the body wraps 270 degrees round the forearm (each hinge solves to the arm's cylinder), a swallowing wave runs front to back at 2 Hz, a sac lights every 5 mana with a glassy tick |
| sated | 0 / 0.3 | 0.2 | keyed + procedural | swollen x1.35, it lets go, drops and crawls away at half speed, sacs sloshing |
| hurt_flinch | 0 / 0.08 / 0.2 | 0 | physics + keyed | the struck group contracts and the bend travels away from the hit side; the impulse throws it (it is 0.7 kg) |
| stagger | 0 / 0.3 / 0.6 | 0 | procedural writhe | writhes in place 0.6 s, no attack |
| knockdown_getup | 0 / 0.8 / 1.2 | 0 | physics + righting torque | flipped belly up, wriggles 0.8-1.2 s and flips with a righting torque |
| death | 0 / 0.3 / 1.2 / 2 | 0 | physics + keyed by cause | burned: curls into a tight spiral and blackens over 1.2 s, smoking; frozen: stops mid-pose, frost runs front to back in 0.3 s, shatters on the next blow or a fall over 1 m; cut: the halves writhe out of phase, slowing over 2 s; crushed by a Ward: flattens 60% in 0.1 s and spurts mana; arcane: the sacs drain in 0.5 s and it deflates |

## 4. Attacks

It has one way in (the leap or the drop) and one thing it does once it is on (drink). The coil is the read: from 12 m the throat dot turns toward your arm and the body knots into an S. Lowering or moving the wand arm during the coil is enough.

### A1. Leap and latch

- **Telegraph:** 0.5 s. the coil: a tight S, tail pressed down, the sucker opens on the blue throat dot turned at the wand arm; a rising wet squeak
- **Range / area:** 1.2 / 3.7 m; one wand forearm or hand, aimed where it was at the start of the coil plus 0.15 s of its motion
- **Timing:** active 0.8 s, recovery 0.6 s, cooldown 2.6 s.
- **Hit:** `HitEvent` kind `stab`, 0.7 kg at 4.5 m/s, 12 tooth points, 0.5 cm deep; can_sever false.
- **Push:** 3.15 N s -> dv 0.11 m/s: **rock**.
- **Voxels:** a ring of 12 tooth pits on the sleeve first (cloth holes), then 1-4 skin voxels; a bite-ring wound, never through to bone
- **Effect:** pins to the forearm (PinJoint3D at the hit point) and goes to the latched state (A2); the arm flinches: a 0.015 screen-height tremor on a line in progress for 0.2 s
- **Counter / dodge:** a 1 m sidestep, or moving or lowering the wand arm during the coil (the aim is locked at its start); a Ward in front (it splats on the pane and drops stunned 1.0 s; Ward cost 6); any Burst during the coil throws it
- **Draw-then-aim:** it prefers a wizard holding a charged orb (mana waiting in the air); the leap never reads a glyph, only the arm's position at the coil's start

### A2. Drain (latched)

- **Telegraph:** 0.5 s. a pulsing stream of mana motes runs from the wand tip into the sucker; sacs light one by one
- **Range / area:** 0 / 0 m; the wizard it holds
- **Timing:** active 10 s, recovery 0 s, cooldown 0 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none while it drinks (the bite was the harm)
- **Effect:** -3 mana/s (then -5 focus/s), effective accuracy x0.8 (the cap: several leeches never pass it), the line wobbles with its pulse; at 30 mana it is sated, lets go and crawls away to digest (the refund window starts)
- **Counter / dodge:** swap hands (J: the shake throws it off within 0.2 s), raise the Ward with the free hand (the pane crushes it: dead), fire on it (it lets go and flees 3 s), any hit on it of 4 N s or more, a telekinesis grip
- **Draw-then-aim:** a charged orb keeps waiting while it drinks; the accuracy penalty was already judged at release, so the orb is unharmed

### A3. Ceiling drop

- **Telegraph:** 0.4 s. it hangs by its tail from a ledge or ceiling, swinging; glowing mana drips fall and plink on the floor where it will land
- **Range / area:** 0 / 1 m; head or shoulders of a wizard passing under, from up to 4 m
- **Timing:** active 0.9 s, recovery 0.4 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `stab`, 0.7 kg at 6.2 m/s; can_sever false.
- **Push:** 4.3 N s -> dv 0.15 m/s: **rock**.
- **Voxels:** tooth pits in the hat or hood first, then 1-3 skin voxels
- **Effect:** latches on the shoulder, then crawls down the arm to the wand forearm in 0.8 s (a visible second chance) and drains
- **Counter / dodge:** look up at the drip and step 1 m aside; swap hands or Ward while it crawls down
- **Draw-then-aim:** none special

### A4. Swarm cling (group)

- **Telegraph:** 0.5 s. two or more coil at once from different sides
- **Range / area:** 1.2 / 3.7 m; free limbs: wand forearm, wand upper arm, off arm, a shin (4 slots per wizard)
- **Timing:** active 0.8 s, recovery 0.6 s, cooldown 2.6 s.
- **Hit:** `HitEvent` kind `stab`, 0.7 kg at 4.5 m/s; can_sever false.
- **Push:** 3.15 N s -> dv 0.11 m/s: **rock**.
- **Voxels:** as A1 on each limb
- **Effect:** drains stack to 9/s; the accuracy penalty stays at x0.8; each leech on a leg slows walking 10% (30% cap)
- **Counter / dodge:** a Nova or a Burst at the feet clears several; swapping hands throws off only the arm ones
- **Draw-then-aim:** as A1

## 5. Mechanic and the 28 schools

**It disrupts the resource and the arm.** Mana goes to the leech (3/s), the arm is heavier (effective accuracy x0.8, one cap for any number of leeches), and a line drawn while it pulses wobbles. **How the player beats it:** watch the coil and step aside; swap hands (DESIGN: J swaps the wand, the shake throws it off); raise the Ward with the free hand (the pane crushes it); burn it; kill a sated one within 8 s and the mana it drank flies back to the nearest wand (in PvP, that can be the foe's wand).

| school | what happens to it |
| --- | --- |
| fire | burns x1.5 (crater 0.36); any fire contact on a latched leech makes it let go and flee 3 s; a burning leech writhes and dies at 40% cells; a sated one pops its sacs (refund) |
| water | slick: a latched leech hit by water slips off at a rock-tier push; pushed x1.75 (school factor); damage x0.5 (it likes water) |
| earth | a stone through its girth cuts it in two; a lodged stone of 0.1 kg or more halves its speed; grit pits it |
| air | pushed x2.5: thrown; a latched leech holds unless the gust on it passes 4 N s; it cannot leap through an air Wall |
| ice | frozen 4 s: a rigid curl that falls off the arm (a frozen sucker cannot hold) and shatters on a blunt hit or a 1 m fall |
| lightning | kills it (full of mana); on a latched leech 30% of the hit arcs into the host's forearm as a burn (do not zap your own arm) |
| telekinesis | grips it off the arm in 0.35 s; squeezing pops it (refund); thrown at a wizard it latches on him if it hits an arm |
| levitation | lifted off the floor it flails and cannot crawl or leap for 3 s |
| metal | blunt as earth; no magnetism (no metal in it) |
| psychic | flees 4 s; a latched one lets go (mental drives beasts off) |
| shadow | nothing special: it smells mana, not light (a chip only) |
| necromancy | a dead leech raised latches on the raiser's foes and its drained mana goes to the raiser |
| life | it swells sated at once (all six sacs) and drops off: a clean answer |
| blood | on a blood caster it drinks blood instead of mana (a bleed at the bite, 1 voxel/s); a bleeding wound within 2 m raises a wizard's priority |
| arcane | empties its sacs (the mana returns to the victim) and kills it |
| time | rewinds 2 s: drunk mana returns and the leech is put back where it was (often off the arm) |
| gravity | pulled down: a latched leech falls off (the pull beats suction) and is pinned 3 s |
| space | a portal moves it like any body; no special |
| alchemy | its flesh becomes the target material: glass shatters on the next hit, lead is too heavy to leap and falls off the arm |
| size | shrunk: half drain, half reach; grown x2: double drain, a big target |
| illusion | illusory doubles have no mana: leeches ignore them (it is not fooled) |
| sound | a sound wave detaches a latched leech and stuns it 1.5 s (a soft body rings) |
| nature | vines wrap and hold it 3 s |
| light | a chip only: it is blind |
| animation | an animated object strikes or carries it like any body; no special |
| beasts | summoned creatures fight it by their own AI; no special |
| chaos | acts as the rolled school |
| blades | one cut through the girth severs it; a latched leech cut on the arm: the blade goes on into the arm with what is left of its momentum |

Plain matter (debris, thrown props, falls, a thrown wizard): a fall of 3 m or more stuns it 1 s; a thrown prop or a chunk with a push of 4 N s on it tears it off the arm; a thrown wizard landing on it crushes it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | kills or throws it; aimed at a leech on your own arm it also hits the arm (lead it before it lands) |
| burst | the tool: any Burst throws every leech in the cone, and one during a coil cancels the leap |
| beam | sweeps crawling leeches; a fire Beam kills them in a line |
| wall | it splats on a Wall and drops stunned 1 s; it crawls round or climbs over in 1.5 s |
| nova | throws every leech within its radius, latched ones too (each is torn off by the push) |
| rune | a crawling leech triggers runes; a ceiling dropper does not |
| raise | a raised pillar blocks its path; it climbs it and drops from the top |
| imbue | a fire imbue on your arm burns any leech that latches (it lets go at once) |

## 6. AI

A small predator with a nose for mana: it picks the wizard with the most mana in reach, prefers the one holding a charged orb, hugs walls and climbs to ledges to drop. Leeches share four latch slots per wizard and stagger their coils.

| state | enter when | leave when |
| --- | --- | --- |
| dormant | spawned in a crack, a conduit or under a prop | a wizard with mana within 8 m |
| seek | a target | in leap range and ready, or a ceiling route is shorter |
| climb | a wall or ceiling route reaches the target's path with a drop spot | over the drop spot |
| coil | range 1.2-3.7 m, cooldown over, a free latch slot | after the telegraph: leap |
| leap | coil done | latched, or landed (miss) |
| latched | contact with an arm or hand | sated, swapped off, crushed, burned, torn off |
| sated | 30 mana drunk | digested after 12 s (it is a normal leech again, sacs dark) |
| flee | fire, psychic, a Ward splat | 3-4 s |
| stunned | knocked down, splat, sound | righting done |
| dead | the wear rule, a crush, a cut | - |

- **Target choice:** score = mana / 100 + 0.6 if holding a charged orb + 0.3 if drawing + 0.3 if bleeding (blood casters) - distance / 10 - 1.0 behind fire; ties by wizard id. A latch slot must be free (4 per wizard).
- **Spacing:** it closes to 1.2-3.7 m and coils; a miss sends it 0.6 s flopping, then it re-coils from where it landed
- **Cover and breakables:** paths cost 0.7x next to cover props and walls (it hugs them); it climbs to ledges and drops; it never breaks props, it goes under them
- **In a group:** the first takes the wand forearm, the next take the other slots; coils are staggered 0.3 s so a single sidestep does not clear them all; sated ones crawl to the farthest dark corner

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 2 / 4 | 2 / 3 | 3 / 5 | 4 / 8 |
| telegraph_s | 0.65 | 0.75 | 0.55 | 0.45 |
| drain_per_s | 3 | 2 | 3 | 3 |
| leap_mps | 4 | 4 | 4.5 | 5 |
| cooldown_s | 2.6 | 3.2 | 2.6 | 2 |
| ceiling_drops | False | False | True | True |

## 7. Where it appears

Chapter 5 is the necromancy, life and Raise chapter; the leech arrives first because its answers (swap hands, Ward, fire) are things the player already owns.

- **Trials:** chapter 5, after the Raise lesson: a lab cellar with cracked mana conduits; 2 leeches, then 4 with a ceiling ledge. Lesson (the existing encounters.json line): change hands, raise your ward or burn the leech.
- **Waves:** from wave 2, packs of 3-6 that pour out of a gate's drain; on wave 5 and 10 they ride with the boss
- **Deathmatch:** the 60 s creature can be a leech nest: 4 leeches burst out of a cracked conduit near the arena's centre (one spawn event, 4 bodies in the cap); they go for the wizard with the most mana
- **Summon:** not in the launch summon list (moths, Foldlings, rune snake). If ever summoned: it latches only on the summoner's foes and the drained mana flows to the summoner; it vanishes when he falls; mental drives it off.

## 8. Sound and VFX cues

Wet, small and close: suction, rubber, teeth. No human sounds. The drain loop is the one sustained cue and it is quiet: the sacs' glassy tick counts the mana away.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| crawl | wet suction pops, one per anchor (CC0 suction-cup and wet rubber recordings, dried and shortened) |
| coil | a rising wet squeak over the telegraph (synth: filtered noise with a pitch glide), cut dry at the leap |
| leap | a rubber snap |
| latch | a sticky thup and a dry teeth click |
| drain_loop | a low gulping pulse at 2 Hz; a small glassy tick as each sac lights |
| detach | a suction pop |
| burn | a short sizzle and a squeal (synth, non-human) |
| crush | a wet squelch on the Ward's hum |
| death | a deflating hiss; a sated death adds the mana motes' soft rising chime |

| VFX cue | what it is |
| --- | --- |
| drain_stream | a thin pulsing line of mana-blue motes from the wand tip into the sucker (everyone sees it) |
| sacs | six dorsal sacs light one per 5 mana (mana_glow core) |
| coil | the throat's blue dot brightens over the telegraph |
| ward_splat | the leech flattens on the pane, a smear stays 0.5 s |
| mana_spill | cut or burst: a spurt of glowing mana liquid that evaporates in 2 s into motes that fly to a wand |
| bite_wound | a ring of tooth pits in sleeve and skin |

## 9. Tests and shots

The gate suites below are to be written with the build (headless, 120 Hz, seeded); `tests/data/test_bestiary_hand_group.gd` already checks this file's data (parse, no bare numbers, 28 schools, telegraphs, push tiers recomputed from momentum, palette, 12 m size).

- `test_leech_latch (gate)`:
  - a leech leaps at a still wand arm: pinned within 0.05 m of the aim point
  - drain 3.0 +- 0.1 mana/s over 5 s
  - effective accuracy x0.8 with one and with three leeches (cap)
  - sated at 30: lets go within 0.2 s
- `test_leech_breakfree (gate)`:
  - swap hands throws it off within 0.2 s
  - a Ward raised by the free hand kills it
  - fire on it: detached and 2 m away within 3 s
  - a 4 N s hit on it detaches it, a 3 N s one does not
- `test_leech_telegraph (gate)`:
  - coil to leap >= 0.3 s on every difficulty
  - a 1 m sidestep started at the coil's first frame makes it miss
  - the aim point is the arm at the coil start + 0.15 s lead
- `test_leech_physics (gate)`:
  - a medium Burst throws it at least 2 m
  - every hit removes cells at the hit point
  - a cut through ring_05 leaves a live front piece and a dying tail
  - the bite takes cloth first, then skin voxels
- `test_leech_refund (gate)`:
  - killing a sated leech within 8 s puts 30 mana back on the nearest wand within 6 m in under 3 s
- `test_leech_determinism (gate)`:
  - two runs with one seed give the same leech positions hash at 120 Hz over 20 s

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the coil, foe camera at 12 m: the throat dot readable
- latched on a forearm with 3 of 6 sacs lit and the drain stream
- the Ward crush splat
- a burned husk curling
- a leech cut in two, the front piece crawling on
- four leeches on one wizard (slots)

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:213-255, 354-357): it leaps, pins with a PinJoint3D, drains 3/s, -20% accuracy; breaks free on hand swap, distance over 1.5 m or a Ward (crushed); dies to fire or 40% voxel loss. Changes: the distance rule goes (a leech on your arm cannot be outrun), the coil becomes a real telegraph pose, the leap is a body hit (stab, tooth pits), the drop and swarm slots are new, the sacs and refund are new, the leech gets the 28-school table, the bite takes cloth then skin voxels.

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/mana_leech.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
