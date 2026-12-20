# Heart of the Pot (chapter 2 boss)

Detailed, buildable design. Data: `data/creatures/bestiary/pot_heart.json`. DESIGN.md: boss table row "לב העציץ" ("a greenhouse tree whose roots are the arena; it throws seeds that grow into cover and obstacles; its heart is in a hanging glass pot: levitate a root out, break the glass, hit the heart") and the Hebrew summary "לב העציץ: התכנון המפורט". Disrupts: **the line of fire** (where you cast from).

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

The greenhouse's oldest tree, potted in the academy's first teaching pot and fed for a century on spilled growth tonics. Its sap pooled into a garnet heart that it hangs, like a lantern, in a glass bell jar on a brass chain; its roots learned to run under every floor tile of the greenhouse. A bark mask grew where a teaching label was once nailed. Not a dryad or a tree-spirit of legend: a potted specimen with a heart of sap.

- **Size:** 6.5 x 6.75 x 4.65 m (voxel 0.075 m): 328 px tall at 12 m; the jar 68 px.
- **Readability:** the bark is dark and the leaves mid-green, so the bright reads are few and meaningful: the amber eyes, the pink blossoms, the jar's cyan glass with **amber sap veins** (lit = it heals, grey = it can break) and the **garnet heart**. Every tell is on the floor or the jar, where the player looks.
- **Colour rules:** blossoms moved off the Ward, the heart off blood, two bark tones and the gold off beasts, animation and alchemy. The only school colour on it is a torn root's glow (the school that tore it).

| role | colour | kind |
| --- | --- | --- |
| bark_dark | `#352139` | body |
| bark | `#502930` | body |
| bark_warm | `#723b2b` | body |
| bark_light | `#8a5236` | body |
| sapwood | `#a7845a` | body |
| moss_dark | `#243f38` | body |
| moss | `#285741` | body |
| leaf | `#437340` | body |
| leaf_light | `#6e9737` | body |
| leaf_tip | `#9fb837` | body |
| blossom | `#e8b8c8` | body |
| blossom_eye | `#fcbc32` | body |
| glass | `#5aa4ab` | body |
| glass_dark | `#44798b` | body |
| glass_hi | `#9ce7e7` | body |
| glass_rim | `#b3e1e7` | body |
| sap | `#c88d3a` | body |
| sap_glow | `#ffe8a8` | body |
| heart_dark | `#7a0f30` | body |
| heart | `#a8123c` | body |
| heart_glow | `#e0306a` | body |
| chain | `#b08858` | body |
| eyes | `#ff9415` | body |
| mask_line | `#2a1930` | body |
| school_scorch | a lifted or burnt root glows in the colour of the school that tore it (levitation, telekinesis, air, fire) for the thirst window: the player sees what opened the glass | magic (reserved meaning) |

## 2. Body plan and rig

1800 kg, anchored to the floor's bedrock by its root crown (the tree never slides). Hinges let the trunk sway, reel and turn (+-0.35 rad), the boughs sweep and slam, the leaf clumps whip on springs, the six arena roots move as hinge chains whose tips are held in the floor by breakable soil anchors. The chain is pinned link to link; the jar hangs from it; the heart hangs in the jar on a sap stalk.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **root_crown** | 530 | fixed to the floor's bedrock (the anchor); released only when all six arena roots are severed | bark over pale root-wood, a dark heartwood core with the sap column rising through it | cannot come off; it is where the trunk breaks when the tree topples |
| **trunk** | 640 | two hinges at the root crown: pitch and roll +-0.18 rad, yaw +-0.35 rad (it turns to face), kp 9000 / kd 900 | bark 1 voxel, sapwood 3 voxels, heartwood to the core, the amber sap column (0.3 m wide) up the middle | never severed; splits along the grain only in death; chips and burns at the point of impact |
| **mask** | 40 | fixed to the trunk (its own VoxelPart so it chips and cracks on its own) | thick bark plates over heartwood, two amber resin eyes 2 voxels deep | the eyes go out when 60% of their resin is lost (the tree is blind on that side: its aim error +12 degrees); the mask cracks off at 50% cells as one bark plate |
| **bough_jar** | 110 | hinge to the trunk: pitch -0.6..+0.4, yaw +-0.3, kp 2400 / kd 240 | bark over wood with the sap line running inside to the chain | breaks in two stages (deep cut or charred to 50%, then off) only after the heart is bare: before that it is a guarded puzzle part (chips, never below 75%) |
| **bough_left** | 90 | hinge to the trunk: yaw -0.7..+0.8 (the sweep), pitch -0.9..+0.6 (the slam), kp 2600 / kd 200 | bark over wood, thorn studs on the outer edge | two stages (blades, a great earth bolt, or fire burning through 2 s): once off, bough_sweep and bough_slam are gone; it falls as a log (a real body, 90 kg, it rolls) |
| **bough_rear** | 70 | hinge to the trunk: pitch +-0.5, kp 1800 / kd 160 | bark over wood | two stages; it carries two canopy clumps that fall with it |
| **canopy_x4** | 120 | spring hinge to its bough +-0.3 rad, kp 300 (they lag and whip) | dense leaf matter to the centre over a twig mesh, blossoms on the outside (never a shell of leaves) | cut or burnt away clump by clump (leaves fall as light pieces, capped); each clump lost exposes the heart's hoist 25% more |
| **arena_roots_x6** | 150 | a hinge chain (+-0.4 rad per segment) from the root crown; each tip held in the floor by a soil anchor (a breakable fixed joint, 900 N) | bark over pale root-wood with a sap thread at the core | a root is cut in two stages (blades, fire 2 s, a great earth bolt) and stays cut; a lifted root (see the puzzle) tears its anchor out but stays attached |
| **hanging_chain** | 6 | pin joints link to link, from the bough tip | solid brass links with the sap tube threaded through them | one blades or metal hit on a link, or a frozen link struck: the jar falls (see the puzzle: an alternative answer) |
| **glass_pot** | 32 | pin to the last chain link | living glass two voxels thick with amber sap veins running inside it; brass rim bands | the puzzle part: cracks seal while sap flows; broken by earth, ice, sound or a blunt total during the thirst window (section 5) |
| **heart** | 12 | a sap stalk (hinge +-0.5, kp 60) from the jar's lid | a garnet sap heart: hard resin rind, soft garnet sap flesh, a seed stone (the core) at the centre | the target: each solving hit takes a crater of sap; it never comes off before death |

