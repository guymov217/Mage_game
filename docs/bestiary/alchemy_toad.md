# Alchemy Toad (`alchemy_toad`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "קרפדת אלכימיה: העיצוב המפורט"). Data: `data/creatures/bestiary/alchemy_toad.json` (every number). Trial chapter 7. Disrupts: **the school and the mix (what you cast comes back brewed with what it ate before)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The alchemy lab's familiar drank from every flask it could reach until its belly turned to glass. Spells that hit its front go into the jar, brew with whatever was there before, and come back out as a spit. It is the creature that teaches the grammar's order rule (subject then payload) and the rhythm channel (three spells fast make it burst).

## 1. Concept, silhouette, matter, readability, colour

A dull olive toad (nothing on its skin is saturated) carrying the brightest object in the room: a glass jar whose potion shows, in layers, the school colours of what it swallowed. The player can read the next spit through the glass.

- **Silhouette:** a squat warty toad as wide as a barrel, a big glass jar for a belly with a brass rim at the neck and a scholar's stole over its shoulders; the potion in the jar glows in the colour of the spells inside
- **Original:** not a frog prince or a familiar from a story: a lab animal that drank from every flask until its belly turned to glass; the jar is the mechanic
- **Size:** 1.449 x 0.966 x 1.008 m (voxel 0.021 m). From the foe camera at 12 m: 70.4 x 46.9 x 49 px (minimum 10 px).
- **Accent:** `glints`, `eyes` cover at least 0.08 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| hide | `#5f5a38` | olive warty hide |
| warts | `#7c7448` | lit warts |
| hide_dark | `#3e3c26` | shadowed hide and folds |
| belly | `#a89a6a` | pale throat and underside |
| stole | `#46304f` | the scholar's stole (dull plum velvet) |
| brass | `#6a5038` | the jar's rim and the charm |
| glass | `#6a7470` | the jar's glass shell |
| potion_idle | `#7a6a4a` | an empty, murky potion (before it has swallowed anything) |
| glints | `#ffddcc` | highlights on the jar (accent) |
| eyes | `#eeccaa` | the bulging gold-pale eyes (accent) |

## 2. Body plan and rig

**Inside:** never hollow: warty hide over toad flesh and light cartilage bones (it bleeds a dark green-brown ichor); the jar is a thick glass shell (3 cells) full of liquid potion, never less than 40% full (it refills from its body); a cut into the jar cracks the glass and lets the potion out

Real flesh and cartilage (it bleeds), a glass jar that cracks and breaks, legs and a head that sever in two stages, a tongue that a cut takes off while it is out. The front is the puzzle; the back is just a toad.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| body (root, with the jar) | 18 | flesh, cartilage, glass shell, liquid potion | root | the jar breaks at 50% of its cells (dead); the body can be cut in two (flesh, bone, potion spill) |
| haunches (2) | 7 | flesh, cartilage | hinge on `body`, axis x, limit 1.3 rad, kp 220 / kd 14 | two stages (deep cut or broken, then off): without a haunch it cannot hop and crawls at 0.6 m/s |
| arms (2) | 3 | flesh, cartilage | hinge on `body`, axis x, limit 1.3 rad, kp 120 / kd 8 | two stages; without an arm it lands lopsided (turn rate halved) |
| head (eyes, tongue) | 3 | flesh, cartilage, the tongue | hinge on `body`, axis x, limit 0.8 rad, kp 160 / kd 10 | two stages; off = dead. The tongue is cut off by one cut while it is out |

- **Total mass:** 31 kg. **Wear rule:** dies when the jar breaks (50% of its cells), the head comes off, the overload bursts it, or 60% of its flesh is gone. Hits on the front (a 70 degree cone round the jar) are swallowed if they are spells; everything else hits hide and flesh normally (x1.0)
- **Poise (pushes on it):** 31 kg on four feet: dv = 2 J / 31, so a medium fire bolt (31 N s, dv 2.0) staggers it a hop back, a medium air bolt (x2.5) tips it on its back (knockdown), a great charged bolt throws it

| how it died | what it leaves |
| --- | --- |
| overload | the jar explodes, the toad flops deflated in a potion puddle that keeps the mixture's effect 8 s; glass shards lodge in whatever was near |
| jar broken | the glass breaks, the potion pours out, the toad collapses |
| burned | the hide chars and blisters, the legs curl |
| frozen | a frozen statue that shatters on a blunt hit into frozen flesh and jar shards |
| cut | head or trunk cut: flesh, cartilage and potion at both faces |
| always | the brass jar rim (in the trials it flies to the book) |

