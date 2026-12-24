# Heart of the Pot (chapter 2 boss)

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he circles it. A torn root makes it wrench its jar behind its trunk and stay so; the root is dead after it, so the next opening is another root. Three solving hits. Where the two differ, living_bosses.md holds.

Detailed, buildable design. Data: `data/creatures/bestiary/pot_heart.json`. DESIGN.md: boss table row "לב העציץ" ("a greenhouse tree whose roots are the arena; it throws seeds that grow into cover and obstacles; its heart is in a hanging glass pot: levitate a root out, break the glass, hit the heart") and the Hebrew summary "לב העציץ: התכנון המפורט". Disrupts: **the line of fire** (where you cast from).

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

The greenhouse's oldest tree, potted in the academy's first teaching pot and fed for a century on spilled growth tonics. Its sap pooled into a garnet heart that it hangs, like a lantern, in a glass bell jar on a brass chain; its roots learned to run under every floor tile of the greenhouse. A bark mask grew where a teaching label was once nailed. Not a dryad or a tree-spirit of legend: a potted specimen with a heart of sap.

- **Size:** 6.5 x 6.75 x 4.65 m (voxel 0.075 m): 328 px tall at 12 m; the jar 68 px.
- **Readability:** the bark is dark and the leaves mid-green, so the bright reads are few and meaningful: the tonic-green eyes, the pink blossoms, the jar's cyan glass with **sap veins lit by the growth tonic's chartreuse** (lit = it heals, grey = it can break) and the **garnet heart**. Every tell is on the floor or the jar, where the player looks.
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
| sap_glow | `#b0f000` | body |
| heart_dark | `#7a0f30` | body |
| heart | `#a8123c` | body |
| heart_glow | `#e0306a` | body |
| chain | `#b08858` | body |
| eyes | `#90c810` | body |
| mask_line | `#2a1930` | body |
| school_scorch | a lifted or burnt root glows in the colour of the school that tore it (levitation, telekinesis, air, fire) for the thirst window: the player sees what opened the glass | magic (reserved meaning) |

## 2. Body plan and rig

1800 kg, anchored to the floor's bedrock by its root crown (the tree never slides). Hinges let the trunk sway, reel and turn (+-0.35 rad), the boughs sweep and slam, the leaf clumps whip on springs, the six arena roots move as hinge chains whose tips are held in the floor by breakable soil anchors. The chain is pinned link to link; the jar hangs from it; the heart hangs in the jar on a sap stalk.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **root_crown** | 530 | fixed to the floor's bedrock (the anchor); released only when all six arena roots are severed | bark over pale root-wood, a dark heartwood core with the sap column rising through it | cannot come off; it is where the trunk breaks when the tree topples |
| **trunk** | 640 | two hinges at the root crown: pitch and roll +-0.18 rad, yaw +-0.35 rad (it turns to face); rig: trunk.pitch, trunk.yaw | bark 1 voxel, sapwood 3 voxels, heartwood to the core, the amber sap column (0.3 m wide) up the middle | never severed; splits along the grain only in death; chips and burns at the point of impact |
| **mask** | 40 | fixed to the trunk (its own VoxelPart so it chips and cracks on its own) | thick bark plates over heartwood, two resin eyes lit green by the tonic 2 voxels deep | the eyes go out when 60% of their resin is lost (the tree is blind on that side: its aim error +12 degrees); the mask cracks off at 50% cells as one bark plate |
| **bough_jar** | 110 | hinge to the trunk: pitch -0.6..+0.4, yaw +-0.3; rig: bough_jar.pitch (1.2 rad/s cap). It only carries the jar: the seeds are thrown by bough_rear, so the jar never whips (critique 15) | bark over wood with the sap line running inside to the chain | breaks in two stages (deep cut or charred to 50%, then off) only after the heart is bare: before that it is a guarded puzzle part (chips, never below 75%) |
| **bough_left** | 90 | hinge to the trunk: yaw -0.7..+0.8 (the sweep), pitch -0.9..+0.6 (the slam); rig: bough_left.yaw, bough_left.pitch | bark over wood, thorn studs on the outer edge | two stages (blades, a great earth bolt, or fire burning through 2 s): once off, bough_sweep and bough_slam are gone; it falls as a log (a real body, 90 kg, it rolls) |
| **bough_rear** | 70 | hinge to the trunk: pitch +-0.5 (the seed throw over the crown), yaw +-0.6 (the rear swat); rig: bough_rear.pitch, bough_rear.yaw | bark over wood | two stages; it carries two canopy clumps that fall with it |
| **canopy_x4** | 120 | spring hinge to its bough +-0.3 rad; rig: canopy (soft: they lag and whip) | dense leaf matter to the centre over a twig mesh, blossoms on the outside (never a shell of leaves) | cut or burnt away clump by clump (leaves fall as light pieces, capped); each clump lost exposes the heart's hoist 25% more |
| **arena_roots_x6** | 150 | a hinge chain (+-0.4 rad per segment) from the root crown; rig: root_segment. Each tip is held in the floor by a soil anchor, a breakable joint that tears when the impulse out of the soil passes anchor_tear_J within 0.25 s (section 5) | bark over pale root-wood with a sap thread at the core | a root is cut in two stages (blades, fire 2 s, a great earth bolt) and stays cut; a torn root (its anchor out) stays attached and writhes |
| **hanging_chain** | 6 | pin joints link to link from the bough tip: a 1.5 m pendulum with the jar (period 2.5 s, idle sway +-0.12 rad, damped by the bough) | solid brass links with the sap tube threaded through them | one blades or metal hit on a link, or a frozen link struck: the jar falls (see the puzzle: an alternative answer) |
| **glass_pot** | 32 | pin to the last chain link | living glass two voxels thick with amber sap veins running inside it; brass rim bands | the puzzle part: cracks seal while sap flows; broken by earth, ice, sound or a blunt total during the thirst window (section 5); glass striking the trunk or a bough is a blunt hit on the glass (a crack that seals at once while the sap flows); on the floor after a chain cut, with its sap tube cut, it cannot heal |
| **heart** | 12 | a sap stalk (hinge +-0.5) from the jar's lid; rig: heart_stalk | a garnet sap heart: hard resin rind, soft garnet sap flesh, a seed stone (the core) at the centre | the target: each solving hit takes a crater of sap; it never comes off before death |

**Never hollow:** never hollow: bark over sapwood over dark heartwood to the core, an amber sap column up the trunk and along the jar bough, sap threads in every root; leaf clumps are solid leaf matter; the glass is two voxels of living glass with sap veins; the heart is resin rind over garnet sap around a seed stone

**Wounds:** bark chips fly as real pieces and pale sapwood shows, deeper hits weep amber sap that runs down the bark; fire chars bark black then glows in the cracks; cuts show the grain and the rings

**Remains:** the tree stays where it stood as a dead, leafless trunk (a map Breakable of 1800 kg that can still be broken up), boughs and roots that came off lie as logs, the leaves cover the floor, the jar's glass is in shards; the seed stone (the core) drops from the heart; trial: the seed stone flies to the book

**Rig (creature_rig.gd units).** the global rig drives every hinge at kp 42 1/s up to 36 rad/s: a 640 kg trunk and a 3 kg leaf would both snap to a target in two frames. The tree overrides every joint: heavy parts are slow to start and slow to stop, the canopy springs lag, the roots are quick. kp values here are rig units (round 1 gave torque-style gains such as kp 9000: critique 3).

