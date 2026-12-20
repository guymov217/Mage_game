# Ink Whale (chapter 5 boss)

Detailed, buildable design. Data: `data/creatures/bestiary/ink_whale.json`. DESIGN.md: boss table row "לווייתן הדיו" ("an ink creature that swims inside the walls and the floor; it rises from ink blots; seal blots with ice or fire until one opening is left, and wait for it there") and the Hebrew summary "לווייתן הדיו: התכנון המפורט". Disrupts: **timing and the aim phase** (draw early, hold, release at the breach).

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

The founding ink of the academy seeped into the cisterns under the scriptorium; the margin drawing of a whale on the bestiary's first page gave it a shape. It swims in a sheet of ink under the floor and inside the walls and rises through ink blots. It is the ink drops' great ancestor: their golden line is its script. Not a sea monster of legend: brush-stroke fins, gilt script, a paper-white eye.

- **Size:** 7.0 m long (340 px at 12 m); the model with splash and pool is 8.7 x 8.6 x 5.7 m.
- **Readability:** a blue-black ink body against the night floor would vanish, so its accent is bright: the gilt script on its flanks (it flows toward the blowhole before a spout), the pale eye and the white splash crowns. Under the floor its **wake** is the read: tiles lifting and ink welling along its path.
- **Colour rules:** the first model's bright blue read as the water school; it is now the ink drops' blue-black with gilt.

| role | colour | kind |
| --- | --- | --- |
| ink_black | `#0e1224` | body |
| ink | `#141936` | body |
| ink_sheen | `#2c3a78` | body |
| belly | `#3a4468` | body |
| spray | `#4a5890` | body |
| script | `#ead9a0` | body |
| script_glow | `#f2d48e` | body |
| eye | `#ffcf9a` | body |
| eye_dark | `#070914` | body |
| pool | `#0a0d1c` | body |
| dried | `#2a2622` | body |
| frozen | `#33476e` | body |
| seal_marks | a sealed pool shows the school that sealed it: frost-white ice lid (ice), a cracked crust with ember glow (fire), a stone plug (earth): the colours mean those schools | magic (reserved meaning) |
| spout | its spout is a real water spell carrying ink: water's colour shows at the jet's core | magic (reserved meaning) |

## 2. Body plan and rig