## 3. Animation set

The hop is physics (impulses on the root and haunches) with IK feet at the crouch and the landing, so it lands on steps and debris correctly; the potion sloshes as a shader on the jar's liquid voxels. Tipped on its back is a real state: the jar faces up and it cannot swallow.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| hop | 1.9 | 1.7 | crouch 0.35 s (haunches fold, IK feet planted), launch 2.25 m/s up and 1.9 m/s forward by real impulses on the root and haunches (about 1.1 m), legs trail in the air, land on IK feet with a belly jiggle and a potion slosh |
| walk | 0.5 | 0.8 | alternating legs with IK feet, when it repositions a little |
| pivot | 0 | 0.6 | turns on its hands up to 1.5 rad/s, or up to 45 degrees in a hop |
| long_jump | 3.7 | 0.9 | a 2.2 m escape jump when a wizard is within 1 m behind it |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 0.8 / 2.4 | 0.2 | keyed + procedural | variants: throat pulse (the throat sac swells and falls at 1 Hz), blink (a slow double blink), stir (the potion swirls in the jar, the toad looks down at it) |
| locomotion | 0 / 0.35 / 0.81 / 1 | 0.1 | keyed + physics impulses + IK feet | crouch, launch, flight, land and settle; walk with IK feet |
| turn | 0 / 0.3 | 0.1 | keyed + IK feet | pivots on its hands, the feet step round |
| alert | 0 / 0.2 / 0.4 | 0.1 | keyed | the eyes swivel to the wizard, the throat swells, it turns its jar toward him |
| attack_anticipation | 0 / 0.3 / 0.65 | 0.05 | keyed | spit: throat 1.4x, cheeks bulge, a glowing column of potion rises into the neck, it rears on its haunches; tongue: head down, jaw wide, tongue tip visible; slam: deep crouch, it swells 1.15x, its shadow spreads |
| attack_active | 0 / 0.15 | 0 | keyed + physics | the spit, the tongue snap, the slam hop |
| attack_recovery | 0 / 0.5 | 0.1 | keyed | it settles, the throat deflates, the jar level drops |
| swallow | 0 / 0.1 / 0.3 | 0 | keyed | the mouth snaps on the spell, a gulp ripples down the throat, the potion takes the new colour on top |
| overload | 0 / 0.4 / 0.8 | 0 | keyed | it freezes, the eyes bulge, the jar swells and crack lines race over the glass glowing in the mixture's colours, then it bursts |
| hurt_flinch | 0 / 0.1 / 0.3 | 0 | physics + keyed | the struck side jerks away, the eyes shut, a croak; the jar sloshes the other way |
| stagger | 0 / 0.4 / 0.7 | 0 | physics | it is shoved a hop back, lands splayed, gathers its feet (IK) in 0.7 s; a slam in its wind-up is cancelled |
| knockdown_getup | 0 / 0.6 / 1.6 | 0 | physics + righting torque | tipped on its back (X/Z lock off), legs kicking, the jar facing up (it cannot swallow from there), it rocks itself over in 1.6 s |
| death | 0 / 0.3 / 1.5 | 0 | physics + keyed by cause | by cause, as the remains table: overload: a burst; jar broken: it pours out and collapses; burned: a charred curl; frozen: a statue that shatters; cut: flesh, cartilage and potion |

## 4. Attacks

A ranged answer (the spit), a pull (the tongue), a crush (the slam), and the overload, which is its death and the player's goal, now with a 0.8 s tell.

### A1. Swallow and spit

- **Telegraph:** 0.65 s. the throat swells 1.4x, the cheeks bulge, a glowing column of potion (in the colours you will get) rises into the neck, and it rears on its haunches, mouth toward the target
- **Range / area:** 0 / 8 m; a Bolt of brewed potion at the target's position at the tell's start plus 0.2 s lead
- **Timing:** active 0.15 s, recovery 0.5 s, cooldown 2.8 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as the brewed spell
- **Effect:** a spell built by the grammar: subject = the school it just swallowed, payload = the school already in the jar (the order rule: "water then fire" is boiling water, "fire then water" is a steam blast), form Bolt, power x1.15; a first swallow with nothing in the jar is spat back plain
- **Counter / dodge:** sidestep, the Ward, or the counter glyph of the subject school (it is a spell, so it deflects); better, do not feed it: cast at its back or flank, outside the 70 degree front
- **Draw-then-aim:** when you hold a charged orb it turns its jar to face you, mouth open: the tell that it will swallow; wait for it to hop, or go round it