| joint | part | axis | kp 1/s | kd | max_speed rad/s | accel rad/s^2 | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **trunk.pitch** | trunk | pitch/roll | 6 | 0.3 | 0.6 | 3 | sways and reels; 640 kg |
| **trunk.yaw** | trunk | yaw | 4 | 0.3 | 0.6 | 2 | turn to face (0.6 rad/s) |
| **bough_jar.pitch** | bough_jar | pitch/yaw | 8 | 0.25 | 1.2 | 6 | 110 kg: it carries the jar, never throws |
| **bough_left.yaw** | bough_left | yaw | 12 | 0.2 | 1.6 | 6 | the sweep |
| **bough_left.pitch** | bough_left | pitch | 14 | 0.2 | 2 | 14 | the slam (gravity helps the drop) |
| **bough_rear.pitch** | bough_rear | pitch | 12 | 0.2 | 2.2 | 12 | the seed throw over the crown |
| **bough_rear.yaw** | bough_rear | yaw | 12 | 0.2 | 2.2 | 12 | the rear swat |
| **canopy** | canopy_x4 | spring | 5 | 0.05 | 3 | 20 | 30 kg clumps: lag and whip |
| **root_segment** | arena_roots_x6 | chain | 20 | 0.15 | 4 | 40 | drives one 8.3 kg segment of one root at a time (the 150 kg is six roots of three segments): quick |
| **heart_stalk** | heart | hinge | 30 | 0.2 | 6 | 60 | 12 kg |

Anticipation and strike speeds (the cock is always slower than the blow; `test_anticipation_speeds` measures them):

| attack | joint | cock rad | cock mean rad/s | strike rad | strike mean rad/s |
| --- | --- | --- | --- | --- | --- |
| **seed_lob** | bough_rear.pitch | 0.5 | 0.6 | 0.6 | 2 |
| **bough_sweep** | bough_left.yaw | 0.6 | 0.9 | 1.35 | 1.4 |
| **bough_slam** | bough_left.pitch | 0.9 | 1 | 1.45 | 1.8 |
| **root_stab** | root_segment | 1 | 1.8 | 1.2 | 3.6 |
| **rear_swat** | bough_rear.yaw | 0.45 | 0.6 | 0.95 | 1.9 |
| **thorn_volley** | trunk.pitch | 0.04 | 0.07 | 0.08 | 0.4 |

## 3. Animation set

The tree never travels: its motion is sway, reach and roots. Every state below is driven by the rig's PD targets (keyed poses) with procedural secondary motion (canopy springs, leaf shiver, sap pulse). Its 'knockdown' is a **reel** (anchored, it cannot fall); un-anchored by cutting all roots it **topples** for real. Hurt flinches by direction and strength: the struck part takes its share of the push (0.35 point share) and flinches away; bark chips and sap weeps at the point. Round 2: every joint has rig-unit gains and speed caps (section 2), so the trunk starts and stops slowly, the boughs swing through in about a second and the roots are quick; poise and reactions are listed after the poses.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 3 / 6 | keyed rest + procedural sway (0.12 Hz, 0.015 rad trunk, 0.08 rad canopy springs) + seeded wind gusts | 0 s rest; 2 s rest (trunk yaw drifts +-0.05 toward the nearest wizard) | the mask blinks its tonic-green eyes every 3-7 s (seeded), leaves shiver, a blossom falls every few seconds; the heart beats (glow 0.7 -> 1.0, 1.4 s period) and the sap veins in the glass pulse with it; variation: 1 in 3 idles the canopy shakes off petals; 1 in 4 a root shifts under the floor (tiles click) |
| **root_creep** | while re-seating | procedural: when the thirst ends the torn root drags itself back over the floor to its socket at 0.3 m/s (visible, scraping), then root_stab drives it in | 0 s rest | tiles click; the root's bark scrapes; it is its only locomotion (the tree never travels) |
| **turn** | 0.6 | PD yaw of the trunk to the target (0.6 rad/s, +-0.35), mask leading by 0.1 s, canopy lagging on springs | 0 s rest; 0.6 s rest (yawed) | creak of the trunk; leaves whip on the side that turns away |
| **intro** | 3.2 | keyed: the tree wakes when the room's trial starts or a wizard comes within 14 m | 0 s rest; 1 s hoist; 2.2 s sweep_cock; 3.2 s rest | 0-1 s: the tonic-green eyes open in the bark mask, sap floods into the glass veins (they light bottom to top); 1-2.2 s: the roots heave under the floor in a ring (tiles lift and crack), the jar bough lifts the jar; 2.2-3.2 s: the canopy shakes and throws a burst of blossoms (a petal cloud) - the fight starts |
| **alert** | 0.5 | keyed: the mask turns to a new threat (a wizard who lifts a root or draws at the jar) | 0 s rest; 0.5 s rest (yawed to the threat) | eyes flare; a low creak |
| **seed_windup** | 0.9 | keyed seed_cock on bough_rear (it reaches over the crown); a seed pod swells at its tip | 0 s rest; 0.55 s seed_cock; 0.9 s seed_cock | the pod glows chartreuse from 0.3 to 1.0; the landing spot shows the seed's shadow and a ring of sprouting shoots from 0.4 s |
| **seed_throw** | 0.25 | physics: bough_rear's PD target jumps to seed_throw (2.2 rad/s cap); the pod is released at the top of the arc as a real body (1.2 kg) | 0 s seed_cock; 0.25 s seed_throw | leaves whip forward; creak |
| **screen_grow** | 0.8 | the seed's voxels grow (a scripted voxel growth, collision live as it grows) into a 2.4 x 1.82 x 0.16 m wooden screen | 0 s seed; 0.8 s screen | the screen pushes loose things aside as it grows (real impulses); green shoots at its foot |
| **sweep_windup** | 0.7 | keyed sweep_cock | 0 s rest; 0.7 s sweep_cock | bark creaks, leaves rustle along the bough, the mask turns toward the target, thorn studs glint |
| **sweep** | 1 | physics: the bough's yaw target jumps to sweep_end; the rig (1.6 rad/s cap, 6 rad/s^2) carries 90 kg round in 1.0 s; its collider hits what it meets | 0 s sweep_cock; 1 s sweep_end | leaves trail; on contact the bough flexes back 0.1 rad |
| **thorn_windup** | 0.6 | keyed: the trunk's thorn cluster stands up facing the target (voxel bristle), trunk leans back 0.04 | 0 s rest; 0.6 s rest (leaned) | the thorn tips glow chartreuse, a dry crackle |
| **snare_windup** | 0.75 | procedural: a living root whips out of the tiles and runs over them toward the target's foot (2.5 m/s, 3 Hz side whip), shoots sprouting behind it | 0 s rest | the mask looks down; soil spits from the cracks |
| **sap_windup** | 0.5 | keyed: the mask's mouth bulges amber, the trunk leans back 0.06 | 0 s rest; 0.5 s seed_cock | sap gurgle |
| **root_stab_windup** | 0.6 | keyed: the torn root, back at its socket after root_creep, rears up 1.2 m (its chain curls), tip glowing chartreuse; shoots sprout in the 0.8 m patch at the socket | 0 s rest; 0.6 s rest (root reared) | dust and soil fall from the root |
| **heave_windup** | 0.8 | procedural: a fast surge from the trunk to the target (8 m/s): tiles burst up in a fountain ahead of it, root knuckles break through | 0 s rest; 0.8 s seed_cock | the whole tree leans toward the line; roots groan |
| **slam_windup** | 1 | keyed slam_raise; the bough's shadow lands on the floor at the slam spot and darkens | 0 s rest; 1 s slam_raise | leaves shed from the raised bough; the trunk creaks back |
| **slam** | 0.85 | physics: the bough's pitch target jumps to slam_end; it strikes the floor | 0 s slam_raise; 0.85 s slam_end | the floor cracks; the bough is stuck 1.5 s (recover) |
| **recover** | 0.6 | keyed back to rest | 0 s any; 0.6 s rest | boughs settle with an overshoot |
| **hurt** | 0.15 / 0.4 | physics impulse at the point through the knockback model + the struck part's own flinch (0.25 rad per m/s of its dv, up to 0.5) away from the hit; the trunk sways by the poise lines |  | by strength: bark chips (rock), sap weeps (stagger), a bough bends back and leaves shower (bigger); by direction: the struck side's leaves whip away; the mask grimaces (bark lines tighten) on hits near it |
| **stagger** | 0.6 | physics: the trunk sways from the push with 2 overshoots (kp x0.5 for 0.4 s) |  | the telegraph in progress is lost; leaves shower |
| **knockdown** | 1.5 | physics: the reel - the trunk is bent back by the push to -0.18 rad (kp x0.2), boughs whip, the mask dazed (eyes dim) | 0 s reel | its knockdown is a reel: anchored, it cannot fall; un-anchored (all roots cut) it is a real topple (death) |
| **getup** | 1 | PD back to rest with two overshoots | 0 s reel; 1 s rest | eyes relight, leaves settle |
| **thirst** | 8 | special: a root is torn (lifted out); the sap stops | 0 s reel; 1 s rest | the sap veins in the glass go grey from the top down in 0.4 s, the heart's glow drops to 0.5, the tree thrashes its boughs once (a shriek of wood), leaves fall; the torn root writhes on the floor and its tip glows in the colour of the school that tore it |
| **phase_change** | 1.6 | keyed: glass_break (P2 to P3): the jar shatters; the heart drops 0.3 m on its stalk; the bough hoists the bare heart into the canopy edge | 0 s reel; 0.6 s hoist; 1.6 s rest | glass shards fall as real pieces; sap spills; the canopy bristles |
| **heart_hit** | 1.2 | physics + keyed: a solving hit on the heart: the whole tree convulses (reel) and the glass starts regrowing from the rim | 0 s reel; 1.2 s rest | sap sprays from the heart; every leaf shivers; a deep wooden groan |
| **death** | 2.5 | physics: the trunk's motors go limp (kp 0); by cause |  | by cause: heart pierced (the leaves brown in a wave from the top, blossoms fall, the trunk sags and splits along the grain, the seed stone drops), burned (the canopy burns out, ash falls, the trunk stands charred), frozen (frost climbs from the roots, it stands grey-white and cracks into chunks when struck), toppled (all roots cut: it falls by its lean, the jar smashes) |
| **rear_windup** | 0.8 | keyed rear_cock: bough_rear swings out behind the trunk; two eye-knots on the trunk's back open | 0 s rest; 0.8 s rear_cock | leaves hiss; the mask's eyes slide back in the bark |
| **rear_swat** | 0.5 | physics: bough_rear's yaw target jumps to rear_end (2.2 rad/s cap) | 0 s rear_cock; 0.5 s rear_end | leaves trail; on contact the bough flexes back 0.1 rad |

