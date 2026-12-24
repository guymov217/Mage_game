# Ink Whale (chapter 5 boss)

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he leads it. It hunts him under the floor; struck against a lid he sealed, it is thrown up helpless, and only then does the last blow count. Where the two differ, living_bosses.md holds.

Detailed, buildable design. Data: `data/creatures/bestiary/ink_whale.json`. DESIGN.md: boss table row "לווייתן הדיו" ("an ink creature that swims inside the walls and the floor; it rises from ink blots; seal blots with ice or fire until one opening is left, and wait for it there") and the Hebrew summary "לווייתן הדיו: התכנון המפורט". Disrupts: **timing and the aim phase** (draw early, hold, release at the breach).

**Shared terms (the same in the four boss designs of this group; they extend the chapter 1-4 terms).**

- **Knockback.** Every hit on a boss goes through the KnockbackModel (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast
  7.0, school push factor, blast falloff) with the boss's own mass; its `knock.tier_dv` = [stagger, knockdown, fly] picks the
  tier. A boss is big, so most hits only **rock** a part (a hinge flinch scaled by the part's share of the push); a stagger
  **interrupts the telegraph in progress** (the attack is lost, its cooldown restarts at half), at most once per 3 s (the
  poise rule below: four wizards cannot lock a boss). Each boss has its own **knockdown** (a reel,
  a dispersal, a fall, a beaching): its body really gives way under physics (the root's angular X/Z lock is released), never a
  canned flinch.
- **Push tiers of attacks** are recomputed from the momentum `J` through the same model on a 59.3 kg wizard (point: dv = 2.0 J /
  59.3; blast: dv = 7.0 J / 59.3 at the centre, falling off to the radius): rock < 1.0 m/s, stagger < 2.5, knockdown < 5.0,
  fly above. `as_spell` = the boss casts a real spell through the game's spell executor, which pushes by its own momentum.
- **Damage to a wizard** is never a bare number: every blow is a physical contact or a solid or liquid missile with a kind (cut,
  stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss at the point of
  impact, cloth damage, wounds and push. Numbers are at `normal` (x `damage_k` by tier).
- **Poses** are hinge targets (rad) for the rig's PD motors, blended by the state machine (cross-fade 0.12 s for bosses unless
  given); procedural secondary motion is added on top. Times are seconds at 120 Hz physics; previews at 30 fps.
- **Reading the player.** A boss sees what a human foe sees: that a wizard is drawing (the light line is in the world) at
  once; a glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the wand
  tip (its colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It never reads
  the grammar's result, mana or input.
- **Puzzle and wear.** The puzzle (Guy's decision, DESIGN "בוסים") is the main way to win and is never skipped. Puzzle parts
  are guarded as on beasts/chapter1 (a wrong answer chips 30% of the blow, never below 75% of the part). In players vs bots a
  boss also has a **wear** path so four wizards who cannot solve it still progress, slower, and it is never immune.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Hard adds a phase or a move; it never removes a telegraph.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour (data/schools.json),
  from blades #fff096 and from the Ward #f3ead2; only `magic_palette` entries use a school's colour, and only to mean that school.
- **Deterministic.** Every choice (target, pool, page, seed spot) is drawn from the director's seeded RNG (room seed, boss
  serial, beat), so replays, the kill camera and the network see the same fight.


**Shared rules added in round 2 (answers to the critique of 0ffb091; the same in all four designs; proposed for every boss
in `docs/bestiary/boss_rules.md`).**

- **Rig units.** Every joint is given in `creature_rig.gd`'s own units: `kp` is a velocity gain in 1/s (the motor's target speed is
  `kp x error - kd x rate`, clamped to `max_speed` rad/s) and the motor's impulse is capped by `accel` rad/s^2 x the link's inertia
  (data/creatures/joints.json `tuning`: global kp 42, kd 0.18, max_speed 36, accel 2800). A boss overrides them per joint (a
  build delta: joints.json gains per-joint `kp`, `kd`, `max_speed`, `accel`). Parts of 100 kg or more are capped at 3 rad/s
  and 40 rad/s^2 so they read heavy; every attack's anticipation turns slower than its strike (section 2, rig table).
- **Contact rule (boss to wizard).** A boss body that strikes a wizard is a blunt (or cut / stab) `HitEvent` through
  `Knockback.on_hit` like any blow. Its momentum is the shared effective-mass rule `J = (1 + e) mu v`, `mu = M x 59.3 / (M + 59.3)`,
  `M` the effective mass of the striking part at the contact point (`I / r^2` for a swinging part), `v` its speed there, `e` the
  restitution. A soft or yielding body (ink, paper, vapour) is **capped**: the file gives the cap and why (`effective_rule:
  capped`). A body that lands on a wizard (a slam, a flop, a breach) has two separate numbers: the **crush** `J` on the wizard
  directly under it (the contact) and the **blast** `J` of the shock round it. The knockback model's own caps (dv soft above 6 m/s,
  never above 8) apply on top, and the wizard is never interpenetrated: the solver pushes him out of the body.
- **Aim lock.** Every aimed attack says how it aims: `tracked` (the aim follows the target until `lock_s` before the release,
  then is frozen: the counter "sidestep" works after it), `committed` (the spot or line is fixed when the windup starts: the whole
  telegraph is the lock), `self_area` (round the boss's own body: no aim) or `none`. A lock is a fixed time, never scaled by tier,
  at least 0.3 s, and never longer than the hard tier's telegraph.
- **Holds.** While a wizard is held by the boss (rooted, snared, dragged), no windup of any attack that can reach him starts; the
  hold ends on its own timer or at the first windup that would reach him (he is released at that windup's first frame), and a
  further `hold_rule.grace_s` (0.6 s) passes before such a windup may start.
- **Enrage never shortens a telegraph.** Enrage changes cooldowns, counts and the attack set (`enrage_k.telegraph_k` = 1.0); a
  second cast is a visible echo of at least 0.3 s.
- **Poise.** Every hit pushes the boss through the knockback model with its real mass and levers (section 3, the poise lines).
  A stagger-tier hit interrupts the telegraph in progress **at most once per `interrupt_cooldown_s` (3 s)**; inside that time a
  stagger-tier hit still pushes, flinches, takes voxels and draws a cry but does not cancel the attack. A knockdown is at most once
  per `knockdown_cooldown_s`. Four wizards cannot lock a boss; one wizard can still break a single telegraph.
- **Creatures react to every spell (CLAUDE.md, 20 Dec).** Every spell that touches the boss goes through the wizard's own path
  (SpellHits / HitQueue / Knockback / HitChips / solid matter) and gets a visible answer at once: the push, voxels lost at the point
  in the element's way, solid matter lodged, a flinch of the struck part away from the hit, the boss's own cry, and the school's
  status on its own matter (section 3, reactions). A guarded part still reacts in full; only the puzzle progress is guarded.
- **Telegraph signatures.** Each floor tell has its own shape, matter, motion and sound, distinct from every other attack of the
  same boss and from the escorts in the same room (the root lurker's dust ridge with root hairs, the ink drops' blots).
- **Rich effects (CLAUDE.md "runes and spells look rich").** No telegraph ships as one flat shape, ring or blob: every cue is
  written as anticipation -> release -> impact -> dissipation with at least three layers of matter (section 8), gets an entry in
  `docs/style/spell_vfx_bible.md` (boss telegraphs) and is judged by the independent effect critics before it ships.
- **Boss camera.** While a boss is the duel target the Magister camera's default pitch becomes the boss's `camera.pitch_deg` (the
  mouse still rules): every telegraph anchor at the AI's spacing is inside the frame with a 3 degree margin, and the wizard's hips
  stay in frame. A tell at the target's own feet always has a part at least 1 m high or starts at least 2 m in front of him.
- **Pacing.** Every tier has a target fight length; a seeded bot simulation (`test_<id>_pacing`, 20 seeds) keeps the median
  inside it.


## 1. Concept, silhouette and readability

The founding ink of the academy seeped into the cisterns under the scriptorium; the margin drawing of a whale on the bestiary's first page gave it a shape. It swims in a sheet of ink under the floor and behind the walls' faces and rises through ink blots. It is the ink drops' great ancestor: their golden line is its script. Not a sea monster of legend: brush-stroke fins, gilt script, a paper-white eye.

- **Size:** 7.0 m long (340 px at 12 m); the model with splash and pool is 8.7 x 8.6 x 5.7 m.
- **Readability:** a blue-black ink body against the night floor would vanish, so its accent is bright: the gilt script on its flanks (it flows toward the blowhole before a spout), the pale eye and the white splash crowns. Under the floor its **wake** is the read: glossy ink welling between the tiles with gilt glints and the dorsal's tip cutting it (no tile lifts).
- **Colour rules:** the first model's bright blue read as the water school; it is now the ink drops' blue-black with gilt.

| role | colour | kind |
| --- | --- | --- |
| ink_black | `#0e1224` | body |
| ink | `#141936` | body |
| ink_sheen | `#2c3a78` | body |
| belly | `#3a4468` | body |
| spray | `#4a5890` | body |
| script | `#ead9a0` | body |
| script_glow | `#bcac78` | body |
| eye | `#ffcf9a` | body |
| eye_dark | `#070914` | body |
| pool | `#0a0d1c` | body |
| dried | `#2a2622` | body |
| frozen | `#33476e` | body |
| seal_marks | a sealed pool shows the school that sealed it: frost-white ice lid (ice), a cracked crust with ember glow (fire), a stone plug (earth): the colours mean those schools | magic (reserved meaning) |
| spout | its spout is a real water spell carrying ink: water's colour shows at the jet's core | magic (reserved meaning) |

## 2. Body plan and rig

1600 kg: a hinged chain of ink segments (head, three body segments, flukes) with two fins and a dorsal, and the First Letter (its gilt heart, the core) inside the chest. It moves by a lift and swim drive with colliders always on: it never teleports and never hides by switching its body off. Under the floor it swims in an ink volume on its own collision layer (section 2, ink volume) with only its dorsal tip in the world. Ink cannot be severed through (it closes over) but fins and flukes come off as great ink drops that crawl.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **head** | 420 | the root body, driven by the swim drive (4 m/s, 3 m/s^2) in the ink volume and the lift drive (6 m/s) out of a pool; gravity on out of the ink | ink to the core, thickening to a dark gel at the centre; the eye a 3x3x3 paper-white resin bead with a dark pupil | never severed; the eye goes dark at 60% of its cells (its aim error +10 degrees); a cut through ink closes over in 0.5 s leaving a gilt seam |
| **body_1** | 380 | hinge (pitch +-0.5, yaw +-0.3) to the head; rig: body_1 | ink to the core, gilt script at 1 voxel depth | not severed (ink closes); dents and splashes |
| **body_2** | 320 | hinge (pitch +-0.6, yaw +-0.35) to body_1; rig: body_2 | as body_1 | as body_1 |
| **body_3** | 220 | hinge (pitch +-0.7, yaw +-0.4) to body_2; rig: body_3 | as body_1 | as body_1 |
| **flukes** | 120 | hinge (pitch +-0.9) to body_3; rig: flukes (the tail slap) | ink with a stiff brush-stroke edge | two stages (blades or a great earth or ice bolt in the tail slap's recover): it falls as a great ink drop that crawls (the ch1 creature, counted in the cap); no tail slap after |
| **fin_near** | 40 | hinge (roll +-0.8) to body_1; rig: fin | brush-stroke ink | one stage by blades, two by others: it falls as an ink drop that crawls away |
| **fin_far** | 40 | hinge (roll +-0.8) to body_1; rig: fin | brush-stroke ink | as fin_near |
| **dorsal** | 30 | fixed to body_2; its tip is the whale's one world-facing collider while it swims (section 2, ink volume) | brush-stroke ink | cut in one stage by blades: then the wake shows no fin, only the welling ink |
| **first_letter** | 30 | fixed inside body_1 (its heart) | a gilt letter of solid gold-ink resin, the first letter ever written at the academy | never; it is the core it drops |

**Never hollow:** never hollow: ink to the core in every segment, thickening to a dark gel at the centre, gilt script a voxel under the skin, the First Letter (gilt resin) in the chest; a hit opens onto glossy ink that wells and closes over

**Wounds:** hits dent the ink (squash) and splash the lost voxels as ink stains and droplets (the ink drops' rule: liquid, never chunks); frozen ink chips as dark ice; dried ink flakes

**Remains:** it collapses into a wave of ink that spreads over the floor and drains into the last pool, leaving stains; the First Letter floats on the pool (the core); trial: the letter flies to the book

**Rig (creature_rig.gd units).** round 1 gave torque-style gains (body_1 kp 6000 / kd 500: critique 3). In the rig's units the 380 kg neck turns at most 2 rad/s and the chain gets quicker toward the tail, so the head leads slowly and the flukes whip; the head itself is the root body on its drives.

| joint | part | axis | kp 1/s | kd | max_speed rad/s | accel rad/s^2 | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **body_1** | body_1 | pitch/yaw | 10 | 0.3 | 2 | 10 | 380 kg |
| **body_2** | body_2 | pitch/yaw | 12 | 0.25 | 2.4 | 14 | 320 kg |
| **body_3** | body_3 | pitch/yaw | 14 | 0.2 | 2.8 | 18 | 220 kg |
| **flukes** | flukes | pitch | 18 | 0.2 | 2.5 | 20 | 120 kg: the tail slap |
| **fin** | fin_near | roll | 20 | 0.15 | 4 | 40 | 40 kg each |

Anticipation and strike speeds (the cock is always slower than the blow; `test_anticipation_speeds` measures them):

| attack | joint | cock rad | cock mean rad/s | strike rad | strike mean rad/s |
| --- | --- | --- | --- | --- | --- |
| **tail_slap** | flukes | 0.9 | 1.3 | 1.8 | 2.3 |

## 3. Animation set

Keyed poses on the segment hinges with procedural secondary motion: the InkSurface squash and ripple of the ink drops on every segment, fins sculling, the gilt script flowing. Under the floor the animation is the world's: the wake through the tiles. Its knockdown is a **beaching** (only while it is up), its getup the flop back into the pool.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 2 / 5 | it is under the floor: only the ink veins between the tiles pulse dark-blue above it; the open pools' surfaces breathe (a slow 0.3 Hz swell) and bubble now and then | 0 s level | variation: 1 in 3 idles a fluke tip breaks the surface of a pool and slips back; 1 in 4 a long low call rises from under the floor |
| **swim** | while swimming | the swim drive in the ink volume at 4 m/s (3 m/s^2): the wake - glossy ink wells up between the tiles along its path with gilt glints, and the dorsal's tip cuts the film, 0.25 m tall; no tile lifts | 0 s level | a liquid slosh and a fin's hiss; the wake curves as it turns; swim time = path / 4 m/s (adjacent pools 3.4 m apart: 0.85 s; the boss_ai 1.0 s is the least gap between a dive and the next surfacing) |
| **turn** | 0.5 | submerged: the wake curves (yaw 3 rad/s); surfaced: the body yaws on its hinges, the head leading | 0 s level; 0.5 s level | the fins scull |
| **intro** | 3.4 | keyed: every ink vein in the floor pulses at once, the first pool boils, a fluke rises and slaps the surface, then the head rises in a spyhop and looks at the wizard | 0 s level; 1.2 s tail_cock; 1.8 s tail_end; 2.6 s spyhop; 3.4 s dive | the camera holds the pool; ink rain from the slap |
| **alert** | 0.4 | the eye turns to a wizard who draws (surfaced) or the wake bends toward him (submerged) | 0 s level; 0.4 s level | a short gurgle |
| **surface** | 0.84 | the pool domes and bubbles, ink rings run outward, then the head rises (lift drive) to spyhop | 0 s dive; 0.84 s spyhop | the gilt script lights from the tail toward the head as it rises |
| **spout_windup** | 0.95 | keyed spout_flex: the head rises 0.8 m higher, the blowhole flexes, the gilt script flows toward the blowhole | 0 s spyhop; 0.95 s spout_flex | a gurgle rising in pitch by itself (a real recording's rise, not tuned) |
| **spout** | 0.15 | a real water Bolt carrying ink through the spell executor from the blowhole | 0 s spout_flex; 0.15 s spyhop | the head kicks back; ink drips |
| **breach_windup** | 1 | the pool under or beside the target domes, bubbles and throws out expanding ink rings | 0 s dive; 1 s dive | the floor around the pool shivers |
| **breach** | 0.6 | physics: the lift drive throws it up out of the pool at 6 m/s, breach_arc; its head collider and a blast hit what is over the pool | 0 s dive; 0.6 s breach_arc | a crown of splash; it falls back (dive) under gravity; a rooted wizard at that pool was released when the dome began |
| **flop_windup** | 0.6 | the last pool domes and it leans back in it (body_3 and flukes coil) | 0 s dive; 0.6 s breach_arc | the fins spread wide |
| **flop** | 0.4 | physics: it falls forward onto the floor; its whole body is the collider | 0 s flop_reach; 0.4 s beached | the floor cracks under it; a wave of ink spreads |
| **slide_back** | 2 | it lies on the floor, then slides back into the pool by its flukes' push | 0 s beached; 2 s dive | the big exposure window: it squirms, ink smearing the floor |
| **tail_windup** | 0.7 | keyed tail_cock: body_3 and the flukes come out of a wall pool (flukes only) and cock back, ink dripping | 0 s level; 0.7 s tail_cock | drips spatter the floor under the flukes |
| **tail_slap** | 0.8 | physics: the flukes' target jumps to tail_end; they sweep across | 0 s tail_cock; 0.8 s tail_end | a wet crack; ink spray |
| **rain_windup** | 0.6 | the blowhole puffs a tall column that arcs over; the floor where it will fall darkens with a speckle | 0 s spyhop; 0.6 s spout_flex | a hiss of spray |
| **undertow_windup** | 0.6 | the pool's surface spins into a whirlpool | 0 s level; 0.6 s level | a draining gurgle |
| **dive** | 0.84 | head down, the body follows, the flukes last out | 0 s spyhop; 0.84 s dive | a splash ring; ink drips back into the pool |
| **recover** | 0.6 | back to spyhop or dive | 0 s any; 0.6 s level | fins settle |
| **hurt** | 0.15 / 0.4 | physics impulse at the point through the knockback model (dv by the poise lines) + squash: the ink dents at the hit and ripples spread over the body (InkSurface, as the ink drops); the head jerks away from the hit |  | by strength: a dent and a splash (rock), the head knocked back and the body rippling (stagger), a hole that wells closed (bigger); by direction: ink sprays out away from the hit and stains the floor |
| **stagger** | 0.5 | physics: the body wobbles like jelly (3 Hz decaying) on its hinges; it sinks 0.3 m |  | the spout or breach in its telegraph is lost |
| **knockdown** | 2.5 | physics: beached - a knockdown-tier push while it is up topples it out of the pool onto the floor on its side (gravity on, angular lock released) | 0 s beached | it flops and slaps the floor; the biggest window |
| **getup** | 1.2 | it flops back toward the pool and slides in | 0 s beached; 1.2 s dive | ink smears along its path |
| **ram_lid** | 1.2 | special: it rams a sealed ice lid from below - the lid bulges and a crack spreads each ram (three rams break it) | 0 s dive; 0.6 s spyhop; 1.2 s dive | a muffled thud under the ice, a crack line, ink seeping into the crack |
| **plug_blast** | 1 | special: it blows an earth plug out of a pool - the plug rises 0.3 m shaking, then shoots up and arcs toward a wizard | 0 s dive; 1 s spyhop | grinding stone; the plug is a real stone body |
| **phase_change** | 2 | keyed: cornered (one pool left) - it rises fully out of the last pool, every ink vein in the floor flares at once and it gives a long low call | 0 s dive; 1 s spyhop; 2 s dive | the gilt script burns bright, then it dives |
| **harpooned** | 1 | a solving hit while it is up: it convulses, ink spurts from the hit, it dives at once and the next breach is 1 s later | 0 s spyhop; 1 s dive | a rippling shudder down the body |
| **death** | 3 | physics: hinges go limp out of the ink; by cause |  | by cause: harpooned (it stiffens mid-breach, loses its sheen and collapses into a wave of ink that drains into the pool, the First Letter floating), frozen (it stands as a dark ice sculpture and shatters on the next hit), dried (it cracks into flakes that crumble), drained by wear (it beaches and dries into a great stain) |
| **flop_flight** | 1.245 | physics: launched at 6.5 m/s, 70 degrees; its shadow, committed at launch, races ahead and darkens | 0 s breach_arc; 1.245 s flop_reach | ink streams off it; the gilt script blazes |
| **lid_ram_windup** | 0.6 | procedural: the dark shape under the ice, the lid bulging 2 cm, a crack line growing | 0 s dive; 0.6 s dive | a muffled thud |
| **plug_windup** | 1 | the plug rises 0.3 m shaking (its stone body on a lift force), cracks radiating, then it points at the target | 0 s dive; 1 s spyhop | grinding stone |
| **drained** | while ink is lost | procedural: the body shortens and thins with its ink: length = 7.0 x (0.6 + 0.4 x ink share); every solving hit leaves a permanent gilt seam | 0 s level | the sheen dulls a step at each 10% lost |

Key poses:

| pose (rad) | head.pitch | body_1.pitch | body_2.pitch | body_3.pitch | flukes.pitch | fin.roll |
| --- | --- | --- | --- | --- | --- | --- |
| **level** | 0 | 0 | 0 | 0 | 0 | 0 |
| **spyhop** | 1.3 | 0.2 | 0.1 | 0 | 0 | 0.4 |
| **spout_flex** | 1.2 | 0.3 | 0.1 | 0 | 0 | 0.6 |
| **breach_arc** | 0.5 | 0.1 | -0.1 | -0.25 | -0.5 | 0.7 |
| **dive** | -1 | -0.2 | 0 | 0.2 | 0.7 | -0.3 |
| **flop_reach** | -0.3 | -0.2 | 0.1 | 0.3 | 0.6 | 0.8 |
| **tail_cock** | 0 | 0 | 0.3 | 0.5 | 0.9 | 0 |
| **tail_end** | 0 | 0 | -0.3 | -0.5 | -0.9 | 0 |
| **beached** | -0.1 | 0.15 | -0.15 | 0.2 | 0.3 | 1.2 |

**Poise (pushes on it).** a medium bolt dents it (rock); a great charged earth bolt or a large Burst staggers it and the breach or spout in its windup is lost; two great earth bolts while it is up beach it.

| spell | J N s | school k | lever coef | dv m/s | tier | how |
| --- | --- | --- | --- | --- | --- | --- |
| medium fire bolt | 31 | 1.15 | 0.001250 | 0.045 | rock | rock: a dent that wells closed, ink spray |
| medium water bolt | 62.1 | 1.75 | 0.001250 | 0.136 | rock | rock: the struck ink is washed away (x1.2 voxels) |
| medium earth bolt | 86.9 | 1.45 | 0.001250 | 0.158 | rock | rock: a deep dent, ripples down the body |
| great charged air bolt | 110.4 | 2.5 | 0.001250 | 0.345 | stagger | stagger: the head knocked back, the body jelly-wobbles |
| great charged earth bolt | 386.4 | 1.45 | 0.001250 | 0.7 | stagger | stagger: the windup is lost (once per 3 s) |
| two great charged earth bolts in one step | 772.8 | 1.45 | 0.001250 | 1.401 | knockdown | knockdown: beached on the floor |
| large charged Burst 0.5 m from it | 106.7 | 1.15 | 0.003881 | 0.476 | stagger | stagger |

- **Interrupts:** at most one per 3 s (poise recharge); a knockdown at most once per 10 s. a beaching while two pools are open is still a solving hit (wear), at most once per 10 s.

**Reaction to every spell (CLAUDE.md "creatures react to every spell").**

- **push:** every spell pushes it through the knockback model with its 1600 kg (the head knocked back, the chain rippling) while it is up; submerged, a hit on the dorsal makes the wake swerve
- **voxels:** the ink dents at the point and the lost voxels splash as ink drops and stains (liquid, never chunks); fire dries the struck ink into flakes; frost freezes it into dark ice that chips; water washes it thin
- **lodge:** stones, shards and blades sink into the ink and are carried under (they fall out at the next breach); fluids mix into it
- **sever:** fins and flukes come off as section 2 says and crawl away as ink drops; the body closes over a cut and keeps a gilt seam
- **flinch:** the ink dents and ripples spread from the hit over the whole body (InkSurface), the head jerks away from the hit, the fins flare
- **cry:** a short low groan-gurgle scaled by the hit (CC0 water and bowed-metal recordings, L1 crisp); never a voice
- **status:** drying: the struck ink cracks into flakes and its sheen dulls; diluted: it goes grey-blue and thin; frozen: dark ice spreads from the hit; stunned: sparks crawl the gilt script; gripped: the head held up out of the pool, trembling; confused: the script scrambles; blinded: the eye clouds; dazzled: the eye whites out
- **interrupt:** by the poise rule: a stagger-tier hit loses the spout or breach in its windup once per 3 s; inside that time the hit still dents, splashes, pushes and draws the groan

## 4. Attacks

Nine moves. The spout is a real water cast; the breach, flop and tail slap are its body moving through the world as colliders; the undertow is a force; the brood are real ink drops.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **ink_spout** | 0.95 s: it rises 0.8 m in a spyhop, the blowhole flexes and the gilt script on its flank flows toward the blowhole with a rising gurgle; the aim locks 0.3 s before the jet | 0-14 m; a jet from the blowhole at the target | active 0.15 s, recover 0.6 s | a real water Bolt through the spell executor (power 1.25) carrying ink: on the wand arm, accuracy -0.1 for 5 s (the ink drops' rule); it stains the robe | as_spell (a water Bolt of power 1.25: a stagger by its own momentum (water pushes more than it hurts)) | ice's counter symbol within the deflect window; Ward; Wall; sidestep after the lock | 4.8 | the inked wand arm is less accurate 5 s; the stagger cancels a stroke | roaming, cornered |
| **breach_strike** | 1 s: the pool next to you domes and bubbles, glossy ink rings with gilt glints racing outward over its rim | 0-2.2 m; everyone within 2.2 m of the pool's centre | active 0.6 s, recover 0.8 s | it erupts out of the pool: a blast (J 50, radius 2.2 m) and its head's crush on whoever is directly over the pool (blunt J 160, capped) | fly (J 50 N s at the centre, falling off to 0 at 2.2 m: dv 5.90 m/s) | step back from the rim past 2.2 m; Ward (half); seal the pool before it comes | 6 | a fly-tier throw cancels the stroke and the charged orb: do not stand on a pool's rim to aim at it | roaming, cornered |
| **belly_flop** | 1.85 s: the last pool domes and it leans back in it (0.6 s), then it launches up and forward: its shadow, committed at launch, races ahead and darkens on the floor 0.5-6.5 m from the rim while it is in the air (1.25 s) | 0-7 m; its body's footprint, 6 x 2 m ahead of the pool | active 0.15 s, recover 2 s | 1600 kg of ink lands: a blast along the footprint (J 45, radius 3.0 m from its line) and the crush on anyone under it (J 160, capped); it then lies 2 s on the floor and slides back | fly (J 45 N s at the centre, falling off to 0 at 3.0 m: dv 5.31 m/s) | leave the shadow sideways; Ward (half) | 9 | a fly-tier throw cancels everything; the 2 s on the floor after is the best window for a solving hit | cornered |
| **tail_slap** | 0.7 s: the flukes rise out of a wall pool and cock back, ink dripping on the floor under them | 0-3 m; a 120 degree arc in front of the wall pool at 0.5-2 m height, to 3.0 m from the wall (only the flukes come out) | active 0.8 s, recover 0.8 s | the flukes sweep across: blunt J 98 where they meet (contact rule) | knockdown (J 98 N s point: dv 3.31 m/s) | step out of the arc; Ward; cut the flukes in the recover (blades, great earth or ice) | 6 | the stagger cancels a stroke | roaming, cornered |
| **ink_rain** | 0.6 s: the blowhole puffs a tall black column that arcs over; where it will fall, the drops' shadows freckle the floor and gilt glints fall first (5 m across) | 3-12 m; a 5 m circle | active 1 s, recover 0.5 s | a rain of ink drops: the wand line stained (accuracy -0.1 for 5 s, the ink drops' rule) and the floor stained slick (it slides feet) | none (drops do not push) | leave the freckled circle; Ward over the wand hand; water washes the stain | 8 | the inked line is the disruption: draw after it passes | cornered |
| **undertow** | 0.6 s: the pool's surface spins into a whirlpool with a draining gurgle | 0-3 m; a pull toward the pool's centre, 3 m round | active 1.2 s, recover 0.4 s | no hit: a pull of 4 m/s2 for 1.2 s; a wizard pulled into the pool sinks to the knees in ink (rooted 1 s, robe soaked black) | none (a pull force, not a blow) | step away from the rim; jump; hold onto cover | 7 | rooted, you can still draw and fire; no breach can start at that pool until 0.6 s after the root ends (hold rule) | roaming, cornered |
| **splash_brood** | 0.95 s: the same breach tell; the gilt script flickers on the splash crown as droplets with golden lines fall out of it | 0-4 m; 2 ink drops land around the pool | active 0.6 s, recover 0.5 s | spawns 2 ink drops (the chapter 1 creature, cap 6 from it) that seek the nearest wizard | none (no hit: it spawns creatures) | fire dries them, a Burst scatters them (chapter 1's lessons) | 9 | the drops stain the wand line as in chapter 1 | cornered |
| **plug_blast** | 1 s: the earth plug in a sealed pool rises 0.3 m, shaking and grinding, cracks radiating from it, then it points at you | 0-12 m; the 5 kg stone plug on an arc at the wizard nearest the pool | active 0.2 s, recover 0.6 s | the plug is a real 5 kg stone at 8 m/s: blunt J 40 (light body m v); it lodges or bounces by the solid-matter rule; the pool is open again | stagger (J 40 N s point: dv 1.35 m/s) | step aside after the lock (0.4 s); Ward; Wall; an earth Bolt on the rising plug drives it back (the blast fails and the plug holds) | 8 | a stagger cancels a stroke: do not draw beside a shaking plug | roaming, cornered |
| **lid_ram** | 0.6 s: a dark shape glides under the ice lid, a muffled thud, the lid bulges 2 cm and a crack line grows across it | 0-1.35 m; anyone standing on the sealed lid | active 0.15 s, recover 1.05 s | the lid heaves under his feet: J 63 up (contact rule); on the third ram the lid breaks and a wizard on it drops knee-deep into the ink (not rooted: he wades out at half speed) | stagger (J 63 N s point: dv 2.12 m/s) | step off a bulging lid; frost it again (a fresh lid needs three new rams); jump as it bulges | 4.8 | a stagger cancels a stroke: do not stand on a sealed pool to draw | roaming, cornered |

**Aim and lock** (`tracked` locks `lock_s` before release; `committed` fixes the spot at the windup's start):

| attack | aim | lock s | how |
| --- | --- | --- | --- |
| **ink_spout** | tracked | 0.3 | the jet's aim freezes 0.3 s before it fires |
| **breach_strike** | committed | 1 | the pool is chosen when the dome starts |
| **belly_flop** | committed | 1.85 | the direction is chosen at the lean; the landing is fixed by physics at launch |
| **tail_slap** | self_area | - | an arc in front of its wall pool |
| **ink_rain** | committed | 0.6 | the circle is fixed when the column leaves the blowhole |
| **undertow** | self_area | - | a pull toward its own pool |
| **splash_brood** | none | - | it spawns creatures |
| **plug_blast** | tracked | 0.4 | it points at the nearest wizard and freezes 0.4 s before it flies |
| **lid_ram** | self_area | - | its own lid |

**Body contacts (the contact rule):**

| attack | rule | M kg | v m/s | e | J N s | tier on the wizard | why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **breach_strike** | capped | 420 | 6 | - | 160 | fly | the 420 kg head rises out of the pool at 6 m/s Cap: ink yields: the head squashes on contact (InkSurface, restitution 0, a 0.12 s contact), so a wizard directly over the pool takes a capped 160 N s (fly; the model's 8 m/s cap on top) rather than a rigid 343; the 50 N s blast is the splash round it |
| **belly_flop** | capped | 1600 | 6.11 | - | 160 | fly | 1600 kg lands at 6.1 m/s down Cap: ink yields over its whole underside (restitution 0); a wizard under the body takes a capped 160 N s crush (fly, the model's cap on top); the 45 N s blast is the wave round the footprint |
| **tail_slap** | effective_mass | 71.11 | 2.76 | 0.1 | 98.2 | knockdown | the flukes (120 kg, I = 102 kg m^2 about the body_3 hinge) meet the wizard 1.2 m out at the strike's mean 2.3 rad/s |
| **plug_blast** | mv | 5 | 8 | - | 40 | stagger | a light stone: J = m v |
| **lid_ram** | effective_mass | 1575 | 1 | 0.1 | 62.9 | stagger | the ice lid (1.6 m wide, 0.3 m thick, 1,575 kg) heaves up 0.15 m at 1.0 m/s under a wizard standing on it |

**Holds:** a wizard rooted by the undertow is released at the first frame of any dome at that pool; no breach windup there starts until the root has ended plus the grace (grace 0.6 s)

| attack | hold | s | released by |
| --- | --- | --- | --- |
| **undertow** | root | 1 | the root's end (1 s), or at once when any dome starts at that pool |

**Telegraph signatures** (each floor tell distinct; critique 11):

| tell | attack | shape | matter and colour | motion | sound | differs from |
| --- | --- | --- | --- | --- | --- | --- |
| **ink_wake** | (swim, before every surfacing) | a line of glossy ink welling between the tiles with the dorsal's gilt-edged tip cutting it | ink film, gilt glints, no tile lift | 4 m/s along its path | a liquid slosh and a fin's hiss | the pot's whipping surface root and the root lurker's dust ridge (both lift or break tiles) |
| **pool_dome** | breach_strike | the pool's surface doming with glossy rings and gilt glints racing over the rim | ink, bubbles, gilt | swells 1.0 s | a deep bubbling swell | the whirlpool (the surface spins down) |
| **flop_shadow** | belly_flop | the airborne whale's own whale-shaped shadow racing ahead of the pool | real shadow, ink streaming off the body | committed at launch, darkening as it falls | a rising rush of air | the breach (at the pool) and the ink rain (freckled) |
| **whirlpool** | undertow | the pool's surface spinning down into a funnel | ink, spiral foam | spins up 0.6 s | a draining gurgle | the dome (the surface swells up instead of spinning down) |
| **rain_freckles** | ink_rain | the falling drops' shadows freckling a 5 m circle, gilt glints falling first | drop shadows, gilt | the column arcs over | a hiss of spray | the cloud's rain curtain (grey, from above) |
| **plug_shake** | plug_blast | a stone plug rising and shaking with cracks radiating | stone, ink seeping | rises 0.3 m, points | grinding stone | the lid ram (ice) |
| **lid_bulge** | lid_ram | a dark shape under the ice and a crack line growing | ice, ink | a 2 cm bulge | a muffled thud | the plug shake (stone rising, never ice cracking) |

## 5. Mechanic, phases and school reactions

**What it disrupts:** timing and the aim phase: it is only hittable while it is up, so the player must draw early, hold the charged spell at the wand tip (it fires itself after 1.5 s) and release at the breach; and where you stand (pools, rims, the shadow)

**How the player beats it:** seal pools with ice or fire (earth plugs too, but it can blow them out) until one is left, read its wake under the floor, wait at the last pool (not on the rim), draw when the pool domes and release as it rises

**Phases.** Roaming (seal the pools; it fights to keep them open) -> cornered (one pool: it must rise there; solving hits count, and after each it tries to reopen a seal).

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **roaming** | the intro ends | ink_spout, breach_strike, tail_slap, undertow, plug_blast, lid_ram | one surfacing per interval (4.8 s) at a seeded open pool weighted away from the last and toward the target; between, it swims (the wake) | it rams ice lids and blows out plugs between surfacings (one per 2 intervals) |
| **cornered** | one pool is left open | ink_spout, breach_strike, belly_flop, tail_slap, ink_rain, undertow, splash_brood, plug_blast, lid_ram | it must surface at the last pool: every 4.0 s, exposed 1.6 s each time (spyhop 2.0 s when it spouts) | solving hits count; after each one it tries to re-open a sealed pool (rams the nearest ice lid, blows a plug); fire crusts it cannot open |

- **Puzzle (Guy's decision, kept):** DESIGN: 'it rises from ink blots; seal blots with ice or fire until one opening is left, and wait for it there'. Kept: ice and fire seal, the last opening is where you win; new: ice lids can be rammed open and earth plugs blown out (fire is permanent but slow), solving hits by tier while it is cornered, its wake under the floor shows where it goes (today it is hidden)
- **Guarded parts:** while two or more pools are open the whale is guarded (a hit chips 30% of the blow, never below 75% of its parts): the answer is sealing; drained ink is exempt
- **Wear (players vs bots):** every hit while it is up splashes ink away; drained ink is exempt from the guard floor (the guard limits damage to its parts, never the ink it loses); the body visibly shortens and each solving hit leaves a gilt seam; at 50% of its ink it is drained - it cannot dive, beaches on the floor and every hit counts; a beaching (knockdown) while two pools are open is also a solving hit (once per 10 s)
- **solving_hits by tier (trials / easy / normal / hard):** 1 / 2 / 3 / 3
- **Guard (shared rule):** a wrong answer chips 0.3 of the blow, never below 0.75 of the part. its parts while two or more pools are open; the ink it loses is never guarded
- **Wear threshold reachable under the guard:** its ink drained at 0.5; the drained share (50%) is past the 75% floor, so the ink is exempt from the guard (round 1 made it unreachable: critique 8)
- **Enrage:** 40 s cornered without a solving hit: it bursts the oldest ice lid or plug open (never a fire crust) and returns to roaming for one surfacing; every telegraph stays at full length (enrage never shortens one)
- **End:** the tier's solving hits, or drained by wear
- **Intro:** every ink vein in the floor pulses, the first pool boils, a fluke slaps the surface, then the head rises and looks at the wizard (3.4 s)
- **Defeat:** the last hit: it stiffens mid-breach, its gilt script goes out from tail to head, it collapses into a wave of ink that drains into the pool and leaves the First Letter floating
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **First Letter** (school: water). Diving water: a water Bolt aimed at the floor dives under it and surfaces at the aim point up to 4 m on (a ripple marks its path for the foe), passing under one Wall or piece of cover. The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | drying | Fire held 2 s on a pool dries it to a permanent crust (a seal). On the whale: dries the struck ink (it flakes, x1.3 voxel loss) and its fins stiffen 3 s; a final fire hit kills it 'dried' | yes: seals pools; solving hits when cornered |
| **water** | diluted | Water dilutes ink: on the whale it washes ink away (x1.2 voxel loss, the wear path) and makes its spout weaker for 4 s (power x0.8); on a pool it widens it 0.3 m: never a seal | only by wear |
| **earth** | - | An earth Bolt plugs a pool with a stone (a seal it can blow out once). On the whale: full blunt (a deep dent); a great earth bolt on the flukes in the tail recover cuts them | yes: seals; solving hits |
| **air** | - | Air blows its ink rain back (the speckle moves 3 m) and scatters its brood drops; a gust on a pool ripples it (no seal) | no |
| **ice** | frozen | Frost on a pool freezes a lid (a seal it can ram open in 3 rams); frost on the whale freezes the struck segment 3 s (it cannot dive: the exposure is extended 1 s); a final ice hit kills it 'frozen' | yes: seals; solving hits |
| **lightning** | stunned | Ink is wet: lightning stuns it 1.2 s (it cannot dive); a lightning hit on a pool runs through the ink veins and stuns it wherever it swims (it surfaces at once at the nearest pool) | no |
| **telekinesis** | gripped | 1600 kg: telekinesis cannot lift it, but it holds its head up 1.0 s longer when it spyhops (the exposure is extended); grips a brood drop and throws it | no |
| **levitation** | floating | On yourself: you float over the rim out of breach range and the undertow. On the whale: it cannot be lifted (ink), but a levitated pool plug flies off: a mistake | no |
| **metal** | - | Nothing metal in ink; metal shards sink into the ink and are carried under (they fall out at the next breach) | only by wear |
| **psychic** | confused | Psychic confuses it 3 s: it surfaces at a random open pool (with one pool open it changes nothing); the ripple runs over the ink in rings from the struck point | no |
| **shadow** | - | It is ink: shadow hides nothing from it and it swims as well in the dark; shadow over its eye blinds it 2 s (its spout aims at your last place); the shadow pools on the ink's surface | no |
| **necromancy** | - | Ink is not alive, but its drops answer the raiser: a raised ink drop (a severed fin, a brood drop) sent into a pool clogs it, a temporary seal for 6 s that it rams out in one ram (chapter 5's lesson, a positive use) | no (it seals for a while) |
| **life** | - | Life on a pool grows a living lid of roots and lily pads: a weak seal for 4 s that domes visibly 0.4 s before the ink would when it comes, an early tell at the last pool (chapter 5's lesson); nothing to heal in the ink | no |
| **blood** | - | A blood cut is a cut in ink: it closes over; ink is not blood | only by wear |
| **arcane** | - | Raw force: full blunt dent; it counts by momentum like any hit | yes: solving hits |
| **time** | slowed | A slow zone on the last pool halves its surfacing and its exposure is twice as long; a rewind on a rammed ice lid restores it | no |
| **gravity** | heavy | Heavy on the whale while it is up drags it back down (shorter exposure: a mistake); heavy on a plug makes it unblowable | no |
| **space** | - | A portal over the last pool: its breach comes out of the exit (a way to choose where it rises) | no |
| **alchemy** | transmuted | Turns a pool's ink to stone (a permanent seal) or the struck segment to glass for 6 s (the next blunt hit shatters that segment: a big wear chunk) | yes: seals |
| **size** | resized | Shrink on a pool narrows it (radius x0.5): it can still rise but cannot flop; shrink on the whale is a 3.5 m whale for 6 s | no |
| **illusion** | - | A decoy on a pool's rim draws its breach strike there | no |
| **sound** | rattled | A sound wave on a pool reaches the whale under it: it surfaces at once (stunned 0.6 s, exposed); sound through the floor shows its wake brighter for 3 s | no |
| **nature** | bound | Roots across a pool's mouth net it 4 s (a weak temporary seal it tears in one ram) | no |
| **light** | dazzled | A flash on its eye dazzles it 1.5 s (no spout); light on the floor shows the wake under the tiles more clearly | no |
| **animation** | - | An animated object is a foe: it breaches under it | no |
| **beasts** | - | A beasts summon fights it; its brood drops fight the summon | no |
| **chaos** | - | A random school at 150%: that school's rule applies | via that school |
| **blades** | - | Blades cut its fins (one stage) and flukes (two stages); a cut through the body closes over with a gilt seam | only by wear and solving hits |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | The solving hit while it is up; an ice or earth Bolt on a pool seals it; fire takes two Bolts within 2 s. |
| **burst** | A Burst on a pool's surface as it domes hits it the moment it rises (a timed solving hit); a Burst scatters its brood. |
| **beam** | A fire Beam held 2 s on a pool dries it to a crust (the clean permanent seal); a Beam held on the last pool's surface hits it the moment it rises. |
| **wall** | A Wall stops its spout; a Wall cannot seal a pool (it rises through and breaks it); stand behind a Wall at the last pool. |
| **nova** | A Nova on the rim throws you clear of the undertow and hits it if it breaches beside you. |
| **rune** | A rune on the last pool's rim triggers as it breaches (an ice rune freezes the struck segment: a longer exposure; any rune hit counts as a solving hit). Chapter 5 uses this: lay it and wait. |
| **raise** | Necromancy Raise on a severed fin or a brood drop makes an ink drop that can be sent to clog a pool (a 6 s seal); beasts Raise summons fight it. |
| **imbue** | An imbued wand touch on a pool's surface counts as that school's seal (ice, fire, earth). |

## 6. AI

A hunter from below: it hides where the orb-holder cannot see, punishes rims and shadows, and fights its seals.

| state | behaviour and conditions |
| --- | --- |
| **submerged** | under the floor between surfacings; choose the next open pool (seeded, weighted toward the target and away from the last pool) and swim there (the wake, 1.0 s) |
| **surface** | rise in a spyhop and spout at the target; or breach_strike if a wizard is within 2.2 m of that pool; or tail_slap from a wall pool (flukes only) if a wizard is in its arc; undertow if a wizard is within 3 m, after which no breach at that pool for the root plus 0.6 s, and any dome there releases the rooted wizard |
| **unseal** | between surfacings: lid_ram on the nearest ice lid (1 ram per surfacing) or plug_blast on an earth plug (once per plug) at the wizard nearest it |
| **cornered** | one pool left: surface there every cornered_interval_s; belly_flop toward the densest group of wizards, ink_rain on the one drawing longest, splash_brood every third surfacing |
| **beached** | after a knockdown-tier push while up: down_s on the floor, then getup |

- **Target:** the wizard holding a charged orb aimed at its pool (it surfaces elsewhere if it can), else the nearest to the chosen pool, else the nearest; ties by the seeded RNG
- **Spacing:** 0 / 14 m. Its spacing is the choice of pool: it surfaces where the orb-holder has no line of sight, when it can.
- **Cover and breakables:** it reads lines of sight from the orb-holder to each pool and picks a hidden one; its wake leaves the tiles whole (ink between them) but a breach or a flop breaks the floor round a pool (everything breaks); it blows earth plugs at whoever stands behind cover
- **Group:** in waves its splash broods ink drops (the chapter 1 creature) and it is escorted by mana leeches that come out of the pools; in co-op it surfaces away from the group and breaches under the loner

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.25 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.4 | 1.25 | 1 | 0.8 |
| damage_k | 0.5 | 0.7 | 1 | 1.25 |
| count_k | 1 | 1 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 0.8 | 0.9 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| phases | 2 | 2 | 2 | 2 |
| moves | ink_spout, breach_strike, tail_slap | ink_spout, breach_strike, tail_slap, undertow, belly_flop | all | all |

**Boss camera.** its tells live low (pool domes, the wake, the shadow) and in the air above a pool (the breach, the flop, the rain column): a +2 degree pitch keeps both. Default pitch while it is the target: 2 degrees (duel default -6).

| telegraph anchor | height m | distance from the wizard m | angle from the view's centre (deg; frame +-31, margin 3) |
| --- | --- | --- | --- |
| a pool's dome (0.3 m) at 3 m | 0.3 | 3 | -21.8 |
| the wake's dorsal (0.25 m) at 5 m | 0.25 | 5 | -17.6 |
| the spyhop head for the spout (2.2 m) at 6 m | 2.2 | 6 | -4.4 |
| the breach head at its top (2.6 m) at 2.5 m | 2.6 | 2.5 | -2.0 |
| the flop's airborne body (3.5 m) at 3 m | 3.5 | 3 | 6.0 |
| the ink rain column's top (5.0 m) at 6 m | 5 | 6 | 12.3 |
| the flukes out of a wall pool (1.5 m) at 2 m | 1.5 | 2 | -13.5 |

**Pacing.** sealing two (hard three) pools takes 30-60 s; cornered, it rises every 4 s and three hits land in 3-6 risings on normal. test_ink_whale_pacing runs 20 seeded bot fights per tier. Target fight length (s): trials 60 / 120; easy 100 / 170; normal 140 / 220; hard 180 / 300.

## 7. Where it appears

- **Trials, chapter 5:** the flooded scriptorium under the library: after the mana leeches and the lantern eater, the ink veins in the floor wake. Lesson: chapter 5 (necromancy, life, Raise): seal pools with frost or flame (a stone plug can be blown out), raise an ink drop and send it to clog a pool, grow a living lid with life for an early tell, read the wake, wait at the last opening, draw when it domes and release as it rises; a rune on the rim fires itself
- **Players vs bots** (a boss every 5th wave; its core is the prize):

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 10 | 1 / 1 / 1 | the final boss of the 10th wave on maps whose floor is a slab over bedrock: its intro opens 3 (hard 4) ink pools in the floor and on wall faces (flukes only); its splashes brood ink drops, mana leeches crawl out of the pools |

- **Deathmatch:** not eligible: a boss is a wave prize; its pools would rewrite a free-for-all map
- **Beasts school summon:** not a summon: bosses are never summoned (DESIGN 341)


## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **wake** | CC0 liquid slosh + a short fin swish | ink sloshing and a hiss along its path under the floor (no tile clicks: its own signature) |
| **dome** | CC0 large bubbles in thick liquid | a deep bubbling swell (the breach tell) |
| **breach** | CC0 big splash, cut to the impact and a few heavy drops | a heavy splash and a crown of drops |
| **spout** | CC0 water jet / hose burst, short | a gurgle rising then a hard jet |
| **call** | synth: a low sliding drone from filtered noise and a slow pitch glide of a recorded bowed metal sheet (CC0), no scale; half tails (L1) and Guy's A/B before it ships | a long low call from under the floor (intro, cornered) |
| **slap** | CC0 wet slap on stone | a wet crack of the flukes |
| **flop** | CC0 heavy wet body dropped on stone + a splash | a crushing wet thud |
| **ram** | CC0 ice cracking + a muffled thud | a muffled thud under the lid and a crack |
| **seal** | ice: CC0 ice crackle; fire: CC0 sizzle; earth: CC0 stone thud into mud | the seal's own sound |
| **drops** | the ink drops' own cues (chapter 1) | the brood landing and hopping |
| **death** | CC0 wave washing over stone + a drain gurgle | a long wash that drains away |

| cue | anticipation | release | impact | dissipation | layers (matter) |
| --- | --- | --- | --- | --- | --- |
| **wake** | glossy ink wells up between the tiles along its path, gilt glints in it, the dorsal's gilt-edged tip cutting the film | - | - | the film drains back into the joints in 1 s, leaving a dark sheen | ink film; gilt glints; dorsal tip; wet sheen |
| **dome** | the pool's surface domes, bubbles burst, glossy rings with gilt glints race over the rim | it erupts: a crown of ink splash | the splash falls as real drops and stains | the pool settles, rings fading | ink surface; bubbles; gilt rings; splash crown; stains |
| **script** | gilt script lines flow along its flank toward the blowhole | the jet leaves with the script flaring | - | the script settles | gilt script; ink skin; glow |
| **flop** | it leans back in the pool; at launch its whale-shaped shadow races ahead and darkens | it lands across the footprint | the floor cracks under it, a wave of ink spreads, rubble | it lies 2 s, ink smearing as it slides back | real shadow; airborne ink body; ink wave; rubble |
| **splash** | - | a hit dents the ink | the lost voxels splash as ink droplets and stains (never chunks), ripples run over the body | stains dry on the floor | dent; droplets; stains; ripples |
| **seals** | frost creeps over the pool / fire held crusts it / a stone settles in it | the lid, crust or plug sets | a ram: a bulge and a crack line; a blast: the plug flies | frost-white lid with growing cracks; a cracked crust with ember glow; a stone plug | ice; crust; stone; ink seeping |
| **rain_freckles** | a black column arcs over; drops' shadows freckle the floor and gilt glints fall first | the rain falls | the floor and robes stain slick | stains dry in 5 s | column; drop shadows; gilt glints; stains |
| **drained** | - | - | the body shortens and thins with its ink; each solving hit leaves a gilt seam | the seams stay | ink body; gilt seams; dulling sheen |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10; round 2: aim lock on every aimed attack, the hold rule, enrage never shortens a telegraph, rig kp in rig units, wear reachable under the guard, contact J by the rule, flop ballistics, poise lines, framing, signatures unique |
| test_ink_whale (gate, to build) | `test_wake_is_visible` | while it swims the ink film wells between the tiles along its path and the dorsal tip cuts it (no tile lifts); swim time = path / 4 m/s +-0.1; the head's path is continuous (it never teleports) |
| test_ink_whale | `test_breach_physical` | a breach is a lift drive: the head leaves the pool at 6 m/s +-0.5 and falls back under gravity; its colliders move to the world layer at the pool's mouth; a wizard on the rim gets centre-of-mass dv >= 5 m/s (fly) |
| test_ink_whale | `test_seals` | frost seals a pool and three rams break the lid; fire held 2 s crusts it for good; an earth plug is blown out once and a second plug holds |
| test_ink_whale | `test_cornered_solving_hits` | with one pool open it surfaces there every 4.0 s; normal: three hits while it is up end the fight; hits while two pools are open only chip (guarded) |
| test_ink_whale | `test_spout_real_cast` | the spout is a water CastEvent of power 1.25; the aim stops tracking 0.3 s before; on the wand arm accuracy drops 0.1 for 5 s |
| test_ink_whale | `test_wear_drained` | at 50% of its ink it cannot dive and beaches; every hit then counts |
| test_ink_whale | `test_deterministic` | two runs with the same seed choose the same pools and targets |
| test_ink_whale | `test_ink_volume` | submerged, the whale's segments collide only with the ink sheet's bounds and shafts (never the bedrock or a wall's cells) and only the dorsal tip is on the world layer; at the mouth every segment switches to the world layer |
| test_ink_whale | `test_undertow_release` | a wizard rooted by the undertow is released at the first frame of a dome at that pool; no breach windup there starts before the root's end + 0.6 s |
| test_ink_whale | `test_flop_ballistics` | launched at 6.5 m/s and 70 degrees it lands 1.25 s later with its footprint where the shadow was committed at launch (+-0.3 m) |
| test_ink_whale | `test_wear_reachable` | with two pools open, hits on it chip its parts to no less than 75% but drain its ink past 50%: it beaches; its length shrinks with the ink and each solving hit leaves a gilt seam |
| test_ink_whale | `test_lesson_seals` | a raised ink drop sent into a pool seals it 6 s (one ram opens it); a life lid seals 4 s and domes 0.4 s early |
| test_ink_whale | `test_poise` | a medium bolt never interrupts; a great charged earth bolt while it is up does; a second within 3 s does not |
| test_ink_whale | `test_reacts_to_every_school` | each of the 28 schools' Bolts on it while up produces within 0.1 s a dent, ink splash, ripples, a push, the groan and its status visual |
| test_ink_whale | `test_framing` | every camera anchor of section 6 projects inside the frame (3 degree margin) at the listed distances |
| test_ink_whale | `test_ink_whale_pacing` | 20 seeded bot fights per tier: the median length is inside pacing.target_s |

| shot | what it must show |
| --- | --- |
| whale_intro_12m | from 12 m: the veins pulsing, the pool boiling, the fluke slap, the head rising |
| whale_wake | the wake: ink welling between the tiles with gilt glints and the dorsal tip cutting it, pool to pool (top-down and from 12 m) |
| whale_breach_rim | a wizard on the rim thrown by the breach (fly tier) |
| whale_seals | an ice lid rammed and cracking, a fire crust, an earth plug blown out at a wizard |
| whale_last_pool | the cornered phase: draw at the dome, release at the rise, the solving hit and the ink spurting |
| whale_death | the last hit: it stiffens, its script goes out, the ink wave drains, the First Letter floats |
| whale_telegraphs_12m | every attack's telegraph from the real 12 m duel camera at the AI's spacing, in colour, greyscale and the three colour-blind modes |
| whale_hit_reactions | fire, water, earth, ice and lightning Bolts on it while up: the dent, the splash, ripples, the push and each status |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 627-656, 675-749): three ink pools; it breaches with a 0.95 s telegraph rising 0.8 m and fires a water shot at power 1.25; diving and swimming are a kinematic set_pose with colliders off and the visual hidden, the wake 5 boxes; fire or ice seals a pool; with one pool left one hit kills.
- Kept: the pool layout numbers, the breach lift, the spout power, ice and fire seals, the last opening.
- New: a physical lift and swim drive (colliders on, never hidden), the wake under the floor tiles, ice lids it rams open, earth plugs it blows out (fire permanent), breach strike, belly flop, tail slap, ink rain, undertow, splash brood; solving hits by tier; beaching knockdown; the drained wear path.
- Mass 400 -> 1600 kg. Palette: bright blue -> ink blue-black with gilt script.
- Round 2: the ink volume on its own collision layer with the dorsal as its world collider, flukes-only wall pools, the wake without tile lift, the undertow release rule, flop ballistics, capped crushes, plug_blast and lid_ram in the table, drained ink exempt from the guard with visible shrinking and gilt seams, necromancy and life seals, rig-unit joints, poise, reactions, camera, pacing, rich VFX phases.

## 11. Round 2: answers to the critique of 0ffb091

Each finding of the adversarial critique that touches this boss, and what changed (or why not).

| # | finding | answer |
| --- | --- | --- |
| 1 | under-floor swimming with live colliders contradicts bedrock and breakable walls | option one: the ink volume on its own collision layer (colliding only with the sheet and the shafts), the dorsal tip as its one world collider, full collision from the pool's mouth up; maps without a slab over bedrock leave it out; wall pools are flukes only, with their geometry |
| 3 | kp 6000 / 500 in a velocity rig | rig units: body_1 kp 10, 2 rad/s, accel 10, quicker toward the flukes (2.5 rad/s); the tail slap now takes 0.8 s |
| 4 | undertow roots into the breach | a dome releases a rooted wizard at once; no breach at that pool until the root's end + 0.6 s; aim kinds and locks on every attack |
| 5 | heavy contacts and the flop's ballistics | breach head and flop crush capped at 160 N s (ink yields), separate from their blasts; the flop launches at 6.5 m/s, 70 degrees: 1.25 s of flight, committed shadow, telegraph 1.85 s; tail slap by the effective-mass rule |
| 8 | the wear path is unreachable under the 75% floor; no visible progress | drained ink is exempt from the guard; the body shortens and thins with its ink; each solving hit leaves a permanent gilt seam |
| 9 | flat speckle and ellipse | drop-shadow freckles with falling gilt, a whale-shaped real shadow, and every cue in four phases with layers |
| 11 | the wake reuses the ridge tell | the wake lifts no tiles: glossy ink wells between them with gilt glints and the dorsal tip cuts it |
| 13 | glow colours | script glow #bcac78 (26.8 from time); glow entries keep 20 |
| 14 | no poise | poise lines (medium bolt rock, great earth bolt stagger, two beach it), 3 s interrupt and 10 s beaching cooldowns |
| 16 | plug_blast and ram_lid missing from the table | plug_blast (5 kg stone, J 40, lock 0.4 s) and lid_ram (J 63 up on a wizard on the lid) are in the table |
| 17 | chapter 5 schools do nothing | necromancy sends a raised ink drop to clog a pool (6 s seal); life grows a living lid (4 s seal and an early tell) |
| 20 | no pacing | target lengths per tier and a seeded bot test |
| L | 1.0 s pool to pool vs 4 m/s; long call tails; i18n | swim time = path / 4 m/s (0.85 s for adjacent pools; 1.0 s is the least dive-to-surface gap); half tails and Guy's A/B; 'First Letter' ships with its 16 translations |
