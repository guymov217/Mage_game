# Root Lurker (chapter 2)

Detailed, buildable design. Data: `data/creatures/bestiary/root_lurker.json` (every number). DESIGN.md: "הבסטיארי
הקסום" table row "אורב שורשים" and the Hebrew summary "אורב שורשים: התכנון המפורט". This replaces the chapter1 build's
floor-sliding stalk with a creature that lives in the floor, as DESIGN says ("גבעול שעולה מהרצפה").


**Shared terms (the same in all six chapter 1-4 designs).**

- **Knockback on creatures.** A creature is a Fighter, so a hit pushes it through the same KnockbackModel as a wizard
  (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast 7.0, school push factor, blast falloff), with the creature's own
  mass. The push's speed of its centre of mass `dv` picks the tier from the creature's `knock.tier_dv` = [stagger, knockdown,
  fly] (m/s). Below the first it **rocks** (flinch only). A stagger or more **interrupts any telegraph** (the attack is
  lost, its cooldown restarts at half). Knockdown and fly release the root's angular X/Z lock (creature.gd:243-244) so the
  body really topples, tumbles and hits things; get-up is a PD righting torque on the root plus the creature's own get-up
  pose. A thrown creature that meets a wall, a prop or a wizard at `knockback.impact_min_mps` or more strikes it as a body
  (`knockback.impact_J_k` x mass x speed): everything breaks.
- **Push tiers of attacks** are the tier the blow gives a 59 kg wizard at normal difficulty (rock, stagger, knockdown,
  fly, or none); `as_spell` means the creature casts or reflects a real spell, which pushes by that spell's own momentum.