Key poses:

| pose (rad) | trunk.pitch | trunk.yaw | bough_jar.pitch | bough_left.yaw | bough_left.pitch | bough_rear.pitch | bough_rear.yaw |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **rest** | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| **seed_cock** | -0.05 | 0.1 | -0.1 | 0 | 0.1 | -0.5 | 0 |
| **seed_throw** | 0.06 | -0.05 | 0 | 0 | 0 | 0.1 | 0 |
| **sweep_cock** | 0 | -0.3 | 0.1 | -0.6 | 0.1 | 0 | 0 |
| **sweep_end** | 0.02 | 0.3 | -0.1 | 0.75 | 0.15 | 0 | 0 |
| **slam_raise** | -0.1 | 0 | -0.2 | 0.1 | -0.9 | 0.2 | 0 |
| **slam_end** | 0.12 | 0 | 0.1 | 0.1 | 0.55 | -0.1 | 0 |
| **hoist** | -0.04 | 0 | -0.55 | 0 | -0.2 | 0 | 0 |
| **reel** | -0.18 | 0 | 0.3 | 0.2 | 0.4 | 0.4 | 0 |
| **rear_cock** | 0.02 | 0 | 0 | 0 | 0 | 0.1 | 0.45 |
| **rear_end** | -0.02 | 0 | 0 | 0 | 0 | 0.1 | -0.5 |

**Poise (pushes on it).** anchored by its root crown, it sways about it: a point push gives the trunk top dv = 2.0 J k x 4 x 6 / 62,500 (coef 0.000768 per N s); a blast low on the trunk has a short lever and mostly throws the boughs, roots and leaves it reaches. The struck part takes part_share 0.35 of the push as its own swing: a medium earth bolt on bough_left swings it 0.5 rad and drops its leaves even though the trunk only rocks. A medium bolt never staggers it; a great charged earth bolt does; two together reel it.

| spell | J N s | school k | lever coef | dv m/s | tier | how |
| --- | --- | --- | --- | --- | --- | --- |
| medium fire bolt on the trunk | 31 | 1.15 | 0.000768 | 0.027 | rock | rock: bark chips, the struck side's leaves whip, the trunk sways 1 cm |
| medium earth bolt on the trunk | 86.9 | 1.45 | 0.000768 | 0.097 | rock | rock: a bark crater, sap weeps, a creak |
| great charged air bolt on the trunk | 110.4 | 2.5 | 0.000768 | 0.212 | rock | rock: the canopy is stripped on that side, the trunk leans and springs back |
| great charged earth bolt on the trunk | 386.4 | 1.45 | 0.000768 | 0.43 | stagger | stagger: the telegraph in progress is lost (once per 3 s) |
| two great charged earth bolts in one step | 772.8 | 1.45 | 0.000768 | 0.861 | knockdown | knockdown: the reel (1.5 s) |
| large charged Burst at the trunk's foot (1 m) | 106.7 | 1.15 | 0.000520 | 0.064 | rock | rock on the trunk; every root and bough in the radius flinches hard and loses leaves |