**Never hollow:** never hollow: bark over sapwood over dark heartwood to the core, an amber sap column up the trunk and along the jar bough, sap threads in every root; leaf clumps are solid leaf matter; the glass is two voxels of living glass with sap veins; the heart is resin rind over garnet sap around a seed stone

**Wounds:** bark chips fly as real pieces and pale sapwood shows, deeper hits weep amber sap that runs down the bark; fire chars bark black then glows in the cracks; cuts show the grain and the rings

**Remains:** the tree stays where it stood as a dead, leafless trunk (a map Breakable of 1800 kg that can still be broken up), boughs and roots that came off lie as logs, the leaves cover the floor, the jar's glass is in shards; the seed stone (the core) drops from the heart; trial: the seed stone flies to the book

## 3. Animation set

The tree never travels: its motion is sway, reach and roots. Every state below is driven by the rig's PD targets (keyed poses) with procedural secondary motion (canopy springs, leaf shiver, sap pulse). Its 'knockdown' is a **reel** (anchored, it cannot fall); un-anchored by cutting all roots it **topples** for real. Hurt flinches by direction and strength: the struck part takes its share of the push (0.35 point share) and flinches away; bark chips and sap weeps at the point.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 3 / 6 | keyed rest + procedural sway (0.12 Hz, 0.015 rad trunk, 0.08 rad canopy springs) + seeded wind gusts | 0 s rest; 2 s rest (trunk yaw drifts +-0.05 toward the nearest wizard) | the mask blinks its amber eyes every 3-7 s (seeded), leaves shiver, a blossom falls every few seconds; the heart beats (glow 0.7 -> 1.0, 1.4 s period) and the sap veins in the glass pulse with it; variation: 1 in 3 idles the canopy shakes off petals; 1 in 4 a root shifts under the floor (tiles click) |
| **root_creep** | while re-seating | procedural: the torn root's chain is drawn back under the floor at 0.3 m/s; the floor tiles over it lift 2 cm and settle | 0 s rest | tiles click; the root's bark scrapes; it is its only locomotion (the tree never travels) |
| **turn** | 0.6 | PD yaw of the trunk to the target (0.6 rad/s, +-0.35), mask leading by 0.1 s, canopy lagging on springs | 0 s rest; 0.6 s rest (yawed) | creak of the trunk; leaves whip on the side that turns away |
| **intro** | 3.2 | keyed: the tree wakes when the room's trial starts or a wizard comes within 14 m | 0 s rest; 1 s hoist; 2.2 s sweep_cock; 3.2 s rest | 0-1 s: the amber eyes open in the bark mask, sap floods into the glass veins (they light bottom to top); 1-2.2 s: the roots heave under the floor in a ring (tiles lift and crack), the jar bough lifts the jar; 2.2-3.2 s: the canopy shakes and throws a burst of blossoms (a petal cloud) - the fight starts |
| **alert** | 0.5 | keyed: the mask turns to a new threat (a wizard who lifts a root or draws at the jar) | 0 s rest; 0.5 s rest (yawed to the threat) | eyes flare; a low creak |
| **seed_windup** | 0.9 | keyed seed_cock; a seed pod swells at the bough tip | 0 s rest; 0.55 s seed_cock; 0.9 s seed_cock | the pod glows amber from 0.3 to 1.0; the landing spot shows a growing seed shadow and a ring of lifting soil from 0.4 s |
| **seed_throw** | 0.25 | physics: the bough's PD target jumps to seed_throw; the pod is released at the top of the arc as a real body (1.2 kg) | 0 s seed_cock; 0.25 s seed_throw | leaves whip forward; creak |
| **screen_grow** | 0.8 | the seed's voxels grow (a scripted voxel growth, collision live as it grows) into a 2.4 x 1.82 x 0.16 m wooden screen | 0 s seed; 0.8 s screen | the screen pushes loose things aside as it grows (real impulses); green shoots at its foot |
| **sweep_windup** | 0.7 | keyed sweep_cock | 0 s rest; 0.7 s sweep_cock | bark creaks, leaves rustle along the bough, the mask turns toward the target, thorn studs glint |
| **sweep** | 0.35 | physics: the bough's yaw target jumps to sweep_end; its collider hits what it meets | 0 s sweep_cock; 0.35 s sweep_end | leaves trail; on contact the bough flexes back 0.1 rad |
| **thorn_windup** | 0.6 | keyed: the trunk's thorn cluster stands up facing the target (voxel bristle), trunk leans back 0.04 | 0 s rest; 0.6 s rest (leaned) | the thorn tips glow amber, a dry crackle |
| **snare_windup** | 0.75 | procedural: a ridge runs along the chosen arena root toward the target's foot (2.5 m/s), lifting and cracking tiles | 0 s rest | the mask looks down; soil spits from the cracks |
| **sap_windup** | 0.5 | keyed: the mask's mouth bulges amber, the trunk leans back 0.06 | 0 s rest; 0.5 s seed_cock | sap gurgle |
| **root_stab_windup** | 0.6 | keyed: a torn root rears up 1.2 m (its chain curls), tip glowing; the target spot's tiles crack in a 0.8 m circle | 0 s rest; 0.6 s rest (root reared) | dust and soil fall from the root |
| **heave_windup** | 0.8 | procedural: a fast ridge runs from the trunk to the target (8 m/s) and the line of tiles lifts | 0 s rest; 0.8 s seed_cock | the whole tree leans toward the line; roots groan |
| **slam_windup** | 1 | keyed slam_raise; the bough's shadow lands on the floor at the slam spot and darkens | 0 s rest; 1 s slam_raise | leaves shed from the raised bough; the trunk creaks back |
| **slam** | 0.3 | physics: the bough's pitch target jumps to slam_end; it strikes the floor | 0 s slam_raise; 0.3 s slam_end | the floor cracks; the bough is stuck 1.5 s (recover) |
| **recover** | 0.6 | keyed back to rest | 0 s any; 0.6 s rest | boughs settle with an overshoot |
| **hurt** | 0.15 / 0.4 | physics impulse at the point + additive flinch of the struck part (0.25 rad per m/s of its dv) away from the hit |  | by strength: bark chips (rock), sap weeps (stagger), a bough bends back and leaves shower (bigger); by direction: the struck side's leaves whip away; the mask grimaces (bark lines tighten) on hits near it |
| **stagger** | 0.6 | physics: the trunk sways from the push with 2 overshoots (kp x0.5 for 0.4 s) |  | the telegraph in progress is lost; leaves shower |
| **knockdown** | 1.5 | physics: the reel - the trunk is bent back by the push to -0.18 rad (kp x0.2), boughs whip, the mask dazed (eyes dim) | 0 s reel | its knockdown is a reel: anchored, it cannot fall; un-anchored (all roots cut) it is a real topple (death) |
| **getup** | 1 | PD back to rest with two overshoots | 0 s reel; 1 s rest | eyes relight, leaves settle |
| **thirst** | 8 | special: a root is torn (lifted out); the sap stops | 0 s reel; 1 s rest | the sap veins in the glass go grey from the top down in 0.4 s, the heart's glow drops to 0.5, the tree thrashes its boughs once (a shriek of wood), leaves fall; the torn root writhes on the floor and its tip glows in the colour of the school that tore it |
| **phase_change** | 1.6 | keyed: glass_break (P2 to P3): the jar shatters; the heart drops 0.3 m on its stalk; the bough hoists the bare heart into the canopy edge | 0 s reel; 0.6 s hoist; 1.6 s rest | glass shards fall as real pieces; sap spills; the canopy bristles |
| **heart_hit** | 1.2 | physics + keyed: a solving hit on the heart: the whole tree convulses (reel) and the glass starts regrowing from the rim | 0 s reel; 1.2 s rest | sap sprays from the heart; every leaf shivers; a deep wooden groan |
| **death** | 2.5 | physics: the trunk's motors go limp (kp 0); by cause |  | by cause: heart pierced (the leaves brown in a wave from the top, blossoms fall, the trunk sags and splits along the grain, the seed stone drops), burned (the canopy burns out, ash falls, the trunk stands charred), frozen (frost climbs from the roots, it stands grey-white and cracks into chunks when struck), toppled (all roots cut: it falls by its lean, the jar smashes) |

