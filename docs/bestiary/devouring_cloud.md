# Devouring Cloud (chapter 3 boss)

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he runs in. The open eye stands in a wall of hail, and only a spell from the calm under it reaches the heart. Where the two differ, living_bosses.md holds.

Detailed, buildable design. Data: `data/creatures/bestiary/devouring_cloud.json`. DESIGN.md: boss table row "הענן הבולע" ("a storm cloud that grows from every spell that enters it; it returns what it swallowed as lightning; starve it, then cast water and fire together so it falls apart into steam") and the Hebrew summary "הענן הבולע: התכנון המפורט". Disrupts: **resources and restraint** (what you spend, and the spell waiting at your wand tip).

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

The observatory kept a weather jar for the lightning class; a misfired spell cracked it and the bottled storm learned that spells are food. A slate thunderhead turning round an eye, a hail kernel at the centre. Not a storm god or an elemental of legend: it has no face and no limbs, only appetite.

- **Size:** 8.0 x 8.3 x 5.2 m at scale 1 (402 px at 12 m); it grows to 1.44 at four charges and shrinks to 0.75 starved.
- **Readability:** the body is unsaturated slate (it never competes with spells); the moonlit rim separates it from the night sky; **what it ate is visible**: each stored charge is a glowing node in that school's colour, so the player reads how much lightning is coming and who fed it. Starved, its eye opens on the pale kernel: the moment to strike. Each node also wears its school's sigil shape, so similar colours are told apart.
- **Colour rules:** the violet and magenta of the first model are gone (they read as telekinesis, shadow and chaos); only the charge nodes and its real lightning bolts wear school colours, and they mean those schools.

| role | colour | kind |
| --- | --- | --- |
| underbelly | `#1c2028` | body |
| vapour_dark | `#2a303c` | body |
| vapour | `#3e4656` | body |
| vapour_mid | `#58627a` | body |
| vapour_light | `#8a94a8` | body |
| moon_rim | `#d4ccd4` | body |
| rain | `#6a7a90` | body |
| kernel | `#c8e0f0` | body |
| kernel_core | `#547cac` | body |
| hail | `#cfdbe6` | body |
| steam | `#b4b8bc` | body |
| charge_nodes | each stored charge is a node in the colour of the school it ate AND in that school's own sigil shape (a 0.35 m voxel glyph: fire's flame tongue, air's spiral, arcane's star, light's ray-burst, metal's hexagon...): air, arcane and light nodes are 11.5-13.9 apart in colour, so the shape says who fed it and the count says how much; the nodes face the camera | magic (reserved meaning) |
| discharge | its returned bolts are real lightning spells: they wear lightning's colour because they are lightning | magic (reserved meaning) |

## 2. Body plan and rig

135 kg: a dense hail kernel (75 kg, the root body, gravity off while it lives) with twelve vapour puffs on soft springs around it (54 kg) and a thin anvil on top. The vortex is a tangential force on the puffs, so pushes scatter them for real and they spiral back. Vapour is not solid, but nothing passes through it as if it were not there: entering spells are slowed and bent by the inflow, push the puffs they pass, and are **caught** by the vortex (section 5).

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **kernel** | 75 | the root body at the eye; gravity off while the storm lives (lift 4.9 m) | a 0.55 m ball of layered hail: a clear ice shell, milky rime, and a cold blue-white seed of compressed storm at the centre (the core) | never severed; it cracks (a crater by hit) only when hit through the open eye (hungry) or by the wear path; at 50% cells the cloud is forced to break |
| **puff_x12** | 54 | soft 6DOF springs to the kernel (linear k 60 N/m, the vortex is a tangential force, they orbit freely) | dense grey vapour voxels to the centre of each puff (never a shell), rain-heavy darker cores in the lower puffs | a hit blows vapour voxels off as real drifting mist pieces that re-merge in 4 s unless air or heat disperses them; a puff blown 3 m away is lost for the phase |
| **anvil** | 6 | spring to the top puffs | thin ice-crystal vapour, moonlit | blown off by any air hit; it regrows at the next feeding (cosmetic, it marks the top) |

**Never hollow:** never hollow: dense vapour to the centre of every puff, a dark rain shaft spiralling into the eye, and the hail kernel at the eye: clear ice over milky rime over the storm seed; a hit opens onto vapour, a kernel crater onto rime and then the glowing seed

**Wounds:** vapour voxels torn off drift as mist and re-merge; on the kernel, hail chips fall as real ice pieces and the seed's light leaks from the crater

**Remains:** it rains out: a 2 s shower wets the floor under it (puddles that conduct and slow), a drifting haze for 6 s, and the cracked kernel falls and lies as a hail ball (the storm seed inside is the core); trial: the storm seed flies to the book

**Rig (creature_rig.gd units).** the cloud has no hinges: its puffs hang on soft springs round the kernel and its pose channels (vortex spin, ring radius, underbelly drop, eye) are procedural, so the rig's kp does not apply; instead every channel has a rate cap, so it gathers slowly and fires fast (round 1 gave no rates: critique 3).

| spring | what | k N/m | mass kg | period s |
| --- | --- | --- | --- | --- |
| **puff** | each of the 12 vapour puffs to the kernel (6DOF, linear) | 60 | 4.5 | 1.721 |

| pose channel | rate cap | note |
| --- | --- | --- |
| **vortex.spin** | 0.6 | spin-up for the inhale takes 1.2 s from rest; the stall on a stagger is instant (physics) |
| **puff_ring.radius_k** | 0.5 | the gather (1.0 -> 0.92) is slow; the burst (-> 1.3) is the puffs' own springs releasing |
| **underbelly.drop** | 1.2 | the stoop takes 0.75 s |
| **eye.open** | 1.5 | the hungry eye opens over 0.7 s |
| **body.lean** | 0.3 | it leans into the travel |


## 3. Animation set