- **Interrupts:** at most one per 3 s (poise recharge); a knockdown at most once per 8 s. a stagger-tier hit on the cocked bough (bough_sweep's counter) counts against the same 3 s.

**Reaction to every spell (CLAUDE.md "creatures react to every spell").**

- **push:** every spell pushes it through the knockback model with its real levers: the struck bough, root or clump takes 35% of the push as its own swing, the trunk sways by the poise lines; nothing is absorbed without motion
- **voxels:** bark chips fly as real pieces and pale sapwood shows; fire chars bark black and glows in the cracks; frost whitens and splits bark; a blade shows the grain and rings; lightning leaves a branching scorch along the sap; water darkens and runs down the bark
- **lodge:** stones, ice shards, metal shards, blades and its own thrown-back thorns lodge in the bark and move with the part; fluids splash and run down; a lodged stone in a root makes it limp
- **sever:** roots, boughs, canopy clumps and chain links come off as section 2 says; the trunk never does
- **flinch:** the struck part flinches away from the hit at 0.25 rad per m/s of its own dv (up to 0.5 rad), the canopy on that side whips, the mask winces (bark lines tighten) on any hit within 1.5 m of it
- **cry:** a wooden groan and creak scaled by the hit (CC0 tree creak, L1 crisp, short tail), a split-and-shriek of wood on a severing; never a voice
- **status:** burning: flame climbs the bark grain and leaves curl; wet: bark darkens and drips; frozen: frost climbs and leaves stiffen white; charged: sparks crawl the sap veins; gripped: the held root trembles in the air; slowed: leaves fall in slow motion; confused: the green-gold eyes roll and the mask's lines twist; blinded: a shadow film over the eyes; transmuted: the root's bark turns to stone grain; grown (the life mistake): blossoms burst open
- **interrupt:** by the poise rule: a stagger-tier hit on the trunk or on the cocked bough cancels the telegraph in progress once per 3 s; hits inside that time still push, flinch, chip and cry; a solving hit always reels it

## 4. Attacks

Nine moves in three phases. Its body hits (bough sweep, bough slam, root stab, root heave, snare) are real colliders moving through the world; its missiles (seeds, thorns, sap) are solid or liquid matter that lodge, splash or grow.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **seed_lob** | 0.9 s: the rear bough reaches over the crown and draws back, a seed pod swells with a chartreuse glow at its tip; from 0.4 s the seed's shadow and a ring of sprouting shoots mark where it will land | 4-13 m; an arc; it lands on the line between the target and the jar (1.6 m to the side of the target, never closer than 1.8 m), then grows a screen | active 0.25 s, recover 0.6 s | the seed is solid: a 1.2 kg nut at 9 m/s, blunt J 10.8 if it lands on someone; the screen that grows is cover for both sides | rock (J 11 N s point: dv 0.36 m/s) | hit the seed in flight (any Bolt pops it: no screen); burn or break the screen (fire, earth); move to a new line | 4.8 | its point is the line of fire: the screen grows across the line from you to the jar, so a spell drawn and aimed at the jar must be re-aimed | rooted, thirst, bare_heart |
| **root_snare** | 0.75 s: a living root whips up out of the floor tiles and runs over them toward your foot, bark scales flicking, chartreuse tonic glints along it and green shoots sprouting in its wake | 0-9 m; the nearer shin; the ridge's path is visible the whole 0.75 s | active 0.2 s, recover 0.5 s | a 4 kg shoot wraps the shin (blunt J 6, light body m v), then drags the wizard toward the trunk 2 s at 4 m/s2 (a real force on the shin, never a hit's J) | rock (J 6 N s point: dv 0.20 m/s) | step 0.9 m sideways after the lock (0.4 s); jump; a Wall across its path stops it; cut the shoot (any Bolt: it is 4 kg of wood); levitation frees | 6 | the drag shakes the wand line (tremor 0.02 screen) but never cancels it; while he is held no attack that can reach him winds up (hold rule), so the drag is a repositioning, not a combo | rooted, thirst, bare_heart |
| **bough_sweep** | 0.7 s: the left bough cocks back with a creak, leaves rustle along it, the mask turns to the target and the thorn studs glint | 0-4 m; a 140 degree arc round the trunk at 1.0-1.6 m height (the bough's collider) | active 1 s, recover 0.6 s | body contact by the contact rule: blunt J 125 where the bough meets (thorn studs stab J 3 more) | knockdown (J 125 N s point: dv 4.21 m/s) | step out past 4 m; Ward (half the push); a Wall in the arc takes the blow (it breaks); a stagger-tier hit on the cocked bough | 5 | the knockdown cancels any stroke; drawing at the trunk's foot is the mistake it punishes; it never winds up while that wizard is held by a shoot | rooted, thirst, bare_heart |
| **thorn_volley** | 0.6 s: a cluster of thorns stands up on the trunk facing the target, tips glowing chartreuse, the trunk leans back | 2-12 m; 7 thorns in a 6 degree cone | active 0.2 s, recover 0.5 s | solid thorns 0.04 kg at 28 m/s: stab J 1.1 each, they lodge in robe and flesh (solid matter rule) | rock (J 8 N s point: dv 0.26 m/s) | cover (a screen it grew works for you too); Wall; Ward; sidestep 1 m | 7 | a thorn lodged in the wand forearm jerks the line (tremor 0.03 for 0.4 s): finish short strokes between volleys | rooted, thirst, bare_heart |
| **sap_spit** | 0.5 s: the bark mouth bulges amber and gurgles, the trunk leans back | 2-10 m; a 0.8 kg glob on an arc | active 0.2 s, recover 0.5 s | splash J 8.8; it sticks: on the wand hand the stroke drags (stroke points lag 0.04 s) for 4 s; water washes it, fire burns it off (and the robe) | rock (J 9 N s point: dv 0.30 m/s) | sidestep; Ward; water on the hand washes it | 5 | the sticky hand makes long strokes slower: draw short glyphs until it is washed | thirst, bare_heart |
| **root_stab** | 0.6 s: a torn root that has crept back to its socket rears 1.2 m, its tip glowing chartreuse; green shoots and sap beads sprout in a 0.8 m patch at the socket (the spot is known for the whole thirst window) | 0-6 m; the 0.8 m patch at the root's own socket | active 0.35 s, recover 0.4 s | the root tip drives into its socket: stab J 58 on whoever stands on the patch (contact rule) | stagger (J 58 N s point: dv 1.95 m/s) | step out of the cracked circle; hold the root up with levitation or telekinesis (it cannot re-seat) | 8 | it comes only when a root re-seats (the thirst window ends): stand off the sprouting patch | thirst, bare_heart |
| **root_heave** | 0.8 s: a fast surge runs from the trunk to the target: floor tiles burst upward in a fountain ahead of it, root knuckles breaking through, and the whole tree leans toward the line | 3-9 m; a line 6 m long and 1.2 m wide from the trunk through the target | active 0.3 s, recover 0.8 s | roots surge up along the line: a blast (J 28, radius 1.2 m from the line), the floor's top layer breaks into rubble | knockdown (J 28 N s at the centre, falling off to 0 at 1.2 m: dv 3.31 m/s) | step off the line sideways; levitation (a jumping wizard is thrown higher); a Wall on the line takes the first 2 m | 8 | a knockdown cancels any stroke | bare_heart |
| **bough_slam** | 1 s: the left bough rises high overhead shedding leaves; its shadow lands on the floor at the slam spot and darkens | 0-5 m; a 2.2 m circle under the bough's tip | active 0.85 s, recover 1.5 s | the bough strikes the floor: a blast (J 45, radius 2.2 m) and a crater; whoever is directly under the tip takes the crush (blunt J 183, contact rule); it stays stuck 1.5 s (open to cutting) | fly (J 45 N s at the centre, falling off to 0 at 2.2 m: dv 5.31 m/s) | leave the shadow; Ward (half); cut the bough while it is stuck | 10 | a fly-tier throw cancels the stroke and the charged orb | bare_heart |
| **rear_swat** | 0.8 s: behind the trunk the rear bough swings out and cocks, its leaves hissing, and two eye-knots open in the bark on the tree's back (it sees you) | 0-4 m; a 140 degree arc behind the trunk at 1.0-1.8 m height (the bough's collider) | active 0.5 s, recover 0.6 s | body contact by the contact rule: blunt J 137 where the bough meets | knockdown (J 137 N s point: dv 4.62 m/s) | step out past 4 m; Ward (half the push); a Wall in the arc takes the blow (it breaks); a stagger-tier hit on the cocked bough | 5 | its back is not a blind spot: the knockdown cancels any stroke drawn there | rooted, thirst, bare_heart |

