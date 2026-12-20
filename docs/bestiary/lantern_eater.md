# Lantern Eater (`lantern_eater`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "אוכל פנסים: העיצוב המפורט"). Data: `data/creatures/bestiary/lantern_eater.json` (every number). Trial chapter 5. Disrupts: **sight and the aim phase (the charged orb waiting at the wand tip)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The academy keeps hundreds of lanterns, and every one that goes out leaves a little soot behind. In the oldest towers the soot gathered, and the dark bound it into a hooded shape that hungers for light. The Lantern Eater drinks flames: it puts out the lamps it passes (its seams glow with what it ate), blacks out the room, and in its dark it goes for the brightest thing there is: a charged spell waiting at a wand tip. Light and fire expose it.

## 1. Concept, silhouette, matter, readability, colour

It is the darkest thing in the game (soot L* 5 to 23), so it lives by its accents: two eye slits and the warm light leaking through its seams, one seam per lamp eaten. The cloak's rim colour separates it from night stone by value. Inside its own Snuff the seams halve but the eyes stay full: a player always knows where it is, never what it is about to do until the tell.

- **Silhouette:** a tall hooded cloak floating 1.24 m up with its hem trailing to the floor, one long reaching arm holding a snuffed brass lantern; two eye slits; warm light leaks through the seams of the cloak (the lights it ate)
- **Original:** not a ghost, wraith or reaper: lamp soot that the dark bound together; no face, no hands, no scythe; the lantern is its stomach and trophy
- **Size:** 1.888 x 1.792 x 1.024 m (voxel 0.032 m). From the foe camera at 12 m: 91.8 x 87.1 x 49.8 px (minimum 10 px).
- **Accent:** `eaten_light`, `eyes` cover at least 0.08 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| soot | `#120f1c` | the body, soot-velvet, shaded |
| soot_fold | `#221a33` | folds catching a little light |
| soot_rim | `#3c3152` | cloak edges (separates it from night stone in value) |
| wick_heart | `#3a2a20` | the knot of charred wicks in its chest |
| brass | `#6a5038` | the lantern cage |
| brass_light | `#b08858` | lit brass edges |
| glass | `#5c6878` | the lantern's dark glass |
| eaten_light | `#ffccaa` | light leaking through seams, one seam per lamp eaten (accent) |
| eyes | `#ffddcc` | two eye slits (accent) |

## 2. Body plan and rig

**Inside:** never hollow: soot-velvet all the way through (packed lamp soot, crumbly, a quarter the density of wood) and in the chest the wick heart, a knot of charred wicks that holds every light it ate; a cut opens onto grey crumbling soot that puffs as dust, a deep cut or a light burn shows the heart glowing

Soot-velvet is solid matter: spells hit it, stones lodge in it, and nothing passes through. What makes it hard is that darkness feeds it: in its own dark it takes a third of the damage and regrows. That replaces today's immunity with a rule the player can see: make light, then hit it.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| cowl (root, with the wick heart) | 4 | soot-velvet; wick heart 1.0 kg inside | root | cannot come off (root); the heart dies by the wear rule |
| cloak (cloak, cloak_mid, hem, billow, tail_back) | 5 | soot-velvet | hinge on `cowl`, axis x, limit 0.9 rad, kp 20 / kd 2 | hem strips tear off like cloth (a cut or a blast); they crumble to dust in 2 s |
| shroud (shroud, lip, scarf) | 2 | soot-velvet | hinge on `cowl`, axis x, limit 0.7 rad, kp 20 / kd 2 | tears off in strips |
| reaching arm (with the soot tongue) | 1.5 | soot-velvet | hinge x2 (shoulder, elbow) on `cowl`, axis z, limit 1.4 rad, kp 40 / kd 2.5 | two stages (deep cut, then off): the lantern falls with it |
| snuffed lantern | 3.5 | brass cage, dark glass | pin (swings free) on `reaching arm`, axis free, limit 3.14 rad, kp 0 / kd 0.4 | its ring snaps at 2 strikes; the glass breaks (Breakable) |

- **Total mass:** 16 kg. **Wear rule:** dies when the wick heart has lost 60% of its cells or the whole body 55%. Damage taken depends on light: in its own darkness x0.35 and it regrows soot; in ordinary light x0.7 with no regrowth; exposed x1.5.
- **Poise (pushes on it):** 16 kg floating: dv = 2 J / 16, so a medium bolt (31 N s, dv 3.9) knocks it tumbling to the floor and a small one (12.6 N s, dv 1.6) staggers it back; exposed, its poise is halved (every push counts double)

