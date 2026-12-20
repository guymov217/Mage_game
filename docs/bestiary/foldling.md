# Foldling (chapter 1): crane, frog, box, sheet

Detailed, buildable design on top of DESIGN "קיפולית: העיצוב המלא" (DESIGN.md 749-836) and its data
(`data/creatures/folding.json`, `data/creatures/fold_map.json`), which stay the source for what they already fixed. New data:
`data/creatures/bestiary/foldling.json` (entries marked `same_as` repeat a chapter-1 number and are checked equal). Hebrew
summary in DESIGN.md: "קיפולית: התכנון המפורט".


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

DESIGN (kept): a page of the academy's folding exercise book that learned to fold itself; the rune printed at its centre is
its life. Three forms (crane, frog, box) and the sheet that air forces it into; the form decides what works on it, and it
reads the glyph you draw and folds into the form that stands it. No face, no eyes: the only sign of life is the rune.

- **Size:** crane wingspan 1.4 m (68 px at 12 m), frog 0.6 m (22), box 0.4 x 0.4 x 0.48 m (19), sheet 1.6 x 1.2 m (78).
- **Readability:** the printed lines turn with every fold, so it reads as a page at any range; the knot's gold lines are the
  only saturated thing (only magic is saturated).
- **Colour (a proposed change):** paper `#ddd3bb` is 8.1 Delta E from the Ward's `#f3ead2` and the torn edge `#efe8d6`
  only 3.2, so a foldling against a Ward reads as part of it. Proposed (revision 1, section 11.5): paper `#c9b98e`, torn edge `#d2c094`, both over 15 from the Ward (chroma stays
  under DESIGN's 25). This doc does not edit folding.json; the chapter-1 owner applies it.

| role | colour | kind |
| --- | --- | --- |
| paper | `#c9b98e` | body |
| paper_shade | `#b9ae94` | body |
| print | `#7d7262` | body |
| crease | `#9d927a` | body |
| torn_edge | `#d2c094` | body |
| soot | `#2a2420` | body |
| ash | `#6d6658` | body |
| wet | `#a89d84` | body |
| knot_ink | `#1a1d33` | body |
| knot_lines | `#b5475a` | body (the accent, seal red) |

## 2. Body plan and rig

DESIGN (kept): 1.2 kg page + 0.6 kg knot; the truth is the 1200-cell sheet plus the knot, and every form is a fold map of the
same cells, each cell in every form exactly once.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **crane: body** | 0.9 | root (holds the knot) | 4 plies of paper round the knot | - |
| **crane: wing_l / wing_r** | 0.15 | hinge along the body (z) -1.0..+1.0 rad, kp 40: the flap | 2 plies | a blade or a Bolt through the root crease (or 50% of its cells lost) cuts it off: it flutters down as a paper piece; the crane falls (grounded: it must refold to frog or box) |
| **crane: neck_head / tail** | 0.1 | hinge x +-0.6, kp 30 | 3 plies | cut off as a piece: the dive aims worse (+-10 deg) without the head |
| **frog: body** | 1.1 | root | 4 plies with the knot | - |
| **frog: hind_l / hind_r** | 0.2 | 2-segment visual leg on one hinge x -1.2..+0.4, kp 80; the foot plants by IK on landing | 3 plies | cut off: hop length x0.5 per leg lost |
| **frog: fore_l / fore_r, head** | 0.1 | hinge x +-0.5 | 3-4 plies | cut off as pieces |
| **box: block** | 1.2 / 0.6 | one body (12 plies, folded solid: never hollow) | 12 plies with the knot in the middle | none: only holes |
| **sheet: panel_a..d** | 0.3 | soft fold hinges +-1.2 rad, kp 6 (cloth-like) | 1 ply | a blade along a crease cuts a panel off (a loose page piece) |

**Sever map (new):** every cell of the 1200-cell sheet is in every form exactly once (DESIGN): a part cut off in one form takes its cells out of the sheet, so the holes and missing corners show in every later form. A wing, leg, head or tail cut off flutters down as a real paper piece; the
knot cut through kills (under 50% of the knot). **Never hollow:** plies to the knot; the box is folded solid.

## 3. Animation set

Folding is the signature animation: rigid crease rotations in four steps (DESIGN 0.4 s), stepped with a one-frame hold so it
reads as paper, not as a morph. Flight, hops and rolls are physical (lift, impulses, torques).

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **fold** | 0.4 | fold_map: 4 crease steps of 0.1 s (DESIGN); each step rotates a panel group rigidly about its crease line (not a lerp), with a 1-frame hold at the end of each step (stepped, paper-like); colliders swap to the new form at the last step | 0 s creases light gold (tell at -0.15 s); 0.1 s step 1; 0.2 s step 2; 0.3 s step 3; 0.4 s step 4: new form | four crisp crease clicks; printed lines turn with the paper |
| **crane_idle_hover** | loop | real flapping lift (3 Hz between crane_up and crane_down), circling 5-8 m at 2.5-3.5 m |  | glides 1 in 3 cycles (crane_glide for 0.6 s, sinking 0.2 m); neck bobs with each beat; variation: banks 0.3 rad into turns |
| **crane_turn** | 0.4 | bank 0.4 rad (asymmetric flap: the inner wing beats 30% less) |  | tail steers |
| **frog_idle** | 0.8 / 1.6 | frog_sit with a 'breath' (body rises 1 cm at 1 Hz) |  | head turns to the nearest drawing wizard; variation: a sideways shuffle 0.1 m |
| **frog_hop** | 0.7 | keyed crouch -> extend with a real impulse (1.5 m long, 0.8 m high), feet plant by IK on landing | 0 s frog_sit; 0.15 s frog_crouch; 0.22 s frog_extend + impulse; 0.55 s tuck; 0.7 s land: frog_sit, IK feet | jinks up to 60 deg per hop (DESIGN) |
| **box_idle** | loop | still (it is a fold of 12 plies) |  | the outer flap lifts 0.02 m and settles every 1-2 s (breathing) |
| **box_tumble** | 0.5 | a real tumble: torque impulse about the leading bottom edge |  | a dense thump per 90 deg (a solid block, not a hollow box) |
| **sheet_drift** | while airborne | 4 soft panels on fold hinges; drag per panel: it sails and falls at 0.8 m/s |  | ripples run along the panels |
| **alert** | 0.3 | the knot's lines brighten 0.3 -> 0.6; crane: head snaps to the wizard; frog: rises on the forelegs; box: the top flap ticks |  | a paper tick |
| **dive_windup** | 0.5 | climbs 0.5 m and hovers in crane_dive_v, beak at the wand hand (DESIGN) |  | rising paper flutter |
| **slice_windup** | 0.4 | banks onto its side (crane_bank_edge): the wing's edge turns vertical and glints |  | a thin rising whistle |
| **pounce_windup** | 0.4 | frog_crouch, knot glows (DESIGN) |  | paper creak |
| **kick_windup** | 0.35 | turns its back (0.15 s), hind legs coil (frog_crouch) |  | creak |
| **snap_windup** | 0.3 | the plies tremble (DESIGN) |  | rattle |
| **ram_windup** | 0.4 | rocks back on an edge twice |  | two thumps |
| **recover** | 0.5 | back to the form's idle |  | crane: a heavy flap climb; frog: shakes |
| **hurt** | 0.12 / 0.35 | physics impulse + additive flinch on the struck part: a wing folds back 0.6 rad for 0.12 s and the body rolls 15 deg toward the hit and drops 0.3 m (crane); skids 0.2 m and flattens 10% (frog); rocks on an edge (box); a ripple runs the panels (sheet) |  | torn fibres and paper scraps fly from holes |
| **stagger** | 0.5 | crane: loses 1 m of height and flails; frog: skids and spins; box: rocks |  | telegraph lost |
| **knockdown** | 0.8 | root lock off: the crane tumbles out of the air and lands on its back; the frog flips on its back |  | paper rustle |
| **getup** | 0.6 | crane: wings beat against the floor and right it (0.6 s), then a take-off of 0.8 s (vulnerable); frog: legs kick and it flips (0.5 s) |  | flaps |
| **crumpled** | 3 | a paper-ball model (the cells crumpled), then unfolds in 2 s |  | crinkle |
| **death** | 1 | physics |  | by cause: burned (the front consumes it, ash flakes and the charred knot), cut through the knot (the halves fall limp, the rune greys), soaked (slumps as a wet pulp lump), frozen-shattered (paper-ice flakes), crumpled-squeezed (a torn paper ball); then the limp page |

Key poses (hinge angles; crane wings about the body axis z, frog legs about x):

| pose (rad) | wing_l.z | wing_r.z | neck.x | tail.x | body.roll | hind_l.x | hind_r.x | fore_l.x | fore_r.x | head.x |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **crane_glide** | 0.15 | -0.15 | 0.1 | -0.05 | 0 | 0 | 0 | 0 | 0 | 0 |
| **crane_up** | 0.9 | -0.9 | 0.2 | 0.1 | 0 | 0 | 0 | 0 | 0 | 0 |
| **crane_down** | -0.7 | 0.7 | 0 | -0.1 | 0 | 0 | 0 | 0 | 0 | 0 |
| **crane_dive_v** | 1 | -1 | -0.5 | 0.3 | 0 | 0 | 0 | 0 | 0 | 0 |
| **crane_bank_edge** | 0 | 0 | 0 | 0 | 1.3 | 0 | 0 | 0 | 0 | 0 |
| **frog_sit** | 0 | 0 | 0 | 0 | 0 | -1 | -1 | 0.2 | 0.2 | 0.1 |
| **frog_crouch** | 0 | 0 | 0 | 0 | 0 | -1.2 | -1.2 | 0.4 | 0.4 | -0.2 |
| **frog_extend** | 0 | 0 | 0 | 0 | 0 | 0.4 | 0.4 | -0.4 | -0.4 | 0.3 |
| **frog_kick** | 0 | 0 | 0 | 0 | 0 | 0.4 | 0.4 | 0.5 | 0.5 | -0.3 |

**Hurt flinch by direction and strength:** the struck wing folds back and the body rolls toward the hit and drops (crane), the
frog skids and flattens, the box rocks on an edge, the sheet ripples; holes open where the hit landed through every ply it
reached. **Stagger** loses height or skids (telegraph lost). **Knockdown:** the crane tumbles out of the air onto its back
and rights itself with wing beats (0.6 s) then takes off (0.8 s, vulnerable); the frog flips and kicks back over (0.5 s); a
box just tumbles.

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **crane_dive** | 0.5 s: DESIGN (kept): climbs and hovers 0.5 s, wings raised in a V, beak at the wand hand | 6 m; a straight dive at 7 m/s at the wand hand or forearm | active 0.6 s, recover 0.8 s | DESIGN (kept): a paper cut on the hand or forearm (cut up to 1 cm deep, a few voxels, never a sever), 1.8 kg x 7 m/s = 12.6 N s (a rock), and a flinch that bends the stroke being drawn: tremor 0.02 screen height for 0.3 s | rock | DESIGN: a 1 m sidestep (the dive is straight); Ward in front; a Bolt during the hover | 3 | the flinch bends the line; it never cancels the glyph | all |
| **crane_slice** | 0.4 s: it banks onto its side and the wing's edge turns vertical and glints, lined up with your head | 5 m; a pass at 1.95 m height (the hat's crown and brim) across the target | active 0.4 s, recover 0.8 s | the wing edge cuts what it meets at 1.6 m: the hat or the robe's shoulder first (cloth: slit, no wound), skin only if bare (cut 0.5 cm) | rock | crouch-step aside; Ward; a Beam tracking it | 4 | never touches the stroke; it cuts cloth to show the wizard it can | normal and hard |
| **frog_pounce** | 0.4 s: DESIGN (kept): it crouches 0.4 s, hind legs folded, the knot glowing | 2.5 m; a leap at 5 m/s at the chest or shins | active 0.5 s, recover 0.6 s | DESIGN (kept as a line shake): the frog slaps on the chest or shins (1.8 kg x 5 m/s = 9 N s, a rock; DESIGN's stagger cannot come from a 1.8 kg body: flagged for Guy); the step in mid-stroke shakes the line (tremor 0.02, 0.3 s) | rock | DESIGN: step back or jump; Burst during the crouch | 2.5 | the stagger shakes the stroke (tremor), it does not cancel it | all |
| **frog_kick** | 0.35 s: a frog with a wizard behind it turns its back and coils its hind legs | 1 m; both hind legs behind it | active 0.15 s, recover 0.5 s | the hind legs kick off his shins: 1.8 kg x 4 m/s = 7.2 N s (a rock), and the frog springs 1.5 m away by the reaction | rock | do not stand behind a frog; step aside | 3 | the stagger shakes the line | easy, normal, hard |
| **box_snap** | 0.3 s: DESIGN (kept): the plies tremble 0.3 s | 1.2 m; a paper clap round the box | active 0.15 s, recover 0.4 s | DESIGN (kept as a line shake): the plies open in a paper clap (a 4 N s air blast, a rock; DESIGN's stagger flagged for Guy) and it refolds into a frog; tremor 0.02 for 0.3 s | rock | DESIGN: stay out of 1.2 m, or step back when the plies tremble | 3 | the stagger shakes the line | all |
| **box_ram** | 0.4 s: the box rocks back on an edge twice | 2 m; two fast tumbles (0.25 s each) into the shins | active 0.5 s, recover 0.5 s | 1.8 kg of solid folded paper at 4 m/s: blunt J 7 on the shin (a rock push) | rock | step aside; a Wall; air opens it mid-roll | 4 | a rock push does not disturb the stroke | normal and hard |

## 5. Mechanic and school reactions

DESIGN (kept): the form decides what works, and it changes form by the glyph you draw. The six MVP schools and the five forms
are DESIGN's; the rest are new here.

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | DESIGN (kept): paper catches after 0.15 s; a one-voxel glowing edge advances (sheet 0.5 m/s, wings 0.35, body 0.15, box 0.1 and chokes in 1.5 s unfed), soot crumbles to ash; a crane with 30% of a wing burning loses lift and falls (catch_s 0.15, spread_mps 0.5 / 0.35 / 0.15 / 0.1) | yes |
| **water** | soaked | DESIGN (kept): wet paper cannot hold a fold for 6 s: a crane drops and opens to a sodden sheet, a frog hops half as far, a box sinks and will not snap; wet it tears 1.5x and will not catch fire (soak_s 6) | no (it sets it up) |
| **earth** | pinned | DESIGN (kept): stone never passes through paper: a pebble tears a hole and stays caught in the torn plies, weighing it (a crane over 0.3 kg of stone falls); a chunk folds the paper round it and pins it 2 s; on the box chunks bounce and shards lodge in the outer plies; Burst grit lace-punches it (pin_s 2) | by wear |
| **air** | unfolded | DESIGN (kept): unfolds it: every gust forces it open to the sheet, which sails 3x a normal body; a held air Beam pins the open sheet to a wall; a wind blade cuts straight through every ply (push_mult 3) | no (it sets it up) |
| **ice** | locked | DESIGN (kept): frost stiffens it: the form locks for 4 s (no fold; a frozen crane falls) and it is brittle: a blunt blow shatters frozen cells into sharp paper-ice flakes; an ice shard pins the paper to what is behind it (lock_s 4) | yes (frozen then struck) |
| **lightning** | scorched | Dry paper does not conduct: lightning burns a small entry and exit hole and has a 50% chance (seeded) to catch it like fire; wet paper conducts and the knot is stunned 1 s (catch_chance 0.5, wet_stun_s 1) | by fire it starts |
| **telekinesis** | crumpled | DESIGN (kept): crumples it into a ball (0.4 s grip, box 1.0): all folds lost, it cannot move for 3 s; squeeze tears it, a throw makes it a light blunt ball (into fire, at a foe); released it unfolds slowly to a crumpled sheet in 2 s (grip_s 0.4 / 1, crumpled_s 3) | yes (squeezed) |
| **levitation** | floating | Lifts it: a frog or box floats helpless (no hop, no roll) for 3 s; a crane is unaffected (it flies) (float_s 3) | no |
| **metal** | - | Paper: nothing to pull. Metal shards tear holes like stones (solid) | by wear |
| **psychic** | fleeing | The knot is a mind (it reads glyphs): psychic confuses it 3 s (it folds at random and reads nothing). On a SUMMONED foldling psychic (beasts' counter) drives it off: it flees 2 s and unfolds into a blank page (confuse_s 3) | no (drives a summoned one off) |
| **shadow** | - | A wizard drawing inside a shadow cloud hides his line: the foldling cannot read his glyph (no reaction folds) for its duration | no |
| **necromancy** | - | Paper is no body; a necromancer can raise its remains (a torn page) as a flapping sheet that wraps a foe's face for 1 s (blinds his view, once) | no |
| **life** | - | Paper was a plant once, but is not alive: nothing | no |
| **blood** | stained | Blood soaks paper like water (wet for 4 s: no fold, no fire) and stains it red-brown; a blood cut slices plies like a blade (wet_s 4) | as blades |
| **arcane** | - | Raw force: punches a clean hole through every ply it reaches; on the knot it tears 30% of the knot cells (knot_share 0.3) | by wear |
| **time** | slowed | A slow zone doubles its fold time (0.8 s) and its telegraphs; rewind does not restore paper (slow_k 2) | no |
| **gravity** | grounded | Heavy paper: a crane falls and cannot take off 4 s; a frog's hop halves (heavy_s 4) | no |
| **space** | - | A diving crane that enters a portal leaves the other end still diving (it can hit the portal's owner) | no |
| **alchemy** | transmuted | Paper to stone: the form is locked as a stone figure (no fold, it falls; blunt breaks it); paper to metal foil: it cannot be burned and folds 2x slower (transmute_s 6) | yes (stone then broken) |
| **size** | resized | Shrink: a half-size page (the crane's dive cut halves); grow: x1.5 (a mistake) (shrink_k 0.5) | no |
| **illusion** | - | It reads glyphs like a foe: a decoy's fake trail draws a reaction fold (the cheapest bluff in the game) | no |
| **sound** | flutter | A sound wave flutters paper: a crane is knocked out of its hover (stagger), a box springs open (sheet) within 3 m (reach_m 3) | no |
| **nature** | - | Vines catch a frog or box (held 3 s) and thorns tear holes; a crane is out of reach | by wear |
| **light** | - | Light shows the printed lines through the paper; a focused light Beam held 0.5 s scorches like a slow fire (catches at 0.5 s) (catch_s 0.5) | by fire it starts |
| **animation** | - | An animated object is a foe; a crane dives at it if it carries a wand | no |
| **beasts** | - | A wild foldling and a summoned one fight each other; a beasts summon's foldling counts in its owner's caps | no |
| **chaos** | - | As the random school at 150% | as that school |
| **blades** | cut | Blades cut paper and every ply: a blade across a wing, leg, head or tail severs it as a paper piece (the cells leave the sheet: holes in every form); across the knot it kills | yes (through the knot) |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | DESIGN (kept): the precise answer to the crane (lead it; a torn wing grounds it) and to the knot. The frog dodges it, the box bounces chunks and keeps shards in its plies. |
| **burst** | DESIGN (kept): the answer to the frog and the sheet (instant: nothing to read); it does not reach a crane at 2.5 m+, and rolls a box. |
| **beam** | DESIGN (kept): tracks a crane in the air (up to 120 deg/s): a fire Beam lights it in 0.15 s; held on a box it chars only the outer plies. |
| **wall** | DESIGN (kept): a frog cannot pass a 1.9 m Wall and goes round; a crane flies over; a crane diving through a fire Wall catches; an air Wall opens what passes. |
| **nova** | A Nova flings a frog or box away (paper is light: x3), opens a box to the sheet, and knocks a hovering crane down. |
| **rune** | DESIGN (kept): the frog lands on runes (each landing is contact); the crane never touches the floor; a box rolls over them. |
| **raise** | A beasts Raise summons a foldling (section 7). Necromancy can raise a torn page (schools). |
| **imbue** | A fire-imbued wand touch lights it; an air-imbued touch opens it. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **harass** | DESIGN (kept): mid range, harassing from the air as a crane circling 5-8 m |
| **read** | DESIGN (kept): 0.35 s after the live read knows the glyph within 14 m: a charged Bolt/Beam aimed at it -> crane rolls 1.2 m / frog hops aside / on the ground: box; a Burst drawn within 3 m -> frog leaps and folds to crane; a fire glyph -> it leaves the 4 m cone; one answer per refold cooldown (2.5 s: the bluff window) |
| **attack** | crane: dive (3 s), slice on normal and hard; frog: pounce within 2.5 m, kick if a wizard is behind it; box: snap within 1.2 m, ram within 2 m |
| **burning** | DESIGN (kept): folds to a box (the plies choke the fire) if it can |
| **grounded** | a crane that lost a wing or lift folds to a frog on landing (or a box if hurt) |
| **sheet** | forced open (air): drifts; refolds after 3 s (DESIGN sheet_refold_s) |

- **Target:** DESIGN (kept): the wand hand of the nearest drawing wizard; in deathmatch the nearest player; summoned: only its summoner's foes.
- **Cover:** a crane hides behind columns between dives (it flies round them); a frog uses Walls and low cover to break a Bolt's line; a box parks in doorways and gaps.
- **Group:** two foldlings never take the same form at once (one crane, one frog or box): the player must switch forms.

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.3 | 1.15 | 1 | 0.85 |
| cooldown_k | 1.5 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | dive, pounce, snap | + kick | all | all |
| reads_glyphs | after 0.45 s | after 0.45 s | after 0.35 s | after 0.3 s |

## 7. Where it appears

- **Trials, chapter 1:** DESIGN (kept): one foldling, then 8 drops and 2 foldlings.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 1 | 0 / 1 / 2 | teaches the read in the open |
| 2 | 1 / 2 / 2 | cranes over the ink swarm |
| 4 | 2 / 2 / 3 | with mirror shards |
| 6 | 2 / 1 / 2 | cranes harass while lurkers pin |
| 8 | 1 / 2 / 2 | fast harassers in the late mix |

- **Deathmatch:** eligible (weight 1.0): a page tears out of a book or noticeboard and folds into a crane.
- **Beasts school summon:** DESIGN (kept): a beasts-school Raise; one cast is one foldling, counted once in the caps (6 per wizard, 24 in the arena) and the 2-summons limit. A page from the summoner's own spellbook: the knot's lines in seal red with a thin band of the summoner's robe colour; it reads only his foes' glyphs, with the same read delay; it follows him within 6 m when it has no target; it vanishes (unfolds into a blank page that drifts down) when he falls; psychic drives it off; DESIGN: a burning summoned foldling drops burning scraps every 0.5 m for 8 s.
  Raise size small / medium / large = sheet x0.8 / 1 / 1.25 (cells and reach scale); lasts 30 s.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **fold** | DESIGN: CC0 paper recordings, stylized | four crisp crease clicks, one per step |
| **wings** | CC0 paper flap | paper flaps at the beat (3 per second) |
| **dive** | CC0 paper flutter, rising | a rising flutter ending in a sharp cut |
| **slice** | CC0 paper swish + thin whistle | a thin whistle and a slit |
| **hop** | CC0 paper thump | a soft thump and a rustle on landing |
| **kick** | CC0 paper thump x2 | a double thump |
| **tumble** | CC0 dense paper block thump | a dense thump per 90 deg (a solid block) |
| **snap** | CC0 paper clap | a loud paper clap |
| **unfold** | CC0 sail flap | a sail 'whump' and a flutter |
| **burn** | CC0 paper burning | a quick crackle with a curling hiss |
| **tear** | CC0 paper tear | a tear by size |
| **death** | CC0 paper falling | a limp page settling |

| cue | what it looks like |
| --- | --- |
| **crease_tell** | DESIGN (kept): the next crease lines light gold 0.15 s before a fold |
| **knot** | DESIGN (kept): the knot's gold lines emit 0.3 resting, 1.0 folding, in 8 steps |
| **holes** | torn holes with light fibre edges show in every form (the sheet's history) |
| **burn_front** | DESIGN (kept): a glowing one-voxel edge advancing, soot behind crumbling to ash |
| **edge_glint** | the crane's wing edge glints in the slice tell |
| **wet** | darkened, sagging paper |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers (box_snap held at the 0.3 floor), palette Delta E >= 10 with the proposed paper colours |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_same_as_base` | every same_as number equals data/creatures/folding.json at that path |
| test_foldling (gate, to build) | `test_crane_lift_physical` | the crane holds altitude by its flap lift; cutting 50% of one wing's cells makes it fall within 1 s |
| test_foldling | `test_severed_wing_holes` | a wing cut off as a crane leaves its 300 cells missing from the frog, box and sheet forms (cells counted) |
| test_foldling | `test_box_roll_physical` | the box rolls by torque impulses (no set_pose), 90 deg per 0.5 s, and a Bolt on it moves it by the knockback model |
| test_foldling | `test_fold_steps` | a fold takes 0.4 s in 4 steps of rigid crease rotations; the crease tell lights 0.15 s before |
| test_foldling | `test_read_not_faster_than_human` | a glyph cancelled before 0.35 s after the live read is sure draws no fold; one held past it does (and only one per 2.5 s) |
| test_foldling | `test_kick_and_ram_contact` | the frog kick's leg colliders and the box ram's body touch the wizard and give rock tiers (7.2 N s each) |
| test_foldling | `test_summon_rules` | a summoned foldling reads only foes' glyphs, follows within 6 m, vanishes when the summoner falls, counts once in the caps |

| shot | what it must show |
| --- | --- |
| fold_sequence | the 4-step fold crane -> frog -> box at 30 fps, crease tells |
| crane_dive_12m | the V hover and the straight dive from 12 m |
| crane_wing_cut | a Bolt cuts a wing: the wing flutters down, the crane falls, later the sheet shows the missing wing |
| frog_kick | a wizard behind the frog kicked a step |
| box_roll | the physical tumble and the ram |
| foldling_paper_vs_ward | a foldling beside a raised Ward: the paper reads apart from the Ward with the proposed colours |

## 10. Build delta from beasts/chapter1

- Kept: forms, folding, reading, the three DESIGN attacks, the MVP school table, fire front.
- Physical motion: the crane flies by flap lift (loses it with wing cells and stone); the box rolls by torque impulses
  (today a kinematic set_pose roll, chapter_ai.gd:853-866); the frog's feet plant by IK.
- Sever map: wings, legs, head, tail and sheet panels come off as paper pieces; their cells leave the sheet for good.
- New attacks: crane_slice, frog_kick (body contact), box_ram.
- Knockdown and get-up per form (crane tumbles and rights itself, frog flips).
- Palette: proposed change of paper and torn edge (Ward conflict) for the chapter-1 owner to apply to folding.json.
- Summon details (beasts Raise): spellbook page, robe-colour band, follow 6 m, 30 s, size scaling.

## 11. Revision 1: answers to the critique of 20 Dec

The shared rules are in [ch1to4_shared.md](ch1to4_shared.md); this section applies them to this body and answers every
finding (11.7). Where this section and sections 1-10 differ, this section wins.

### 11.1 Knockback calibrated against real spell momentum (finding 1)

Paper takes 3.5% of a Bolt's push (the Bolt tears through and goes on), so a small fire Bolt rocks it, a medium one staggers a crane out of its hover, a medium earth Bolt knocks it down, and only a great Bolt throws it. Air pushes paper 3x (DESIGN), so air throws it and opens it to the sheet: that is DESIGN's answer. A wall crumples it, never kills it, so no throw skips the fire or the knot.

Body M = 1.8 kg, take_k = 0.035. dv = soft_cap(take_k x push_mult x 2.0 x J x school_k / M) (shared 1).

| Bolt | J (N s) | school_k | push_mult | dv (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | 1.15 | 1.0 | 0.56 | rock |
| medium fire bolt | 31.0 | 1.15 | 1.0 | 1.39 | stagger |
| great fire bolt | 138.0 | 1.15 | 1.0 | 5.74 | fly |
| small water bolt | 25.2 | 1.75 | 1.0 | 1.72 | stagger |
| medium water bolt | 62.1 | 1.75 | 1.0 | 4.23 | knockdown |
| great water bolt | 276.4 | 1.75 | 1.0 | 7.0 | fly |
| small earth bolt | 35.3 | 1.45 | 1.0 | 1.99 | stagger |
| medium earth bolt | 86.9 | 1.45 | 1.0 | 4.9 | knockdown |
| great earth bolt | 386.4 | 1.45 | 1.0 | 7.0 | fly |
| small air bolt | 10.1 | 2.5 | 3.0 | 2.95 | knockdown |
| medium air bolt | 24.8 | 2.5 | 3.0 | 6.11 | fly |
| great air bolt | 110.4 | 2.5 | 3.0 | 7.0 | fly |
| small ice bolt | 20.2 | 1.15 | 1.0 | 0.9 | rock |
| medium ice bolt | 49.7 | 1.15 | 1.0 | 2.22 | stagger |
| great ice bolt | 221.2 | 1.15 | 1.0 | 7.0 | fly |

### 11.2 Every hit reads (Guy, 20 Dec)

Within 0.1 s: the tier's push, at least 4 cells lost at the point as real pieces, the matter flash, a hurt sound by
tier and the school's state. The smallest flinch that must read from 12 m: 0.05 m or 0.14 rad of the struck part.

| tier | what the player sees |
| --- | --- |
| rock | the struck wing folds back 0.3 rad (crane) or the frog skids 5 cm and flattens 10%; a hole opens through every ply the hit reached; 4+ paper scraps and torn fibres fly |
| stagger | the crane loses 1 m of height and flails; the frog skids and spins; the box rocks on an edge; the telegraph is lost |
| knockdown | the crane tumbles out of the air onto its back; the frog flips; the box tumbles over |
| fly | thrown as a light body (air: forced open to the sheet and sailing); into a wall at 6 m/s it crumples into a ball |

### 11.3 Its blows on a wizard, from momentum (finding 13)

| attack | class | blow (moving mass x speed x share, or force x time) | J (N s) | dv on 59.3 kg (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| crane_dive | melee | 1.8 kg x 7.0 m/s x 1.0: the whole crane stops on the hand | 12.6 | 0.42 | rock |
| crane_slice | melee | 1.8 kg x 6.0 m/s x 0.15: a glancing cut: the edge slides through cloth and the crane flies on, losing 0.9 m/s | 1.62 | 0.05 | rock |
| frog_pounce | melee | 1.8 kg x 5.0 m/s x 1.0: the frog stops on him | 9.0 | 0.3 | rock |
| frog_kick | melee | 1.8 kg x 4.0 m/s x 1.0: the frog springs off him at 4 m/s: its own momentum is what he gets | 7.2 | 0.24 | rock |
| box_snap | area | blast 4.0 N s, r 1.2 m, at 0.4 m, 1.0 m: the clap of opening plies: a small air blast | 4.0 | 0.31 / 0.08 | rock / rock |
| box_ram | melee | 1.8 kg x 4.0 m/s x 1.0: the solid folded block stops on the shin | 7.2 | 0.24 | rock |



### 11.4 Off-camera rule, disruption budget and the four VFX beats (findings 2, 3, 19)

| attack | from outside the frozen drawing camera | disrupts |
| --- | --- | --- |
| crane_dive | in view only: the AI starts it only from inside the target's view while he draws | tremor 0.02 (the flinch: 0.02 screen height for 0.3 s) |
| crane_slice | in view only: the AI starts it only from inside the target's view while he draws | none (it cuts the hat: no stroke effect) |
| frog_pounce | in view only: the AI starts it only from inside the target's view while he draws | tremor 0.02 (DESIGN's line shake: 0.02 for 0.3 s (the momentum gives only a rock)) |
| frog_kick | in view only: the AI starts it only from inside the target's view while he draws | none (a rock on the shins) |
| box_snap | in view only: the AI starts it only from inside the target's view while he draws | tremor 0.02 (DESIGN's line shake: 0.02 for 0.3 s) |
| box_ram | in view only: the AI starts it only from inside the target's view while he draws | none (a rock on the shin) |

| attack | anticipation | release | impact | dissipation | greyscale / colour-blind / 12 m |
| --- | --- | --- | --- | --- | --- |
| crane_dive | 0-0.5 s: it climbs 0.5 m into his view and hangs in a V, beak on the wand hand; the seal-red knot lines pulse 0.3 -> 1.0 | 0.5 s: a straight dive at 7 m/s, paper flutter streaks off the wing tips | 0.6-0.9 s: a paper slit on the hand: 2-4 skin voxels and a thin cut, a burst of paper scraps off its beak | 0.9-1.7 s: it climbs away with heavy flaps; scraps drift down | pale page on the dark yard; the V silhouette / the V shape carries it; the red knot is extra / a 1.4 m V held still for 0.5 s |
| crane_slice | 0-0.4 s: it banks onto its side, the wing edge turns vertical at the hat's height and a glint runs along it | 0.4 s: a low fast pass, a thin streak along the edge | 0.5 s: the hat's crown or brim slit (cloth falls), a puff of felt fibres | 0.5-1.2 s: the cut piece flutters down, the crane climbs | the edge glint is the brightest line / shape: a vertical blade line / a 1.4 m edge-on silhouette turning to a line |
| frog_pounce | 0-0.4 s: a deep crouch, hind legs folded, the knot lines glow seal red | 0.4 s: the leap: legs extend, the folds snap straight | 0.6 s: it slaps flat on his chest or shins: a paper crumple at the contact, dust off the robe | 0.6-1.2 s: it drops and shakes itself, creases settle | crouch silhouette halves its height / shape and motion / a 0.6 m body dropping to 0.3 m |
| frog_kick | 0-0.35 s: it turns its back (0.15 s) and coils the hind legs | 0.35 s: both legs snap back; the frog springs away 1.5 m | 0.4 s: a dust puff at the shins, a dent in the robe hem | 0.4-1.0 s: the frog lands and turns | the turn-away reads by silhouette / shape and motion / a 0.6 m body flipping its heading |
| box_snap | 0-0.3 s: the plies tremble and a ring of paper dust lifts off the floor at 1.2 m: the area mark | 0.3 s: all the plies open at once: a flat clap of paper | 0.3-0.45 s: a ring of dust and paper scraps blown out to 1.2 m | 0.45-0.9 s: it refolds into a frog in four stepped creases | the dust ring is lighter than the floor / shape: a ring at the true radius / a 2.4 m ring |
| box_ram | 0-0.4 s: it rocks back on an edge twice, two dense thumps | 0.4 s: two fast tumbles | 0.65-0.9 s: a thud on the shin, a scuff on the boot, paper dust | 0.9-1.4 s: it settles flat | the rocking reads by silhouette / shape and motion / a 0.4 m block tipping |

### 11.5 Changes

- **Calibration (finding 1):** take_k 0.035 and tier_dv [1.0, 2.5, 5.0] (was [1.5, 3.0, 5.0]); a wall at 6 m/s crumples it
  (3 s), never kills it.
- **Blows from momentum (finding 13):** dive 12.6 N s and slice (a glancing pass, 15%) are rocks, not "none"; the frog kick
  is 7.2 N s (a 1.8 kg frog cannot give 30 N s: it would recoil at 16.7 m/s); the pounce is 9 N s, a rock. DESIGN's
  "stagger" for the pounce and the snap cannot come from a 1.8 kg page; the gameplay DESIGN wanted (the line shakes) stays as
  a 0.02 tremor. Flagged for Guy rather than inventing a contact multiplier.
- **Slice height (LOW):** 1.95 m, the hat's crown and brim, so it is cloth only for a standing wizard; a jumping wizard meets
  it with his face (a real cut).
- **Off-camera (finding 2):** every foldling attack starts only from inside the drawing wizard's view (the crane takes its V
  hover in front of him: it wants to be read).
- **Palette (findings 16, 20):** paper `#c9b98e` (20.6 from the Ward), torn edge `#d2c094` (18.8); knot lines seal red
  `#b5475a` instead of the ink's gold. folding.json is the chapter-1 owner's: the new pure test reads it live and reports
  EXPECTED-FAIL until the owner applies the change, so no test passes on a palette the game does not use.
- **Buildability (finding 21):** crane lift = lift_k x live wing cells x downstroke rate squared (it falls when it loses wing
  cells or carries stone); the root tilt lock is off in flight (bank poses roll 1.3 rad); a fold starts only with clearance
  for the new form, or depenetrates softly.
- **Generator artifacts (LOW):** "-0" in the bank pose and the lowercase "a page" in the summon are fixed.

### 11.6 Where it appears (finding 3)

The section 7 wave table is the revised one (the group's share of the arena cap, shared 5).

### 11.7 Findings answered

| finding | answer |
| --- | --- |
| 1 light bodies | take_k 0.035, tier_dv [1, 2.5, 5], crumple (no kill) at 6 m/s; 11.1 |
| 2 frozen camera | all six attacks in view only; pov_crane_dive |
| 3 waves | w6 hard 2, w8 hard 2 (group share) |
| 4 trial schools | chapter 1 lesson: fire, Burst, a Bolt through the crease; air only from chapter 2 |
| 13 push tiers | dive 12.6 rock, slice 1.6 rock, pounce 9 rock, kick 7.2 rock, snap blast 4 rock, ram 7.2 rock; DESIGN stagger flagged |
| 16 sameness | seal-red accent; the frog hops at 0.7 s with legs (ink has none; the shard no longer hops) |
| 19 VFX | four beats per attack (11.4) |
| 20 palette | new colours >= 15 from the Ward; live-file test reports EXPECTED-FAIL until applied |
| 21 buildability | lift model, tilt lock off in flight, fold clearance / depenetration |
| 22 reading the form | it reads the form from the drawn glyph's ending (shown at 15% of the screen at 12 m), not from the charged orb, which shows only colour and size; see section 11.5 of mirror_shard |
| LOW | slice at the hat; "-0" and "a page" fixed; trials differ from easy |