**Aim and lock** (`tracked` locks `lock_s` before release; `committed` fixes the spot at the windup's start):

| attack | aim | lock s | how |
| --- | --- | --- | --- |
| **seed_lob** | tracked | 0.5 | the landing spot follows the line from the target to the jar until the shadow appears, 0.5 s before the throw; then it is fixed |
| **root_snare** | tracked | 0.4 | the shoot heads for where the foot was 0.4 s before the grab |
| **bough_sweep** | self_area | - | an arc round its own trunk; the arc's side is fixed when the cock starts |
| **thorn_volley** | tracked | 0.35 | the cone's axis freezes 0.35 s before the volley: a 1 m sidestep then clears a 6 degree cone at 10 m |
| **sap_spit** | tracked | 0.35 | the arc is fixed 0.35 s before the spit |
| **root_stab** | committed | 0.6 | the socket: fixed for the whole thirst window |
| **root_heave** | committed | 0.8 | the line is fixed when the surge leaves the trunk |
| **bough_slam** | committed | 1 | the shadow lands where the slam will, at the windup's start |
| **rear_swat** | self_area | - | an arc behind its own trunk |

**Body contacts (the contact rule):**

| attack | rule | M kg | v m/s | e | J N s | tier on the wizard | why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **root_snare** | mv | 4 | 1.5 | - | 6 | rock | a light shoot: J = m v |
| **bough_sweep** | effective_mass | 187.5 | 2.52 | 0.1 | 124.9 | knockdown | bough_left (90 kg, a 4.5 m limb: I = 607.5 kg m^2 about its hinge) meets the wizard 1.8 m out at the strike's mean 1.4 rad/s |
| **root_stab** | effective_mass | 8.33 | 7.2 | 0.1 | 57.8 | stagger | the reared root's last segment (8.3 kg) drives down at its tip, 2.0 m from the bend, at 3.6 rad/s |
| **bough_slam** | effective_mass | 37.97 | 7.2 | 0.1 | 183.3 | fly | bough_left's tip (effective 38 kg at 4.0 m) at the strike's mean 1.8 rad/s |
| **rear_swat** | effective_mass | 165.91 | 2.85 | 0.1 | 137 | knockdown | bough_rear (70 kg, a 4 m limb: I = 373 kg m^2) meets the wizard 1.5 m out at the strike's mean 1.9 rad/s |

**Holds:** while a wizard is held by a root_snare shoot no windup that can reach him starts (bough_sweep, rear_swat, bough_slam, root_stab, root_heave); the shoot releases at the drag's end (2 s) or at the first frame of such a windup (grace 0.6 s)

| attack | hold | s | released by |
| --- | --- | --- | --- |
| **root_snare** | drag | 2 | the drag's end (2 s), a cut shoot, levitation, or the first frame of any windup that could reach him; the shoot lets go and withers |

**Telegraph signatures** (each floor tell distinct; critique 11):

| tell | attack | shape | matter and colour | motion | sound | differs from |
| --- | --- | --- | --- | --- | --- | --- |
| **snare_whip** | root_snare | one living root running over the tiles toward a foot | bark scales, chartreuse tonic glints, green shoots in its wake | 2.5 m/s with a 3 Hz side whip | a wet woody slither and a leaf rustle | the root lurker's burrow (a dust ridge under the tiles with root hairs) and the whale's ink wake |
| **heave_fountain** | root_heave | a straight line of tiles bursting upward in a fountain ahead of a surge | tile shards, soil, root knuckles | 8 m/s from the trunk outward, the tree leaning after it | a rolling crack of tiles | the snare's single whipping root; the lurker's slow ridge |
| **stab_sprouts** | root_stab | a 0.8 m patch of sprouting shoots and sap beads at a root's socket, the reared root above it | green shoots, amber sap beads, a chartreuse tip glow | shoots grow 0 -> 0.3 m over the windup, the root above trembles | a creak and dripping sap | the lurker's erupt (a cracking 0.8 m ring of dust) |
| **seed_shadow** | seed_lob | a seed's shadow ringed by sprouting shoots | shadow, shoots, soil crumbs | the shadow sharpens as the pod swells | a hollow wooden pop | the slam's leaf-shaped shadow |
| **slam_shadow** | bough_slam | the raised bough's own leaf-shaped shadow | shadow with falling leaves landing in it | darkens and sharpens as the bough rises | the trunk's long creak | the seed's small round shadow |

## 5. Mechanic, phases and school reactions

**What it disrupts:** the line of fire (where you cast from): it grows screens across your line to its heart and drags you to its trunk

**How the player beats it:** tear a root's anchor out of the floor (an air Burst's updraft, levitation or telekinesis) to stop the sap, break the glass while it cannot heal (earth, ice, sound, or enough blunt force), then hit the bare heart; keep moving to a clear line as screens grow

**Phases.** The puzzle sets the phase: rooted (healing glass) -> thirst (a root torn, 8 s) -> bare heart (glass broken). After each heart hit the glass regrows in 10 s and the player must tear a root again.

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **rooted** | the intro ends | seed_lob, root_snare, bough_sweep, thorn_volley, rear_swat | one attack per interval (4.8 s), melee pre-empts | the glass heals; the heart is out of reach |
| **thirst** | a root's anchor is torn (anchor_tear_J out of the soil within 0.25 s) | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab, rear_swat | interval x0.85; the tree turns to whoever tore the root | 8 s with no healing; it ends with root_stab as the root re-seats; after the first thirst the tree stays in this attack set |
| **bare_heart** | the glass breaks | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab, root_heave, bough_slam, rear_swat | interval x0.8; between attacks the jar bough hoists the bare heart to 4.6 m under its own wood (never into the leaves) | each solving hit on the heart reels the tree and starts the glass regrowing (glass_regrow_s): the loop repeats until heart_hits |