- **Damage to a wizard** is never a bare number: every creature blow is a physical contact or a solid/liquid missile with a
  kind (cut, stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss,
  cloth damage, wounds and push. `J` here is at normal difficulty (x `damage_k` by tier).
- **Poses.** Keyed poses are hinge targets (rad) for the rig's PD motors (creature_rig.gd), blended by the state machine
  (cross-fade 0.08 s unless given); procedural secondary motion is added on top. Times are in seconds at 120 Hz physics,
  previews at 30 fps.
- **Reading the player.** A creature sees what a human foe sees: that a wizard is drawing (the light line is in the world)
  at once; the glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the
  wand tip (its school colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It
  never reads the grammar's result, mana or the player's input directly.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Numbers in this doc are at `normal` unless marked.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour
  (data/schools.json) and from the Ward #f3ead2; only `magic_palette` entries may use a school's colour, and only to mean
  that school.


## 1. Concept, silhouette and readability

A greenhouse root that drank spilled growth tonic in the academy's glasshouse and learned to hunt by footsteps. It lives in
the floor's soil and seams, travels under it as a moving ridge, and rises as a crooked bark stalk (2.1 m) from a fan of roots,
ending in one recurved amber **talon** and a **seed pod**. The stalk is thick at the floor and thin at the **neck** under the
talon, so the place to cut is obvious. No face, no eyes: it senses vibration.

- **Size:** 1.96 x 2.12 x 1.4 m, voxel 4 cm; 103 px tall at 12 m (well over the 10 px minimum).
- **Readability at 12 m:** dark bark separates from the lit flagstones by value; the amber talon and sap channel are the accent
  (9% of the silhouette). Underground it is read by the **ridge**: lifted floor pieces and dust puffs moving toward a wizard.
- **Colour rules:** bark and moss are low-chroma; amber accents stay 10+ Delta E from every school colour (it is not alchemy's
  amber or fire's orange). Changed from the chapter1 model: bark `#965735` -> `#8a5236` (was 8.3 from the beasts school), sap
  glow `#ffe49b` -> `#ffe8a8` (was 9.5 from blades), talon `#c76b20` -> `#c88d3a` (read as fire next to a burn front).

| role | colour | kind |
| --- | --- | --- |
| bark_dark | `#352139` | body |
| bark | `#502930` | body |
| bark_warm | `#723b2b` | body |
| bark_light | `#8a5236` | body |
| moss_dark | `#285741` | body |
| moss | `#437340` | body |
| moss_light | `#6e9737` | body |
| heartwood | `#5a3a22` | body |
| sapwood | `#a7845a` | body |
| sap | `#c88d3a` | body |
| sap_glow | `#ffe8a8` | body |
| talon | `#c88d3a` | body |
| talon_tip | `#ffe8a8` | body |

## 2. Body plan and rig

36 kg. The root_fan is pinned to the floor by a **breakable anchor** while it is up (uproot at 180 N s, see telekinesis); the
stalk is four 6DOF swing segments (limits widening toward the tip) and a talon hinge. Leaves (12) and thorns (10) are cells of
the segments: thorn cells are hard (a contact through a thorn is a stab).

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **root_fan** | 12 | root; pinned to the floor by a breakable anchor (uproot_J) while emerged | root wood: bark shell 1 voxel, sapwood, heartwood core | never severed; uprooted whole |
| **stalk_0** | 7 | 6DOF swing x/z +-0.5 rad to root_fan, kp 60 | bark 1 voxel, sapwood 2, heartwood core r 0.06 m, sap channel | two stages (deep notch, then off) by blade L or 3 stone Bolts; never by blunt alone |
| **stalk_1** | 6 | swing +-0.6, kp 50 | as stalk_0 | two stages |
| **stalk_2** | 5 | swing +-0.7, kp 42 | as stalk_0, heartwood r 0.04 | two stages; a large blade in one |
| **stalk_3** | 3 | swing +-0.8, kp 36 | thin neck: bark and sapwood, heartwood r 0.02 | ONE medium Bolt of earth, ice or blades (two of any other school): the lesson |
| **talon** | 3 | hinge x +-0.9 to stalk_3 (the strike), kp 70 | amber horn talon (solid, hard), seed pod full of burrs (8 burrs, 0.02 kg each) | the pod is shot off by any Bolt (no more burr volley); the talon breaks in two stages |

**Never hollow.** Bark (1 voxel) over pale sapwood over dark heartwood, with an amber sap channel up the core. A cut shows
rings and sap; sap beads and drips 2 s and leaves a sticky pool (blood school row). **Severing:** the neck (stalk_3) is the
designed weak point: one medium Bolt of earth, ice or blades severs it (two of any other school). Thicker segments need the
two stages (deep notch, then off). **Remains:** the cut stalk falls as real wooden pieces and writhes 1.5 s; the root_fan
stays in the floor as a dead stump in a crater ring. Burned: charcoal pieces and ash. Frozen and shattered: wood-ice splinters
that thaw to wet wood. In the trials the talon flies to the wizard's book.

**Burrowing is physical, not a teleport.** Underground, the creature is its **tip** (40 cells, a real collider) that breaks
the surface every 1.5 m, plus the floor's top-layer pieces lifting 4 cm in a wave over its path and settling cracked behind
it. The tip can be hit (fire or a blade on it forces the lurker up, stunned). It cannot pass under an earth or ice Wall, a
rune (it triggers it), a wooden floor or a bridge (marked break-through layers): it surfaces against them.

## 3. Animation set

The rig's PD motors drive keyed poses; a travelling wave (base to tip, 0.05 s lag per segment) and leaf flutter are added on
top. The talon is the expressive part (cocks, twitches, points).

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **dormant** | loop | none: underground; the floor shows nothing but a faint seam of moss |  | every 4-7 s (seeded) one leaf tip pokes out of a seam and withdraws (0.4 s) |
| **burrow** | while moving | procedural floor ridge: top-layer floor pieces lift 4 cm in a 0.6 m wave ahead of the tip and settle cracked behind it; the tip (40 cells, a real collider) breaks the surface every 1.5 m |  | dust puffs at each surfacing; root hairs flick |
| **emerge** | 0.6 | keyed + physics: the floor cracks in a 0.6 m ring (real crater in the top layer), the stalk shoots up segment by segment | 0 s ring cracks, dust; 0.15 s talon breaks the floor; 0.35 s stalk_0..2 up, coiled; 0.6 s uncoils to idle_up | soil pieces thrown up (real, sleeping debris); leaves unfurl 0.2 s after |
| **idle_up** | 2 / 4 | keyed sway + travelling wave base->tip | 0 s lean 0.1 rad toward target; 1 s sway left 0.08; 2 s sway right 0.08 | talon twitches every 1.2-2 s (seeded); leaves flutter by wind; variation: 1 in 4 cycles it 'tastes' the floor (talon dips to 0.3 m and rises) |
| **turn** | 0.3 | root_fan does not turn; the stalk twists: each segment yaws 1/4 of the turn with 0.05 s lag base->tip |  | leaves swing out with the twist |
| **alert** | 0.35 | keyed | 0 s stalk stiffens straight; 0.2 s talon cocks toward the footsteps; 0.35 s leaves fold flat | a dry creak |
| **snare_windup** | 0.7 | keyed + floor ridge | 0 s talon stabs down into the floor at its base; 0.1 s a ridge races underground to the target's foot (visible); 0.5 s ring of floor pieces heaves around the foot, 0.4 m; 0.7 s vine bursts up | stalk strains back like a rope being hauled |
| **snare_hold** | 2 | physics: the vine is a 6-segment rope of solid bodies pinned around the shin; the stalk hauls (PD toward lean-back pose) |  | vine creaks, thorns dig (stab hits) |
| **cradle** | 1.5 | keyed + physics: stalk_0..1 coil round the leg, then fling | 0 s coil; 1.2 s wind back; 1.5 s fling | sap glows in the channel |
| **lash_windup** | 0.5 | keyed | 0 s stalk coils back like a spring (segments 0.5 rad each); 0.3 s thorns bristle (thorn cells rise 1 voxel); 0.5 s hold | leaves fold flat; creak rising |
| **lash** | 0.15 | PD release with kp x3 and a torque impulse; the stalk's real colliders sweep a 100 degree arc at 1.0-1.6 m height |  | leaves shed if it hits something hard |
| **lash_recover** | 0.6 | keyed back to idle_up with overshoot 0.15 rad |  | vulnerable: stalk low and slow |
| **burr_windup** | 0.6 | keyed | 0 s stalk leans back 0.4 rad; 0.3 s pod swells 20%, splits show amber; 0.6 s talon points at target | pod rattles |
| **burr_fire** | 0.1 | physics: 3 burrs spawned at the pod with 14 m/s in a 12 degree fan, recoil impulse on talon |  | pod flaps |
| **hurt** | 0.2 / 0.45 | physics impulse + additive flinch: the struck segment bends away from the hit by 0.35 rad per m/s of dv, the segments above follow with 0.04 s lag (whip) |  | leaves shed by hit strength (0 / 1 / 2 / 4 leaves for rock / stagger / knockdown); sap beads at the wound |
| **stagger** | 0.6 | physics: bent back by the push, spring-back with 2 overshoots |  | telegraph lost |
| **knockdown** | 1 | physics: the stalk is bent flat to the floor in the push direction (kp x0.2 while down) |  | talon scrapes the floor |
| **getup** | 0.5 | PD ramps kp back over 0.5 s, segments rise base first |  | shakes soil off |
| **burning** | until put out or 2 s | procedural thrash: random-seeded swings 0.4 rad at 3 Hz |  | burn front (fire VFX) eats leaves first |
| **uprooted** | 3 | physics ragdoll: root lock released, all joints kp x0.1; roots curl and kick |  | tries to dig back in after 3 s if on soil within 1 m |
| **submerge** | 0.8 | keyed: stalk retracts top first into the crater |  | leaves pull in last |
| **death** | 1.5 | physics |  | by cause: severed (the cut stalk falls and writhes 1.5 s, the stump retracts and dies), burned (charred stalk stiffens, cracks at the burn front and topples in pieces), shattered frozen (wood-ice splinters burst from the frozen segment, the rest droops), uprooted (curls up like a dead spider) |

Key poses (swing about the segment's x, positive = toward the target; the rig blends them, the wave and flutter ride on top):

| pose (rad) | stalk_0.x | stalk_1.x | stalk_2.x | stalk_3.x | talon.x |
| --- | --- | --- | --- | --- | --- |
| **idle_up** | 0.05 | 0.05 | 0 | -0.1 | 0.3 |
| **alert** | 0 | 0 | 0 | 0.2 | 0.6 |
| **snare_stab** | 0.2 | 0.35 | 0.45 | 0.7 | -0.9 |
| **snare_haul** | -0.3 | -0.35 | -0.3 | -0.2 | -0.6 |
| **lash_coil** | -0.45 | -0.5 | -0.5 | -0.5 | 0.6 |
| **lash_end** | 0.4 | 0.5 | 0.6 | 0.7 | -0.3 |
| **burr_aim** | -0.15 | -0.15 | -0.1 | 0.25 | 0.5 |
| **flat** | 0.5 | 0.6 | 0.6 | 0.4 | 0 |

**Hurt flinch by direction and strength:** the struck segment bends away from the hit by 0.35 rad per m/s of dv (capped at
the joint limit), the segments above follow as a whip, leaves shed by tier (0 / 1 / 2 / 4). **Stagger** springs back with two
overshoots (0.6 s) and loses the telegraph. **Knockdown** is the anchored version: the stalk is bent flat to the floor for 1.0 s
(kp x0.2) and rises base first. **Uprooted** it ragdolls (root lock off) and can be thrown; the knockback tiers become
[0.8, 2.0, 4.0] m/s.

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **ankle_snare** | 0.7 s: the talon stabs the floor, an underground ridge runs from the stalk to the target's foot, and a 0.4 m ring of floor pieces heaves round that foot for the last 0.2 s | 4.5 m; one foot: the nearer shin's position when the ridge arrives; missed if the foot is 0.85 m or more from it at the burst | active 2 s, recover 0.8 s | 2 thorn stabs on the shin (stab, J 3 each); then dragged 2 s at 5 m/s2 toward the stalk (a real force on the shin: he trips if running); reaching 0.8 m starts the cradle | stagger (the drag; knockdown if he was running) | step 0.85 m out of the heaving ring; jump or levitate (the vine slips off); Ward (cuts the vine); any Bolt, blade or fire on the vine; shadow step, portal, rewind | 3 | a snared wizard can keep drawing; the drag jerks his body and adds stroke tremor 0.015 screen height while it pulls. It never cancels the glyph | all |
| **thorn_cradle** | 0.5 s: the dragged wizard reaches the stalk's base: stalk_0 and stalk_1 open round him (0.5 s), sap glows | 0.8 m; the snared leg | active 1.5 s, recover 1 s | holds 1.5 s: 2 thorn stabs per second on the leg (stab, J 4), then flings him 2 m away (blunt J 110 on the trunk: 3.7 m/s, knockdown) | knockdown (the fling) | anything that frees the snare before 0.8 m; fire on the stalk (it lets go burning); a stagger-tier hit on stalk_0 during the 0.5 s open | 6 | a wizard in the cradle can still cast; the fling cancels a glyph in progress (knockdown) | all |
| **thorn_lash** | 0.5 s: the stalk coils back like a spring, thorns bristle, leaves fold flat; the coil faces where the lash will come from | 2.6 m; 100 degree arc at 1.0-1.6 m height in front of the coil | active 0.15 s, recover 0.6 s | body contact of the stalk's real colliders: blunt J 32 (x gain_hit 2 = 1.08 m/s: a stagger) with thorn stabs where thorns touch (J 4) | stagger | step back out of 2.6 m; Wall (the lash hits the wall and breaks into it); a stagger hit during the coil | 3.5 | the stagger cancels a stroke in progress | all |
| **burr_volley** | 0.6 s: the stalk leans back, the seed pod swells 20% and its splits glow amber, the talon points at the target | 4.5 / 9 m; 3 burrs in a 12 degree fan, ballistic at 14 m/s | active 0.1 s, recover 0.5 s | each burr is solid matter (0.02 kg): a stab (J 0.28) that LODGES in cloth or skin and stays; each burr in the wand hand or forearm adds 0.006 screen height of stroke tremor (max 3 counted) until it falls off after 6 s, is burned off (any fire on him) or washed off (water) | none | sidestep (they are slow and ballistic); Ward; Wall; break line of sight (cover); shoot the pod off | 5 | never cancels; burrs in the wand arm make drawing shakier: the lesson is to keep the wand arm out of the volley or burn them off | all |
| **erupt** | 0.8 s: the burrow ridge stops under the wizard and a 0.8 m ring of floor heaves and cracks, dust jets | 0 m; 0.8 m circle | active 0.25 s, recover 0.6 s | the stalk bursts up through him: blunt J 80 upward (2.7 m/s: knockdown) with lift 0.3 (knockdown), floor pieces thrown | knockdown | step out of the ring; jump (lands after); Wall of earth over the ring (it surfaces against it) | 10 | a knockdown cancels the stroke | hard and waves only |

The **snare** is the signature: it reads the nearer shin when the ridge sets off, so stepping 0.85 m during the 0.7 s windup
dodges it. While snared the wizard cannot walk but can cast; the drag is a real force on the shin (he trips if running) and
adds 0.015 screen-height tremor to the stroke while it pulls. Reaching the base (0.8 m) starts the **cradle**, which holds and
then flings (knockdown). The **burrs** are solid seeds that lodge (CLAUDE.md: solid matter lodges) and make the wand arm shaky
until they fall, burn or wash off.

## 5. Mechanic and school reactions

**What it disrupts:** positioning while casting. A snared wizard must choose between finishing his glyph and freeing himself.
**How to beat it:** read the floor (ridge, heaving ring), step, jump, levitate or Ward; then cut the thin neck with a Bolt or
burn it. Water feeds it (the trap lesson of chapter 2, the water chapter).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | Living wood catches after 0.3 s of contact (a fire Bolt catches at once). Burning wood loses cells at the burn front (2 cells per 0.1 s per front), the stalk thrashes (hurt state, no attacks) and every leaf burns off first. A burning snare vine parts in 0.3 s and frees the shin. Wet wood (water in the last 6 s) does not catch. Fire within 2 m makes it burrow if it can (catch_s 0.3, burn_kill_s 2, flee_m 2) | yes: 2 s of burning kills it (charred stalk, see death) |
| **water** | fed | Water feeds it: for 6 s the snare drags 1.2x harder and the stalk re-grows 3% of its lost cells per second (never above 100%). It is also wet: fire cannot catch and lightning carries into it. Teaches the trap: do not water a plant (fed_s 6, drag_k 1.2, regrow_per_s 0.03) | no |
| **earth** | - | Stone is solid: a stone Bolt notches the stalk where it lands (crater by momentum), lodges in the wood and weighs it (each kg lodged bends the stalk 0.1 rad and slows the lash 10%). On the thin neck (stalk_3) one medium stone Bolt severs. An earth Burst on its floor packs the soil: it cannot burrow for 4 s (lodge_bend_rad_per_kg 0.1, packed_s 4) | yes: severing stalk_3 or stalk_2 |
| **air** | - | Rooted: a gust bends the stalk away (spring-back 0.6 s) and strips leaves (each leaf has 6 cells; an air Bolt takes 1-2 leaves). A bent stalk loses its telegraph (stagger tier). An air Burst over the burrow ridge blows the loose soil off: the travelling tip is exposed for 1 s (hittable) (expose_s 1) | only by wear |
| **ice** | frozen | Freezes the struck segment and its neighbours for 4 s: no bending, no snare, brittle. A blunt blow (stone, kick, telekinetic slam) on a frozen segment shatters it to wood-ice splinters, which severs there. A frozen snare vine snaps if the snared wizard steps (freeze_s 4) | yes: frozen then shattered |
| **lightning** | stunned | Dry wood barely conducts: a dry lurker takes the burn pit only. Wet (fed in the last 6 s) it conducts into the root network: stunned 1.5 s, and the charge runs along a snare vine into the snared wizard (half the bolt's charge) (stun_s 1.5, vine_share 0.5) | only by wear |
| **telekinesis** | gripped | Grips the stalk; pulling up with a held grip of at least 2.5 s at full charge (or one thrown grip of momentum 180 N s or more) breaks the root_fan out of the floor (crater 0.6 m): uprooted, it lies helpless 3 s and can be thrown like a log. A shorter grip bends it (stagger) (uproot_J 180, uproot_hold_s 2.5, helpless_s 3, uprooted_death_s 8) | by throwing it into a wall (impact rule) or leaving it uprooted 8 s |
| **levitation** | - | On the snared wizard: frees him at once (the vine slips off the rising foot). On the lurker: lifts the root_fan out of the floor = uprooted, as telekinesis | no |
| **metal** | - | Nothing in it is metal: no pull. Metal shards are solid (they notch and lodge like stone, a third of the mass) | only by wear |
| **psychic** | - | No mind to grip (it senses by vibration): confusion does nothing. Psychic is the beasts school's counter: a summoned lurker (if ever summonable) is driven off | no |
| **shadow** | - | It does not see: hiding in shadow does nothing. A shadow step (short jump) breaks the snare (the foot leaves the vine) | no |
| **necromancy** | - | No body to raise while it lives. A severed stalk (its remains) can be raised by a necromancer as a thrashing deadwood whip for 10 s (it lashes his foes with the lash attack's numbers x0.5) (raised_s 10) | no |
| **life** | fed | Life heals plants: +8% cells per hit and it re-grows a severed leaf. Life's own grasping vines on the lurker bind it 2 s (kin holds kin): no lash, no snare (heal_share 0.08, bind_s 2) | no |
| **blood** | - | A blood cut opens the wood and the amber sap runs (sap drips 2 s; a sap pool is sticky: wizards in it move 30% slower for 3 s) (sap_slow 0.3, sap_slow_s 3) | only by wear |
| **arcane** | - | Raw force: full damage and push, ignores the fed state. An arcane Bolt on the snare vine dispels it (vine withers in 0.2 s) | only by wear |
| **time** | slowed | A slow zone stretches every telegraph and motion inside it by 2x (the floor ridge too). Rewind frees a snared wizard (he returns to where he stood 2 s ago; the vine snaps) (slow_k 2) | no |
| **gravity** | heavy | Heavier: the stalk droops and cannot lift the talon for 4 s (no snare, no burr volley; lash range -40%). A gravity well over its ridge pins the travelling tip: it surfaces (heavy_s 4, lash_range_k 0.6) | no |
| **space** | - | A snared wizard who steps into a portal snaps the vine. A portal under the lurker's root_fan (floor portal) drops it out of its burrow onto the floor: uprooted | no |
| **alchemy** | transmuted | Turns struck wood to stone (2.5x heavier, no bending: it cannot lash or snare, and a blunt blow breaks it like masonry) or to glass (brittle: any blunt hit shatters the transmuted part). Lasts 6 s (transmute_s 6) | yes: shattered while transmuted |
| **size** | resized | Shrink: x0.5 size and reach (snare range 2.25 m) for 6 s. Grow: x1.5 and reach (a mistake) (shrink_k 0.5, grow_k 1.5, resize_s 6) | no |
| **illusion** | - | It hunts by footsteps: a decoy that does not step is ignored; a decoy that is made to walk draws one snare | no |
| **sound** | stunned | A shock wave in the floor is felt by a creature that lives in it: a sound Burst or Nova within 5 m stuns it 1.5 s and forces a burrowed lurker to the surface (surfaced, stunned) (stun_s 1.5, reach_m 5) | only by wear |
| **nature** | bound | Nature roots grip its stalk (kin): bound 3 s, no lash or snare; nature's thorns notch it. Nature's counter is fire, and so is the lurker's (bind_s 3) | only by wear |
| **light** | - | No eyes: light neither blinds nor exposes it. A light Beam held 1 s on the stalk scorches it (fire-like burn front, half speed) | only by wear |
| **animation** | - | An animated object that walks makes footsteps: the lurker snares it (a decoy that works) | no |
| **beasts** | - | A summoned beast is a foe like a wizard: the lurker snares foldlings that land and bites rune snakes with the lash | no |
| **chaos** | - | A random school at 150%: whatever that school does above, x1.5 | as that school |
| **blades** | - | Blades cut wood clean (DESIGN: blades cut wood): a medium blade severs stalk_3, a large one stalk_2; any blade parts a snare vine at once and strips the leaves it passes | yes: severing |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | The tool: a Bolt on the neck (stalk_3) severs it (one medium earth, ice or blade Bolt; two of the others). On the snare vine it parts the vine and frees the shin. On the travelling tip it forces it to surface. |
| **burst** | Point-blank cone: strips leaves and burns (fire) or packs the soil (earth: no burrow 4 s). A Burst at the ridge exposes the tip. |
| **beam** | A fire Beam held on the stalk sets it burning in 0.3 s; a held Beam follows it while it burrows only as far as the tip shows. |
| **wall** | A Wall stands on the floor's top layer: the underground runner cannot pass under a Wall of earth or ice (it surfaces against it and goes round, +1.5 s). Fire Wall: it will not emerge within 2 m of it. |
| **nova** | A Nova around a snared wizard parts the vine (any school) and pushes the stalk (stagger). |
| **rune** | Runes on the floor are felt: it never emerges on a rune, and a travelling ridge that crosses one triggers it (an earth rune's spikes throw the tip up: surfaced and stunned). |
| **raise** | Necromancy Raise on a severed stalk: a deadwood whip for 10 s. A beasts Raise summons the caster's own creatures, which it treats as foes. |
| **imbue** | A fire-imbued wand-tip touch (the wand as a stick) sets it burning like a Bolt. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **dormant** | underground, no tip shown; -> hunt when it feels footsteps within 12 m (4 m for a still wizard) |
| **hunt** | burrow toward an emerge spot: 3.0-4.5 m from the target, with line of sight, preferring a spot within 1.5 m of cover (a pillar shields it from half the angles); on hard behind the target (more than 120 degrees off his facing) |
| **emerge** | 0.6 s; never within 1.2 m of a wizard except erupt (hard) |
| **fight** | snare if the target is within 4.5 m and not snared; lash if within 2.6 m; burr volley if 4.5-9 m; re-hunt if the target is beyond 9 m for 2 s |
| **retreat** | submerge if it lost 30% of its cells within 3 s, or fire is within 2 m, or it was staggered twice in 4 s; re-hunt from 6 m away after 2 s underground |
| **burning** | thrash, no attacks, submerge if it can (not while burning: burning wood cannot burrow) |
| **uprooted** | helpless 3 s; re-roots if on soil or a cracked floor within 1 m; dies after 8 s uprooted |

- **Target:** the nearest wizard it can feel (footsteps), a snared one first for lash and cradle; in deathmatch the nearest player (DESIGN); never two snares on one wizard (group rule).
- **Spacing:** emerges 3.0-4.5 m from the target; re-hunts if the target is beyond 9 m for 2 s.
- **Cover and breakables:** emerges beside cover; uses breakables: it will lash a wooden screen or a crate between it and the target (everything breaks) and burr-volley over low cover (ballistic arc).
- **Group:** up to 3 lurkers share one target list: one snares, the others lash or volley the snared wizard; they emerge at least 2 m apart.

**Tiers:**

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.2 | 1.15 | 1 | 0.85 |
| cooldown_k | 1.3 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | snare, lash | snare, lash, volley | all but erupt | all, erupt |
| emerge | in front | in front | beside cover | behind the target |

## 7. Where it appears

- **Trials, chapter 2** (water, air, Wall): two lurkers in the greenhouse corner, then the Heart of the Pot. The lesson: watch
  the floor, a Wall stops the runner, levitation frees, cut the neck, do not water a plant.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 2 | 1 / 1 / 2 | area denial at a gate |
| 3 | 1 / 2 / 2 | pins players for the drops and foldlings |
| 4 | 1 / 2 / 3 | flanker (emerges behind) |
| 6 | 2 / 2 / 3 | with mirror shards: snared wizards cannot angle their beams |
| 7 | 2 / 3 / 3 | with rune snakes |

- **Deathmatch** (a creature every 60 s attacks the nearest player): eligible, weight 1.0; emerges from a planter, a cracked
  flagstone or a bookcase's foot (seeded among the map's soil spots). A snared player is a gift to the others; points go to
  the last wizard who hit a downed player within 5 s.
- **Beasts school:** not a summon at launch.

## 8. Sound and VFX

Non-human; CC0 recordings stylized to L1 "game-crisp" (short, dry, chunky; no tuned grains, no bit-crush), sources listed in
art/CREDITS.md when built.

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **burrow** | CC0 soil and gravel scrape recordings, stylized | dry crumbling scrape that moves with the ridge, a soft thump at each surfacing |
| **emerge** | CC0 flagstone crack + root tear | short crack and a fibrous rip, small stone patter |
| **creak** | CC0 wood creak (branch bent) | a tight creak, pitch by bend; under the alert and the lash coil |
| **snare_run** | CC0 soil scrape, pitched up | a quick rising scrape under the floor toward the foot (the telegraph by ear) |
| **snare_grab** | CC0 rope tighten + leather squeeze | a wet tighten and a thorn prick |
| **lash** | CC0 branch swish + wood hit | whoosh then a hard woody thwack on contact |
| **burr_fire** | CC0 seed pod pop | three dry pops |
| **burr_stick** | CC0 velcro tick (very short) | tiny catch |
| **hurt** | CC0 wood split, short | crack scaled by hit tier |
| **burn** | CC0 green wood hiss + crackle | hiss of sap boiling, crackle |
| **death** | CC0 tree fall (small), stylized | splintering crack and a woody thud; burned: crumbling charcoal |

| cue | what it looks like |
| --- | --- |
| **ridge** | floor top-layer pieces lift and settle along the path; dust puffs in the floor's colour; cracked decals behind (fade 6 s) |
| **snare_ring** | 0.4 m ring of floor pieces lifting 2 cm with dust: readable at 12 m as a moving ring (the telegraph) |
| **sap** | amber sap beads and drips from cuts (liquid, stains 6 s) |
| **burn** | the shared fire front on wood: glowing rim, char behind, embers; leaves burn first |
| **burrs** | small amber-brown burrs with a hook glint; lodged burrs stay on the robe until they fall |
| **talon_glint** | the talon tip catches light during the lash coil (the accent) |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | the JSON parses, no bare numbers, all 28 schools answered, every attack's effective telegraph >= 0.3 s on every tier, palette keeps Delta E >= 10 from schools and the Ward |
| test_root_lurker (gate, to build) | `test_burrow_never_hollow` | while burrowed the tip collider exists and surfaces every 1.5 m (+-0.2); a fire Bolt on the surfaced tip forces emerge within 0.2 s |
| test_root_lurker | `test_snare_dodge_distance` | a foot moved 0.85 m during the 0.7 s windup is not snared; 0.6 m is snared (deterministic seed) |
| test_root_lurker | `test_snare_releases` | levitation, Ward, jump at the burst, a Bolt on the vine, fire on the vine each free the shin within 0.3 s |
| test_root_lurker | `test_neck_sever` | one medium earth Bolt on stalk_3 severs it (separate body falls, voxels from the crater are real chunks); one medium fire Bolt on stalk_0 does not sever but sets it burning; 2 s burning kills |
| test_root_lurker | `test_lash_contact_push` | the lash's stalk colliders touch the wizard and give dv 1.0-2.5 m/s (stagger tier) and take voxels at the contact |
| test_root_lurker | `test_burrs_lodge` | burrs hit, lodge, move with the forearm, add tremor 0.006 each (max 3), fall at 6 s, burn off on fire |
| test_root_lurker | `test_uproot` | a telekinetic grip of 2.5 s full charge uproots (crater, root lock off), a 1 s grip does not |
| test_root_lurker | `test_knock_tiers` | dv 0.5 rocks, 1.0 staggers (telegraph lost), 2.2 bends it flat for 1.0 s; nothing throws it while rooted |
| test_root_lurker | `test_determinism` | two runs of 20 s with seed 7 give the same emerge spots and the same hash of body transforms |

Shots the renders must show (12 m duel camera unless named):

| shot | what it must show |
| --- | --- |
| lurker_ridge_12m | from the 12 m duel camera: the burrow ridge and dust crossing the yard toward the wizard |
| lurker_snare_tell | the heaving 0.4 m ring round the foot at 0.5 s of the windup, then the vine round the shin |
| lurker_lash | coil, lash contact, the wizard staggering a step, leaves shed |
| lurker_neck_cut | an earth Bolt severs the neck: the talon and stalk_3 fall as a real piece, sap at both faces, rings visible |
| lurker_burn | fire front climbing the stalk, leaves burning first, charred collapse |
| lurker_uproot | telekinesis tearing it out with a floor crater, then thrown into a pillar |

## 10. Build delta from beasts/chapter1

- Replace the floor slide (creature_ai.gd:101, 189-190) with burrow/emerge; the travelling tip is a real collider (never a
  teleport with colliders off).
- Rig: 1 hinge -> 4 stalk segments (6DOF swing) + talon hinge; split the model's `snare` part into stalk_0..3, talon, pod.
- The snare vine becomes a 6-body rope (solid nature matter wrapping the shin) instead of a scaled green box.
- New attacks: thorn_cradle, thorn_lash (body contact), burr_volley (lodging solid burrs), erupt (hard).
- Death by fire 2 s, by severing stalk_3/stalk_2, or by wear (cells under 35%); never only by puzzle.
- Inner matter: heartwood core, sap channel (inner colours, not the bark continued).