Almost all procedural: the vortex spin, the puff ring radius, the underbelly's drop and the eye's opening are the pose channels (blended like hinge targets); the puffs answer pushes on their springs. Its knockdown is a **dispersal**; its getup is the regroup.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 3 / 6 | procedural churn: the puffs orbit the kernel at the rest spin, bob 0.32 m at 0.25 Hz, vapour voxels boil on the surface (noise displacement, render only) | 0 s rest | faint inner flickers every 1-4 s (seeded), lit from inside by the charge nodes; variation: 1 in 3 idles a short rumble with a flash deep inside; the anvil drifts |
| **drift** | while moving | velocity seek at lift (drag-limited, 1.3 m/s, 2.0 in phase 2): the body leans 0.1 rad into the travel and trails wisps behind | 0 s rest | wisps peel off the back edge and re-merge |
| **stoop** | 0.8 | it sinks to stoop_m over the target (PD on height) | 0 s rest; 0.8 s stoop | rain begins to fall in a ring below it |
| **turn** | 0.5 | the eye (the only facing it has) turns toward the target; the vortex speeds up on the turning side | 0 s rest; 0.5 s rest | a rolling rumble |
| **intro** | 2.4 | the storm condenses: mist pours from the cracked weather jar on its plinth, spirals up into the vortex, the kernel freezes at the eye | 0 s dispersed; 1.6 s gather; 2.4 s rest | a thunderclap at 2.4 s and the first flash; the camera holds the jar then tilts up |
| **alert** | 0.4 | the eye turns to a wizard who starts drawing | 0 s rest; 0.4 s gather | a crackle |
| **feed** | 0.3 | a spell enters: the entry point puckers inward, the whole cloud swells by scale_per_charge over 0.3 s, a new node lights in the eaten school's colour | 0 s gather; 0.3 s rest | a low gulp-whoomp; the fast timer resets |
| **hold_matter** | 0.6 / 1.2 | a caught solid (stone, shard, blade) orbits the eye at 4 m/s on the vortex force, slowing, while hail crusts on it | 0 s rest | the caught thing is visible, white crust growing |
| **storm_windup** | 0.8 | keyed gather: the charge nodes drift to the underbelly facing the target and the underbelly glows from inside; a dotted spark ladder hangs toward the target and stops tracking 0.3 s before the strike | 0 s rest; 0.8 s gather | crackle rising; the nodes' colours show how much is coming |
| **storm_fire** | 0.45 | a real lightning cast through the spell executor from the underbelly | 0 s gather; 0.15 s burst; 0.45 s rest | every node spent goes out; flash and clap; follow-through: the underbelly kicks up 0.4 m and the puffs puff out (ring 1.3) and spring back over 0.3 s |
| **hail_windup** | 0.6 | the caught solid stops orbiting and points at the target, hail crust thickening | 0 s rest; 0.6 s gather | a hiss of sleet |
| **hail_throw** | 0.3 | physics: the crusted solid is released at 14 m/s as a real body | 0 s gather; 0.1 s inhale; 0.3 s rest | a whoosh; follow-through: the vortex whips round 0.5 rad the other way and a streamer of mist follows the stone out |
| **downdraft_windup** | 0.7 | keyed stoop over the target; the underbelly bulges down; a curtain of rain falls in a 3 m circle | 0 s rest; 0.7 s stoop | wind rising |
| **downdraft** | 0.3 | a blast from the underbelly downward and outward (a real blast through the knockback model) | 0 s stoop; 0.3 s burst | rain sheets out; loose things fly |
| **inhale_windup** | 0.6 | keyed inhale: the vortex spins up, streams of mist spiral inward, loose chunks begin to drift toward it | 0 s rest; 0.6 s inhale | a rising wind |
| **inhale** | 1.5 | a pull force on wizards and loose bodies within 7 m toward the point under it | 0 s inhale; 1.5 s rest | debris swirls; a held charged orb within 7 m stretches toward it on the wand tip and its aim line bends |
| **chain_windup** | 1 | keyed gather at full size; every node flares; three arcs crawl down toward the targets and a 1.6 m column of rising sparks stands at each target's feet | 0 s rest; 1 s gather | a deep rolling rumble |
| **chain** | 0.6 | three real lightning casts 0.2 s apart | 0 s gather; 0.6 s rest | flash, flash, flash |
| **recover** | 0.6 | back to rest | 0 s any; 0.6 s rest | the vortex settles |
| **hurt** | 0.15 / 0.4 | physics: the struck puff takes half the push and recoils out of the ring on its spring; a dimple puckers at the entry and mist bursts out of the far side; the kernel moves by the poise lines |  | by strength: a wisp torn (rock), a puff knocked out of the ring that swings back (stagger), a hole punched through (bigger); by direction: mist streams out away from the hit |
| **stagger** | 0.5 | the vortex stalls (spin to 0 for 0.3 s), the puffs wobble on their springs |  | the telegraph in progress is lost; the nodes flicker |
| **knockdown** | 1.5 | physics: dispersal - the puffs are blown 2 m apart (spring k x0.1), the kernel hangs exposed | 0 s dispersed | mist everywhere; the kernel glints |
| **getup** | 1 | regroup: the springs return to full k and the puffs spiral back in | 0 s dispersed; 1 s rest | a rumble that rises back |
| **hungry** | while starved | special: no feeding for fast_s: it shrinks to hungry_scale over 1 s, sinks to hungry_lift_m, the vortex slows, the eye opens wide on the kernel | 0 s rest; 1 s hungry | the nodes dim, the rim light thins, wisps fray; a low hollow drone; it drifts toward whoever is drawing but stops 4 m short of him and never pulls (it begs, it does not steal) |
| **phase_change** | 1.8 | boil: a steam break - a white steam burst from the eye outward, 40% of the vapour rains out, it re-forms smaller, darker and lower (phase 2) | 0 s hungry; 0.6 s dispersed; 1.8 s rest | steam hiss, a rain sheet, then a deeper rumble |
| **split** | 1.2 | supercell (hard): the cloud tears into two cells of half mass, each with half the kernel's light (the kernel splits into two hail balls) | 0 s dispersed; 1.2 s rest | a ripping thunder |
| **death** | 2.5 | physics: the springs go slack (k 0) and the vapour pieces drift; by cause |  | by cause: steamed (a steam burst, it rains out, the kernel drops), dispersed by wear (the puffs blow apart into haze, the kernel drops and cracks), frozen (it falls as a hail shower), kernel shattered (the kernel bursts with one flash and the vapour collapses into rain) |