- **Puzzle (Guy's decision, kept):** DESIGN: 'its heart hangs in a glass pot: levitate a root out, break the glass, hit the heart'. Kept and made physical: the glass heals while all roots drink; a root torn out of its anchor stops the sap 8 s (levitation, telekinesis, or an air Burst's updraft: chapter 2 can solve it); earth, ice or sound break the glass in that window; any spell on the bare heart is a solving hit
- **Guarded parts:** glass, heart and the jar bough are guarded while the puzzle is not at their step (a wrong answer chips 30% of the blow, never below 75% of the part, as on beasts/chapter1)
- **Wear (players vs bots):** three cracks open at once break even healing glass (four wizards hitting together); cutting all six roots un-anchors it: it topples by physics, the jar smashes, the heart is bare on the floor for 6 s and any hit counts; burning the bare heart 3 s counts as a solving hit
- **heart_hits by tier (trials / easy / normal / hard):** 1 / 2 / 3 / 3
- **Guard (shared rule):** a wrong answer chips 0.3 of the blow, never below 0.75 of the part. glass, heart and jar bough while the puzzle is not at their step; roots, boughs and canopy are never guarded
- **Wear threshold reachable under the guard:** all six roots cut (the topple) at 1; roots are never guarded, and the three-crack break counts open cracks, not glass cells, so neither path meets the 75% floor
- **Enrage:** after the second solving hit (or 240 s): Bloom - every blossom opens, seed lobs come in pairs, up to 5 screens, cooldowns x0.85; telegraphs unchanged
- **End:** heart_hits solving hits, or the topple plus one hit; it never ends by damage to the trunk
- **Intro:** the eyes open in the bark mask, sap floods the glass veins, the roots heave in a ring under the floor, a burst of blossoms (3.2 s; the camera holds the jar)
- **Defeat:** the last solving hit: the heart cracks, its glow pours out as a wave of light down the trunk, the leaves brown from the top, the seed stone drops from the heart
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **Heartseed** (school: nature). Regrowth: a Wall you cast that is broken regrows half its cells from its base over 3 s, once per Wall. The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | Wood burns: bark chars and the fire spreads 0.25 m/s over leaves (a clump burns out in 4 s, its leaves fall as ash); a root burnt 2 s is cut. Fire on the glass does nothing (glass); fire on the bare heart 3 s is a solving hit. A wet tree (water) does not catch for 6 s | yes: burning the bare heart, or burning roots and boughs off |
| **water** | wet | Water feeds it (chapter 2's trap): a water hit on a root or the trunk heals 2 open cracks at once and adds 2 s to the next sap flow; it also puts out its fires and makes it unburnable 6 s | no |
| **earth** | - | The glass-breaker: an earth Bolt on the jar breaks it in the thirst window; out of it the crack seals. On wood: full blunt (bark craters); a great earth bolt cuts a root in one stage | yes: breaks the glass (step 2) |
| **air** | - | An air Burst or Nova cast at the floor rises as an updraft: a medium one centred within 1.5 m of a root tears its anchor (157 N s up against anchor_tear_J 150: chapter 2's air lesson). A gust strips leaves (a clump thins) and blows seeds off course (+-2 m) | opens step 1 |
| **ice** | frozen | Frost on the jar freezes the sap veins 4 s (no healing even while roots drink) and the next hit breaks the frozen glass; frost on a root freezes it in the floor (it cannot snare 4 s); a frozen chain link breaks on a blow (the jar falls) | yes: breaks the glass |
| **lightning** | charged | The sap conducts: a lightning hit runs down the roots and stuns every root 1.5 s (no snare, no stab); wet wood stuns 3 s. It does not open the glass | no |
| **telekinesis** | gripped | Grips a root segment and pulls it out of the soil (900 N for 0.25 s): the cleanest way to tear a root (step 1). Grips a seed in flight and throws it back (it grows a screen where it lands). The jar cannot be pulled off its chain (the chain holds 900 N) | opens step 1 |
| **levitation** | floating | Levitation on a root pulls it out of the soil with more than 900 N for 0.25 s (DESIGN's answer: step 1). Levitation on a wizard frees him from a snare and lifts him over the root heave | opens step 1 |
| **metal** | - | The chain is brass: a metal spell cannot pull it, but a metal blade cuts a link (the jar falls). Metal shards lodge in bark; a metal Bolt on the trunk lodges its shards in the bark (they stay) | with the chain cut |
| **psychic** | confused | The mask is a mind: psychic confuses it 3 s: seeds land at random (they can grow screens that help you), sweeps aim at the nearest prop; the psychic ripple shivers every leaf on the canopy (its physical answer) | no |
| **shadow** | blinded | Shadow over the mask blinds it 3 s: it keeps lobbing seeds at the last place it saw you and cannot place screens on your new line; the shadow pools on the mask and clings there for the 3 s | no |
| **necromancy** | - | It is alive, but wood is not flesh: necromancy withers a leaf clump (it browns and drops) and makes no undead. A severed bough can be raised as a log that rolls at the foes 6 s | no |
| **life** | grown | Life heals it (heals 3 cracks and regrows one leaf clump): a mistake. Life on a screen makes it bloom (it grows 30% taller): a mistake too | no |
| **blood** | - | Sap is not blood: a blood cut is an ordinary cut on bark; it does not bleed | only by wear |
| **arcane** | - | Raw force: full blunt on whatever it hits; on the glass it is blunt (counts toward glass_break_J) | through the wear path |
| **time** | slowed | A slow zone on the tree halves its sap flow: cracks seal in 2.4 s (heal_s x2), its attacks are telegraphed x2. A rewind on the glass undoes one healed crack | no |
| **gravity** | heavy | Heavy on the jar pulls it down on its chain (the chain links strain; a heavy jar dropped by a chain cut breaks); heavy on a root presses it in (cannot be lifted 4 s: a mistake) | no |
| **space** | - | A portal under the jar swallows it: the jar is pulled through and falls from the exit 2 m up (it breaks if the sap is stopped) | can open the glass |
| **alchemy** | transmuted | Turns a root to stone (it cannot snare, cannot be lifted) or the glass to brittle crystal (the next blunt hit shatters it even while healing) | yes: glass to crystal, then a hit |
| **size** | resized | Shrink on the jar makes it a small target but does not break it; shrink on a root halves its anchor (it tears at 75 N s). Grow: a mistake | no |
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
| **burst** | An air Burst at a root's middle is an updraft that tears its anchor (step 1); a Burst on the trunk's foot hits several roots at once (each takes its own school rule). |
| **beam** | A fire Beam held on a root burns it through in 2 s; a Beam on the heart through the leaves burns them away and then the heart (3 s). |
| **wall** | A Wall across a root's ridge stops the snare; a Wall in the bough's arc takes the sweep and breaks; its screens and your Walls are both cover. |
| **nova** | A Nova round you breaks the shoot that holds you and throws seeds off; an air Nova next to a root is an updraft that tears it. |
| **rune** | A rune on a root's path triggers when the ridge passes (a fire rune burns the root, an ice rune freezes it in the floor). |
| **raise** | A beasts Raise summon fights it; a necromancy Raise on a severed bough rolls it at foes. |
| **imbue** | An imbued wand touch on the chain counts as that school's hit (blades: the chain is cut). |

## 6. AI

Anchored and patient: it reshapes the room around its heart and punishes standing at its foot.

| state | behaviour and conditions |
| --- | --- |
| **dormant** | the tree before the intro; -> intro when the trial starts or a wizard comes within 14 m |
| **rooted** | phase rooted: every interval pick the attack: bough_sweep if a wizard is within 4 m in front, rear_swat if one is within 4 m behind; seed_lob if screens < max and the most threatening wizard has a clear line to the jar; else root_snare (target within 9 m) or thorn_volley |
| **protect** | when a wizard holds a charged orb aimed within 1 m of the jar (read after read_delay_s): it turns the jar bough so the trunk is between (0.6 s) and lobs a seed on that line |
| **thirst** | a root is torn: it turns to the wizard who tore it, adds sap_spit, and re-seats the root after thirst_s with root_stab on whoever stands at the spot |
| **bare_heart** | the glass is broken: it hoists the heart into the canopy edge between attacks and adds root_heave and bough_slam |
| **reel** | after a knockdown-tier push or a heart hit: no attacks for down_s, then getup |
| **held** | while any wizard is held by a shoot, no attack that can reach him winds up; other wizards are fair targets |

- **Target:** the most threatening wizard: the one with a clear line to the jar holding a charged orb, else the one near a torn root, else the nearest; ties by the seeded RNG; never a wizard held by a shoot for a move that can reach him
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
| moves | seed_lob, root_snare, bough_sweep, thorn_volley, root_stab, rear_swat | seed_lob, root_snare, bough_sweep, thorn_volley, sap_spit, root_stab, root_heave, rear_swat | all | all |

**Boss camera.** a 6.75 m tree: its telegraphs sit between the floor (snares, the stab patch) and the raised bough at 4.8 m; a +4 degree default pitch keeps both, and the wizard's hips, in frame at its reach. Default pitch while it is the target: 4 degrees (duel default -6).

| telegraph anchor | height m | distance from the wizard m | angle from the view's centre (deg; frame +-31, margin 3) |
| --- | --- | --- | --- |
| jar and heart (4.3 m) at 6 m | 4.3 | 6 | 6.3 |
| seed pod over the crown (6.2 m) at 6 m | 6.2 | 6 | 17.0 |
| raised bough's middle for the slam (4.8 m) at 2 m | 4.8 | 2 | 18.2 |
| cocked bough for the sweep (1.6 m) at 1.5 m | 1.6 | 1.5 | -15.5 |
| the snare's root 2 m in front of the foot (0.4 m) | 0.4 | 2 | -26.2 |
| the reared root at its socket (1.2 m) at 1 m | 1.2 | 1 | -21.7 |
| mask eyes (4.2 m) at 2 m | 4.2 | 2 | 12.5 |

**Pacing.** two thirst loops on normal (tear, break, hit; regrow 10 s; again); enrage at 240 s lies past the normal band. test_pot_heart_pacing runs 20 seeded bot fights per tier and keeps the median inside the band. Target fight length (s): trials 60 / 120; easy 90 / 150; normal 120 / 200; hard 180 / 300.

## 7. Where it appears

- **Trials, chapter 2:** the greenhouse: two root lurkers in the corner bed, then the Heart of the Pot in the old teaching pot. Lesson: chapter 2 (water, air, Wall): the floor is its roots - an air Burst's updraft (or later levitation) tears a root out, earth, ice or sound break the glass, then any spell hits the heart; a Wall stops its snares; do not water a plant; move when a screen grows across your line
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
| **heart** | synth: a low wooden thump (filtered noise + a 75 Hz body, above L1's 70 Hz floor), not a human heartbeat; Guy's A/B before it ships | a slow woody beat when the heart is bare |
| **slam** | CC0 log dropped on stone | a heavy wooden crash with stone crack |
| **death** | CC0 tree creaking and cracking, leaves falling | a long creak, a split, a rush of leaves |
| **snare** | CC0 branch dragged over stone + leaf rustle | a wet woody slither (the snare's own tell, not the tiles) |
| **rear** | CC0 branch swish + leaves | a hiss of leaves behind the trunk (the rear swat's tell) |

| cue | anticipation | release | impact | dissipation | layers (matter) |
| --- | --- | --- | --- | --- | --- |
| **sap_veins** | the veins in the glass glow chartreuse from the rim down as the sap runs (the healing tell) | a crack fills with flowing tonic light | the crack's edges knit with a bead of amber that hardens | the bead dulls to a scar line in the glass | living glass with refraction; chartreuse vein light inside it; amber sap beads on the cracks |
| **thirst** | the torn root writhes, tiles bursting where its anchor came out | the veins go grey from the top down in 0.4 s | the heart's glow drops; leaves shower | the torn root's tip keeps the colour of the school that tore it for the window | grey dead veins; soil and tile debris; school-coloured tip glow; falling leaves |
| **seed_mark** | the pod swells and glows on bough_rear's tip; from 0.4 s a seed shadow and a ring of shoots grow where it will land | the pod's arc, trailing petals | it cracks open and the screen grows in voxel layers (bark, grain, leaves at its foot) | loose soil settles; the screen stays as cover | shadow; sprouting shoots; soil crumbs; growing wood voxels |
| **snare_whip** | a root whips out of the tiles and runs over them toward the foot, chartreuse glints and shoots in its wake | it rears and wraps the shin | bark scraping, a puff of soil, the shoot tightening | the shoot withers and drops when it lets go | bark root body; tonic glints; shoots; soil spit |
| **heave_fountain** | a surge runs from the trunk: tiles burst up in a fountain ahead of it, root knuckles breaking through | the roots surge up along the line | rubble flies (real pieces), the floor's top layer breaks | dust falls; the line is a scar of broken tiles | tile shards; root knuckles; soil fountain; dust |
| **stab_sprouts** | shoots and sap beads sprout in a 0.8 m patch at the socket while the root rears above, tip glowing | the tip drives down | the patch bursts: soil, shoots and sap spray | the root sits re-seated; the shoots wilt | green shoots; amber sap beads; chartreuse tip glow; soil spray |
| **slam_shadow** | the bough rises shedding leaves; its leaf-shaped shadow darkens on the floor | the bough falls | a crater, a ring of real rubble, a leaf burst | the bough lies stuck 1.5 s, dust settling | real shadow; falling leaves; rubble; dust |
| **thorn_bristle** | a cluster of thorns stands up on the trunk, tips glowing chartreuse, the trunk leaning back | seven thorns in a fan, each with a short streak | thorns lodge (solid) with a puff of cloth fibres | the bristle lies down, bare sockets in the bark | voxel thorns; tip glow; streaks; lodged thorns |
| **sap_spit** | the bark mouth bulges amber and gurgles | a glob on an arc, stringing | a splash that sticks and drips | it dries to a dull crust | amber glob; strings; splash |
| **hit_reaction** | - | the struck part flinches away from the hit | bark chips fly as real pieces, sapwood shows, sap weeps, leaves whip | chips settle on the floor; sap runs down the bark | bark chips; sapwood; sap; leaves |
| **heart_glow** | the heart pulses garnet (1.4 s) | bare, it lights the bough's underside | a solving hit sprays sap and the light jumps | the glow pours down the trunk in death | garnet resin; inner light; sap spray |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10; round 2: aim lock on every aimed attack, the hold rule, enrage never shortens a telegraph, rig kp in rig units, wear reachable under the guard, contact J by the rule, poise lines by the tier, glow entries >= 20, framing angles from the Magister camera, telegraph signatures unique |
| test_pot_heart | `test_root_tear` | a medium air Burst centred 1.5 m from a root segment tears its anchor (>= 150 N s out of the soil within 0.25 s) and starts thirst; a small air Burst, an earth Bolt from standing height and a 600 N pull do not; levitation and telekinesis tear it |
| test_pot_heart | `test_chapter2_loadout_solves` | a bot with only fire, earth, water, air and Wall, casting every glyph through the live recognizer, wins the normal trial: air Burst tears a root, earth Bolt breaks the glass, a Bolt hits the heart, twice |
| test_pot_heart (gate, to build) | `test_glass_heals_while_drinking` | with all six roots seated a crack seals in 1.2 s +-0.1; with one root torn no crack seals for 8 s |
| test_pot_heart | `test_seed_blocks_line` | the seed lands within 0.3 m of the line from the target to the jar, at least 1.8 m from any wizard; the grown screen stops a Bolt aimed at the jar |
| test_pot_heart | `test_bough_sweep_contact` | the bough's collider meets the wizard and gives his centre of mass 2.5-3.5 m/s (knockdown); a wizard at 4.5 m is untouched |
| test_pot_heart | `test_heart_hits_by_tier` | normal: three solving hits on the bare heart end the fight; between them the glass regrows in 10 s; trials: one |
| test_pot_heart | `test_wear_topple` | cutting all six roots releases the anchor; the trunk tilts past 60 degrees within 3 s by physics and the jar breaks |
| test_pot_heart | `test_telegraph_floor` | on hard every attack's windup state lasts >= 0.3 s from its first frame to the active frame |
| test_pot_heart | `test_deterministic` | two runs with the same room seed give the same attack sequence and seed spots |
| test_pot_heart | `test_hold_rule` | while a wizard is dragged by a shoot no bough_sweep, rear_swat, bough_slam, root_stab or root_heave windup that reaches him starts; after the release none starts for 0.6 s |
| test_pot_heart | `test_anticipation_speeds` | measured on the rig: each attack's cock turns slower than its strike and no joint passes its max_speed; the trunk never turns faster than 0.6 rad/s |
| test_pot_heart | `test_poise` | a medium bolt never interrupts a telegraph; a great charged earth bolt on the trunk does; a second one within 3 s pushes and flinches but does not interrupt |
| test_pot_heart | `test_reacts_to_every_school` | each of the 28 schools' Bolts on a bough produces within 0.1 s a push, voxel loss at the point, a flinch away from the hit, a cry and its status visual (REACTIONS.md) |
| test_pot_heart | `test_framing` | in the duel scene every camera anchor of section 6 projects inside the frame (3 degree margin) at the listed distances |
| test_pot_heart | `test_pot_heart_pacing` | 20 seeded bot fights per tier: the median length is inside pacing.target_s |
| test_pot_heart | `test_lookdev_de_rendered` | on a rendered lookdev frame (bloom on) the glow entries keep Delta E >= 20 from every school colour, blades and the Ward |

| shot | what it must show |
| --- | --- |
| pot_intro_12m | from 12 m: the eyes open, the sap veins light, the roots heave in a ring, the blossom burst |
| pot_root_lift | an air Burst's updraft tearing a root: tiles bursting, the veins going grey, the torn root glowing in air's colour |
| pot_glass_break | an earth Bolt shattering the jar in the thirst window and the bare heart hoisted |
| pot_seed_screen | the seed arc, the landing mark, the screen growing across the line to the jar |
| pot_sweep_contact | the bough sweep hitting a wizard who stood at the trunk's foot (knockdown) |
| pot_topple | all six roots cut: the tree falls by physics and the jar smashes |
| pot_telegraphs_12m | every attack's telegraph from the real 12 m duel camera at the AI's spacing, in colour, greyscale and the three colour-blind modes (deutan, protan, tritan) |
| pot_hit_reactions | fire, earth, ice, lightning and blades Bolts on a bough and the trunk: the push, chips, lodged matter, flinch and status on each |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 121-125, 184-194, 232-234, 353-373, 415-437): a glowing box seed arcs over and grows a breakable screen (max 3) plus an earth bolt; the puzzle steps exist (lift, break, hit), one hit wins.
- New: sap-flow healing glass with a thirst window (the physical reason a lifted root matters), air updraft as a lift, the body attacks (bough sweep and slam, root snare and stab, root heave) as real colliders, thorns and sap as solid and liquid matter, three phases, heart hits by tier, the topple wear path, the reel knockdown.
- Mass 300 -> 1800 kg (anchored). Palette: blossoms, heart, bark and gold moved off the Ward and school colours.
- The seed is a real 1.2 kg body (today a glowing box); seeds land on the line to the jar (today 1.6 m to the side of the player).
- Round 2: anchor-torn lift trigger with the air updraft, rig-unit joints, contact rule, aim locks, the hold rule, rear_swat, seeds from bough_rear, the hoist under the bough, chain-cut and glass-restore rules, poise, reactions, camera, pacing, chartreuse telegraph glow, rich VFX phases. Build: joints.json per-joint overrides; Knockback contact HitEvents for the boughs and roots.

## 11. Round 2: answers to the critique of 0ffb091

Each finding of the adversarial critique that touches this boss, and what changed (or why not).

| # | finding | answer |
| --- | --- | --- |
| 2 | chapter 2 trial may be unsolvable (lift 0.6 m held 0.8 s by an instant Burst) | the trigger is now 'anchor torn': >= 150 N s out of the soil within 0.25 s (or 900 N for 0.25 s); an air Burst at the floor is an updraft (157 N s at 1.5 m); test_chapter2_loadout_solves casts fire, earth, water, air and Wall through the recognizer and wins |
| 3 | torque-style gains (kp 9000) in a velocity-gain rig | every joint is in rig units with per-joint max_speed and accel (trunk 0.6 rad/s, 3 rad/s^2); anticipation speeds listed and measured by test_anticipation_speeds; the sweep and slam now take 1.0 s and 0.85 s |
| 4 | root_snare drags into the bough sweep; no aim lock on thorns, sap, snare | hold rule (no windup that can reach a held wizard; release at the drag's end or at such a windup; 0.6 s grace); every aimed attack has an aim kind and lock (thorns 0.35 s, sap 0.35 s, snare 0.4 s, seed 0.5 s) |
| 5 | body contacts have no contact rule | sweep, rear swat, slam crush and root stab use the effective-mass rule from the rig's speeds (J 125, 133, 183, 58); the slam's blast and crush are separate |
| 9 | flat telegraphs below the bar | section 8 is rewritten as anticipation / release / impact / dissipation with layered matter per cue; per-attack telegraph shots at 12 m in colour, greyscale and three colour-blind modes |
| 10 | camera framing | boss camera pitch +4 degrees; anchors and their angles in section 6; test_framing |
| 11 | the same ridge tell for snare, heave, creep, lurker, whale | own signatures: a whipping surface root (snare), a tile fountain (heave), a sprouting patch at the socket (stab); creep is not an attack and has no tell |
| 13 | amber telegraphs read as fire; sap_glow near blades | the telegraph glow is chartreuse #b0f000 (34 from life), eyes #90c810; glow entries keep 20; a rendered-frame Delta E test |
| 14 | no poise table; stun-lock | poise lines (medium bolt 0.027 m/s rock, great earth bolt 0.43 stagger, two 0.86 reel) and an interrupt cooldown of 3 s, reel 8 s; test_poise |
| 15 | canopy hides the heart; jar whips; no rear attack; chain cut; broken jar restore | the heart is hoisted under the bough's wood at 4.6 m, never into leaves; seeds move to bough_rear and the jar is a damped pendulum; rear_swat covers its back; the chain cut is an earned bypass (no healing on the floor, re-hung in 6 s); the glass regrows once the sap flows |
| 16 | missing attacks | rear_swat added to the table (the whale's plug and lid are in its own file) |
| 18 | cross-group rules | proposed in docs/bestiary/boss_rules.md for the lead: guard and wear, the roster, deathmatch |
| 19 | every spell is physical (main, 20 Dec) | origin/main merged; the school table's energy schools now say what they do to the wood (psychic shivers the leaves, shadow clings to the mask, metal lodges) |
| 20 | no pacing | target lengths per tier and a seeded bot test |
| L | 55 Hz heart; root re-seat twice; i18n | 75 Hz body (Guy's A/B); one re-seat path (creep then stab at the socket); 'Heartseed' ships with its 16 translations in the change that adds the core system |