### A2. Tongue lash

- **Telegraph:** 0.5 s. the head drops, the jaw opens wide on a coiled pink tongue tip, the eyes squint, a gulping click
- **Range / area:** 1.5 / 3.5 m; a straight line to the target's wand hand or chest
- **Timing:** active 0.15 s, recovery 0.6 s, cooldown 4 s.
- **Hit:** `HitEvent` kind `push`, 0.4 kg at 12 m/s, a sticky tip, then a tether pull toward the toad; can_sever false.
- **Push:** 35 N s -> dv 1.18 m/s: **stagger**.
- **Voxels:** a slime-wet sleeve (soaked cloth), 1 skin voxel where the tip struck
- **Effect:** pulls the wizard about 1.4 m toward the toad, into slam range; if he holds a charged orb the tongue snatches it and swallows it (it counts as a swallow)
- **Counter / dodge:** step out of the line during the 0.5 s; the Ward (the tongue sticks to the pane, Ward cost 12, and the toad is yanked a step forward instead); cut the tongue while it is out (any cut in the 0.15-0.6 s it is extended severs it: no more lashes, the toad staggers 1 s)
- **Draw-then-aim:** the tongue goes for a waiting orb first: never hold a charge in front of it

### A3. Belly slam

- **Telegraph:** 0.6 s. a deep crouch with the haunches coiled, it swells 1.15x, the jar creaks, and its shadow spreads on the floor where it will land
- **Range / area:** 0 / 2.5 m; the spot locked at the tell's start; a shock ring of 2.0 m
- **Timing:** active 0.5 s, recovery 0.8 s, cooldown 3.5 s.
- **Hit:** `HitEvent` kind `blunt`, 31 kg at 2.9 m/s, radius 2 m; can_sever false.
- **Push:** 90 N s -> dv 3.04 m/s: **knockdown**.
- **Push (wave):** blast 30 N s, r 2 m; dv at 0.5 m: 2.66 (knockdown), 1 m: 1.77 (stagger), 1.5 m: 0.89 (rock).
- **Voxels:** a blunt crater about 0.05 m on the part it lands on; the floor's top layer cracks in a shallow crater; props within the ring jump
- **Effect:** a knockdown under it, a stagger or a rock in the ring; a damaged jar cracks a little more on every slam
- **Counter / dodge:** move 1 m off the shadow during the crouch (the spot is locked), the Ward (half), or a stagger-tier hit in the crouch cancels the slam
- **Draw-then-aim:** none special

### A4. Overload burst (its death, with a tell)