Key poses:

| pose (rad) | vortex.spin | puff_ring.radius_k | underbelly.drop | eye.open | body.lean |
| --- | --- | --- | --- | --- | --- |
| **rest** | 0.2 | 1 | 0 | 0.2 | 0 |
| **gather** | 0.5 | 0.92 | 0.3 | 0.1 | 0.15 |
| **stoop** | 0.4 | 1.05 | 0.9 | 0 | 0.1 |
| **burst** | 0.3 | 1.3 | -0.2 | 0.3 | 0 |
| **inhale** | 0.9 | 0.85 | 0.2 | 0.6 | 0 |
| **hungry** | 0.08 | 0.75 | 0 | 1 | 0 |
| **dispersed** | 0 | 1.6 | 0 | 1 | 0 |

**Poise (pushes on it).** three ways in, three levers (section 3 knock note). A medium bolt of any energy school rocks it; a great charged air bolt or a medium air Burst underneath disperses it; a great charged earth stone it catches staggers it.

| spell | J N s | school k | lever coef | dv m/s | tier | how |
| --- | --- | --- | --- | --- | --- | --- |
| medium fire bolt into a puff | 31 | 1.15 | 0.007407 | 0.264 | rock | rock: the puff is blown out of the ring (15.8 m/s: stripped), the vortex stutters |
| medium air bolt into a puff | 24.8 | 5 | 0.007407 | 0.919 | rock | rock on the kernel (air 2.5 x vapour 2.0); the puff is torn away as mist |
| great charged air bolt | 110.4 | 5 | 0.007407 | 4.089 | knockdown | knockdown: dispersal (1.5 s) |
| medium earth bolt's stone, caught | 86.9 | 1 | 0.007407 | 0.644 | rock | rock: the cloud lurches along the stone's line as it catches it |
| great charged earth bolt's stone, caught | 386.4 | 1 | 0.007407 | 2.862 | stagger | stagger: the telegraph is lost (once per 3 s), the stone orbits |
| medium air Burst 1 m under it | 24 | 5 | 0.030247 | 3.63 | knockdown | knockdown: dispersal |
| medium fire Burst 1 m under it | 24 | 1.15 | 0.030247 | 0.835 | rock | rock: the underbelly thins and steams |

- **Interrupts:** at most one per 3 s (poise recharge); a knockdown at most once per 8 s. after a dispersal it regroups (1.0 s) and cannot be dispersed again for 8 s: air players cannot keep it apart forever.

**Reaction to every spell (CLAUDE.md "creatures react to every spell").**

- **push:** every spell that enters pushes the puffs it passes by its momentum (they scatter as mist pieces and swing back on their springs) and the kernel by the poise lines; caught matter drags the whole cloud along its line
- **voxels:** vapour voxels torn off drift as mist pieces and re-merge in 4 s unless air or heat disperses them; a kernel hit chips hail off as real ice pieces and the seed's light leaks from the crater
- **lodge:** vapour holds nothing: a solid is caught by the vortex and orbits the eye visibly, crusting with hail (hail_return); fluids spread into it as rain falling from the underbelly
- **sever:** a puff blown more than 3 m away is lost for the phase (the strip path); the anvil blows off on any air hit
- **flinch:** a dimple puckers in at the entry point and a plume of mist bursts out the far side, the struck puff recoils out of the ring, the vortex stutters for 0.2 s
- **cry:** a rumble scaled by the hit (CC0 thunder, cut short), a hiss when fire enters, a crackle when lightning enters, the gulp when it feeds; never a voice
- **status:** heated: the struck puffs thin and glow warm at the edges, steam wisps; wet: it swells darker and rain falls under it; frosted: puffs crust white and drop hail; lifted: it rises 2 m; heavy: it sags low and its rain thickens; slowed: the vortex turns in slow motion; resized: smaller and paler; charged: the node of the school lights
- **interrupt:** by the poise rule: a stagger cancels the storm_bolt in its windup once per 3 s; feeding never interrupts (it is what it wants)

## 4. Attacks