Key poses:

| pose (rad) | trunk.pitch | trunk.yaw | bough_jar.pitch | bough_left.yaw | bough_left.pitch | bough_rear.pitch |
| --- | --- | --- | --- | --- | --- | --- |
| **rest** | 0 | 0 | 0 | 0 | 0 | 0 |
| **seed_cock** | -0.05 | 0.1 | -0.4 | 0 | 0.1 | 0.1 |
| **seed_throw** | 0.06 | -0.05 | 0.35 | 0 | 0 | -0.1 |
| **sweep_cock** | 0 | -0.3 | 0.1 | -0.6 | 0.1 | 0 |
| **sweep_end** | 0.02 | 0.3 | -0.1 | 0.75 | 0.15 | 0 |
| **slam_raise** | -0.1 | 0 | -0.2 | 0.1 | -0.9 | 0.2 |
| **slam_end** | 0.12 | 0 | 0.1 | 0.1 | 0.55 | -0.1 |
| **hoist** | -0.04 | 0 | -0.55 | 0 | -0.2 | 0 |
| **reel** | -0.18 | 0 | 0.3 | 0.2 | 0.4 | 0.4 |

## 4. Attacks

Eight moves in three phases. Its body hits (bough sweep, bough slam, root stab, root heave, snare) are real colliders moving through the world; its missiles (seeds, thorns, sap) are solid or liquid matter that lodge, splash or grow.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **seed_lob** | 0.9 s: the jar bough draws back, a seed pod swells glowing amber at its tip; from 0.4 s a seed shadow and a ring of lifting soil mark where it will land | 4-13 m; an arc; it lands on the line between the target and the jar (1.6 m to the side of the target, never closer than 1.8 m), then grows a screen | active 0.25 s, recover 0.6 s | the seed is solid: a 1.2 kg nut at 9 m/s, blunt J 10.8 if it lands on someone; the screen that grows is cover for both sides | rock (J 11 N s point: dv 0.36 m/s) | hit the seed in flight (any Bolt pops it: no screen); burn or break the screen (fire, earth); move to a new line | 4.8 | its point is the line of fire: the screen grows across the line from you to the jar, so a spell drawn and aimed at the jar must be re-aimed | rooted, thirst, bare_heart |
| **root_snare** | 0.75 s: a ridge runs along an arena root toward the target's foot, lifting and cracking floor tiles, soil spitting from the cracks | 0-9 m; the nearer shin; the ridge's path is visible the whole 0.75 s | active 0.2 s, recover 0.5 s | a shoot wraps the shin (blunt J 6), then drags the wizard toward the trunk 2 s at 4 m/s2 (a real force on the shin) | rock (J 20 N s point: dv 0.67 m/s) | step 0.9 m sideways during the ridge; jump; a Wall across the ridge stops it; cut the shoot (any Bolt, it is 4 kg of wood); levitation frees | 6 | the drag shakes the wand line (tremor 0.02 screen) but never cancels it; a wizard dragged to 2 m of the trunk meets the bough sweep | rooted, thirst, bare_heart |
| **bough_sweep** | 0.7 s: the left bough cocks back with a creak, leaves rustle along it, the mask turns to the target and the thorn studs glint | 0-4 m; a 140 degree arc round the trunk at 1.0-1.6 m height (the bough's collider) | active 0.35 s, recover 0.6 s | body contact: the bough (effective 40 kg at 2.2 m/s) hits blunt J 88 where it meets, thorn studs stab J 3 | knockdown (J 88 N s point: dv 2.97 m/s) | step out past 4 m; Ward (half the push); a Wall in the arc takes the blow (it breaks); a stagger-tier hit on the cocked bough | 5 | the knockdown cancels any stroke; drawing at the trunk's foot is the mistake it punishes | rooted, thirst, bare_heart |
| **thorn_volley** | 0.6 s: a cluster of thorns stands up on the trunk facing the target, tips glowing amber, the trunk leans back | 2-12 m; 7 thorns in a 6 degree cone | active 0.15 s, recover 0.5 s | solid thorns 0.04 kg at 28 m/s: stab J 1.1 each, they lodge in robe and flesh (solid matter rule) | rock (J 8 N s point: dv 0.26 m/s) | cover (a screen it grew works for you too); Wall; Ward; sidestep 1 m | 7 | a thorn lodged in the wand forearm jerks the line (tremor 0.03 for 0.4 s): finish short strokes between volleys | rooted, thirst, bare_heart |
| **sap_spit** | 0.5 s: the bark mouth bulges amber and gurgles, the trunk leans back | 2-10 m; a 0.8 kg glob on an arc | active 0.2 s, recover 0.5 s | splash J 8.8; it sticks: on the wand hand the stroke drags (stroke points lag 0.04 s) for 4 s; water washes it, fire burns it off (and the robe) | rock (J 9 N s point: dv 0.30 m/s) | sidestep; Ward; water on the hand washes it | 5 | the sticky hand makes long strokes slower: draw short glyphs until it is washed | thirst, bare_heart |
| **root_stab** | 0.6 s: a torn root rears 1.2 m, its tip glowing; the floor where it will strike cracks in a 0.8 m circle | 0-6 m; a 0.8 m circle where the torn root re-seats itself | active 0.15 s, recover 0.4 s | the root tip drives into the floor: stab J 60 on whoever stands in the circle | stagger (J 60 N s point: dv 2.02 m/s) | step out of the cracked circle; hold the root up with levitation or telekinesis (it cannot re-seat) | 8 | it comes when a root re-seats (the thirst window ends); the wizard who lifted the root is usually the one standing there | thirst, bare_heart |
| **root_heave** | 0.8 s: a fast ridge runs from the trunk to the target and the whole line of floor tiles lifts; the tree leans toward the line | 3-9 m; a line 6 m long and 1.2 m wide from the trunk through the target | active 0.3 s, recover 0.8 s | roots surge up along the line: a blast (J 28, radius 1.2 m from the line), the floor's top layer breaks into rubble | knockdown (J 28 N s at the centre, falling off to 0 at 1.2 m: dv 3.31 m/s) | step off the line sideways; levitation (a jumping wizard is thrown higher); a Wall on the line takes the first 2 m | 8 | a knockdown cancels any stroke | bare_heart |
| **bough_slam** | 1 s: the left bough rises high overhead shedding leaves; its shadow lands on the floor at the slam spot and darkens | 0-5 m; a 2.2 m circle under the bough's tip | active 0.3 s, recover 1.5 s | the bough strikes the floor: a blast (J 45, radius 2.2 m) and a crater in the floor; it stays stuck 1.5 s (open to cutting) | fly (J 45 N s at the centre, falling off to 0 at 2.2 m: dv 5.31 m/s) | leave the shadow; Ward (half); cut the bough while it is stuck | 10 | a fly-tier throw cancels the stroke and the charged orb | bare_heart |

## 5. Mechanic, phases and school reactions

**What it disrupts:** the line of fire (where you cast from): it grows screens across your line to its heart and drags you to its trunk

**How the player beats it:** tear a root out of the floor (levitation, telekinesis or an air updraft) to stop the sap, break the glass while it cannot heal (earth, ice, sound, or enough blunt force), then hit the bare heart; keep moving to a clear line as screens grow

**Phases.** The puzzle sets the phase: rooted (healing glass) -> thirst (a root torn, 8 s) -> bare heart (glass broken). After each heart hit the glass regrows in 10 s and the player must tear a root again.

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **rooted** | the intro ends | seed_lob, root_snare, bough_sweep, thorn_volley | one attack per interval (4.8 s), melee pre-empts | the glass heals; the heart is out of reach |
| **thirst** | a root is torn out (lift_m for lift_hold_s) | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab | interval x0.85; the tree turns to whoever tore the root | 8 s with no healing; it ends with root_stab as the root re-seats; after the first thirst the tree stays in this attack set |
| **bare_heart** | the glass breaks | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab, root_heave, bough_slam | interval x0.8; the bough hoists the heart into the canopy edge between attacks (hit it through the leaves or burn them away) | each solving hit on the heart reels the tree and starts the glass regrowing (glass_regrow_s): the loop repeats until heart_hits |

- **Puzzle (Guy's decision, kept):** DESIGN: 'its heart hangs in a glass pot: levitate a root out, break the glass, hit the heart'. Kept and made physical: the glass heals while all roots drink; a lifted root stops the sap 8 s (air updrafts count, for chapter 2's air lesson); earth, ice or sound break the glass in that window; any spell on the bare heart is a solving hit
- **Guarded parts:** glass, heart and the jar bough are guarded while the puzzle is not at their step (a wrong answer chips 30% of the blow, never below 75% of the part, as on beasts/chapter1)
- **Wear (players vs bots):** three cracks open at once break even healing glass (four wizards hitting together); cutting all six roots un-anchors it: it topples by physics, the jar smashes, the heart is bare on the floor for 6 s and any hit counts; burning the bare heart 3 s counts as a solving hit
- **heart_hits by tier (trials / easy / normal / hard):** 1 / 2 / 2 / 3
- **Enrage:** after the second solving hit (or 240 s): Bloom - every blossom opens, seed lobs come in pairs, up to 5 screens, cooldowns x0.85
- **End:** heart_hits solving hits, or the topple plus one hit; it never ends by damage to the trunk
- **Intro:** the eyes open in the bark mask, sap floods the glass veins, the roots heave in a ring under the floor, a burst of blossoms (3.2 s; the camera holds the jar)
- **Defeat:** the last solving hit: the heart cracks, its glow pours out as a wave of light down the trunk, the leaves brown from the top, the seed stone drops from the heart
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **Heartseed** (school: nature). Regrowth: a Wall you cast that is broken regrows half its cells from its base over 3 s, once per Wall. The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | Wood burns: bark chars and the fire spreads 0.25 m/s over leaves (a clump burns out in 4 s, its leaves fall as ash); a root burnt 2 s is cut. Fire on the glass does nothing (glass); fire on the bare heart 3 s is a solving hit. A wet tree (water) does not catch for 6 s | yes: burning the bare heart, or burning roots and boughs off |
| **water** | wet | Water feeds it (chapter 2's trap): a water hit on a root or the trunk heals 2 open cracks at once and adds 2 s to the next sap flow; it also puts out its fires and makes it unburnable 6 s | no |
| **earth** | - | The glass-breaker: an earth Bolt on the jar breaks it in the thirst window; out of it the crack seals. On wood: full blunt (bark craters); a great earth bolt cuts a root in one stage | yes: breaks the glass (step 2) |
| **air** | - | An air Burst or Nova under a root lifts it (an updraft): it counts as a lift if it raises a segment lift_m for lift_hold_s (chapter 2's air lesson). A gust strips leaves (a clump thins) and blows seeds off course (+-2 m) | opens step 1 |
| **ice** | frozen | Frost on the jar freezes the sap veins 4 s (no healing even while roots drink) and the next hit breaks the frozen glass; frost on a root freezes it in the floor (it cannot snare 4 s); a frozen chain link breaks on a blow (the jar falls) | yes: breaks the glass |
| **lightning** | charged | The sap conducts: a lightning hit runs down the roots and stuns every root 1.5 s (no snare, no stab); wet wood stuns 3 s. It does not open the glass | no |
| **telekinesis** | gripped | Grips a root segment and lifts it: the cleanest way to tear a root (step 1). Grips a seed in flight and throws it back (it grows a screen where it lands). The jar cannot be pulled off its chain (the chain holds 900 N) | opens step 1 |
| **levitation** | floating | Levitation on a root lifts it out (DESIGN's answer: step 1). Levitation on a wizard frees him from a snare and lifts him over the root heave | opens step 1 |
| **metal** | - | The chain is brass: a metal spell cannot pull it, but a metal blade cuts a link (the jar falls). Metal shards lodge in bark | with the chain cut |
| **psychic** | confused | The mask is a mind: psychic confuses it 3 s: seeds land at random (they can grow screens that help you), sweeps aim at the nearest prop | no |
| **shadow** | blinded | Shadow over the mask blinds it 3 s: it keeps lobbing seeds at the last place it saw you and cannot place screens on your new line | no |
| **necromancy** | - | It is alive, but wood is not flesh: necromancy withers a leaf clump (it browns and drops) and makes no undead. A severed bough can be raised as a log that rolls at the foes 6 s | no |
| **life** | grown | Life heals it (heals 3 cracks and regrows one leaf clump): a mistake. Life on a screen makes it bloom (it grows 30% taller): a mistake too | no |
| **blood** | - | Sap is not blood: a blood cut is an ordinary cut on bark; it does not bleed | only by wear |
| **arcane** | - | Raw force: full blunt on whatever it hits; on the glass it is blunt (counts toward glass_break_J) | through the wear path |
| **time** | slowed | A slow zone on the tree halves its sap flow: cracks seal in 2.4 s (heal_s x2), its attacks are telegraphed x2. A rewind on the glass undoes one healed crack | no |
| **gravity** | heavy | Heavy on the jar pulls it down on its chain (the chain links strain; a heavy jar dropped by a chain cut breaks); heavy on a root presses it in (cannot be lifted 4 s: a mistake) | no |
| **space** | - | A portal under the jar swallows it: the jar is pulled through and falls from the exit 2 m up (it breaks if the sap is stopped) | can open the glass |
| **alchemy** | transmuted | Turns a root to stone (it cannot snare, cannot be lifted) or the glass to brittle crystal (the next blunt hit shatters it even while healing) | yes: glass to crystal, then a hit |
| **size** | resized | Shrink on the jar makes it a small target but does not break it; shrink on a root makes it easy to lift (half the hold time). Grow: a mistake | no |
| **illusion** | - | A decoy draws its next seed lob and its next snare (it reads the decoy as a wizard) | no |
| **sound** | rattled | A sound wave within 6 m of the jar shatters it in the thirst window (glass) and rattles the screens (they crack); out of the window it opens two cracks | yes: breaks the glass |
| **nature** | bound | Nature is its own school: a nature spell feeds it like water (heals 2 cracks); nature roots on its roots do nothing | no |
| **light** | dazzled | A light flash on the mask dazzles it 1.5 s; light does not burn wood | no |
| **animation** | - | An animated object is a foe: it snares and sweeps it | no |
| **beasts** | - | A beasts summon fights it (it is snared like a wizard); a beasts spell has no grip on a tree | no |
| **chaos** | - | A random school at 150%: that school's rule applies | via that school |
| **blades** | - | The cutter: a blade cuts a root in two stages, a bough in two stages, a chain link in one (the jar falls) | through roots (topple) and the chain |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | The main answer: an earth Bolt breaks the glass in the thirst window; any Bolt on the bare heart is a solving hit; a Bolt pops a seed in flight. |
| **burst** | An air Burst under a root lifts it (step 1); a Burst on the trunk's foot hits several roots at once (each takes its own school rule). |
| **beam** | A fire Beam held on a root burns it through in 2 s; a Beam on the heart through the leaves burns them away and then the heart (3 s). |
| **wall** | A Wall across a root's ridge stops the snare; a Wall in the bough's arc takes the sweep and breaks; its screens and your Walls are both cover. |
| **nova** | A Nova round you breaks the shoot that holds you and throws seeds off; an air Nova near a root lifts it. |
| **rune** | A rune on a root's path triggers when the ridge passes (a fire rune burns the root, an ice rune freezes it in the floor). |
| **raise** | A beasts Raise summon fights it; a necromancy Raise on a severed bough rolls it at foes. |
| **imbue** | An imbued wand touch on the chain counts as that school's hit (blades: the chain is cut). |

## 6. AI

Anchored and patient: it reshapes the room around its heart and punishes standing at its foot.

| state | behaviour and conditions |
| --- | --- |
| **dormant** | the tree before the intro; -> intro when the trial starts or a wizard comes within 14 m |
| **rooted** | phase rooted: every interval pick the attack: bough_sweep if a wizard is within 4 m; seed_lob if screens < max and the most threatening wizard has a clear line to the jar; else root_snare (target within 9 m) or thorn_volley |
| **protect** | when a wizard holds a charged orb aimed within 1 m of the jar (read after read_delay_s): it turns the jar bough so the trunk is between (0.6 s) and lobs a seed on that line |
| **thirst** | a root is torn: it turns to the wizard who tore it, adds sap_spit, and re-seats the root after thirst_s with root_stab on whoever stands at the spot |
| **bare_heart** | the glass is broken: it hoists the heart into the canopy edge between attacks and adds root_heave and bough_slam |
| **reel** | after a knockdown-tier push or a heart hit: no attacks for down_s, then getup |

- **Target:** the most threatening wizard: the one with a clear line to the jar holding a charged orb, else the one near a torn root, else the nearest; ties by the seeded RNG
- **Spacing:** 0 / 13 m. Anchored: it shapes the space instead of moving in it (screens, snares that drag to its foot).
- **Cover and breakables:** it builds cover for its heart: each seed lands on the line from the most threatening wizard to the jar; its own screens never break by its attacks; it never uses map cover (it is rooted) but a snare's root breaks through floor tiles and props in its path (everything breaks)
- **Group:** in waves it is escorted by root lurkers that rise from its root tips (they share its roots: a lifted root also stuns the lurker on it); in co-op it splits threats: snare on the lifter, sweep on the one at its foot, seeds on the shooter

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.25 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.4 | 1.25 | 1 | 0.8 |
| damage_k | 0.5 | 0.7 | 1 | 1.25 |
| count_k | 1 | 1 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 0.8 | 0.9 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| phases | 3 | 3 | 3 | 3 |
| moves | seed_lob, root_snare, bough_sweep, thorn_volley, root_stab | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab, root_heave | all | all |

## 7. Where it appears

- **Trials, chapter 2:** the greenhouse: two root lurkers in the corner bed, then the Heart of the Pot in the old teaching pot. Lesson: chapter 2 (water, air, Wall): the floor is its roots - levitation or an air updraft lifts a root out, earth, ice or sound break the glass, then any spell hits the heart; a Wall stops its snares; do not water a plant; move when a screen grows across your line
- **Players vs bots** (a boss every 5th wave; its core is the prize):

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 5 | 1 / 1 / 1 | the first boss wave on maps with soil beds or a greenhouse (it grows up through the floor where its intro starts): escorted by 2 / 3 / 4 root lurkers that rise from its root tips |

- **Deathmatch:** not eligible: a boss is a wave prize and a 6.75 m anchored tree would own an arena; the 60 s creature is drawn from the creature list only
- **Beasts school summon:** not a summon: bosses are never summoned (DESIGN 341 lists glyph moths, foldlings and the rune snake)


## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **creak** | CC0 creaking tree trunk / old wooden beam, shortened | a dry wooden creak under every windup and turn |
| **rustle** | CC0 leaves rustling in wind | short leaf rustle on sweeps and hits |
| **seed_launch** | CC0 wooden thunk + a short swish | a hollow wooden pop and a swish |
| **screen_grow** | CC0 bending branch + twigs cracking, time-squeezed (no pitch tuning) | a quick woody stretch and crackle |
| **ridge** | CC0 stone tiles cracking, gravel | tiles ticking and cracking along the root (the snare's tell) |
| **thorns** | CC0 dart whoosh x7, staggered | a dry crackle then a fan of short whips |
| **sap** | CC0 mud bubble / thick liquid gurgle | a thick gurgle and a wet slap |
| **glass_crack** | CC0 glass crack | a bright tick of a crack |
| **glass_heal** | synth: a soft filtered resin squeak (noise band, short envelope) | a tiny squeak as amber fills the crack |
| **glass_break** | CC0 glass jar breaking | a heavy jar shattering, a few big shards |
| **heart** | synth: a low wooden thump (filtered noise + 55 Hz body), not a human heartbeat | a slow woody beat when the heart is bare |
| **slam** | CC0 log dropped on stone | a heavy wooden crash with stone crack |
| **death** | CC0 tree creaking and cracking, leaves falling | a long creak, a split, a rush of leaves |

| cue | what it looks like |
| --- | --- |
| **sap_veins** | amber veins in the glass glow while the sap flows (the healing tell); a crack fills with amber light as it seals |
| **thirst** | the veins go grey from the top down; the torn root's tip glows in the colour of the school that tore it |
| **seed_mark** | a seed shadow and a ring of lifting soil where a seed will land, from 0.4 s into the windup |
| **ridge** | a line of tiles lifting and cracking along a root's path (the snare and heave tells) |
| **petals** | pink blossoms fall in idle and burst at the intro and the Bloom |
| **bark** | bark chips (real pieces) and pale sapwood at hits; amber sap runs down the bark |
| **heart_glow** | the heart pulses garnet; bare, it lights the canopy's underside |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10 |
| test_pot_heart (gate, to build) | `test_glass_heals_while_drinking` | with all six roots seated a crack seals in 1.2 s +-0.1; with one root torn no crack seals for 8 s |
| test_pot_heart | `test_root_lift_tears` | levitation raising a root segment 0.6 m for 0.8 s tears its anchor (the floor tiles over it break) and starts thirst; 0.4 m or 0.5 s does nothing; an air Burst under the root also tears it |
| test_pot_heart | `test_seed_blocks_line` | the seed lands within 0.3 m of the line from the target to the jar, at least 1.8 m from any wizard; the grown screen stops a Bolt aimed at the jar |
| test_pot_heart | `test_bough_sweep_contact` | the bough's collider meets the wizard and gives his centre of mass 2.5-3.5 m/s (knockdown); a wizard at 4.5 m is untouched |
| test_pot_heart | `test_heart_hits_by_tier` | normal: two solving hits on the bare heart end the fight; between them the glass regrows in 10 s; trials: one |
| test_pot_heart | `test_wear_topple` | cutting all six roots releases the anchor; the trunk tilts past 60 degrees within 3 s by physics and the jar breaks |
| test_pot_heart | `test_telegraph_floor` | on hard every attack's windup state lasts >= 0.3 s from its first frame to the active frame |
| test_pot_heart | `test_deterministic` | two runs with the same room seed give the same attack sequence and seed spots |

| shot | what it must show |
| --- | --- |
| pot_intro_12m | from 12 m: the eyes open, the sap veins light, the roots heave in a ring, the blossom burst |
| pot_root_lift | levitation lifting a root: tiles bursting, the veins going grey, the torn root glowing in the levitation colour |
| pot_glass_break | an earth Bolt shattering the jar in the thirst window and the bare heart hoisted |
| pot_seed_screen | the seed arc, the landing mark, the screen growing across the line to the jar |
| pot_sweep_contact | the bough sweep hitting a wizard who stood at the trunk's foot (knockdown) |
| pot_topple | all six roots cut: the tree falls by physics and the jar smashes |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 121-125, 184-194, 232-234, 353-373, 415-437): a glowing box seed arcs over and grows a breakable screen (max 3) plus an earth bolt; the puzzle steps exist (lift, break, hit), one hit wins.
- New: sap-flow healing glass with a thirst window (the physical reason a lifted root matters), air updraft as a lift, the body attacks (bough sweep and slam, root snare and stab, root heave) as real colliders, thorns and sap as solid and liquid matter, three phases, heart hits by tier, the topple wear path, the reel knockdown.
- Mass 300 -> 1800 kg (anchored). Palette: blossoms, heart, bark and gold moved off the Ward and school colours.
- The seed is a real 1.2 kg body (today a glowing box); seeds land on the line to the jar (today 1.6 m to the side of the player).
