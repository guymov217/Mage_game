# Living Bell (`living_bell`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "פעמון חי: העיצוב המפורט"). Data: `data/creatures/bestiary/living_bell.json` (every number). Trial chapter 8. Disrupts: **timing (the rhythm of drawing)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

For three hundred years this bell rang the academy's lesson hours. It rang so long that it learned the beat by heart, and now it rings by itself. Each ring is a pressure wave that erases any glyph still being drawn within 8 m. It does not hunt: it keeps time, and the player must learn to draw between its beats.

## 1. Concept, silhouette, matter, readability, colour

Aged bronze with green patina and a polished lip, hung from a carved oak wall arm. The only light on it is the band of runes engraved round its waist, which fills like a fuse as it winds up to ring: the countdown is on the bell itself.

- **Silhouette:** a big bronze bell hung from a carved oak wall arm by bronze yoke rings, a velvet pennant on the arm; a band of engraved runes round its waist lights as it winds up to ring
- **Original:** not a cursed church bell or a monster with a face: a lesson bell that rang for so long it learned the beat by heart; no eyes, no mouth, the clapper is the only thing that moves by itself
- **Size:** 3.182 x 2.494 x 1.763 m (voxel 0.043 m). From the foe camera at 12 m: 154.6 x 121.2 x 85.7 px (minimum 10 px).
- **Accent:** `runes`, `ring_rim` cover at least 0.09 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| bronze | `#5a4a30` | aged bronze shell |
| bronze_light | `#9a8a62` | lit shoulders |
| verdigris | `#5e7a6a` | green patina patches |
| lip | `#c4b08a` | the worn, polished lip band |
| inside | `#3a3024` | the shell's inner face |
| clapper | `#2e2a22` | the wrought-iron clapper |
| oak | `#3a2a20` | the corbel arm |
| pennant | `#46304f` | the velvet pennant (dull plum) |
| runes | `#ffddcc` | the engraved waist runes, lit by the wind-up (accent) |
| ring_rim | `#eeccaa` | the ring wave's thin bright rim (accent) |

## 2. Body plan and rig

**Inside:** never hollow: a bell is open at the mouth by nature, but its wall is solid bell bronze through its whole thickness (3 to 4 cells), the clapper solid wrought iron, the yoke solid bronze rings, the corbel oak with brass bands; a crater opens onto bright fresh bronze, a crack runs through the wall