| how it died | what it leaves |
| --- | --- |
| light (exposed and struck) | the wick heart bursts: the eaten lights fly out as small flames and relight their lamps; the soot falls as a dark curtain of dust |
| fire | soot smoulders to ash and falls; the lantern drops clanking, its door opens and a spark escapes |
| cut | the cloak halves fall as soot and crumble to dust in 2 s; the lantern stays |
| frozen and shattered | black ice-soot shards that sublime to dust |
| always | the brass lantern (a breakable prop), soot stains 20 s |
| in the trials | the lantern flies to the book |

## 3. Animation set

The cloak is a set of slow springs (kp 20) so it trails, overshoots and billows; the lantern hangs on a free pin and swings as a real pendulum (it is also the swing attack's weapon). Knocked out of the air it falls as a heap of cloth and rises like smoke.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| drift | 2 | 2.4 | hovers 1.24 m up (gravity 0), accel 3 m/s2 (cloth inertia), the hem drags on the floor and streams back when it moves fast |
| dark_glide | 3.5 | 1.2 | inside darkness (its Snuff or an unlit corner) it folds narrow and slides fast |
| lamp_feed | 0 | 1.2 | it stops over a lamp; the flame stretches up into the cowl and goes out |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 1.2 / 2.4 | 0.3 | keyed + cloth springs | variants: billow (the cloak breathes in and out), lantern swing (it lets the lantern turn on its pin and watches it), listen (the cowl tilts toward the nearest light) |
| locomotion | 0 / 0.6 / 1.2 | 0.2 | procedural cloth follow-through | drift: the hem trails; dark glide: folded narrow, hem streaming straight back |
| turn | 0 / 0.3 | 0.15 | procedural | the cowl turns first, the cloak follows 0.2 s late with overshoot; up to 2 rad/s |
| alert | 0 / 0.2 / 0.4 | 0.1 | keyed | the cowl snaps toward a new light, the eyes widen, the lantern stops swinging |
| attack_anticipation | 0 / 0.3 / 0.55 / 0.8 | 0.08 | keyed | Snuff: cloak spread to 2.6 m; gulp: arm rears back, lantern door opens; smother: hem lifts into a canopy; swing: lantern wound back |
| attack_active | 0 / 0.15 / 0.2 | 0 | keyed + physics (the lantern is a pendulum) | the tongue snap, the cloak drop, the lantern arc |
| attack_recovery | 0 / 0.4 | 0.1 | keyed | folds back to drift, the lantern door clicks shut |
| exposed | 0 / 0.15 / 4 | 0 | keyed + physics | a recoil: drops 0.5 m, the cloak billows open, the wick heart glows through, it shudders and drifts to the nearest dark at 1 m/s for 4 s |
| hurt_flinch | 0 / 0.1 / 0.3 | 0 | physics + cloth | the struck side caves in and puffs soot; the impulse turns it; the cloak flaps the other way |
| stagger | 0 / 0.3 / 0.7 | 0 | physics | pushed back 0.5-1.5 m in the air, the hem whips, it rights its height in 0.7 s |
| knockdown_getup | 0 / 0.5 / 1.2 | 0 | physics + righting torque | knocked out of the air it tumbles to the floor as a heap of cloth (X/Z lock off), then rises like smoke over 0.7 s |
| death | 0 / 0.3 / 1 / 2 | 0 | physics + keyed by cause | light: the heart flares, the lights burst out and fly home, the soot falls as a curtain; fire: it smoulders from the hem up and crumbles; cut: the halves fall and crumble; frozen: it drops like a stiff sheet and shatters |

## 4. Attacks

Four moves around one idea: it makes the dark (Snuff), then takes light from wizards (Gulp), suffocates them (Smother) or clubs them with its lantern. The Snuff's tell is the best in the bestiary: every flame in the room leans toward it.

### A1. Snuff (blackout)

- **Telegraph:** 0.8 s. the cloak spreads wide, the eyes narrow to slits, and every flame within the radius leans and stretches toward it while it inhales: the room itself points at it
- **Range / area:** 0 / 7 m; a sphere of 7 m round it: every map light inside drops to 10%
- **Timing:** active 3.2 s, recovery 0.5 s, cooldown 8 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none
- **Effect:** darkness; glyphs, charged orbs, runes, its eyes and every wand tip stay visible (emissive), so a duel's reads survive; the dark is its hunting ground (A2, A3 and its regrowth)
- **Counter / dodge:** leave the 7 m sphere during the 0.8 s lean; any light spell inside ends it at once and exposes it 4 s; fire lights 3 m round its flames
- **Draw-then-aim:** in the dark the brightest things are glyphs and orbs, and it goes for them: draw and fire fast

### A2. Orb gulp (snatches the charged spell)

- **Telegraph:** 0.5 s. the reaching arm rears back, the cowl tilts, the lantern's little door swings open with a click
- **Range / area:** 0 / 2.4 m; the wand tip of a wizard holding a charged orb or drawing a glyph
- **Timing:** active 0.15 s, recovery 0.4 s, cooldown 3.7 s.
- **Hit:** `HitEvent` kind `push`, 1.5 kg at 5 m/s, toward the eater (a pull); can_sever false.
- **Push:** 7.5 N s -> dv 0.25 m/s: **rock**.
- **Voxels:** 1-2 surface voxels on the wand hand (soot cold), sleeve first
- **Effect:** the orb is snuffed into the lantern (the spell is lost; its mana was paid at release); a glyph being drawn is cut off (no mana was paid yet); a light or fire orb poisons it: exposed 4 s and burned from inside by the orb's own hit
- **Counter / dodge:** click to fire before the 0.5 s ends (the orb leaves and may hit it), step back past 2.4 m, the Ward (the tongue slaps the pane: Ward cost 10), or feed it a light or fire orb on purpose
- **Draw-then-aim:** this is the attack on draw-then-aim: holding a charge near it is the mistake it punishes; it reacts to the orb's existence, never to what the glyph was

### A3. Smother (cloak wrap)

- **Telegraph:** 0.6 s. behind or beside the target the hem lifts and spreads into a canopy over his head, the eyes flare, a cold hiss
- **Range / area:** 0 / 1.3 m; head and shoulders of one wizard
- **Timing:** active 1.5 s, recovery 0.6 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `push`, 16 kg at 1.5 m/s, a soft wrap that pulls toward it; can_sever false.
- **Push:** 24 N s -> dv 0.81 m/s: **rock**.
- **Voxels:** cold chap: 3 surface voxels per 0.5 s on exposed skin (face, hands), the hat and hood first
- **Effect:** the victim is blind but for emissive things, loses 15 focus/s and is dragged a little; the eater is wrapped round him and takes every hit meant for his head
- **Counter / dodge:** step 1.5 m out during the canopy; any fire or light (from anyone) burns it off; any rock-tier push on it from inside (a Burst, a Nova) throws it off; the Ward toward it
- **Draw-then-aim:** a charged orb in a smothered wizard's wand is gulped at the end of the wrap if still there

### A4. Lantern swing

- **Telegraph:** 0.55 s. the arm winds the lantern back on its chain; the chain clinks and the glass glints
- **Range / area:** 0 / 2 m; a horizontal arc in front, 2.0 m
- **Timing:** active 0.2 s, recovery 0.5 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `blunt`, 3.5 kg at 9 m/s; can_sever false.
- **Push:** 31.5 N s -> dv 1.06 m/s: **stagger**.
- **Voxels:** a blunt crater about 0.05 m where it lands; on the head, DESIGN's head-hit penalty (blurred line, a less forgiving recognizer for 15 s)
- **Effect:** a stagger; the lantern's glass can crack on a hard hit (its own Breakable)
- **Counter / dodge:** back off past 2 m; the Ward (cost 18); a stagger-tier hit on it during the wind-up cancels the swing
- **Draw-then-aim:** it swings at whoever is close, orb or not

## 5. Mechanic and the 28 schools

**It disrupts sight and the aim phase.** In its dark the player still sees glyphs, orbs, runes and its eyes (Guy's read rule holds), but the room is gone, and holding a charged orb near it gets the orb eaten. **How the player beats it:** fire charges at once (click right after the release), keep out of 2.4 m with a charge, carry light (a fire spell lights 3 m, a light spell exposes it 4 s), feed it a fire or light orb on purpose, and hit it while exposed (x1.5 damage, double push).

| school | what happens to it |
| --- | --- |
| fire | fire is light: exposed 2 s and soot burns x1.5 (smoulders 2 s, crumbles to ash); a fire orb it gulps exposes it 4 s and burns it from inside |
| water | wet soot clumps: it sinks 0.4 m, moves x0.6 and cannot Snuff for 6 s (wet wicks) |
| earth | the stone bursts soot in a cloud (crater 0.32) and lodges in it; 1.5 kg of lodged stone drags it to the floor |
| air | blows soot off (crater x1.6: soot is loose), pushed x2.5; an air Wall blocks it; a gust throws the smother off |
| ice | frost stiffens it 3 s: it cannot float, drops and clatters; a blunt hit then shatters it |
| lightning | the flash is light: exposed 1.5 s; burns pit it |
| telekinesis | grips the cloak 3 s (squeezing crumbles 4 cells/s); a grip on the lantern (pull over 30 N) tears it from the arm: no more gulps, and it goes frantic (x1.3 speed) |
| levitation | lifted out of reach 4 s, flailing |
| metal | a magnet pulls the brass lantern and the arm toward the caster (as the telekinesis rip); a metal shot is blunt |
| psychic | confused 4 s: it wanders, its Snuff on cooldown |
| shadow | feeds it: shadow heals its soot and a shadow spell inside its Snuff doubles the dark's length (do not use shadow) |
| necromancy | nothing on soot (never alive); its dead wick heart raised becomes a small wick-wisp that follows the raiser as a light |
| life | nothing to heal or grow; a chip |
| blood | a cut through soot strips; no special |
| arcane | ends the Snuff at once (pure magic) without exposing it; no regrowth for 3 s |
| time | rewinds 2 s: a gulped orb pops back to the wand it came from |
| gravity | pulled down: it lands and cannot float for 3 s |
| space | a portal moves it like any body |
| alchemy | soot to stone: a heavy statue for 5 s that takes x2 from blows; to glass: black glass that shatters |
| size | shrunk: its Snuff is 3 m; grown x2: a 14 m blackout |
| illusion | an illusory light lures it 3 s (it eats light, so a false light is bait) |
| sound | shakes soot loose (crater x1.3) and stuns 1 s; sound reveals nothing |
| nature | vines bind it 3 s; soot crumbles where they hold |
| light | the answer: exposed 4 s and the Snuff ends; a light Beam held on it burns x2 and pins it in the beam |
| animation | animating its snuffed lantern turns the lantern against it: the lantern pulls away and spills the eaten light (exposed 4 s) |
| beasts | summoned creatures fight it by their AI; glyph moths flock to its seams |
| chaos | acts as the rolled school |
| blades | cuts soot cleanly (crater as a cut plane), strips the hem, and severs the reaching arm in two stages |

Plain matter (debris, thrown props, falls, a thrown wizard): debris bursts soot where it hits and lodges; a thrown lit object (a candle, a torch, a burning prop) is light: exposed 2 s.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | a fire or light Bolt exposes it where it hits; a charged Bolt waiting near it is what it gulps |
| burst | fire or light Bursts expose it and burn its hem; a Burst from inside the smother throws it off |
| beam | a light Beam pins and burns it x2; a fire Beam keeps it exposed while held |
| wall | a fire Wall is a light it will not cross (it eats it slowly: 1.2 s per metre) |
| nova | a fire or light Nova clears the smother and exposes it |
| rune | a light or fire Rune is a trap: it is drawn to it and triggers it |
| raise | nothing special |
| imbue | a fire imbue on the wand makes every orb you hold poison to it |

## 6. AI

It hunts by light: the target is the brightest wizard. It plans through dark cells, eats lamps to make dark corridors, Snuffs when it is close, and inside the dark it flanks for the smother or goes for the orb.

| state | enter when | leave when |
| --- | --- | --- |
| lurk | spawned, or no target | a wizard within 14 m |
| feed | a map light within 5 m and feed off cooldown | the lamp is out (1.2 s) |
| stalk | a target; keeps 3-6 m in the darkest cells | Snuff ready, or a gulp/smother/swing opening |
| snuff | target within 7 m, Snuff ready, an eaten light | the dark ends |
| hunt | inside its own dark | the dark ends or it is exposed |
| gulp | an orb or a drawing within 2.4 m | after recovery |
| smother | target's back or side within 1.3 m in the dark | 1.5 s, or burned or thrown off |
| swing | a wizard within 2 m in front | after recovery |
| exposed | any light or fire touch | 4 s |
| dead | the wear rule | - |

- **Target choice:** the brightest wizard: +1.0 holding a charged orb, +0.6 drawing, +0.3 cast fire or light in the last 5 s, - distance / 10; ties by id
- **Spacing:** stalks at 3-6 m staying in dark cells; closes to 1.3-2.4 m only in the dark
- **Cover and breakables:** path cost x2.5 in light (above light 0.5), so it goes round lit pools and hides behind cover in shadow; it eats the lamps along its way, making dark corridors, and knocks hanging lanterns down (they break)
- **In a group:** two eaters share one Snuff token: one makes the dark while the other hunts inside it; they never Snuff together

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 1 | 1 / 1 | 1 / 2 | 2 / 2 |
| snuff_s | 3.2 | 2.5 | 3.2 | 4 |
| gulp_telegraph_s | 0.6 | 0.6 | 0.5 | 0.45 |
| smother | False | False | True | True |
| damage_k | 1 | 0.8 | 1 | 1.25 |
| regrow_cells_per_s | 3 | 2 | 3 | 4 |

## 7. Where it appears

Chapter 5's second creature. The trials room is a gallery of lamps, so the player watches it eat the light room by room and learns that fire is light.

- **Trials:** chapter 5, after the leeches: the lantern gallery of the lab tower, two dozen lamps; it eats them as it comes. Lesson (existing line): light reveals the outline, strike while it is stunned. Fire is the chapter's light (the light school is chapter 8).
- **Waves:** from wave 4, one per wave (two on hard); it eats the gate lamps first
- **Deathmatch:** a 60 s creature: it drifts in from the darkest edge and blacks out one part of the map; it hunts the wizard holding a charge
- **Summon:** not summonable.

## 8. Sound and VFX cues

Cloth, breath of air and fire: the sound of a lamp going out. The shriek when exposed is bowed metal, never a voice.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| idle | a slow airy breath through heavy cloth (filtered noise, CC0 cloth recordings) |
| feed | a flame being drawn off a wick: a soft suck and a sputter (CC0 candle recordings, reversed blow) |
| snuff_tell | a long rising inhale (reversed wind) under the leaning flames |
| snuff | a muffled thoomp and the sputter of every lamp in the radius |
| gulp | a tongue-whip snap, the lantern door's clink and a muffled swallow |
| smother | a cold hiss close to the ear |
| swing | chain clink, a brass whoosh, a dull clang on a hit |
| exposed | a glassy shriek (bowed metal, synthesized; not a voice) |
| death | an ember crackle burst, then the lamps relighting one by one (soft pff) |

| VFX cue | what it is |
| --- | --- |
| lean | every flame within 7 m leans and stretches toward it in the Snuff's tell |
| seams | warm light leaking through the cloak's seams, one per lamp eaten |
| darkness | map lights at 10%, a cool moon fill stays so floors read; emissive things keep full brightness |
| tongue | a soot ribbon from the arm to the wand tip; the orb drawn into the lantern |
| exposed | the heart glowing through the open cloak, soot ash falling |
| relight | small flames flying home to their lamps when it dies |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_eater_snuff (gate)`:
  - lights within 7 m drop to 0.1 for 3.2 s after a 0.8 s tell
  - a glyph, an orb and a waiting rune keep full emission inside the dark
  - a light spell inside ends the dark and exposes it 4 s
- `test_eater_gulp (gate)`:
  - an orb held within 2.4 m is gulped after >= 0.3 s; clicking within the tell fires it first
  - a gulped fire orb exposes it and burns it from inside
  - the Ward stops the tongue at cost 10
- `test_eater_damage (gate)`:
  - damage x0.35 in its dark with 3 cells/s regrowth; x0.7 lit; x1.5 exposed
  - it dies by plain damage in lit air (no immunity)
  - a medium bolt knocks it out of the air (dv >= 2.5)
- `test_eater_lights (gate)`:
  - it eats a lamp within 5 m in 1.2 s; a dead eater relights every lamp it ate
- `test_eater_smother (gate)`:
  - the wrap blinds 80% and drains 15 focus/s; a fire hit from a second wizard ends it
- `test_eater_determinism (gate)`:
  - same seed, same path through lit and dark cells

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the Snuff tell: flames leaning toward it, foe camera at 12 m
- inside its dark: only eyes, seams, a glyph and an orb visible
- the gulp: the tongue taking an orb into the lantern
- exposed: the heart glowing through the open cloak
- the death: lights flying home to their lamps
- lit by day-light courtyard: separation from the stone by value

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:400-403, 490-500): orbit drift, a 3.2 s blackout plus a shadow bolt at power 0.75; light exposes it 4 s and any hit kills it then; otherwise immune. Changes: the shadow bolt goes (it is not a wizard), replaced by the gulp, the smother and the lantern swing (body hits); immunity becomes the light rule (x0.35 / x0.7 / x1.5) so waves can wear it down; map lamps are eaten and relit; the Snuff gets the leaning-flame tell.

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/lantern_eater.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