Five moves. Lightning is cast for real through the spell executor (it pushes by its own momentum); the hail return is the very solid it caught; the downdraft is a real blast; the inhale is a force that bends a held orb's aim.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **storm_bolt** | 0.8 s: the glowing nodes drift to the underbelly facing you and it glows from inside in their colours; a dotted spark ladder hangs toward you and stops tracking 0.3 s before the strike | 0-13 m; a real lightning Bolt from the underbelly at the last feeder (else the nearest) | active 0.15 s, recover 0.6 s | a real lightning Bolt through the spell executor, power 1 + 0.25 per stored charge (1.0-2.0); it jumps to a metal prop or to a wet wizard OTHER than its target within 1.5 m of its line; it spends all charges | as_spell (a lightning Bolt of power 1-2: rock to stagger by its own momentum) | sidestep after the ladder stops tracking (0.3 s; 0.5 s when you are wet); earth's counter symbol within the deflect window; Ward; a Wall (it does not conduct); cover; dry off with fire | 4 | the ladder locks 0.3 s before the strike, so a wizard who finishes his glyph and moves can still dodge; a stagger by a powered bolt cancels the stroke | squall, thunderhead, supercell |
| **hail_return** | 0.6 s: the stone, shard or blade it caught stops orbiting in the eye, turns to point at you and crusts white with hail | 0-12 m; the caught solid itself, thrown straight | active 0.1 s, recover 0.5 s | the solid it caught comes back as itself plus hail: J = 1.2 x its mass x 14 m/s (a medium earth bolt's 1.8 kg stone, spell.size_mass: blunt J 30.2); it lodges or bounces by the solid-matter rule | stagger (J 30 N s point: dv 1.02 m/s) | do not feed it matter; sidestep; Ward; Wall; hit the crusted solid in the eye (it falls) | 2 | it is your own spell coming back: the lesson is that matter is food too | squall, thunderhead, supercell |
| **downdraft** | 0.7 s: it stoops over you, the underbelly bulges down and a curtain of rain begins to fall in a 3 m circle, darkening the floor in wet rings and splashing (a column of falling rain, not a ring painted on the floor) | 0-6 m; a 3 m circle under it | active 0.3 s, recover 0.8 s | a microburst: a blast of wind and rain (J 22, radius 3 m) that wets everyone inside for 6 s (wet wizards take lightning x1.5 and its bolts may jump to them when they are not the target) | knockdown (J 22 N s at the centre, falling off to 0 at 3.0 m: dv 2.60 m/s) | leave the dark ring; Ward (half); a fire hit dries you (steam puff) | 7 | a knockdown at the centre cancels the stroke; the wetting sets up its next storm bolt: read the pair | squall, thunderhead, supercell |
| **inhale** | 0.6 s: the vortex spins up, mist streams spiral inward and loose debris starts drifting toward it; a charged orb held near it stretches toward it on the wand tip | 0-7 m; a pull toward the point under it, 7 m round | active 1.5 s, recover 0.6 s | no hit: a pull of 3 m/s2 on wizards and loose bodies for 1.5 s (they slide, they can walk against it at half speed); a charged orb held within 7 m is dragged: its aim ray bends toward the cloud by up to 15 degrees while the pull lasts, and a spell released then curves into it (food). It never tears an orb off a wand (round 1 did, duplicating the lantern eater and the alchemy toad) | none (a pull force, not a blow) | fire before the pull or after it, never into it; walk out past 7 m; hold onto cover (a wizard touching a wall or pillar is not pulled); re-aim against the bend (it is visible on the aim line) | 9 | the draw-then-aim disruption: it bends the aim of a spell waiting at the wand tip; release after the pull or aim against the bend | squall, thunderhead, supercell |
| **chain_storm** | 1 s: at full charge it swells, every node flares and three arcs crawl down toward the targets; at each target's feet a column of rising sparks 1.6 m tall stands in a 1 m sigil of scorched floor (the column is the in-frame part of the tell) | 0-13 m; three real lightning Bolts 0.2 s apart at up to three wizards (or three at one) | active 0.6 s, recover 1 s | three lightning Bolts of power 1.25 through the spell executor; each jumps to metal and to wet wizards other than its own target | as_spell (three lightning Bolts of power 1.25) | leave the arc circle at your feet; Ward; earth counter on the first; cover | 12 | the first strike's stagger cancels a stroke; the circles at the feet are the tell | thunderhead, supercell |

**Aim and lock** (`tracked` locks `lock_s` before release; `committed` fixes the spot at the windup's start):

| attack | aim | lock s | how |
| --- | --- | --- | --- |
| **storm_bolt** | tracked | 0.3 | the spark ladder follows the target and freezes 0.3 s before the strike, 0.5 s if the target is wet (lock_wet_s) |
| **hail_return** | tracked | 0.35 | the crusted solid stops tracking 0.35 s before it is thrown |
| **downdraft** | committed | 0.7 | it stoops over the spot the target stood on when the stoop began |
| **inhale** | self_area | - | a pull toward the point under itself |
| **chain_storm** | committed | 1 | the three spots are fixed when the arcs start to crawl; they do not track |

**Telegraph signatures** (each floor tell distinct; critique 11):

| tell | attack | shape | matter and colour | motion | sound | differs from |
| --- | --- | --- | --- | --- | --- | --- |
| **storm_ladder** | storm_bolt | a dotted ladder of sparks hanging from the underbelly toward the target | spark beads in lightning's colour, the eaten nodes gathering above | tracks, then freezes 0.3 s (wet 0.5 s) before the strike | a rising crackle | the chain storm's crawling arcs and spark columns |
| **rain_curtain** | downdraft | a falling curtain of rain in a 3 m circle under the stooped underbelly | rain streaks, wet rings on the floor, splashes | the curtain thickens and the underbelly bulges down | rain rising to a roar | the whale's ink rain (black, speckled, from an arc) |
| **inhale_spiral** | inhale | mist streams spiralling into the eye, debris rising toward it | mist, loose rubble, a stretched orb | the vortex spins up over 1.2 s | a rising suck of air | the whale's whirlpool (on the floor, in a pool) |
| **spark_columns** | chain_storm | a 1.6 m column of rising sparks over a 1 m scorched sigil at each target's feet | sparks, scorch, arcs crawling down the cloud | the arcs crawl down for 1.0 s; the columns stand still (committed) | a deep rolling rumble | the storm bolt's single ladder |

## 5. Mechanic, phases and school reactions

**What it disrupts:** resources and restraint: every spell you cast into it is food, and its inhale bends the aim of a charged spell held near it

**How the player beats it:** stop feeding it for fast_s (3 s) until it shrinks and its eye opens, then land ONE spell carrying both water and fire (a steam mixture, either order) or, in co-op, a water and a fire spell within 0.25 s: it boils apart; repeat for each phase

**Phases.** Squall -> thunderhead (after the first steam break: smaller, darker, lower, faster) -> on hard a supercell of two twin cells that share every meal, so the whole team must go quiet together; each cell is one break (hard: 4 breaks in all).

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **squall** | the intro ends | storm_bolt, hail_return, downdraft, inhale | interval 4.0 s; a feeding starts a storm_bolt windup at once when its cooldown allows (else at the cooldown's end) | lift 4.9 m, 1.3 m/s; hungry after 3 s unfed |
| **thunderhead** | the first steam break | storm_bolt, hail_return, downdraft, inhale, chain_storm | interval x0.85 | re-formed at 60% vapour, darker and lower (lift 3.8 m), 2.0 m/s, hungry after 3.5 s; pull_m x1.5 |
| **supercell** | hard only: the second steam break | storm_bolt, hail_return, downdraft, inhale, chain_storm | two cells, each on its own interval, offset by half | it splits into two cells of half mass; a spell fed to either charges BOTH; each cell is starved and steamed on its own: two breaks (hard: 1 + 1 + 2 = 4 breaks in all) |

- **Puzzle (Guy's decision, kept):** DESIGN: 'a storm cloud that grows from every spell that enters it; it returns what it swallowed as lightning; starve it, then cast water and fire together so it falls apart into steam'. Kept: every spell feeds it, its lightning is fed by what it ate, starving opens it, water and fire together break it; phases add a second (and on hard a third) break
- **Guarded parts:** the kernel is guarded except through the open eye of a hungry cloud (a wrong answer while it is awake is simply food)
- **Wear (players vs bots):** hits on the kernel through the open eye (hungry) crack it without counting as food, but wake it (the fast timer restarts); the kernel at 50% cells forces a break; air and heat that strip 60% of its vapour make it hungry at once
- **breaks by tier (trials / easy / normal / hard):** 1 / 2 / 2 / 4
- **Guard (shared rule):** a wrong answer chips 0.3 of the blow, never below 0.75 of the part. the kernel, except through the open eye of a hungry cloud (a wrong answer while it is awake is simply food)
- **Wear threshold reachable under the guard:** the kernel's cells lost to hits through the open eye at 0.5; hits through the open eye are the unguarded path, so the 75% floor never applies to them; the strip path (60% of the vapour) is vapour, which is never guarded
- **Enrage:** after 90 s in a phase, or 4 charges held 10 s: it swells to scale 1.6 and chain_storm's cooldown drops to 6 s; telegraphs unchanged
- **End:** the tier's number of steam breaks (or wear breaks); never by vapour damage alone
- **Intro:** mist pours from the cracked weather jar on its plinth, spirals up into a vortex, the kernel freezes at the eye, thunderclap (2.4 s)
- **Defeat:** the last break: a great steam burst, a 2 s rain shower over the room, the kernel drops and cracks, the storm seed inside glows
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **Storm Kernel** (school: lightning). Feedback: the first foe spell your Ward stops in any 20 s stores a charge; your next lightning spell gets +25% power (one charge at most). The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | heated | Feeds it (+1). Heat thins the struck puff (vapour lost x1.5, the strip path); with water in the same spell (or within 0.25 s in co-op) and the cloud hungry it is the steam break | yes: with water, hungry |
| **water** | - | Feeds it (+1) and it grows extra (rain: +0.05 scale); with fire in the same spell and the cloud hungry it is the steam break | yes: with fire, hungry |
| **earth** | - | A stone is caught in the vortex (+1) and thrown back crusted with hail (hail_return). Earth is lightning's counter: the deflect answer to its bolts | only by wear (kernel hits through the open eye) |
| **air** | - | Feeds it (+1) but vapour catches air: it is pushed twice as hard, puffs are stripped (the strip path) and a large air Burst disperses it (knockdown). Air disperses its steam at once | only by wear (strip 60%) |
| **ice** | frosted | Ice is cold matter: it does NOT feed it. An ice Bolt or shard entering freezes the puffs it passes into hail that falls out (vapour lost: the strip path), and the cold vapour holds less charge: it loses one stored charge (its next bolt is weaker). On a hungry cloud frost freezes the struck puffs 3 s. Chapter 3's positive tool: ice starves it | by wear (strip) and it starves it |
| **lightning** | - | Its favourite: +2 charges and an instant storm_bolt windup at the caster | no |
| **telekinesis** | gripped | Feeds it (+1); a grip on the kernel through the open eye drags the whole cloud (it follows its kernel): herd it away from the group or down to a co-op partner's steam spell | no |
| **levitation** | lifted | Feeds it (+1); it is lifted 2 m for 4 s (its downdraft cannot reach) | no |
| **metal** | - | A metal shard or blade is caught and returned (hail_return); metal props and metal-wearing wizards draw its bolts (arcs within 1.5 m) | no |
| **psychic** | - | It has no mind: psychic enters as a ripple that rings through the vapour (the puffs shiver outward), feeds it (+1) and does nothing else | no |
| **shadow** | - | Feeds it (+1); shadow pools in the underbelly and hides its node glow 3 s (you cannot read how much is coming): a mistake | no |
| **necromancy** | - | Not alive: bone shards are matter (caught and returned); a necromancy energy spell feeds it (+1) and grey wisps sink out of the underbelly | no |
| **life** | - | Feeds it (+1); life's thorns and seeds are matter (caught and returned); the vapour greens for a moment and the green rains out | no |
| **blood** | - | A blood cut entering is slowed and curved by the inflow and splashes into the puffs as red mist that rains out under it; it feeds it (+1) | no |
| **arcane** | - | Feeds it (+1); raw force punches a hole through the vapour (strip path) and stuns the vortex 0.5 s | only by wear |
| **time** | slowed | A rewind entering it undoes its previous meal (net zero charges) and does not reset the fast timer: a real starving tool. A slow zone on it halves its attacks' speed (telegraphs x2) but also its fast timer | no |
| **gravity** | heavy | Feeds it (+1); heavy pulls it down to 2.5 m for 4 s: easy to hit with the steam spell, but its downdraft lands harder (x1.3) | no |
| **space** | - | A portal swallows its bolts (they come out of the exit); a portal on its edge drinks vapour (strip path) | only by wear |
| **alchemy** | transmuted | A mixture of water and fire made by the grammar IS the steam spell; any other alchemy feeds it (+1) | yes: as the steam mixture |
| **size** | resized | Feeds it (+1); shrink makes it 0.5 for 6 s (smaller pull and smaller bolts); grow is a gift to it | no |
| **illusion** | - | A decoy draws its next storm_bolt (it reads the decoy as a wizard that fed it); the decoy spell itself does not feed it (no matter, no energy entering) | no |
| **sound** | - | Feeds it (+1) and it answers with a thunder roll; a sound wave ripples the vapour in rings; a sound Nova within 6 m strips 20% of its vapour | only by wear |
| **nature** | - | Roots and thorns are matter: caught and returned (hail_return) | no |
| **light** | - | Feeds it (+1); light glances off the rime and shows the kernel through the vapour for 2 s (aim help for the steam spell) | no |
| **animation** | - | An animated object is matter: caught and returned | no |
| **beasts** | - | A beasts summon is struck by its bolts (it reads summons as targets); a summon flying into it is caught and thrown back | no |
| **chaos** | - | Feeds it (+1); the random school's rule applies on top | via that school |
| **blades** | - | A blade passes into vapour and is caught (+1), then returned crusted (hail_return): never throw blades into it | no |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | Any Bolt is food; the steam Bolt (water and fire) on a hungry cloud is the break; a Bolt through the open eye on the kernel is the wear path. |
| **burst** | A Burst inside it feeds it once (not per puff); an air Burst under it disperses it (knockdown). |
| **beam** | A Beam feeds it once per 0.5 s held (a trap), but its storm_bolt windups still wait for the bolt's cooldown; a water Beam and a fire Beam crossing inside a hungry cloud are a steam break; an ice Beam strips it and drains a charge per 0.5 s. |
| **wall** | A Wall does not conduct: the best shelter from its bolts; it does not feed it unless the cloud drifts into it. |
| **nova** | A Nova touching it feeds it once; an air Nova under it disperses it. |
| **rune** | A rune is food only when the cloud drifts over it and triggers it; a water rune and a fire rune triggered together under a hungry cloud are a steam break. |
| **raise** | A beasts Raise summon draws its bolts; matter raised and thrown into it is caught. |
| **imbue** | An imbued wand touch cannot reach it at 4.9 m; at stoop height it counts as that school's hit (food). |

## 6. AI

A glutton with a grudge: it hits back whoever fed it, begs when starved, and arms itself with the broken room.

| state | behaviour and conditions |
| --- | --- |
| **condense** | the intro; -> hover |
| **hover** | keep 5-8 m horizontal from the target at lift; drift to keep the target under its underbelly's reach; every interval: storm_bolt if it holds charges and its cooldown is over, hail_return if it holds a solid, downdraft if the target is under it, inhale if a wizard holds a charged orb within 7 m |
| **feed** | a spell enters: +charge, grow; the feeder is the new target; start a storm_bolt windup if its cooldown is over, else queue one for the cooldown's end |
| **hungry** | unfed for fast_s: shrink, sink, slow; drift toward the nearest wizard who is drawing but stop 4 m short; no attacks at all, never the inhale |
| **dispersed** | after a knockdown-tier push: no attacks for down_s, then regroup |
| **boil** | a steam break: phase change (or death at the last break) |

- **Target:** the last wizard who fed it (it returns what it ate to its source), else the nearest wizard holding a charged orb, else the nearest; ties by the seeded RNG
- **Spacing:** 5 / 8 m. It stays above and beside, never directly over unless it means to downdraft.
- **Cover and breakables:** it has no cover of its own (it is in the sky) but it hunts conductors: its bolts arc to metal props and wet wizards; inhale pulls loose debris (broken pieces of the map) into its vortex and hail_return throws them, so a broken room arms it
- **Group:** in waves it is escorted by mirror shards (their reflected beams feed it: break the shards first); twin cells (supercell) alternate their bolts and both charge from any meal

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.25 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.4 | 1.25 | 1 | 0.8 |
| damage_k | 0.5 | 0.7 | 1 | 1.25 |
| count_k | 1 | 1 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 0.8 | 0.9 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| phases | 1 | 2 | 2 | 3 |
| moves | storm_bolt, hail_return, downdraft | storm_bolt, hail_return, downdraft, inhale | all | all |

**Boss camera.** it hovers 5-8 m away with its kernel at 4.9 m and grows to 11.5 m wide: the whole cloud need not be in frame, but every telegraph anchor is (the nodes gather on the underbelly at lift - 1.3 m x scale, the spark ladder hangs from there, the chain storm's sparks rise 1.6 m at the feet), and its top may leave the frame. Default pitch while it is the target: 4 degrees (duel default -6).

| telegraph anchor | height m | distance from the wizard m | angle from the view's centre (deg; frame +-31, margin 3) |
| --- | --- | --- | --- |
| kernel and eye (4.9 m) at 5 m | 4.9 | 5 | 11.3 |
| underbelly nodes, scale 1 (3.6 m) at 5 m | 3.6 | 5 | 2.8 |
| spark ladder's middle (2.5 m) at 3 m | 2.5 | 3 | -4.9 |
| hungry eye (3.2 m) at 4 m | 3.2 | 4 | 0.6 |
| stooped underbelly for the downdraft (1.3 m) at 1.5 m | 1.3 | 1.5 | -18.9 |
| chain storm spark column top at your feet (1.6 m) at 0.5 m | 1.6 | 0.5 | -18.4 |
| enraged underbelly, scale 1.6 (2.8 m) at 8 m | 2.8 | 8 | -3.0 |

**Pacing.** a break needs a 3 s fast and a steam spell; two breaks on normal; four on hard (the supercell's two cells). The phase enrage (90 s) is a pressure, not a timer. test_devouring_cloud_pacing runs 20 seeded bot fights per tier. Target fight length (s): trials 45 / 90; easy 90 / 150; normal 120 / 200; hard 200 / 330.

## 7. Where it appears

- **Trials, chapter 3:** the observatory roof: two mirror shards on the steps by the braziers, then the Devouring Cloud pours out of the cracked weather jar. Lesson: chapter 3 (ice, lightning, Beam): every spell is food (a Beam most of all) except ice, which starves it; stop casting until it shrinks and its eye opens, then one spell of water and fire together; earth deflects its bolts; do not release a charged orb while it inhales
- **Players vs bots** (a boss every 5th wave; its core is the prize):

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 5 | 1 / 1 / 1 | a boss wave on maps with open sky (observatory, courtyard, bridge): escorted by 1 / 2 / 3 mirror shards |
| 10 | 1 / 1 / 1 | the final wave on open maps; on hard it reaches supercell (two cells); escorted by mirror shards and star grains |

- **Deathmatch:** not eligible: a boss is a wave prize; its feeding rule would turn every duel spell into its food
- **Beasts school summon:** not a summon: bosses are never summoned (DESIGN 341)


## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **rumble** | CC0 distant thunder, shortened, low end kept (70 Hz floor) | a short rolling rumble in idle and turns |
| **crackle** | CC0 electric spark / static crackle | rising crackle under the storm_bolt windup |
| **clap** | CC0 close thunder crack, cut to the attack and two big pieces | the storm bolt's crack |
| **gulp** | synth: a low whoomp (filtered noise swell with a 75 Hz body, above L1's 70 Hz floor); Guy's A/B before it ships | a short gulp each time it feeds |
| **hail** | CC0 hail / gravel on tile | a hiss of sleet as a caught solid crusts |
| **downdraft** | CC0 wind gust burst + rain splash | a heavy whoosh and a slap of rain |
| **inhale** | CC0 wind rising (filtered, no reverse effect) | a rising suck of air |
| **hungry** | synth: a hollow low drone (band-passed noise), not tuned, in 0.6 s swells with half tails (L1); Guy's A/B before it ships | a thin hollow drone while it starves |
| **steam** | CC0 steam hiss + kettle burst | the break: a big hiss and a rain sheet |
| **kernel** | CC0 ice cracking | a sharp ice crack on kernel hits |
| **death** | CC0 thunder roll fading + rain | a long roll that thins into rain |

| cue | anticipation | release | impact | dissipation | layers (matter) |
| --- | --- | --- | --- | --- | --- |
| **charge_nodes** | a node lights where a spell entered and drifts inward | the node settles in the vapour, glowing in the eaten school's colour and sigil shape | - | spent nodes go out with a flicker when it fires | school-coloured light; the school's sigil shape in voxels; vapour scattering the glow |
| **storm_ladder** | the nodes drift down to the underbelly and it glows from inside in their colours; a dotted spark ladder hangs toward the target, tracking | the ladder freezes (lock), then the real lightning Bolt | the bolt's own impact (the spell executor's) | the underbelly kicks up, the puffs puff out and spring back; ozone haze | inner glow in node colours; spark beads; the lightning spell; haze |
| **rain_curtain** | it stoops; the underbelly bulges; a curtain of rain begins to fall in a 3 m circle and wet rings spread on the floor | the microburst: rain sheets blast outward | loose things fly, wizards are soaked (robes darken and drip) | puddles stay 6 s and conduct | rain streaks; wet floor rings; splash crowns; puddles |
| **inhale_spiral** | mist streams spiral inward; debris lifts; a held orb stretches on the wand tip | the pull (1.5 s) | debris swirls into the vortex and orbits | the vortex slows; caught debris stays orbiting for hail_return | mist streams; rising rubble; the stretched orb; orbit trails |
| **hail_crust** | the caught solid stops orbiting, turns to the target and crusts white | thrown with a vortex whip and a mist streamer | it lodges or bounces as itself plus hail | hail chips melt on the floor | the real solid; hail crust voxels; mist streamer; melting chips |
| **spark_columns** | arcs crawl down the cloud; at each target's feet a 1 m sigil scorches into the floor and a 1.6 m column of sparks rises from it | three bolts 0.2 s apart | each bolt's own impact | the sigils stay as scorch scars 3 s | crawling arcs; scorched floor sigil; spark column; scar |
| **eye** | starved, the vortex slows and the rim light thins | the eye opens on the pale kernel (the 'now' tell) | - | it closes when fed | thinning vapour; the kernel's pale rime; the dark eye wall |
| **steam_break** | the water-and-fire spell enters the open eye | a white steam burst from the eye outward | rain sheets fall; the cloud shrinks and darkens | steam drifts 2 s, the floor is wet | steam; rain sheets; shrinking vapour; wet floor |
| **hit_reaction** | - | a dimple puckers at the entry point | mist bursts out of the far side, the struck puff recoils out of the ring | the mist re-merges in 4 s | dimple; mist burst; recoiling puff |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10; round 2: aim lock on every aimed attack, enrage never shortens a telegraph, spring periods, wear reachable under the guard, poise lines by the tier, framing angles, signatures unique |
| test_devouring_cloud (gate, to build) | `test_every_spell_feeds` | each spell entering adds one charge (lightning two), capped at 4; scale = 1 + 0.11 x charges within 0.02 |
| test_devouring_cloud | `test_hungry_after_fast` | unfed for 3.0 s it shrinks to 0.75 within 1 s and opens its eye; a feeding at 2.9 s resets the timer |
| test_devouring_cloud | `test_steam_break` | hungry + a water-and-fire spell (drawn through the recognizer) changes phase; the same spell on an awake cloud adds 2 charges; co-op water and fire 0.2 s apart break it, 0.3 s apart do not; hard needs exactly 4 breaks (1 + 1 + the two cells) |
| test_devouring_cloud | `test_matter_returns` | an earth Bolt's 1.8 kg stone is caught, orbits 1.2 s and is thrown back as the same solid body at 14 m/s (momentum 1.2 x m x 14 = 30.2 N s within 5%) |
| test_devouring_cloud | `test_inhale_bends_aim` | a charged orb held 1.5 s within 7 m during the inhale has its aim ray bent toward the cloud (<= 15 degrees) and stays on the wand; a spell released then curves into it and adds a charge; at 7.5 m nothing bends |
| test_devouring_cloud | `test_storm_bolt_real_cast` | the storm bolt is a lightning CastEvent with power 1 + 0.25 x charges, aimed at the last feeder; the aim stops tracking 0.3 s before release |
| test_devouring_cloud | `test_wear_kernel` | Bolts on the kernel through the open eye crack it without adding charges; at 50% kernel cells it breaks |
| test_devouring_cloud | `test_deterministic` | two runs with the same seed give the same targets, charges and phase times |
| test_devouring_cloud | `test_feed_windup_interval` | a fire Beam held 4 s on it feeds it every 0.5 s but starts at most one storm_bolt windup per 4.0 s cooldown |
| test_devouring_cloud | `test_hungry_never_pulls` | while hungry it never starts an inhale and never comes within 4 m of a wizard; a steam spell then breaks it |
| test_devouring_cloud | `test_wet_lock_and_arcs` | after a downdraft wets the target, the storm bolt's ladder locks 0.5 s before release; its jump never goes to its own target, only to another wet wizard within 1.5 m of the line |
| test_devouring_cloud | `test_ice_starves` | an ice Bolt entering adds no charge, removes one and strips the puffs it passes |
| test_devouring_cloud | `test_poise` | a medium fire bolt rocks it; a great charged air bolt disperses it; a second dispersal within 8 s does not happen; one interrupt per 3 s |
| test_devouring_cloud | `test_reacts_to_every_school` | each of the 28 schools entering produces within 0.1 s a dimple, a mist burst out of the far side, a puff push and its status visual |
| test_devouring_cloud | `test_framing` | every camera anchor of section 6 projects inside the frame (3 degree margin) at the listed distances |
| test_devouring_cloud | `test_devouring_cloud_pacing` | 20 seeded bot fights per tier: the median length is inside pacing.target_s |
| test_devouring_cloud | `test_lookdev_de_rendered` | on a rendered frame (bloom on) the nodes of air, arcane and light are told apart by shape at 12 m (a shape classifier on the crop) and the body keeps Delta E >= 10 |

| shot | what it must show |
| --- | --- |
| cloud_feed_12m | from 12 m: three spells of three schools enter, three nodes light in their colours, the cloud swells each time |
| cloud_storm_bolt | the nodes gathering, the spark ladder, the lock, the bolt at the feeder |
| cloud_hail_return | an earth Bolt caught in the eye, crusting white and thrown back |
| cloud_hungry_steam | starved: shrink, the eye opening on the kernel, then the water-and-fire spell and the steam break |
| cloud_inhale_orb | a wizard holding a charged orb during the inhale: the orb stretching and the aim line bending, then a release that curves into the cloud |
| cloud_death_rain | the last break: steam, rain over the room, the kernel falling |
| cloud_telegraphs_12m | every attack's telegraph from the real 12 m duel camera at the AI's spacing, in colour, greyscale and the three colour-blind modes |
| cloud_hit_reactions | fire, air, earth, ice and lightning entering: the dimple, mist burst, puff recoil, node or hail answer for each |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 388-412; creature_rig.gd 177-201): a lightning bolt with power 1 + 0.25 per charge (max 4); every spell feeds and triggers a windup; 3 s unfed -> hungry; one water-and-fire spell kills it; growth by visual scale and resized colliders.
- Kept: the feeding numbers (per_charge, charge_cap, fast), the instant windup on feeding, the water-and-fire answer.
- New: solids are caught and returned (hail_return), downdraft and inhale (round 1: the orb steal; round 2: the aim bend), chain storm, phases (2 breaks on normal, the twin supercell on hard), dispersal knockdown, the kernel wear path, co-op steam within 0.25 s, charge nodes in the eaten schools' colours.
- Palette: violet vortex -> slate vapour with a pale kernel.
- Round 2: the inhale bends instead of stealing; hungry never inhales; feeding windups respect the cooldown; wet targets get a 0.5 s lock and its jumps skip the target; ice starves it; poise, reactions, camera, pacing, node sigil shapes, rich VFX phases; hard = 4 breaks.

## 11. Round 2: answers to the critique of 0ffb091

Each finding of the adversarial critique that touches this boss, and what changed (or why not).

| # | finding | answer |
| --- | --- | --- |
| 3 | motor numbers in the wrong units | the cloud has no hinges: puff springs (k 60 N/m on 4.5 kg, period 1.72 s) and rate caps on every pose channel are given in section 2 |
| 4 | downdraft wetting + storm bolt arcs make the dodge impossible; chain circles track? | the bolt never jumps to its own target, only to another wet wizard; a wet target gets a 0.5 s lock; the chain storm's spots are committed when the arcs start |
| 9 | flat rain ring and foot circles | a falling rain curtain with wet rings and splashes; spark columns over scorched sigils; every cue in four phases with layers |
| 10 | underbelly and nodes above the frame | boss camera pitch +4; every anchor's angle in section 6; the cloud's top may leave the frame, no tell lives there |
| 12 | the solution can be eaten; feeding windups ignore the cooldown; hard break count | the inhale no longer steals (it bends the aim); a hungry cloud never inhales and keeps 4 m; feeding windups wait for the cooldown; hard is exactly 4 breaks |
| 13 | nodes and kernel colours too close | nodes carry their school's sigil shape; kernel_core 27 from metal; the kernel's emissive glow is removed (lit by value); rendered-frame test |
| 14 | no poise | three levers (energy into a puff, caught matter, blast) with examples; 3 s interrupt and 8 s dispersal cooldowns |
| 17 | chapter 3 schools are all traps | ice is now a positive tool: cold matter does not feed it, drains a charge and strips vapour |
| 19 | every spell is physical | mechanic.entry: spells are slowed and bent by the inflow, push the puffs, and then each school's matter does its own thing (fire splashes, lightning jumps to the kernel, blood splashes as red mist) |
| 20 | no pacing | target lengths per tier and a seeded bot test |
| L | gulp 60 Hz, drone tails; storm_fire and hail_throw lack follow-through; hail 1.6 kg; orb steal duplicates two creatures | 75 Hz gulp and half-tail drone for Guy's A/B; underbelly kick and puff-out, vortex whip; the stone is 1.8 kg (J 30.2); the steal is gone (the pull bends the aim) |
