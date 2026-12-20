# Devouring Cloud (chapter 3 boss)

Detailed, buildable design. Data: `data/creatures/bestiary/devouring_cloud.json`. DESIGN.md: boss table row "הענן הבולע" ("a storm cloud that grows from every spell that enters it; it returns what it swallowed as lightning; starve it, then cast water and fire together so it falls apart into steam") and the Hebrew summary "הענן הבולע: התכנון המפורט". Disrupts: **resources and restraint** (what you spend, and the spell waiting at your wand tip).

**Shared terms (the same in the four boss designs of this group; they extend the chapter 1-4 terms).**

- **Knockback.** Every hit on a boss goes through the KnockbackModel (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast
  7.0, school push factor, blast falloff) with the boss's own mass; its `knock.tier_dv` = [stagger, knockdown, fly] picks the
  tier. A boss is big, so most hits only **rock** a part (a hinge flinch scaled by the part's share of the push); a stagger
  **interrupts any telegraph** (the attack is lost, its cooldown restarts at half). Each boss has its own **knockdown** (a reel,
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


## 1. Concept, silhouette and readability

The observatory kept a weather jar for the lightning class; a misfired spell cracked it and the bottled storm learned that spells are food. A slate thunderhead turning round an eye, a hail kernel at the centre. Not a storm god or an elemental of legend: it has no face and no limbs, only appetite.

- **Size:** 8.0 x 8.3 x 5.2 m at scale 1 (402 px at 12 m); it grows to 1.44 at four charges and shrinks to 0.75 starved.
- **Readability:** the body is unsaturated slate (it never competes with spells); the moonlit rim separates it from the night sky; **what it ate is visible**: each stored charge is a glowing node in that school's colour, so the player reads how much lightning is coming and who fed it. Starved, its eye opens on the pale kernel: the moment to strike.
- **Colour rules:** the violet and magenta of the first model are gone (they read as telekinesis, shadow and chaos); only the charge nodes and its real lightning bolts wear school colours, and they mean those schools.

| role | colour | kind |
| --- | --- | --- |
| underbelly | `#1c2028` | body |
| vapour_dark | `#2a303c` | body |
| vapour | `#3e4656` | body |
| vapour_mid | `#58627a` | body |
| vapour_light | `#8a94a8` | body |
| moon_rim | `#c4ccd8` | body |
| rain | `#6a7a90` | body |
| kernel | `#b8d0e0` | body |
| kernel_core | `#7f9bb8` | body |
| kernel_glow | `#d8e8f4` | body |
| hail | `#cfdbe6` | body |
| steam | `#b4b8bc` | body |
| charge_nodes | each stored charge is a glowing node in the colour of the school it ate (data/schools.json): the colour means that school | magic (reserved meaning) |
| discharge | its returned bolts are real lightning spells: they wear lightning's colour because they are lightning | magic (reserved meaning) |

## 2. Body plan and rig

135 kg: a dense hail kernel (75 kg, the root body, gravity off while it lives) with twelve vapour puffs on soft springs around it (54 kg) and a thin anvil on top. The vortex is a tangential force on the puffs, so pushes scatter them for real and they spiral back. Vapour is not solid: spell matter entering it is not stopped by vapour but **caught** by the vortex.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **kernel** | 75 | the root body at the eye; gravity off while the storm lives (lift 4.9 m) | a 0.55 m ball of layered hail: a clear ice shell, milky rime, and a cold blue-white seed of compressed storm at the centre (the core) | never severed; it cracks (a crater by hit) only when hit through the open eye (hungry) or by the wear path; at 50% cells the cloud is forced to break |
| **puff_x12** | 54 | soft 6DOF springs to the kernel (linear k 60 N/m, the vortex is a tangential force, they orbit freely) | dense grey vapour voxels to the centre of each puff (never a shell), rain-heavy darker cores in the lower puffs | a hit blows vapour voxels off as real drifting mist pieces that re-merge in 4 s unless air or heat disperses them; a puff blown 3 m away is lost for the phase |
| **anvil** | 6 | spring to the top puffs | thin ice-crystal vapour, moonlit | blown off by any air hit; it regrows at the next feeding (cosmetic, it marks the top) |

**Never hollow:** never hollow: dense vapour to the centre of every puff, a dark rain shaft spiralling into the eye, and the hail kernel at the eye: clear ice over milky rime over the storm seed; a hit opens onto vapour, a kernel crater onto rime and then the glowing seed

**Wounds:** vapour voxels torn off drift as mist and re-merge; on the kernel, hail chips fall as real ice pieces and the seed's light leaks from the crater

**Remains:** it rains out: a 2 s shower wets the floor under it (puddles that conduct and slow), a drifting haze for 6 s, and the cracked kernel falls and lies as a hail ball (the storm seed inside is the core); trial: the storm seed flies to the book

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
| **storm_fire** | 0.15 | a real lightning cast through the spell executor from the underbelly | 0 s gather; 0.15 s rest | every node spent goes out; flash and clap |
| **hail_windup** | 0.6 | the caught solid stops orbiting and points at the target, hail crust thickening | 0 s rest; 0.6 s gather | a hiss of sleet |
| **hail_throw** | 0.1 | physics: the crusted solid is released at 14 m/s as a real body | 0 s gather; 0.1 s rest | a whoosh |
| **downdraft_windup** | 0.7 | keyed stoop over the target; the underbelly bulges down; a ring of rain darkens the floor 3 m across | 0 s rest; 0.7 s stoop | wind rising |
| **downdraft** | 0.3 | a blast from the underbelly downward and outward (a real blast through the knockback model) | 0 s stoop; 0.3 s burst | rain sheets out; loose things fly |
| **inhale_windup** | 0.6 | keyed inhale: the vortex spins up, streams of mist spiral inward, loose chunks begin to drift toward it | 0 s rest; 0.6 s inhale | a rising wind |
| **inhale** | 1.5 | a pull force on wizards and loose bodies within 7 m toward the point under it | 0 s inhale; 1.5 s rest | debris swirls; a held charged orb within 7 m stretches toward it |
| **chain_windup** | 1 | keyed gather at full size; every node flares; three arcs crawl down to the floor at the targets' feet | 0 s rest; 1 s gather | a deep rolling rumble |
| **chain** | 0.6 | three real lightning casts 0.2 s apart | 0 s gather; 0.6 s rest | flash, flash, flash |
| **recover** | 0.6 | back to rest | 0 s any; 0.6 s rest | the vortex settles |
| **hurt** | 0.15 / 0.4 | physics impulse on the struck puff + vapour voxels blown off on the far side |  | by strength: a wisp torn (rock), a puff knocked out of the ring that swings back (stagger), a hole punched through (bigger); by direction: mist streams out away from the hit |
| **stagger** | 0.5 | the vortex stalls (spin to 0 for 0.3 s), the puffs wobble on their springs |  | the telegraph in progress is lost; the nodes flicker |
| **knockdown** | 1.5 | physics: dispersal - the puffs are blown 2 m apart (spring k x0.1), the kernel hangs exposed | 0 s dispersed | mist everywhere; the kernel glints |
| **getup** | 1 | regroup: the springs return to full k and the puffs spiral back in | 0 s dispersed; 1 s rest | a rumble that rises back |
| **hungry** | while starved | special: no feeding for fast_s: it shrinks to hungry_scale over 1 s, sinks to hungry_lift_m, the vortex slows, the eye opens wide on the kernel | 0 s rest; 1 s hungry | the nodes dim, the rim light thins, wisps fray; a low hollow drone; it drifts toward whoever is drawing |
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

## 4. Attacks

Five moves. Lightning is cast for real through the spell executor (it pushes by its own momentum); the hail return is the very solid it caught; the downdraft is a real blast; the inhale is a force.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **storm_bolt** | 0.8 s: the glowing nodes drift to the underbelly facing you and it glows from inside in their colours; a dotted spark ladder hangs toward you and stops tracking 0.3 s before the strike | 0-13 m; a real lightning Bolt from the underbelly at the last feeder (else the nearest) | active 0.15 s, recover 0.6 s | a real lightning Bolt through the spell executor, power 1 + 0.25 per stored charge (1.0-2.0); it arcs to a metal prop or a wet wizard within 1.5 m of its line; it spends all charges | as_spell (a lightning Bolt of power 1-2: rock to stagger by its own momentum) | sidestep after the ladder stops tracking (0.3 s); earth's counter symbol within the deflect window; Ward; a Wall (it does not conduct); cover | 4 | the ladder locks 0.3 s before the strike, so a wizard who finishes his glyph and moves can still dodge; a stagger by a powered bolt cancels the stroke | squall, thunderhead, supercell |
| **hail_return** | 0.6 s: the stone, shard or blade it caught stops orbiting in the eye, turns to point at you and crusts white with hail | 0-12 m; the caught solid itself, thrown straight | active 0.1 s, recover 0.5 s | the solid it caught comes back as itself plus hail: J = 1.2 x its mass x 14 m/s (a medium earth bolt's 1.6 kg stone: blunt J 27); it lodges or bounces by the solid-matter rule | rock (J 27 N s point: dv 0.91 m/s) | do not feed it matter; sidestep; Ward; Wall; hit the crusted solid in the eye (it falls) | 2 | it is your own spell coming back: the lesson is that matter is food too | squall, thunderhead, supercell |
| **downdraft** | 0.7 s: it stoops over you, the underbelly bulges down and a ring of rain darkens the floor 3 m across under it | 0-6 m; a 3 m circle under it | active 0.3 s, recover 0.8 s | a microburst: a blast of wind and rain (J 22, radius 3 m) that wets everyone inside for 6 s (wet wizards take lightning x1.5 and the storm bolt arcs to them) | knockdown (J 22 N s at the centre, falling off to 0 at 3.0 m: dv 2.60 m/s) | leave the dark ring; Ward (half); a fire hit dries you (steam puff) | 7 | a knockdown at the centre cancels the stroke; the wetting sets up its next storm bolt: read the pair | squall, thunderhead, supercell |
| **inhale** | 0.6 s: the vortex spins up, mist streams spiral inward and loose debris starts drifting toward it | 0-7 m; a pull toward the point under it, 7 m round | active 1.5 s, recover 0.6 s | no hit: a pull of 3 m/s2 on wizards and loose bodies for 1.5 s (they slide, they can walk against it at half speed); a charged orb held at a wand tip within 7 m for 0.5 s of the pull is torn off and eaten (it feeds) | none (a pull force, not a blow) | fire your charged spell before the pull (not into it) or hold no orb near it; walk out past 7 m; hold onto cover (a wizard touching a wall or pillar is not pulled) | 9 | the draw-then-aim disruption: it steals a spell waiting at the wand tip; draw away from it and fire at once | squall, thunderhead, supercell |
| **chain_storm** | 1 s: at full charge it swells, every node flares and three arcs crawl down to the floor at the targets' feet (each foot circle 1 m) | 0-13 m; three real lightning Bolts 0.2 s apart at up to three wizards (or three at one) | active 0.6 s, recover 1 s | three lightning Bolts of power 1.25 through the spell executor; each arcs to metal and wet wizards | as_spell (three lightning Bolts of power 1.25) | leave the arc circle at your feet; Ward; earth counter on the first; cover | 12 | the first strike's stagger cancels a stroke; the circles at the feet are the tell | thunderhead, supercell |

## 5. Mechanic, phases and school reactions

**What it disrupts:** resources and restraint: every spell you cast into it is food, and a charged spell held near it is stolen

**How the player beats it:** stop feeding it for fast_s (3 s) until it shrinks and its eye opens, then land ONE spell carrying both water and fire (a steam mixture, either order) or, in co-op, a water and a fire spell within 0.25 s: it boils apart; repeat for each phase

**Phases.** Squall -> thunderhead (after the first steam break: smaller, darker, lower, faster) -> on hard a supercell of two twin cells that share every meal, so the whole team must go quiet together.

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **squall** | the intro ends | storm_bolt, hail_return, downdraft, inhale | interval 4.0 s; every feeding triggers a storm_bolt windup at once (beasts/chapter1 behaviour kept) | lift 4.9 m, 1.3 m/s; hungry after 3 s unfed |
| **thunderhead** | the first steam break | storm_bolt, hail_return, downdraft, inhale, chain_storm | interval x0.85 | re-formed at 60% vapour, darker and lower (lift 3.8 m), 2.0 m/s, hungry after 3.5 s; pull_m x1.5 |
| **supercell** | hard only: the second steam break | storm_bolt, hail_return, downdraft, inhale, chain_storm | two cells, each on its own interval, offset by half | it splits into two cells of half mass; a spell fed to either charges BOTH; each must be starved and steamed (the twin starve) |

- **Puzzle (Guy's decision, kept):** DESIGN: 'a storm cloud that grows from every spell that enters it; it returns what it swallowed as lightning; starve it, then cast water and fire together so it falls apart into steam'. Kept: every spell feeds it, its lightning is fed by what it ate, starving opens it, water and fire together break it; phases add a second (and on hard a third) break
- **Guarded parts:** the kernel is guarded except through the open eye of a hungry cloud (a wrong answer while it is awake is simply food)
- **Wear (players vs bots):** hits on the kernel through the open eye (hungry) crack it without counting as food, but wake it (the fast timer restarts); the kernel at 50% cells forces a break; air and heat that strip 60% of its vapour make it hungry at once
- **breaks by tier (trials / easy / normal / hard):** 1 / 2 / 2 / 3
- **Enrage:** after 90 s in a phase, or 4 charges held 10 s: it swells to scale 1.6, chain_storm every 6 s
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
| **ice** | frosted | Feeds it (+1); its hail_return gets ice shards; on a hungry cloud frost freezes the struck puffs 3 s (they fall as hail chunks: vapour lost) | only by wear |
| **lightning** | - | Its favourite: +2 charges and an instant storm_bolt windup at the caster | no |
| **telekinesis** | gripped | Feeds it (+1); a grip on the kernel through the open eye drags the whole cloud (it follows its kernel): herd it away from the group or down to a co-op partner's steam spell | no |
| **levitation** | lifted | Feeds it (+1); it is lifted 2 m for 4 s (its downdraft cannot reach) | no |
| **metal** | - | A metal shard or blade is caught and returned (hail_return); metal props and metal-wearing wizards draw its bolts (arcs within 1.5 m) | no |
| **psychic** | - | It has no mind: psychic feeds it (+1) and does nothing else | no |
| **shadow** | - | Feeds it (+1); shadow hides its node glow 3 s (you cannot read how much is coming): a mistake | no |
| **necromancy** | - | Not alive: necromancy feeds it (+1) and does nothing else | no |
| **life** | - | Feeds it (+1); nothing to heal in a storm | no |
| **blood** | - | Feeds it (+1); a blood cut passes through vapour | no |
| **arcane** | - | Feeds it (+1); raw force punches a hole through the vapour (strip path) and stuns the vortex 0.5 s | only by wear |
| **time** | slowed | A rewind entering it undoes its previous meal (net zero charges) and does not reset the fast timer: a real starving tool. A slow zone on it halves its attacks' speed (telegraphs x2) but also its fast timer | no |
| **gravity** | heavy | Feeds it (+1); heavy pulls it down to 2.5 m for 4 s: easy to hit with the steam spell, but its downdraft lands harder (x1.3) | no |
| **space** | - | A portal swallows its bolts (they come out of the exit); a portal on its edge drinks vapour (strip path) | only by wear |
| **alchemy** | transmuted | A mixture of water and fire made by the grammar IS the steam spell; any other alchemy feeds it (+1) | yes: as the steam mixture |
| **size** | resized | Feeds it (+1); shrink makes it 0.5 for 6 s (smaller pull and smaller bolts); grow is a gift to it | no |
| **illusion** | - | A decoy draws its next storm_bolt (it reads the decoy as a wizard that fed it); the decoy spell itself does not feed it (no matter, no energy entering) | no |
| **sound** | - | Feeds it (+1) and it answers with a thunder roll; a sound Nova within 6 m strips 20% of its vapour | only by wear |
| **nature** | - | Roots and thorns are matter: caught and returned (hail_return) | no |
| **light** | - | Feeds it (+1); a light flash shows the kernel through the vapour for 2 s (aim help for the steam spell) | no |
| **animation** | - | An animated object is matter: caught and returned | no |
| **beasts** | - | A beasts summon is struck by its bolts (it reads summons as targets); a summon flying into it is caught and thrown back | no |
| **chaos** | - | Feeds it (+1); the random school's rule applies on top | via that school |
| **blades** | - | A blade passes into vapour and is caught (+1), then returned crusted (hail_return): never throw blades into it | no |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | Any Bolt is food; the steam Bolt (water and fire) on a hungry cloud is the break; a Bolt through the open eye on the kernel is the wear path. |
| **burst** | A Burst inside it feeds it once (not per puff); an air Burst under it disperses it (knockdown). |
| **beam** | A Beam feeds it once per 0.5 s held (a trap); a water Beam and a fire Beam crossing inside a hungry cloud are a steam break. |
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
| **hover** | keep 5-8 m horizontal from the target at lift; drift to keep the target under its underbelly's reach; every interval: storm_bolt if it holds charges, hail_return if it holds a solid, downdraft if the target is under it, inhale if a wizard holds a charged orb within 7 m |
| **feed** | a spell enters: +charge, grow, and start a storm_bolt windup at the feeder (the feeder is the new target) |
| **hungry** | unfed for fast_s: shrink, sink, slow; drift toward the nearest wizard who is drawing (it begs to be fed); no attacks except inhale |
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

## 7. Where it appears

- **Trials, chapter 3:** the observatory roof: two mirror shards on the steps by the braziers, then the Devouring Cloud pours out of the cracked weather jar. Lesson: chapter 3 (ice, lightning, Beam): every spell is food (a Beam most of all); stop casting until it shrinks and its eye opens, then one spell of water and fire together; earth deflects its bolts; do not hold a charged orb near it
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
| **gulp** | synth: a low whoomp (filtered noise swell with a 60 Hz body) | a short gulp each time it feeds |
| **hail** | CC0 hail / gravel on tile | a hiss of sleet as a caught solid crusts |
| **downdraft** | CC0 wind gust burst + rain splash | a heavy whoosh and a slap of rain |
| **inhale** | CC0 wind rising (filtered, no reverse effect) | a rising suck of air |
| **hungry** | synth: a hollow low drone (band-passed noise), not tuned | a thin hollow drone while it starves |
| **steam** | CC0 steam hiss + kettle burst | the break: a big hiss and a rain sheet |
| **kernel** | CC0 ice cracking | a sharp ice crack on kernel hits |
| **death** | CC0 thunder roll fading + rain | a long roll that thins into rain |

| cue | what it looks like |
| --- | --- |
| **charge_nodes** | glowing nodes in the eaten schools' colours inside the vapour: count and colour readable at 12 m (each node 0.35 m) |
| **spark_ladder** | a dotted ladder of sparks from the underbelly toward the target during the storm_bolt windup; it freezes 0.3 s before the strike |
| **rain_ring** | a ring of rain darkening the floor under it before the downdraft |
| **inhale_streams** | mist streams spiralling in; debris drifting toward it |
| **eye** | starved, the vortex slows and the eye opens on the pale kernel (the 'now' tell) |
| **steam_break** | a white steam burst from the eye, rain sheets, the cloud shrinks and darkens |
| **mist_pieces** | vapour voxels torn off by hits drift as mist and re-merge |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10 |
| test_devouring_cloud (gate, to build) | `test_every_spell_feeds` | each spell entering adds one charge (lightning two), capped at 4; scale = 1 + 0.11 x charges within 0.02 |
| test_devouring_cloud | `test_hungry_after_fast` | unfed for 3.0 s it shrinks to 0.75 within 1 s and opens its eye; a feeding at 2.9 s resets the timer |
| test_devouring_cloud | `test_steam_break` | hungry + a water-and-fire spell (drawn through the recognizer) changes phase; the same spell on an awake cloud adds 2 charges; co-op water and fire 0.2 s apart break it, 0.3 s apart do not |
| test_devouring_cloud | `test_matter_returns` | an earth Bolt's stone is caught, orbits 1.2 s and is thrown back as the same solid body at 14 m/s (momentum 1.2 x m x 14 within 5%) |
| test_devouring_cloud | `test_inhale_steals_orb` | a charged orb held 0.5 s within 7 m during inhale is torn off and adds a charge; at 7.5 m it stays |
| test_devouring_cloud | `test_storm_bolt_real_cast` | the storm bolt is a lightning CastEvent with power 1 + 0.25 x charges, aimed at the last feeder; the aim stops tracking 0.3 s before release |
| test_devouring_cloud | `test_wear_kernel` | Bolts on the kernel through the open eye crack it without adding charges; at 50% kernel cells it breaks |
| test_devouring_cloud | `test_deterministic` | two runs with the same seed give the same targets, charges and phase times |

| shot | what it must show |
| --- | --- |
| cloud_feed_12m | from 12 m: three spells of three schools enter, three nodes light in their colours, the cloud swells each time |
| cloud_storm_bolt | the nodes gathering, the spark ladder, the lock, the bolt at the feeder |
| cloud_hail_return | an earth Bolt caught in the eye, crusting white and thrown back |
| cloud_hungry_steam | starved: shrink, the eye opening on the kernel, then the water-and-fire spell and the steam break |
| cloud_inhale_orb | a wizard holding a charged orb pulled off his wand into the vortex |
| cloud_death_rain | the last break: steam, rain over the room, the kernel falling |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 388-412; creature_rig.gd 177-201): a lightning bolt with power 1 + 0.25 per charge (max 4); every spell feeds and triggers a windup; 3 s unfed -> hungry; one water-and-fire spell kills it; growth by visual scale and resized colliders.
- Kept: the feeding numbers (per_charge, charge_cap, fast), the instant windup on feeding, the water-and-fire answer.
- New: solids are caught and returned (hail_return), downdraft and inhale (the orb steal: the draw-then-aim disruption), chain storm, phases (2 breaks on normal, the twin supercell on hard), dispersal knockdown, the kernel wear path, co-op steam within 0.25 s, charge nodes in the eaten schools' colours.
- Palette: violet vortex -> slate vapour with a pale kernel.