1600 kg: a hinged chain of ink segments (head, three body segments, flukes) with two fins and a dorsal, and the First Letter (its gilt heart, the core) inside the chest. It moves by a lift and swim drive with colliders always on: it never teleports and never hides by switching its body off. Ink cannot be severed through (it closes over) but fins and flukes come off as great ink drops that crawl.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **head** | 420 | the root body (it is driven by a lift and swim drive; gravity on when out of the ink) | ink to the core, thickening to a dark gel at the centre; the eye a 3x3x3 paper-white resin bead with a dark pupil | never severed; the eye goes dark at 60% of its cells (its aim error +10 degrees); a cut through ink closes over in 0.5 s leaving a gilt seam |
| **body_1** | 380 | hinge (pitch +-0.5, yaw +-0.3) to the head, kp 6000 / kd 500 | ink to the core, gilt script at 1 voxel depth | not severed (ink closes); dents and splashes |
| **body_2** | 320 | hinge (pitch +-0.6, yaw +-0.35) to body_1, kp 4500 | as body_1 | as body_1 |
| **body_3** | 220 | hinge (pitch +-0.7, yaw +-0.4) to body_2, kp 3200 | as body_1 | as body_1 |
| **flukes** | 120 | hinge (pitch +-0.9) to body_3, kp 2200 (the tail slap) | ink with a stiff brush-stroke edge | two stages (blades or a great earth or ice bolt in the tail slap's recover): it falls as a great ink drop that crawls (the ch1 creature, counted in the cap); no tail slap after |
| **fin_near** | 40 | hinge (roll +-0.8) to body_1 | brush-stroke ink | one stage by blades, two by others: it falls as an ink drop that crawls away |
| **fin_far** | 40 | hinge (roll +-0.8) to body_1 | brush-stroke ink | as fin_near |
| **dorsal** | 30 | fixed to body_2 | brush-stroke ink | cut in one stage by blades (cosmetic: it marks the wake) |
| **first_letter** | 30 | fixed inside body_1 (its heart) | a gilt letter of solid gold-ink resin, the first letter ever written at the academy | never; it is the core it drops |

**Never hollow:** never hollow: ink to the core in every segment, thickening to a dark gel at the centre, gilt script a voxel under the skin, the First Letter (gilt resin) in the chest; a hit opens onto glossy ink that wells and closes over

**Wounds:** hits dent the ink (squash) and splash the lost voxels as ink stains and droplets (the ink drops' rule: liquid, never chunks); frozen ink chips as dark ice; dried ink flakes

**Remains:** it collapses into a wave of ink that spreads over the floor and drains into the last pool, leaving stains; the First Letter floats on the pool (the core); trial: the letter flies to the book

## 3. Animation set

Keyed poses on the segment hinges with procedural secondary motion: the InkSurface squash and ripple of the ink drops on every segment, fins sculling, the gilt script flowing. Under the floor the animation is the world's: the wake through the tiles. Its knockdown is a **beaching** (only while it is up), its getup the flop back into the pool.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 2 / 5 | it is under the floor: only the ink veins between the tiles pulse dark-blue above it; the open pools' surfaces breathe (a slow 0.3 Hz swell) and bubble now and then | 0 s level | variation: 1 in 3 idles a fluke tip breaks the surface of a pool and slips back; 1 in 4 a long low call rises from under the floor |
| **swim** | while swimming | under the floor at 4 m/s along the ink veins: the wake - floor tiles over it lift 2 cm and settle, ink wells up in their joints and the dorsal's ripple runs on the surface of the veins | 0 s level | tiles click; the wake curves as it turns; it is the tell for which pool it heads to (1.0 s) |
| **turn** | 0.5 | submerged: the wake curves (yaw 3 rad/s); surfaced: the body yaws on its hinges, the head leading | 0 s level; 0.5 s level | the fins scull |
| **intro** | 3.4 | keyed: every ink vein in the floor pulses at once, the first pool boils, a fluke rises and slaps the surface, then the head rises in a spyhop and looks at the wizard | 0 s level; 1.2 s tail_cock; 1.8 s tail_end; 2.6 s spyhop; 3.4 s dive | the camera holds the pool; ink rain from the slap |
| **alert** | 0.4 | the eye turns to a wizard who draws (surfaced) or the wake bends toward him (submerged) | 0 s level; 0.4 s level | a short gurgle |
| **surface** | 0.84 | the pool domes and bubbles, ink rings run outward, then the head rises (lift drive) to spyhop | 0 s dive; 0.84 s spyhop | the gilt script lights from the tail toward the head as it rises |
| **spout_windup** | 0.95 | keyed spout_flex: the head rises 0.8 m higher, the blowhole flexes, the gilt script flows toward the blowhole | 0 s spyhop; 0.95 s spout_flex | a gurgle rising in pitch by itself (a real recording's rise, not tuned) |
| **spout** | 0.15 | a real water Bolt carrying ink through the spell executor from the blowhole | 0 s spout_flex; 0.15 s spyhop | the head kicks back; ink drips |
| **breach_windup** | 1 | the pool under or beside the target domes, bubbles and throws out expanding ink rings | 0 s dive; 1 s dive | the floor around the pool shivers |
| **breach** | 0.6 | physics: the lift drive throws it up out of the pool at 6 m/s, breach_arc; its head collider and a blast hit what is over the pool | 0 s dive; 0.6 s breach_arc | a crown of splash; it falls back (dive) under gravity |
| **flop_windup** | 1.1 | it breaches high and leans forward; its shadow (a dark 6 x 2 m ellipse) sweeps onto the floor ahead and darkens | 0 s breach_arc; 1.1 s flop_reach | the fins spread wide |
| **flop** | 0.4 | physics: it falls forward onto the floor; its whole body is the collider | 0 s flop_reach; 0.4 s beached | the floor cracks under it; a wave of ink spreads |
| **slide_back** | 2 | it lies on the floor, then slides back into the pool by its flukes' push | 0 s beached; 2 s dive | the big exposure window: it squirms, ink smearing the floor |
| **tail_windup** | 0.7 | keyed tail_cock: the flukes rise out of a wall pool and cock back, ink dripping | 0 s level; 0.7 s tail_cock | drips spatter the floor under the flukes |
| **tail_slap** | 0.3 | physics: the flukes' target jumps to tail_end; they sweep across | 0 s tail_cock; 0.3 s tail_end | a wet crack; ink spray |
| **rain_windup** | 0.6 | the blowhole puffs a tall column that arcs over; the floor where it will fall darkens with a speckle | 0 s spyhop; 0.6 s spout_flex | a hiss of spray |
| **undertow_windup** | 0.6 | the pool's surface spins into a whirlpool | 0 s level; 0.6 s level | a draining gurgle |
| **dive** | 0.84 | head down, the body follows, the flukes last out | 0 s spyhop; 0.84 s dive | a splash ring; ink drips back into the pool |
| **recover** | 0.6 | back to spyhop or dive | 0 s any; 0.6 s level | fins settle |
| **hurt** | 0.15 / 0.4 | physics impulse at the point + squash: the ink dents at the hit and ripples spread over the body (InkSurface shader, as the ink drops) |  | by strength: a dent and a splash (rock), the head knocked back and the body rippling (stagger), a hole that wells closed (bigger); by direction: ink sprays out away from the hit and stains the floor |
| **stagger** | 0.5 | physics: the body wobbles like jelly (3 Hz decaying) on its hinges; it sinks 0.3 m |  | the spout or breach in its telegraph is lost |
| **knockdown** | 2.5 | physics: beached - a knockdown-tier push while it is up topples it out of the pool onto the floor on its side (gravity on, angular lock released) | 0 s beached | it flops and slaps the floor; the biggest window |
| **getup** | 1.2 | it flops back toward the pool and slides in | 0 s beached; 1.2 s dive | ink smears along its path |
| **ram_lid** | 1.2 | special: it rams a sealed ice lid from below - the lid bulges and a crack spreads each ram (three rams break it) | 0 s dive; 0.6 s spyhop; 1.2 s dive | a muffled thud under the ice, a crack line, ink seeping into the crack |
| **plug_blast** | 1 | special: it blows an earth plug out of a pool - the plug rises 0.3 m shaking, then shoots up and arcs toward a wizard | 0 s dive; 1 s spyhop | grinding stone; the plug is a real stone body |
| **phase_change** | 2 | keyed: cornered (one pool left) - it rises fully out of the last pool, every ink vein in the floor flares at once and it gives a long low call | 0 s dive; 1 s spyhop; 2 s dive | the gilt script burns bright, then it dives |
| **harpooned** | 1 | a solving hit while it is up: it convulses, ink spurts from the hit, it dives at once and the next breach is 1 s later | 0 s spyhop; 1 s dive | a rippling shudder down the body |
| **death** | 3 | physics: hinges go limp out of the ink; by cause |  | by cause: harpooned (it stiffens mid-breach, loses its sheen and collapses into a wave of ink that drains into the pool, the First Letter floating), frozen (it stands as a dark ice sculpture and shatters on the next hit), dried (it cracks into flakes that crumble), drained by wear (it beaches and dries into a great stain) |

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

## 4. Attacks

Seven moves. The spout is a real water cast; the breach, flop and tail slap are its body moving through the world as colliders; the undertow is a force; the brood are real ink drops.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **ink_spout** | 0.95 s: it rises 0.8 m in a spyhop, the blowhole flexes and the gilt script on its flank flows toward the blowhole with a rising gurgle; the aim locks 0.3 s before the jet | 0-14 m; a jet from the blowhole at the target | active 0.15 s, recover 0.6 s | a real water Bolt through the spell executor (power 1.25) carrying ink: on the wand arm, accuracy -0.1 for 5 s (the ink drops' rule); it stains the robe | as_spell (a water Bolt of power 1.25: a stagger by its own momentum (water pushes more than it hurts)) | ice's counter symbol within the deflect window; Ward; Wall; sidestep after the lock | 4.8 | the inked wand arm is less accurate 5 s; the stagger cancels a stroke | roaming, cornered |
| **breach_strike** | 1 s: the pool next to you domes and bubbles, ink rings racing outward over its rim | 0-2.2 m; everyone within 2.2 m of the pool's centre | active 0.6 s, recover 0.8 s | it erupts out of the pool: a blast (J 50, radius 2.2 m) and its head's collider on whoever is over the pool (blunt J 60) | fly (J 50 N s at the centre, falling off to 0 at 2.2 m: dv 5.90 m/s) | step back from the rim past 2.2 m; Ward (half); seal the pool before it comes | 6 | a fly-tier throw cancels the stroke and the charged orb: do not stand on a pool's rim to aim at it | roaming, cornered |
| **belly_flop** | 1.1 s: it breaches high and leans forward; its shadow (a dark 6 x 2 m ellipse) sweeps onto the floor ahead and darkens | 0-7 m; its body's footprint, 6 x 2 m ahead of the pool | active 0.4 s, recover 2 s | 1600 kg of ink lands: a blast along the footprint (J 45, radius 3.0 m from its line), the floor cracks; it then lies 2 s on the floor and slides back | fly (J 45 N s at the centre, falling off to 0 at 3.0 m: dv 5.31 m/s) | leave the shadow sideways; Ward (half) | 9 | a fly-tier throw cancels everything; the 2 s on the floor after is the best window for a solving hit | cornered |
| **tail_slap** | 0.7 s: the flukes rise out of a wall pool and cock back, ink dripping on the floor under them | 0-4.5 m; a 120 degree arc in front of the wall pool at 0.5-2 m height | active 0.3 s, recover 0.8 s | the flukes (effective 60 kg at 1.2 m/s) sweep across: blunt J 70 where they meet | stagger (J 70 N s point: dv 2.36 m/s) | step out of the arc; Ward; cut the flukes in the recover (blades, great earth or ice) | 6 | the stagger cancels a stroke | roaming, cornered |
| **ink_rain** | 0.6 s: the blowhole puffs a tall column that arcs over; the floor where it will fall darkens with a speckle 5 m across | 3-12 m; a 5 m circle | active 1 s, recover 0.5 s | a rain of ink drops: the wand line stained (accuracy -0.1 for 5 s, the ink drops' rule) and the floor stained slick (it slides feet) | none (drops do not push) | leave the speckled circle; Ward over the wand hand; water washes the stain | 8 | the inked line is the disruption: draw after it passes | cornered |
| **undertow** | 0.6 s: the pool's surface spins into a whirlpool with a draining gurgle | 0-3 m; a pull toward the pool's centre, 3 m round | active 1.2 s, recover 0.4 s | no hit: a pull of 4 m/s2 for 1.2 s; a wizard pulled into the pool sinks to the knees in ink (rooted 1 s, robe soaked black) | none (a pull force, not a blow) | step away from the rim; jump; hold onto cover | 7 | rooted, you can still draw and fire: it keeps you on the rim for its breach | roaming, cornered |
| **splash_brood** | 0.95 s: the same breach tell; the gilt script flickers on the splash crown as droplets with golden lines fall out of it | 0-4 m; 2 ink drops land around the pool | active 0.6 s, recover 0.5 s | spawns 2 ink drops (the chapter 1 creature, cap 6 from it) that seek the nearest wizard | none (no hit: it spawns creatures) | fire dries them, a Burst scatters them (chapter 1's lessons) | 9 | the drops stain the wand line as in chapter 1 | cornered |

## 5. Mechanic, phases and school reactions

**What it disrupts:** timing and the aim phase: it is only hittable while it is up, so the player must draw early, hold the charged spell at the wand tip (it fires itself after 1.5 s) and release at the breach; and where you stand (pools, rims, the shadow)

**How the player beats it:** seal pools with ice or fire (earth plugs too, but it can blow them out) until one is left, read its wake under the floor, wait at the last pool (not on the rim), draw when the pool domes and release as it rises

**Phases.** Roaming (seal the pools; it fights to keep them open) -> cornered (one pool: it must rise there; solving hits count, and after each it tries to reopen a seal).

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **roaming** | the intro ends | ink_spout, breach_strike, tail_slap, undertow | one surfacing per interval (4.8 s) at a seeded open pool weighted away from the last and toward the target; between, it swims (the wake) | it rams ice lids and blows out plugs between surfacings (one per 2 intervals) |
| **cornered** | one pool is left open | ink_spout, breach_strike, belly_flop, tail_slap, ink_rain, undertow, splash_brood | it must surface at the last pool: every 4.0 s, exposed 1.6 s each time (spyhop 2.0 s when it spouts) | solving hits count; after each one it tries to re-open a sealed pool (rams the nearest ice lid, blows a plug); fire crusts it cannot open |

- **Puzzle (Guy's decision, kept):** DESIGN: 'it rises from ink blots; seal blots with ice or fire until one opening is left, and wait for it there'. Kept: ice and fire seal, the last opening is where you win; new: ice lids can be rammed open and earth plugs blown out (fire is permanent but slow), solving hits by tier while it is cornered, its wake under the floor shows where it goes (today it is hidden)
- **Guarded parts:** while two or more pools are open the whale is guarded (a hit chips 30% of the blow, never below 75%): the answer is sealing
- **Wear (players vs bots):** every hit while it is up splashes ink away; at 50% of its ink it is drained - it cannot dive, beaches on the floor and every hit counts; a beaching (knockdown) while two pools are open is also a solving hit
- **solving_hits by tier (trials / easy / normal / hard):** 1 / 2 / 3 / 3
- **Enrage:** 40 s cornered without a solving hit: it bursts the oldest ice lid or plug open (never a fire crust) and returns to roaming for one surfacing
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
| **metal** | - | Nothing metal in ink; metal shards lodge in the ink and are carried under (they fall out at the next breach) | only by wear |
| **psychic** | confused | Psychic confuses it 3 s: it surfaces at a random open pool (with one pool open it changes nothing) | no |
| **shadow** | - | It is ink: shadow hides nothing from it and it swims as well in the dark; shadow over its eye blinds it 2 s (its spout aims at your last place) | no |
| **necromancy** | - | Ink is not alive: necromancy does nothing to it; a severed fin or fluke (an ink drop) can be raised as a summon for 6 s | no |
| **life** | - | Nothing to heal: life on a pool grows a skin of algae that hides the dome tell (a mistake) | no |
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
| **raise** | Necromancy Raise on a severed fin makes an ink drop summon; beasts Raise summons fight it. |
| **imbue** | An imbued wand touch on a pool's surface counts as that school's seal (ice, fire, earth). |

## 6. AI

A hunter from below: it hides where the orb-holder cannot see, punishes rims and shadows, and fights its seals.

| state | behaviour and conditions |
| --- | --- |
| **submerged** | under the floor between surfacings; choose the next open pool (seeded, weighted toward the target and away from the last pool) and swim there (the wake, 1.0 s) |
| **surface** | rise in a spyhop and spout at the target; or breach_strike if a wizard is within 2.2 m of that pool; or tail_slap from a wall pool if a wizard is in its arc; undertow before a breach if a wizard is within 3 m |
| **unseal** | between surfacings: ram the nearest ice lid (1 ram per surfacing) or blow out an earth plug (once per plug) at the wizard nearest it |
| **cornered** | one pool left: surface there every cornered_interval_s; belly_flop toward the densest group of wizards, ink_rain on the one drawing longest, splash_brood every third surfacing |
| **beached** | after a knockdown-tier push while up: down_s on the floor, then getup |

- **Target:** the wizard holding a charged orb aimed at its pool (it surfaces elsewhere if it can), else the nearest to the chosen pool, else the nearest; ties by the seeded RNG
- **Spacing:** 0 / 14 m. Its spacing is the choice of pool: it surfaces where the orb-holder has no line of sight, when it can.
- **Cover and breakables:** it reads lines of sight from the orb-holder to each pool and picks a hidden one; its wake cracks floor tiles (everything breaks); it blows earth plugs at whoever stands behind cover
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

## 7. Where it appears

- **Trials, chapter 5:** the flooded scriptorium under the library: after the mana leeches and the lantern eater, the ink veins in the floor wake. Lesson: chapter 5 (necromancy, life, Raise): seal pools with frost or flame (a stone plug can be blown out), read the wake under the floor, wait at the last opening, draw when it domes and release as it rises; a rune on the rim fires itself
- **Players vs bots** (a boss every 5th wave; its core is the prize):

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 10 | 1 / 1 / 1 | the final boss of the 10th wave: its intro opens 3 (hard 4) ink pools in any map's floor and walls; its splashes brood ink drops, mana leeches crawl out of the pools |

- **Deathmatch:** not eligible: a boss is a wave prize; its pools would rewrite a free-for-all map
- **Beasts school summon:** not a summon: bosses are never summoned (DESIGN 341)


## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **wake** | CC0 stone tiles grinding + a liquid slosh | tiles ticking and ink gurgling along its path under the floor |
| **dome** | CC0 large bubbles in thick liquid | a deep bubbling swell (the breach tell) |
| **breach** | CC0 big splash, cut to the impact and a few heavy drops | a heavy splash and a crown of drops |
| **spout** | CC0 water jet / hose burst, short | a gurgle rising then a hard jet |
| **call** | synth: a low sliding drone from filtered noise and a slow pitch glide of a recorded bowed metal sheet (CC0), no scale | a long low call from under the floor (intro, cornered) |
| **slap** | CC0 wet slap on stone | a wet crack of the flukes |
| **flop** | CC0 heavy wet body dropped on stone + a splash | a crushing wet thud |
| **ram** | CC0 ice cracking + a muffled thud | a muffled thud under the lid and a crack |
| **seal** | ice: CC0 ice crackle; fire: CC0 sizzle; earth: CC0 stone thud into mud | the seal's own sound |
| **drops** | the ink drops' own cues (chapter 1) | the brood landing and hopping |
| **death** | CC0 wave washing over stone + a drain gurgle | a long wash that drains away |

| cue | what it looks like |
| --- | --- |
| **wake** | tiles lifting 2 cm and ink welling in their joints along its path; the veins pulse dark blue (readable from 12 m as a moving line) |
| **dome** | the pool's surface domes and ink rings race outward over the rim (1.2 s before it rises) |
| **script** | gilt script lines flowing along its flank toward the blowhole in the spout windup |
| **shadow** | the belly flop's dark ellipse sweeping onto the floor |
| **splash** | a crown of ink at each breach; lost voxels fall as ink droplets and stains (never chunks) |
| **seals** | ice lid frost-white with cracks spreading on each ram; fire crust cracked with ember glow; stone plug |
| **speckle** | the ink rain's speckle darkening the floor before the drops fall |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10 |
| test_ink_whale (gate, to build) | `test_wake_is_visible` | while it swims the floor tiles on its path lift (>= 1.5 cm) in order along the vein, 1.0 s from pool to pool; it never teleports (the head's path is continuous) |
| test_ink_whale | `test_breach_physical` | a breach is a lift drive: the head leaves the pool at 6 m/s +-0.5 and falls back under gravity; colliders stay on; a wizard on the rim gets centre-of-mass dv >= 5 m/s (fly) |
| test_ink_whale | `test_seals` | frost seals a pool and three rams break the lid; fire held 2 s crusts it for good; an earth plug is blown out once and a second plug holds |
| test_ink_whale | `test_cornered_solving_hits` | with one pool open it surfaces there every 4.0 s; normal: three hits while it is up end the fight; hits while two pools are open only chip (guarded) |
| test_ink_whale | `test_spout_real_cast` | the spout is a water CastEvent of power 1.25; the aim stops tracking 0.3 s before; on the wand arm accuracy drops 0.1 for 5 s |
| test_ink_whale | `test_wear_drained` | at 50% of its ink it cannot dive and beaches; every hit then counts |
| test_ink_whale | `test_deterministic` | two runs with the same seed choose the same pools and targets |

| shot | what it must show |
| --- | --- |
| whale_intro_12m | from 12 m: the veins pulsing, the pool boiling, the fluke slap, the head rising |
| whale_wake | the wake running under the floor tiles from one pool to another (top-down and from 12 m) |
| whale_breach_rim | a wizard on the rim thrown by the breach (fly tier) |
| whale_seals | an ice lid rammed and cracking, a fire crust, an earth plug blown out at a wizard |
| whale_last_pool | the cornered phase: draw at the dome, release at the rise, the solving hit and the ink spurting |
| whale_death | the last hit: it stiffens, its script goes out, the ink wave drains, the First Letter floats |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 627-656, 675-749): three ink pools; it breaches with a 0.95 s telegraph rising 0.8 m and fires a water shot at power 1.25; diving and swimming are a kinematic set_pose with colliders off and the visual hidden, the wake 5 boxes; fire or ice seals a pool; with one pool left one hit kills.
- Kept: the pool layout numbers, the breach lift, the spout power, ice and fire seals, the last opening.
- New: a physical lift and swim drive (colliders on, never hidden), the wake under the floor tiles, ice lids it rams open, earth plugs it blows out (fire permanent), breach strike, belly flop, tail slap, ink rain, undertow, splash brood; solving hits by tier; beaching knockdown; the drained wear path.
- Mass 400 -> 1600 kg. Palette: bright blue -> ink blue-black with gilt script.