- **Telegraph:** 0.8 s. it freezes in place, the eyes bulge, the jar swells and crack lines race over the glass glowing in the mixture's colours, a rising boiling whistle
- **Range / area:** 0 / 2.2 m; a sphere of 2.2 m round the jar
- **Timing:** active 0.1 s, recovery 0 s, cooldown 0 s.
- **Hit:** `HitEvent` kind `blunt`, 4 kg at 15 m/s, radius 2.2 m, plus 12 glass shards (0.02 kg at 15 m/s, stab, they lodge) and the mixture's splash; can_sever false.
- **Push:** none.
- **Push (wave):** blast 60 N s, r 2.2 m; dv at 0.5 m: 5.47 (fly), 1 m: 3.86 (knockdown), 1.5 m: 2.25 (stagger), 2 m: 0.64 (rock).
- **Voxels:** the blast's sand-blast chips by distance plus the shards' stab pits (they lodge in the part they hit)
- **Effect:** the toad dies; the potion splash applies the mixture of everything in the jar (the grammar's interactions: steam blinds 1.5 s, frost slows, burning oil burns, mud slows, charged water shocks) and stays as a puddle 8 s
- **Counter / dodge:** the burst is the player's goal: overload it from range (3 spells in 6 s) and be outside 2 m when the cracks race; the Ward halves the blast
- **Draw-then-aim:** a crescendo chain (three schools 0.2-0.8 s apart, DESIGN's rhythm channel) is the natural way to overload it

## 5. Mechanic and the 28 schools

**It disrupts the school and the mix:** your spell comes back with whatever it swallowed before as its payload. **How the player beats it:** cast at its back or flank (not swallowed), overload it with three spells in 6 s from beyond 2 m (a crescendo chain is perfect), feed it what you want back (life heals you, water then water is just water), or defuse it with time.

| school | what happens to it |
| --- | --- |
| fire | on flesh: the wet hide resists (x0.7), it croaks and hops away; swallowed: fire in the jar (burning potion) |
| water | on flesh: it loves water and heals 2 cells/s for 3 s; swallowed: water (pushes, soaks) |
| earth | on flesh: stones crater and lodge in the hide (each lodged 0.3 kg shortens its hop 15%); swallowed: mud (blunt, slows) |
| air | on flesh: pushed x2.5, a medium air bolt tips it on its back; swallowed: fizz (a gust spit) |
| ice | on flesh: legs frozen 3 s (no hop); swallowed: the jar frosts over (you cannot read the potion) and it spits shards; a frozen jar cracks x2 under blunt hits |
| lightning | on flesh: shocked 1 s; swallowed: charged potion that chains on the spit |
| telekinesis | grips 31 kg for 2 s and can tip it (jar up: no swallowing for 2 s); swallowed: a violet grip-and-throw spit |
| levitation | it floats flailing 3 s: no hop, no slam (it still swallows) |
| metal | on flesh: blunt; swallowed: a heavy quicksilver spit (blunt) |
| psychic | confused 4 s: spits at a seeded random target |
| shadow | darkens the jar 4 s: you cannot read what it will spit; a shadow spit blinds |
| necromancy | swallowed: a necrotic spit (its school's bolt); no raise |
| life | heals it; swallowed: its spit heals the target (feed it life and it heals you) |
| blood | swallowed: a spit that opens a bleed (cut) |
| arcane | an arcane hit on the jar empties the potion (the next spit has no payload) and counts as a swallow |
| time | rewinds the jar: the last swallowed school is removed and the count drops by one (a way to defuse an overload) |
| gravity | pinned 3 s (no hop); swallowed: a heavy lobbed spit |
| space | its spits use portals; no special |
| alchemy | turns the potion to stone for 6 s: it cannot spit and hops half as far |
| size | shrunk: spits x0.5, burst x0.5; grown x1.5: a bigger burst |
| illusion | an illusory spell is swallowed and holds nothing, but it counts toward the overload (a cheap way to burst it) |
| sound | rattles the jar: jar damage x1.5 and a 1 s stun |
| nature | vines bind its legs 3 s |
| light | blinds it 2 s (it cannot track you) |
| animation | nothing special |
| beasts | summoned moths that fly at its mouth are eaten (not spells: no swallow count) |
| chaos | swallowed chaos becomes a seeded random school in the jar |
| blades | on flesh: cuts, severs limbs in two stages and the tongue in one; on the jar: scratches (x0.5) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props hit hide and flesh (they are not spells: never swallowed); a thrown wizard landing on its jar cracks it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | swallowed if it hits the front cone; on the back it hits flesh |
| burst | swallowed if the toad is in front of the cone's axis; it counts once |
| beam | a Beam into its mouth is swallowed after 0.5 s of contact and counts once; held longer it overfills the jar (+0.15/s) |
| wall | not swallowed; a Wall blocks its spit and its tongue |
| nova | not swallowed (it surrounds it); hits flesh all round |
| rune | it hops onto runes (each landing is a touch); not swallowed |
| raise | a raised pillar under it tips it on its back |
| imbue | an imbued wand is not a spell in flight: nothing to swallow |

## 6. AI

A tank that returns to sender: it targets whoever fed it, keeps its back to walls, faces a wizard who holds a charge, and closes with tongue and slam.

| state | enter when | leave when |
| --- | --- | --- |
| sit | no target or after an attack | a target in 8 m |
| hop | keep 4-6 m, circling at 0.6 rad/s | an attack opening |
| face | a wizard holding an orb or drawing toward it | he releases or turns |
| swallow | a spell in the front cone | 0.3 s |
| spit | something swallowed and the cooldown over | after recovery |
| tongue | target at 1.5-3.5 m, or an orb held in range | after recovery |
| slam | target within 2.5 m | after recovery |
| overload | 3 swallows in 6 s | the burst (dead) |
| tipped | a knockdown-tier push | righted (1.6 s) |
| dead | the wear rule or the burst | - |

- **Target choice:** the wizard who last fed it (it returns to sender); otherwise the one holding a charged orb; otherwise the nearest
- **Spacing:** 4-6 m, hopping round its target; it closes with the tongue and the slam when he comes within 3.5 m
- **Cover and breakables:** it backs up to walls and big props so only its front (the jar) faces the room: break the wall or prop behind it, or go round
- **In a group:** two toads face different wizards; a toad's spit that hits another toad's front is swallowed (a brewing chain, power capped at x1.5)

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 2 | 1 / 1 | 1 / 2 | 2 / 2 |
| spit_telegraph_s | 0.65 | 0.8 | 0.65 | 0.5 |
| overload_swallows | 3 | 3 | 3 | 3 |
| overload_window_s | 6 | 8 | 6 | 4 |
| tongue_takes_orbs | False | False | True | True |

## 7. Where it appears

In waves and deathmatch it is a hazard that rewards angles and punishes spam into its face.

- **Trials:** chapter 7, in the alchemy lab after the echoes: one toad, then two. Lesson (existing line): land three spells in quick succession to overload the potion. The room teaches the order rule too: feed it water then fire and see what comes back.
- **Waves:** from wave 6, one or two; its back to the gate walls
- **Deathmatch:** a 60 s creature: a mixing machine in the middle of the fight (everyone's spells get brewed)
- **Summon:** not summonable.

## 8. Sound and VFX cues

Wet, glassy and heavy: croaks from real amphibian recordings, the slosh of the jar on every hop, a boiling whistle before the burst.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| croak | a stylized toad croak (CC0 amphibian recordings, short and dry) |
| hop | a soft heavy thud and a glass slosh |
| swallow | a gulp and a glass clink |
| brew | bubbling liquid in glass (CC0), rising through the spit's tell |
| spit | a wet ptoo and the brewed school's launch |
| tongue | a wet whip and a sticky thwap |
| slam | a heavy thud with glass rattle and floor crunch |
| overload | a rising boiling whistle, then a glass burst and a splash |
| death | a deflating croak |

| VFX cue | what it is |
| --- | --- |
| potion | layered school colours in the jar, newest on top, sloshing with every hop |
| rise | the potion column rising into the neck during the spit's tell |
| cracks | crack lines racing over the jar, glowing in the mixture's colours (the overload tell) |
| burst | glass shards, a potion splash, the mixture's cloud (steam, frost, fire) |
| shadow | its landing shadow spreading during the slam's crouch |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_toad_swallow (gate)`:
  - a water bolt into its front then a fire bolt: the second spit is subject fire, payload water, power x1.15
  - a bolt into its back is not swallowed and takes flesh voxels
  - the spit leaves >= 0.3 s after the tell starts on every difficulty
- `test_toad_overload (gate)`:
  - 3 swallows in 6 s: a 0.8 s tell, then the burst; dv at 1.0 m is knockdown tier, at 2.0 m rock
  - 12 shards lodge in what they hit
  - a time hit between the 2nd and 3rd swallow defuses it
- `test_toad_tongue (gate)`:
  - the pull moves a standing wizard 1.0-1.8 m toward it
  - an orb held in range is taken and counted as a swallow
  - a cut while the tongue is out severs it
- `test_toad_slam (gate)`:
  - a direct landing knocks down; a 1 m sidestep in the crouch avoids it; the floor cracks
- `test_toad_physics (gate)`:
  - a medium air bolt tips it on its back; it rights in <= 1.6 s
  - a haunch severed: no hops
- `test_toad_determinism (gate)`:
  - same seed, same hops and the same chaos roll in the jar

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the jar's layered potion readable at 12 m
- the spit's tell: the potion column rising
- the tongue pulling a wizard
- the slam's shadow and the landing
- the overload cracks, then the burst
- tipped on its back

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:664-695, 365-368): hops on a 1.7 s beat, swallows a spell and spits it back with the previous school as payload at x1.15; the third swallow in 6 s bursts the jar (a 3.5 m/s radial push within 2.2 m with no tell and no voxel loss) and it dies. Changes: the front cone (back hits are not swallowed), the 0.8 s overload tell and a real blast through the knockback model with shards and voxel loss, the tongue and the slam (body hits), IK feet, tipping, the jar as breakable glass, the wear rule.

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/alchemy_toad.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