A heavy body (542 kg, not today's 80) because a bell's weight is its menace: it barely sways under small spells, it slams a wizard off his feet, and when players break its yoke or the corbel it falls. The corbel is a map Breakable (everything breaks), so dropping the bell is a real answer, and a fallen bell is a second, slower fight.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| yoke (root, hinged to the corbel) | 20 | bronze rings | hinge (swing) + slow yaw on `corbel (map Breakable)`, axis z (swing), y (yaw 0.5 rad/s), limit 0.61 rad, kp 4000 / kd 300 | breaks at 50% of its cells, or when the corbel (a map Breakable) breaks: the bell falls (A4) |
| shell | 480 | bell bronze | fixed to the yoke (they swing together) on `yoke`, axis -, limit 0 rad, kp 0 / kd 0 | cannot come off; it cracks (the crack rule) and, fallen and battered, splits into 2-3 pieces |
| clapper | 40 | wrought iron on an iron strap | hinge (pendulum with its own motor) on `shell`, axis z, limit 0.5 rad, kp 900 / kd 40 | the strap breaks at 2 strikes (DESIGN's two stages) or shatters in one blow when frozen: the clapper falls and the bell is dead |
| pennant | 2 | velvet cloth on a brass rod | hinge on `corbel`, axis x, limit 1.3 rad, kp 4 / kd 0.3 | cut, torn or burned like cloth (cosmetic, and the great toll's tell) |

- **Total mass:** 542 kg. **Wear rule:** dead when the clapper is gone (frozen and shattered, or its strap broken), when the shell is cracked (45% of the shell's cells lost, or a crack: craters that join in a line of 6 cells from the lip, each at least 60% of the wall deep), or when alchemy makes it glass and it rings itself apart. Bronze is hard: x0.4 from most hits, x0.6 from blunt matter, x0.3 from fire and cuts; a hot bell struck by ice or water cracks x3 (thermal shock).
- **Poise (pushes on it):** hung, a push becomes swing: dv at the lip = 2 J / 542; a medium bolt (31 N s) sways it about 2 degrees, a great charged earth bolt (386 N s) about 24 degrees. A stagger-tier dv (1.0 m/s) knocks its swing out of phase: the ring comes 0.5 s later; a knockdown-tier one restarts its wind-up. Fallen, it rocks and rolls like any heavy body.

| how it died | what it leaves |
| --- | --- |
| clapper shattered | the bell sways to rest and hangs silent, runes dark: an ordinary bell; iron and ice shards below |
| clapper severed | the clapper falls clanging; the bell hangs silent |
| cracked | its last ring is a dull broken clang; the crack glows and dims; it hangs cracked |
| fallen and battered | the bell split into 2-3 bronze pieces (sleeping Breakables) |
| glass (alchemy) | it rings itself to shards |
| always | the clapper (in the trials it flies to the book) |

## 3. Animation set

Almost all physics: the swing is a PD motor on the yoke hinge, the clapper a pendulum with its own motor, and pushes become swing. The keyed part is the tell (swing targets and the rune fuse) and the clapper's draw-back.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| hung | 0 | 4 | it does not travel: it swings on its yoke (PD motor on the swing hinge) and turns its mouth slowly (yaw 0.5 rad/s) toward the nearest wizard |
| rock_roll | 0.6 | 0.9 | fallen: it rolls on its lip, the clapper's swing inside driving the rock; it lurches toward the nearest wizard |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 2 / 4 | 0.3 | physics swing + procedural | variants: a slow 3 degree sway, the clapper drifting and ticking the wall softly, the pennant moving in the draught |
| locomotion | 0 / 0.3 / 0.6 / 0.9 | 0.2 | physics (rocking body) | fallen: rocks three times and lurches |
| turn | 0 / 1 | 0.3 | PD yaw on the yoke | the mouth turns toward the nearest wizard, 0.5 rad/s, the yoke creaking |
| alert | 0 / 0.3 | 0.1 | keyed | a wizard within 10 m: a single soft tick of the clapper and the mouth turns to him |
| attack_anticipation | 0 / 0.35 / 0.7 | 0.05 | PD swing targets + keyed clapper | ring: backswing to 18 degrees, forward to -22 with the clapper drawn back, the rune band filling like a fuse, dust falling from the yoke; slam: a big 35 degree backswing, the yoke groans |
| attack_active | 0 / 0.05 / 0.5 | 0 | physics | the clapper strikes; the wave leaves the bell; the slam's arc |
| attack_recovery | 0 / 0.6 | 0.1 | physics (swing decays) | the swing dies away, the runes fade to rest |
| frozen_clapper | 0 / 0.7 / 5 | 0 | physics + keyed | it swings to ring but the frosted clapper does not move: a shudder and a dull thunk, frost smoking |
| great_toll | 0 / 1.2 / 2.2 / 3.2 | 0 | PD swing + keyed | the pennant flares up, every rune lights at once, then three rings a second apart |
| hurt_flinch | 0 / 0.05 / 0.4 | 0 | physics | the struck shell sways away and hums; dust and a few patina flakes fall from the crater |
| stagger | 0 / 0.5 | 0 | physics | a big swing knocks its rhythm off: the ring is late by 0.5 s |
| knockdown_getup | 0 / 1 / 2 | 0 | physics | hung: a violent swing restarts its wind-up; fallen: it tips onto its side and rocks back upright over 2 s |
| death | 0 / 0.5 / 3 | 0 | physics + keyed by cause | as the remains table: falls silent and sways to rest, or a broken clang and a glowing crack, or it falls and splits |

## 4. Attacks

The ring is the mechanic; the slam keeps players from hiding under it; the great toll is its late-fight escalation; the fall and the roll are what happens when players break its mount.

### A1. Ring

- **Telegraph:** 0.7 s. a two-beat swing (back 18 degrees, forward -22), the clapper drawn back and glowing, the rune band filling like a fuse round the waist, dust falling from the yoke
- **Range / area:** 0 / 8 m; a sphere expanding at 16 m/s to 8 m (0.5 s to the edge); behind the bell the radius is x0.6
- **Timing:** active 0.5 s, recovery 0.6 s, cooldown 4 s.
- **Hit:** `HitEvent` kind `push`, 0 kg at 16 m/s, radius 8 m, a blast whose push reaches only 3 m; can_sever false.
- **Push:** none.
- **Push (wave):** blast 8 N s, r 3 m; dv at 0.5 m: 0.79 (rock), 1 m: 0.63 (rock), 2 m: 0.31 (rock).
- **Voxels:** within 1.5 m of the lip a sand-blast of 1-3 surface voxels (cloth first); none farther out
- **Effect:** as the front passes a wizard, any stroke he is drawing is erased (DESIGN; no mana was paid, the focus spent is lost); a charged orb survives (the glyph was finished) but the aim shakes 0.02 rad for 0.3 s; glass, ice and crystal within 4 m crack (everything breaks)
- **Counter / dodge:** draw between rings (the wave reaches 8 m 1.2 s after the tell starts), draw short, stand past 8 m or behind it, use Echo, freeze the clapper, grip it with telekinesis, or cancel the ring with a sound spell in the wave's path
- **Draw-then-aim:** the bell's lesson: draw right after a ring and hold the charge through the next one; the orb is safe, the stroke is not

### A2. Swing slam

- **Telegraph:** 0.6 s. a big backswing away from the wizard (35 degrees), the yoke groans, the pennant whips
- **Range / area:** 0 / 2.4 m; the swing's arc under and beside the bell (a plane: 1 m sideways is out of it)
- **Timing:** active 0.3 s, recovery 0.8 s, cooldown 5 s.
- **Hit:** `HitEvent` kind `blunt`, 63 kg at 2.06 m/s; can_sever false.
- **Push:** 130 N s -> dv 4.38 m/s: **knockdown**.
- **Voxels:** a blunt crater about 0.06 m where the lip strikes
- **Effect:** a knockdown: the wizard is thrown 1-2 m off his feet
- **Counter / dodge:** do not stand under it; step 1 m sideways out of the swing plane during the backswing; the Ward halves it
- **Draw-then-aim:** none special

### A3. Great toll

- **Telegraph:** 1.2 s. the pennant flares straight up and every rune lights at once; a deep creak from the yoke
- **Range / area:** 0 / 10 m; three rings 1.0 s apart, each to 10 m
- **Timing:** active 2.5 s, recovery 1 s, cooldown 12 s.
- **Hit:** `HitEvent` kind `push`, 0 kg at 16 m/s, radius 10 m; can_sever false.
- **Push:** none.
- **Push (wave):** blast 8 N s, r 3 m; dv at 0.5 m: 0.79 (rock), 1 m: 0.63 (rock), 2 m: 0.31 (rock).
- **Voxels:** as the ring
- **Effect:** three erasing rings; while it tolls the clapper swings wide out of the mouth and is easier to hit (x1.5 hitbox)
- **Counter / dodge:** get out of 10 m during the 1.2 s tell, or draw only short glyphs in the 1.0 s gaps; freeze or strike the exposed clapper
- **Draw-then-aim:** hold a charge from before the toll and fire between rings

### A4. Fall (when its mount breaks)

- **Telegraph:** 0.5 s. the yoke cracks visibly, dust pours from the corbel, a long creak
- **Range / area:** 0 / 1.6 m; the floor under the mouth (radius 1.6 m)
- **Timing:** active 0.6 s, recovery 1 s, cooldown 0 s.
- **Hit:** `HitEvent` kind `blunt`, 480 kg at 6.1 m/s; can_sever false.
- **Push:** 2928 N s -> dv 98.75 m/s: **fly**.
- **Voxels:** a large blunt crater on what it lands on; the floor's top layer cracks
- **Effect:** it is not a choice: players break the yoke or the corbel; the bell drops, its ring is muffled ever after (radius 4 m, every 3 s) and it rolls (A5)
- **Counter / dodge:** step out from under it during the 0.5 s creak
- **Draw-then-aim:** none special

### A5. Roll over (fallen)

- **Telegraph:** 0.9 s. three rocks of growing height toward the wizard, the clapper clanging inside
- **Range / area:** 0 / 1.2 m; the lurch's path, one body length
- **Timing:** active 0.6 s, recovery 0.6 s, cooldown 2 s.
- **Hit:** `HitEvent` kind `blunt`, 100 kg at 0.6 m/s; can_sever false.
- **Push:** 60 N s -> dv 2.02 m/s: **stagger**.
- **Voxels:** crushed feet: blunt voxels on the foot and shin it rolls on
- **Effect:** a stagger and crushed feet; fallen, its muffled ring still erases strokes within 4 m every 3 s
- **Counter / dodge:** walk aside: it is slow and its rocking tells the direction
- **Draw-then-aim:** none special

## 5. Mechanic and the 28 schools

**It disrupts timing.** Its ring erases a stroke in progress, so the player must draw in the gaps. **How the player beats it:** draw right after a ring, short glyphs, Echo, hold a charge through a ring (a finished glyph survives), freeze the clapper and strike it, grip the clapper with telekinesis, cut its strap, cancel a ring with a sound spell, drop it by breaking the yoke or the corbel, or crack it (thermal shock: heat it with fire, then ice or water).

| school | what happens to it |
| --- | --- |
| fire | bronze takes x0.3, but three fire hits within 4 s make it hot (dull red glow) for 6 s: a hot bell struck by ice or water cracks x3 (thermal shock) |
| water | a splash; on a hot bell: steam and thermal shock (x3 crack) |
| earth | dents (blunt x0.6); stones bounce off and fall (they do not lodge in bronze); a blow of 40 N s or more on the shell rings it on its own (half radius, no tell: the player made it ring) |
| air | pushes its swing: an air hit during the ring's tell knocks the swing out of phase (the ring comes 0.5 s later); no damage |
| ice | on the clapper: frozen 5 s (DESIGN), and any hit on the frozen clapper shatters it (dead); on the shell: frosted, the next ring is muffled (radius x0.5); a hot shell cracks x3 |
| lightning | bronze conducts: it arcs to wizards within 1.5 m of it, and the jolt makes it ring on its own |
| telekinesis | grips the clapper still for 3 s (no ring); squeezing the strap breaks it in two stages; the 480 kg shell cannot be lifted |
| levitation | nothing while it hangs; fallen it is too heavy (over 120 kg) |
| metal | a magnet swings the bronze bell toward the caster (it can be swung into a foe) or holds the iron clapper 3 s; a metal shot rings it |
| psychic | nothing: no mind |
| shadow | nothing: it keeps the beat, it does not see |
| necromancy | nothing |
| life | nothing |
| blood | a scratch (cut x0.3) |
| arcane | unbinds its animation 3 s: no self-ring |
| time | rewinds its swing: the ring's tell restarts from the beginning |
| gravity | a heavier swing: its interval is 2 s longer for 4 s; a strong well under it tears a damaged yoke (30% lost) and drops it |
| space | nothing special |
| alchemy | bronze to lead: a dead tone, no ring for 6 s; to glass: its next ring shatters it |
| size | shrunk: ring radius x0.5; grown: x1.5 |
| illusion | nothing |
| sound | a sound spell meeting the ring's wave cancels both (interference); sound on the bell makes it ring on its own (half); a charged sound Nova cracks it x2 (resonance) |
| nature | vines climb the corbel and bind the yoke 4 s: no swing, a ring at half radius |
| light | nothing |
| animation | nothing: it is already animated (the spell fizzles) |
| beasts | nothing special |
| chaos | acts as the rolled school |
| blades | cuts the clapper's strap in two stages; scratches bronze (x0.3) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props dent it and, at 40 N s or more, ring it; a thrown wizard hitting the shell rings it (half radius).

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | dents and swings it; at 40 N s rings it; aimed at the clapper it is the ice answer |
| burst | too short to reach a bell 2.75 m up unless under it |
| beam | a fire Beam heats it fast (hot in 1 s held); an ice Beam on the clapper freezes it in 0.3 s |
| wall | a Wall does not stop the ring (it is a pressure wave); glass and ice Walls within 4 m crack on each ring |
| nova | under the bell a Nova pushes its swing out of phase |
| rune | it never touches the floor while it hangs; a fallen bell rolls onto runes |
| raise | a raised pillar under the mouth stops a fallen bell's roll; under a hung bell it blocks the slam |
| imbue | an ice imbue on the wand lets one touch of a Bolt freeze the clapper (no charge needed) |

## 6. AI

Hardly an AI at all: a beat, a mouth that turns to the nearest wizard, a slam for whoever stands under it. Hard adds a human-like trick: it may hold a ring up to 0.4 s to catch a stroke that started just before the beat.

| state | enter when | leave when |
| --- | --- | --- |
| hang | no wizard within 10 m | a wizard within 10 m |
| alert | a wizard within 10 m | 0.3 s |
| wind | the beat (every 4 s) | the ring |
| ring | wind done | the wave has reached its radius |
| slam | a wizard within 2.4 m in the swing plane and slam ready | after recovery |
| toll | half its shell left or the clapper frozen once, toll ready | three rings |
| frozen_clapper | ice on the clapper | 5 s, or shattered (dead) |
| fallen | the yoke or the corbel broke | dead |
| dead | the wear rule | - |

- **Target choice:** the ring is on its beat and hits everyone; the mouth turns to the nearest wizard (the wave is weaker behind); the slam takes whoever is under it
- **Spacing:** none (it hangs); on hard it may hold a ring up to 0.4 s when a wizard starts a stroke in the last 0.5 s before the beat (a human would; never more than 0.4 s, never reading the glyph)
- **Cover and breakables:** cover does not stop the ring (it is a pressure wave through the room); glass, ice and crystal props within 4 m crack on every ring
- **In a group:** two bells ring half a beat apart, so the gaps are 2 s; on maps with bell anchors they hang on opposite walls

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 1 | 1 / 1 | 1 / 2 | 2 / 2 |
| interval_s | 4 | 5 | 4 | 3.5 |
| telegraph_s | 0.7 | 0.9 | 0.7 | 0.55 |
| radius_m | 8 | 7 | 8 | 9 |
| toll | False | False | True | True |
| hold_s | 0 | 0 | 0 | 0.4 |

## 7. Where it appears

It needs an anchor (a wall arm), so it appears on maps that have one; in waves and deathmatch its beat becomes the rhythm of the whole fight.

- **Trials:** chapter 8 (the advanced schools): the old bell tower before the Forgotten Lecturer. Lesson (existing line): freeze the clapper, then strike between rings. The room has a breakable corbel, so dropping it is a second answer.
- **Waves:** from wave 7, on maps with bell anchors (a wall arm by a gate): it hangs there for the wave and its beat sets the wave's rhythm
- **Deathmatch:** a 60 s creature on maps with a bell anchor: it rings over the whole fight for 60 s or until silenced
- **Summon:** not summonable.

## 8. Sound and VFX cues

Real bell recordings, stylized: the attack hard and the tail cut short (L1), so the ring is a beat, not a wash. Its creaks and ticks are the cues before the beat.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| ring | a real bell strike (CC0 bell recordings), stylized L1: a hard attack, the tail cut to about 1.2 s, almost dry |
| wind | the yoke's wooden creak on each swing (CC0 wood creak) and a rising metal hum |
| tick | a soft clapper tick on the wall |
| slam | a low bronze whoosh and a deep bonk on contact |
| toll | three rings a second apart, the first preceded by a long creak |
| frozen | a dull iron thunk and ice crackle |
| crack | a broken clang (the bell sound with a buzzing split) |
| fall | a groan, a splintering crack, a huge clang on the floor |
| muffled | a choked clank from the fallen bell |

| VFX cue | what it is |
| --- | --- |
| fuse | the waist runes light one by one through the wind-up like the orb's fuse ring |
| wave | one thick expanding shell of refracting air with a thin bright rim, floor dust kicked as it passes (one shell, never the sound school's three nested arcs) |
| erase | a stroke the wave passes shatters into fading grey flecks |
| dust | dust falling from the yoke on the wind-up |
| hot | a dull red glow on a hot shell, steam on thermal shock |
| crack | a crack line glowing along the wall, then dimming |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_bell_ring (gate)`:
  - a stroke in progress 6 m away is erased when the wave reaches it (0.375 s after the strike)
  - a stroke at 9 m is not
  - a charged orb survives; its aim shakes <= 0.02 rad
  - the ring comes every 4.0 +- 0.05 s
- `test_bell_telegraph (gate)`:
  - swing and rune fuse >= 0.3 s before every ring on every difficulty
  - the great toll's tell is 1.2 s
- `test_bell_clapper (gate)`:
  - ice on the clapper: no ring for 5 s; a hit on the frozen clapper kills it
  - telekinesis on the clapper: no ring for 3 s
  - two cuts on the strap drop the clapper
- `test_bell_slam (gate)`:
  - a wizard under it is knocked down (dv >= 2.5); 1 m sideways out of the plane is untouched
- `test_bell_fall (gate)`:
  - breaking the corbel drops it after a 0.5 s creak; fallen, it rings at 4 m every 3 s and rolls 0.6 m/s
- `test_bell_physics (gate)`:
  - a great charged earth bolt swings it about 24 degrees and delays the ring
  - a hot bell hit by ice cracks x3
  - glass within 4 m cracks on a ring
- `test_bell_determinism (gate)`:
  - the same seed rings on the same ticks

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the wind-up: the rune fuse filling, foe camera at 12 m
- the wave passing a wizard and his stroke breaking into grey flecks
- the swing slam throwing a wizard
- the frozen clapper
- the fall after the corbel breaks
- the cracked bell's last clang

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:392-399): it floats with gravity 0 and no rope, rings every 4 s cancelling drawing within 8 m with no sound cue; ice on the clapper freezes it 5 s, then any hit kills it, or the clapper severed; otherwise immune. Changes: it hangs from a breakable corbel by a hinged yoke (real swing), the ring is a travelling wave with a push, a sound and glass cracking, the slam, the great toll and the fall/roll phase are new, bronze takes damage by the wear rule and cracks by thermal shock, and the mass is raised to 542 kg.

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/living_bell.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
