# Mirror Double (`mirror_double`): detailed design

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he gives ground. It chases with three or four wide cuts and is stuck after the last; any direct spell cracks it then. The counters to its phrase stay as they are. Where the two differ, living_bosses.md holds.

DESIGN: "הבסטיארי הקסום" (table row and "כפיל המראה: העיצוב המפורט"). Data: `data/creatures/bestiary/mirror_double.json` (every number). Trial chapter 7. Disrupts: **habit: your own pattern of spells comes back at you, and repeated schools stop working on it**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The academy's oldest standing mirror has watched students practise for centuries. One night a reflection did not step back when its student did. The Mirror Double is your reflection set free: your wizard in silvered glass. It walks your path mirrored across the room, wand in the hand opposite yours. Its first verb is a true mirror's: the schools of your habit (your last three releases) do not hurt it, they ring off its glass and come back along the mirror law. Its second is the copy: with its wand it traces your glyphs mirror-wise and casts three of your releases back at you, each one once. To break it you must change your style. Cast the counter of what it holds, using a school it has not seen from you.

## 1. Concept, silhouette, matter, readability, colour

It is the player's own wizard (the FineBody plan, robe, hat and wand) cut in silvered glass and tinted toward his robe colour, so it reads as his. Its only colour is magic: the school it holds floods up its wand arm, and the glyph it holds is traced mirror-wise at the read size into a mirror plane that stands in front of it. Its cracks glow as its planes break.

- **Silhouette:** the player's own wizard, robe, sleeves, hat and wand, in silvered glass: flat mirror facets catch the room's light, the robe's folds are plates of glass, and three small shards orbit its shoulders; the glass carries a tint of the player's robe colour so his reflection reads as his
- **Original:** not a doppelganger spirit or an evil twin from a story: it is a reflection that the academy's old standing mirror let go of; it is glass all through and does only what a mirror does: it reverses (it walks your path mirrored, holds its wand in the mirrored hand, traces your glyphs mirror-wise) and it returns (your habitual spells ring back off it by the mirror law)
- **Size:** 1.988 x 2.324 x 0.812 m (voxel 0.028 m). From the foe camera at 12 m: 96.6 x 112.9 x 39.5 px (minimum 10 px).
- **Accent:** `glints`, `cracks` cover at least 0.08 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| silver | `#8a9098` | silvered glass in shadow (tinted 25% toward the player's robe colour, which is matter too) |
| silver_light | `#c8ccd0` | lit facets |
| backing | `#3e434a` | the dark silver backing seen at edges and in cracks |
| glints | `#ffe4f0` | specular glints and the orbiting shards' edges (accent) |
| cracks | `#d8f0ff` | light leaking through cracks as its planes break (accent) |

## 2. Body plan and rig

**Inside:** never hollow: solid glass all the way through, the wizard's body plan cut in glass, silvered on its outer faces with a dark silver backing one cell in; inside the chest a prism heart (a faceted crystal 5 x 5 x 5 cells) refracts the light; a crater opens onto clear glass and a bright crack web, a cut leaves a clean glass face, and a severed limb shows solid glass at both ends

The wizard's own body plan, in glass, mirrored: its wand hand is the mirror of yours (the mirror of its wizard's wand hand: a right-handed player faces a left-handed reflection (the wand on forearm_l)). Every limb can crack and then snap, in DESIGN's two stages; the torso can be split in two; the prism heart sits inside. It weighs about what a wizard weighs, so the same knockback model pushes it as it pushes the player.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| torso (root: chest, belly, hips, the prism heart) | 26 | silvered glass, prism heart | root | cannot come off; a great cut or blast through it splits it in two (the body-in-two rule, in glass): dead |
| head (hat, brim, mask) | 6 | silvered glass | cone (neck) on `torso`, axis y, limit 0.8 rad, kp 180 / kd 12 | cracks, then snaps off (two stages); losing its head cracks a plane (a resolve step, the plane_crack beat) and a flat mirror plate grows over the neck in 0.4 s, showing the player's own face reflected: it never reads as a headless wizard fighting on (the wizard rule: a severed head is death) |
| upper_arm_l | 3 | silvered glass | cone (shoulder) on `torso`, axis z, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the shoulder (two stages) |
| upper_arm_r | 3 | silvered glass | cone (shoulder) on `torso`, axis z, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the shoulder (two stages) |
| forearm_l (hand; the glass wand for a right-handed wizard) | 2.5 | silvered glass | hinge (elbow) on `upper_arm_l`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the elbow; this is its wand hand when its wizard is right-handed (the mirror of his wand hand); without it it casts from the other hand at preview +0.2 s |
| forearm_r (hand; the glass wand for a left-handed wizard) | 2.5 | silvered glass | hinge (elbow) on `upper_arm_r`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the elbow; the wand hand when its wizard is left-handed |
| thigh_l | 5 | silvered glass | cone (hip) on `torso`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the hip; one-legged it hops (speed x0.4) and cannot mirror-step |
| thigh_r | 5 | silvered glass | cone (hip) on `torso`, axis x, limit 1.3 rad, kp 180 / kd 12 | as the left |
| shin_l (foot) | 3 | silvered glass | hinge (knee) on `thigh_l`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the knee |
| shin_r (foot) | 3 | silvered glass | hinge (knee) on `thigh_r`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the knee |
| robe plates (4) | 6 | thin silvered glass plates | hinge (hip) on `torso`, axis x, limit 0.6 rad, kp 30 / kd 3 | a plate shatters off in one blunt hit (the glass robe's clothes rule: no wound under it) |

- **Total mass:** 65 kg. **Wear rule:** glass by the crack rule: every hit leaves a crack web at the point of impact, and cracks that meet join; it takes x1.5 from blunt matter and sound, x0.8 from cuts, x0.4 from fire (but hot glass struck by ice or water cracks x2), x0.2 from a known school, which rings off its glass by the mirror law (a crack ring and a few chips at the point: it still shows the hit). A plane cracks at each 25% of the torso's cells lost, so the waves can win without the puzzle; the torso at 55% lost shatters it
- **Poise (pushes on it):** as heavy as a wizard (65 kg against 59.3) and pushed by the same knockback model (section 11.1): a small fire Bolt rocks it (0.45 m/s), a medium fire Bolt staggers it (1.10 m/s: a stiff step back, a crack ring on the struck limb), a medium earth or water Bolt knocks it down, only great Bolts throw it; a known school that rings off its glass still rocks it (take_k 0.3)

| how it died | what it leaves |
| --- | --- |
| shattered (wear) | it bursts into a heap of silvered shards (sleeping pieces); each shard still shows a sliver of the room for 10 s, then dims |
| last plane cracked (the puzzle) | it freezes in the player's last pose, cracks run out from the heart, and it collapses in large plates |
| frozen | it frosts over and falls apart in frosted pieces |
| thermal shock | a white crack web, then it slides apart along the cracks |
| cut in two | two halves fall, each still reflecting |
| always | the prism heart (the core) is left in the shards (in the trials it flies to the book) |

## 3. Animation set

Its locomotion is the player's own, mirrored and 0.15 s late, which makes it uncanny and readable: the player always knows where it will be. When it stops mirroring, that is the alert. Hits are wizard physics with glass on top: crack webs, chips, a stiff recovery.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| mirror_walk | 2.1 | 0.9 | the wizard's walk with IK feet, mirrored: it stands where the player's reflection in the room's centre line would stand (lateral offset clamped to +-4.5 m), 0.15 s behind him; glass feet clink |
| mirror_run | 4.5 | 0.6 | when the player runs it runs, mirrored, robe plates swinging |
| mirror_step | 9 | 0.45 | a slide on a silvered sheen (polished glass on the floor, never frost) to re-take its mirrored place when it has fallen behind by more than 2 m (A5) |
| limp | 0.8 | 1 | with a leg gone it hops on the other, mirrored still |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 1.2 / 2.4 | 0.3 | mirrored from the player's own idle + procedural glints | it does what the player does, mirror-wise and 0.15 s late; when the player is still for 2 s it drifts out of sync: tilts its head, flexes the wand hand, looks at its own glass palm; the three shards orbit its shoulders |
| locomotion | 0 / 0.45 / 0.9 | 0.2 | keyed walk + IK feet (mirrored) | the wizard's walk and run cycles reversed left for right, glass plates of the robe swinging |
| turn | 0 / 0.3 | 0.15 | keyed + IK | it turns as the player turns, mirrored: always facing him across the line |
| alert | 0 / 0.5 | 0.1 | keyed | the moment it stops mirroring: it freezes, tilts its head, then raises its wand a beat before the player does |
| attack_anticipation | 0 / 0.36 / 0.72 | 0.05 | keyed + the glyphs' own strokes | an envelope only: each move has its own pose track (section 3); the reflection is a conducting replay with its wand arm (the mirror of the player's wand hand) into a mirror plane in front of it |
| attack_active | 0 / 0.3 / 0.6 | 0 | keyed + the spell executor | an envelope only: strike and contact frames per move are in its pose track (section 3) |
| attack_recovery | 0 / 0.5 | 0.1 | keyed | an envelope only: overshoot, settle and the return to mirroring are in each move's pose track (section 3) |
| plane_crack | 0 / 0.15 / 1.2 | 0 | physics + keyed | the puzzle's beat: a counter lands, it jerks back, a bright crack runs from the hit across the whole body with a sound like ice on a lake, it drops to one knee for 1.2 s, its copies wiped |
| pane | 0 / 0.3 / 0.6 | 0.05 | keyed | it draws a square in the air with its wand and a pane of mirror glass grows from the floor in front of it |
| hurt_flinch | 0 / 0.08 / 0.35 | 0 | physics (slack) + keyed recovery | by direction and strength, as a wizard: the struck part is knocked back by the impulse and a crack web blooms at the point; small hits rock it, medium ones turn it at the shoulder; it rights stiffly, glass grinding |
| stagger | 0 / 0.5 / 0.9 | 0 | physics + IK step | a stagger-tier push: a stiff step back, the struck limb cracking, and it loses its mirror lag (it is 0.5 s behind until it catches up) |
| knockdown_getup | 0 / 0.6 / 1.4 / 2 | 0 | physics (the angular lock released) + righting | a knockdown-tier hit throws it as a wizard would be thrown; it lands with a clatter, plates chip off, and it rises the way the player rises, mirrored (righting torque, 2.0 s) |
| death | 0 / 0.4 / 1.5 | 0 | physics + keyed by cause | by cause: the last plane cracked: it freezes in the player's pose and collapses in plates; shattered by damage: it bursts; frozen: frosted pieces; burned then quenched: a white crack web and it slides apart; cut in two: two reflecting halves |
| mirror_return | 0 / 0.1 / 0.35 / 0.45 | 0 | keyed | a known school meets its glass: the struck part rocks back, a bright silver ring spreads from the point with a crack ring and chips, the spell is held 0.35 s and leaves along the mirror law (A8); it always shows the hit |
| head_plate | 0 / 0.15 / 0.4 | 0 | keyed + physics | its head snaps off (two stages), it jerks back and the plane crack runs down its body; a flat mirror plate grows up from the neck in 0.4 s, reflecting the player's face: never a headless wizard fighting on |

### Attack pose tracks (critique of 80f0414, finding 7)

Every move has its own track in `attacks.<id>.anim` (data), built from its own tell, active and recovery times. Joint targets are radians on the rig channels below, root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the trials telegraph; active and recovery keys are seconds from the end of the anticipation. Every key is a named pose (wind-up, hold, contact, overshoot, settle...). **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose tell is longer or shorter (section 6 matrix), the hold grows or shrinks by the difference and every key after it moves with it.

Rig channels (limit, rad): `wand_shoulder` 2.6, `wand_elbow` 2.2, `off_shoulder` 2.6, `off_elbow` 2.2, `spine` 0.6, `hips` 0.5, `back_knee` 1.4, `head` 0.8. keyed poses on the PD rig with IK feet; the conducting replay (tracing the glyph) is IK on the wand tip along the copied strokes, mirrored.

**Reflection (your last three spells, back at you) (double)** (telegraph 0.72 s; hold 0.6-0.68 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.15 rad overshoot, settles in 0.15 s). the conducting replay: its wand tip traces the first glyph mirror-wise (IK along the copied strokes, the hold is the aim), then three flicks 0.3 s apart, each with a small recoil of the wrist

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | raise-wand | wand_shoulder 1.2, wand_elbow 0.9, head 0.1 | [0, 0, 0] |
| anticipation | 0.12 | trace-start | wand_shoulder 1.4, wand_elbow 0.6 | [0, 0, 0] |
| anticipation | 0.36 | trace | wand_shoulder 1.0, wand_elbow 0.3, spine 0.05 | [0, 0, 0] |
| anticipation | 0.6 | trace-end | wand_shoulder 1.2, wand_elbow 0.7 | [0, 0, 0] |
| anticipation | 0.72 | aim | wand_shoulder 1.5, wand_elbow 0.2, spine 0.08 | [0, 0, 0] |
| active | 0.0 | cast-1 | wand_shoulder 1.5, wand_elbow -0.1 | [0, 0, 0.03] |
| active | 0.3 | cast-2 | wand_shoulder 1.4, wand_elbow -0.1 | [0, 0, 0.03] |
| active | 0.6 | cast-3 | wand_shoulder 1.5, wand_elbow -0.15 | [0, 0, 0.05] |
| recovery | 0.0 | lower | wand_shoulder 0.8, wand_elbow 0.6 | [0, 0, 0] |
| recovery | 0.5 | mirror | all 0 (rest) | [0, 0, 0] |

Secondary motion: the robe plates swing 0.15 s behind the arm; the orbiting shard carrying the next glyph swings in front as it grows; the tint drains down the arm after the last copy

**Mirror pane (it reads your habit) (double)** (telegraph 0.6 s; hold 0.45-0.55 s; strike frame +0.0 s, contact frame +0.2 s; follow-through 0.1 rad overshoot, settles in 0.15 s). its wand traces a square in the air (three corners), then presses it forward: the pane grows from the floor; it steps back behind it

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | raise | wand_shoulder 1.3, wand_elbow 0.5 | [0, 0, 0] |
| anticipation | 0.15 | corner-1 | wand_shoulder 1.6, wand_elbow 0.3 | [0, 0, 0] |
| anticipation | 0.3 | corner-2 | wand_shoulder 1.0, wand_elbow 0.3 | [0, 0, 0] |
| anticipation | 0.45 | corner-3 | wand_shoulder 1.0, wand_elbow 0.8 | [0, 0, 0] |
| anticipation | 0.6 | press | wand_shoulder 1.2, wand_elbow 0.1, spine 0.15 | [0, -0.03, 0.05] |
| active | 0.0 | press | wand_shoulder 1.2, wand_elbow 0.1, spine 0.15 | [0, -0.03, 0.05] |
| active | 0.2 | pane-grows | wand_shoulder 1.0, spine 0.1 | [0, 0, 0] |
| recovery | 0.0 | step-back | spine -0.05 | [0, 0, -0.2] |
| recovery | 0.3 | guard | all 0 (rest) | [0, 0, -0.2] |

Secondary motion: the pane grows bottom-up with a bright ting at each course of glass; its own glass dims a step while the pane stands

**Staff strike (double)** (telegraph 0.5 s; hold 0.3-0.45 s; strike frame +0.0 s, contact frame +0.08 s; follow-through 0.3 rad overshoot, settles in 0.2 s). the glass wand lifted over the shoulder (wind-up), held cocked with a glint running up the shaft (the hold), a downward arc: contact, overshoot past the line of the arc, settle and back to guard

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | wind-up | wand_shoulder 1.6, spine -0.1 | [0, 0, 0] |
| anticipation | 0.3 | cocked | wand_shoulder 2.3, wand_elbow 1.2, spine -0.2, back_knee 0.3 | [0, 0, -0.05] |
| anticipation | 0.45 | cocked-hold | wand_shoulder 2.35, wand_elbow 1.2, spine -0.22, back_knee 0.3 | [0, 0, -0.05] |
| anticipation | 0.5 | drop | wand_shoulder 2.2, wand_elbow 0.9, spine -0.15 | [0, 0, 0] |
| active | 0.0 | swing | wand_shoulder 1.6, wand_elbow 0.4, spine 0.1 | [0, 0, 0.1] |
| active | 0.08 | contact | wand_shoulder 0.4, wand_elbow 0.1, spine 0.3 | [0, -0.03, 0.2] |
| active | 0.15 | overshoot | wand_shoulder 0.1, wand_elbow 0.0, spine 0.38 | [0, -0.05, 0.22] |
| recovery | 0.0 | overshoot | wand_shoulder 0.1, spine 0.38 | [0, -0.05, 0.22] |
| recovery | 0.2 | settle | wand_shoulder 0.35, spine 0.2 | [0, -0.02, 0.15] |
| recovery | 0.6 | guard | wand_shoulder 1.0, wand_elbow 0.6 | [0, 0, 0] |

Secondary motion: the robe plates and the off arm counter-swing 0.1 s late; three orbiting shards whip round faster at the contact; a ringing tone at contact and a short skid of the front foot

**Mirror shove (double)** (telegraph 0.4 s; hold 0.2-0.35 s; strike frame +0.06 s, contact frame +0.06 s; follow-through 0.1 rad overshoot, settles in 0.35 s). it copies the player's stance exactly, plants its back foot (the hold), drives off the back leg and locks its palm on his chest, then recoils from its own push

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | mirror-stance | all 0 (rest) | [0, 0, 0] |
| anticipation | 0.2 | plant | back_knee 0.45, hips -0.1, off_shoulder 0.6 | [0, -0.04, -0.05] |
| anticipation | 0.35 | plant-hold | back_knee 0.5, hips -0.12, off_shoulder 0.8, off_elbow 1.4 | [0, -0.05, -0.06] |
| anticipation | 0.4 | palm-out | back_knee 0.45, off_shoulder 1.2, off_elbow 1.0 | [0, -0.05, -0.04] |
| active | 0.0 | drive | back_knee 0.2, off_shoulder 1.4, off_elbow 0.5 | [0, -0.03, 0.1] |
| active | 0.06 | contact | back_knee 0.0, off_shoulder 1.5, off_elbow 0.1 | [0, 0, 0.25] |
| active | 0.12 | lock | off_shoulder 1.55, off_elbow 0.0 | [0, 0, 0.3] |
| recovery | 0.0 | recoil | off_shoulder 1.3, off_elbow 0.3, spine -0.1 | [0, 0, 0.2] |
| recovery | 0.15 | overshoot | off_shoulder 0.8, spine -0.05 | [0, 0, 0.12] |
| recovery | 0.5 | settle | all 0 (rest) | [0, 0, 0] |

Secondary motion: its glass palm leaves a frost-free silver smear on the robe (cosmetic); the plates rattle at the lock; the head stays level, mirroring the player to the end

**Mirror step (double)** (telegraph 0.5 s; hold 0.15-0.45 s; strike frame +0.0 s, contact frame +0.45 s; follow-through 0.15 rad overshoot, settles in 0.25 s). it leans and loads (the silver sheen runs ahead during the hold), pushes off and slides 4 m on its own side in 0.45 s, skids 15 cm past and rebounds into its mirrored place

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | lean | spine 0.2, back_knee 0.3 | [0, 0, 0] |
| anticipation | 0.15 | load | spine 0.3, back_knee 0.6 | [0, -0.06, 0] |
| anticipation | 0.45 | load-hold | spine 0.32, back_knee 0.65 | [0, -0.07, 0] |
| anticipation | 0.5 | push-off | spine 0.35, back_knee 0.3 | [0, -0.05, 0.1] |
| active | 0.0 | slide | spine 0.35, back_knee 0.3 | [0, -0.05, 0.1] |
| active | 0.45 | arrive | spine 0.3, back_knee 0.4 | [0, -0.05, 4.0] |
| recovery | 0.0 | skid | spine -0.1, back_knee 0.7 | [0, -0.08, 4.15] |
| recovery | 0.15 | rebound | spine 0.05, back_knee 0.5 | [0, -0.04, 4.05] |
| recovery | 0.4 | mirror | all 0 (rest) | [0, 0, 4.0] |

Secondary motion: glass grit sprays from its feet at the skid; the robe plates fly back on the slide and slap forward at the stop; the silver sheen fades 0.5 s after

**Shard volley (cracked mirror and shattering phases) (double)** (telegraph 0.6 s; hold 0.15-0.55 s; strike frame +0.0 s, contact frame +0.56 s; follow-through 0.12 rad overshoot, settles in 0.15 s). it shrugs and three shards crack off its shoulders with a ting, hang in a fan pointing at the player (the hold), a wand flick sends them; they fly 0.56 s to 10 m

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | shrug | wand_shoulder 0.3, off_shoulder 0.3 | [0, 0.02, 0] |
| anticipation | 0.15 | crack-off | wand_shoulder 0.5, off_shoulder 0.5, head -0.1 | [0, 0.03, 0] |
| anticipation | 0.55 | fan-hold | wand_shoulder 1.2, wand_elbow 0.6, head 0.0 | [0, 0, 0] |
| anticipation | 0.6 | flick-ready | wand_shoulder 1.4, wand_elbow 0.9 | [0, 0, 0] |
| active | 0.0 | flick | wand_shoulder 1.3, wand_elbow -0.1 | [0, 0, 0.05] |
| active | 0.56 | contact | wand_shoulder 1.2, wand_elbow 0.1 | [0, 0, 0.05] |
| recovery | 0.0 | follow-through | wand_shoulder 1.0, wand_elbow 0.2 | [0, 0, 0.05] |
| recovery | 0.4 | guard | all 0 (rest) | [0, 0, 0] |

Secondary motion: the shoulders show fresh bright breaks where the shards came off (they do not grow back); the fan wobbles 2 degrees while it hangs

**Shatter burst (shattering phase) (double)** (telegraph 1.0 s; hold 0.3-0.85 s; strike frame +0.0 s, contact frame +0.2 s; follow-through 0.2 rad overshoot, settles in 0.3 s). every crack glows as it crouches lower through the hum (the hold), it springs open, arms flung wide, and glass flies 4 m in 0.2 s; it sags, spent, then rises

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | crouch | back_knee 0.8, spine 0.4, wand_shoulder 0.3, off_shoulder 0.3 | [0, -0.15, 0] |
| anticipation | 0.3 | hum | back_knee 0.9, spine 0.45 | [0, -0.2, 0] |
| anticipation | 0.85 | hum-hold | back_knee 0.95, spine 0.5 | [0, -0.22, 0] |
| anticipation | 1.0 | gather | back_knee 1.0, spine 0.55, wand_shoulder 0.1, off_shoulder 0.1 | [0, -0.25, 0] |
| active | 0.0 | burst | back_knee 0.2, spine -0.2, wand_shoulder 1.8, off_shoulder 1.8 | [0, 0.05, 0] |
| active | 0.2 | contact | back_knee 0.1, spine -0.25, wand_shoulder 2.0, off_shoulder 2.0 | [0, 0.08, 0] |
| recovery | 0.0 | spent | back_knee 0.6, spine 0.3, wand_shoulder 0.6, off_shoulder 0.6 | [0, -0.1, 0] |
| recovery | 0.5 | sag | back_knee 0.8, spine 0.45 | [0, -0.15, 0] |
| recovery | 1.0 | rise | all 0 (rest) | [0, 0, 0] |

Secondary motion: the hum shakes its plates (a 2 mm tremble that grows); after the burst its body is visibly thinner where the shards left; the heart's light flares through the chest crack

**Mirror law (a known school rings back off its glass) (double)** (telegraph 0.35 s; hold 0.1-0.3 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.06 rad overshoot, settles in 0.12 s). the struck part rocks back with the hit (physics), the silver ring spreads from the point and the spell sits in the glass (the hold), then leaves along the mirror law; a small recoil as it lets go

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | ring | spine -0.05 | [0, 0, -0.03] |
| anticipation | 0.1 | ring-spread | spine -0.08, head -0.05 | [0, 0, -0.05] |
| anticipation | 0.3 | ring-hold | spine -0.06, head -0.03 | [0, 0, -0.04] |
| anticipation | 0.35 | let-go | spine 0.02 | [0, 0, -0.02] |
| active | 0.0 | release | spine 0.05 | [0, 0, -0.02] |
| active | 0.1 | recoil | spine -0.04 | [0, 0, -0.04] |
| recovery | 0.0 | settle | spine 0.0 | [0, 0, -0.02] |
| recovery | 0.2 | mirror | all 0 (rest) | [0, 0, 0] |

Secondary motion: the crack ring stays; chips fall at its feet; the struck facet keeps a faint after-glint 0.5 s

### Hit reactions: every spell visibly moves it (Guy, 20 Dec: "monsters do not look affected")

The pushes are calibrated against real spell momentum (section 11.1); within 0.1 s of any hit, from the 12 m camera, the struck part moves at least 0.05 m (or turns 0.14 rad), at least 6 pieces of its matter leave as real pieces, its matter flashes for one frame, a hurt sound plays by tier and the school's state starts where it hit.

- **Rock:** the struck part is knocked back 5-8 cm and springs back stiffly, a crack web (one ring) blooms at the exact point in the cracks colour, 6+ silvered chips fly and fall as pieces, the facet flashes
- **Stagger:** a stiff step back, two crack rings on the struck limb, a robe plate may chip off; it loses its mirror lag for 0.5 s
- **Knockdown:** thrown as a wizard is thrown: it lands with a clatter, plates chip off, cracks run along the limb that hits the floor; it rises mirrored over 2 s
- **Fly:** only great Bolts: it flies, and a wall at 6 m/s cracks the striking limb through
- **Known school:** a known school still shows: the glass rings (a bright silver flash spreading from the point), one crack ring and 2-4 chips, a rock of the struck part; then the spell leaves by the mirror law
- **Flash:** the struck cells brighten 30% toward white for one frame and a glint runs along the facet
- **Sound:** by tier: a glass tick and chime (rock), a crack and grinding (stagger), a clatter of plates (knockdown); never a human sound; CC0, L1 game-crisp
- **School state:** fire heats the glass (an orange-free dull red glow inside, x2 cracks if quenched), ice frosts the struck facet, water beads and runs, earth leaves a crack crater, air sand-blasts the silvering dull where it hits

## 4. Attacks

The mirror law is its first verb (A8): your habitual schools come back off its glass. The reflection is the second: three fresh releases copied back once each. The pane and the volley come with the first crack; the shatter burst comes with the last. The staff, the shove and the step keep the player off the centre line and punish him for crowding it.

### A1. Reflection (your last three spells, back at you)

- **Telegraph:** 0.72 s (trials; every tier and phase in section 6). it lifts its glass wand (its wand hand mirrors yours) and traces the first glyph it holds mirror-wise, a fast conducting replay of your own strokes, into a vertical mirror plane that stands in front of it at the read size (2.8 m tall, 15% of the screen at 12 m) in the school's colour, the colour flooding up its wand arm; glyphs 2 and 3 hang small (40%) on two of its orbiting shards and each grows to read size by the time the copy before it leaves, a full chain gap before its own release
- **Range / area:** 0 / 12 m; three of the player's releases it has not copied yet, cast back in his order and mirrored in space
- **Timing:** active 0.6 s, recovery 0.5 s, cooldown 5 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (copies from the spell executor (school, form, size, mix and charge kept)).
- **Push:** the copies' own push at x0.9 (example: a medium fire Bolt, 27.9 N s x1.15, dv 1.08: stagger).
- **Voxels:** as each copied spell
- **Effect:** a copy of each of three fresh releases at power x0.9 (same school, form, size, mix, charge), mirrored left for right (a curve bends the other way, a Beam sweeps the other way, a Rune lands on the mirrored side of the line it aimed); each release is copied once (consumed): with fewer than three fresh releases it does not reflect, it fights with its staff, shove, volley and its glass; a crumbled or misfired cast is copied as that same failure; a cancelled glyph is never copied; summons are copied as a fizzle
- **Counter / dodge:** sidestep, the Ward, the counter glyph on each copy (DESIGN's deflect), a Wall; better, cast short and varied so what it holds is weak; arcane on it wipes its pattern
- **Draw-then-aim:** it hears your releases, never your drawing; a held orb is copied only when it is fired

### A2. Mirror pane (it reads your habit)

- **Telegraph:** 0.6 s (trials; every tier and phase in section 6). it draws a square in the air with its wand; a pane of mirror glass grows from the floor in front of it, tinted the colour of the player's most-used school
- **Range / area:** 0 / 1.5 m; a 1.6 x 2.0 m pane 1 m in front of it, facing the player
- **Timing:** active 4 s, recovery 0.3 s, cooldown 9 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none (it never touches the body).
- **Voxels:** none; broken, the pane falls as solid glass pieces
- **Effect:** spells of the player's habit school that meet the pane come back along the mirror law at x0.7 (beams and light reflect exactly; bolts and bursts bounce); any other school cracks it and a second hit breaks it; it reads only the history of released casts, as a human foe would
- **Counter / dodge:** change school, go round it, break it with two hits of anything else
- **Draw-then-aim:** a held orb of the habit school is useless while the pane stands: change glyph

### A3. Staff strike

- **Telegraph:** 0.5 s (trials; every tier and phase in section 6). it lifts its glass wand over its shoulder, the player's own wand pose mirrored, and a glint runs up the shaft
- **Range / area:** 0 / 1.6 m; a downward arc in front of it
- **Timing:** active 0.15 s, recovery 0.6 s, cooldown 2.5 s.
- **Hit:** `HitEvent` kind `blunt`, 4 kg at 9 m/s, a glass edge: it slits cloth; can_sever false.
- **Push:** 36 N s -> dv 1.21 m/s: **stagger**.
- **Voxels:** a blunt crater about 0.04 m; the glass edge slits the robe along the arc
- **Effect:** a stagger; struck on the wand arm, a stroke in progress is cut
- **Counter / dodge:** step back past 1.6 m during the lift, the Ward, a Wall
- **Draw-then-aim:** it strikes the wand arm of a wizard who draws within its reach

### A4. Mirror shove

- **Telegraph:** 0.4 s (trials; every tier and phase in section 6). face to face on the centre line it copies the player's stance exactly, then plants its back foot and turns its palm out
- **Range / area:** 0 / 1.2 m; a palm to the chest
- **Timing:** active 0.12 s, recovery 0.5 s, cooldown 4 s.
- **Hit:** `HitEvent` kind `blunt`, 65 kg at 1 m/s; can_sever false.
- **Push:** 65 N s -> dv 2.19 m/s: **stagger**.
- **Voxels:** a shallow blunt mark; the robe creases (no tear)
- **Effect:** a stagger back over the line; it is how it keeps the player on his own side of the mirror
- **Counter / dodge:** do not stand on the line; step aside during the plant; the Ward halves it
- **Draw-then-aim:** none special

### A5. Mirror step

- **Telegraph:** 0.5 s (trials; every tier and phase in section 6). a silvered sheen runs along the floor ahead of it toward its mirrored place (polished glass, not frost) and it leans into the line
- **Range / area:** 0 / 4 m; a straight slide on its own side of the centre line
- **Timing:** active 0.45 s, recovery 0.4 s, cooldown 5 s.
- **Hit:** `HitEvent` kind `blunt`, 65 kg at 2 m/s; can_sever false.
- **Push:** 130 N s -> dv 4.38 m/s: **knockdown**.
- **Voxels:** a shoulder blow: a blunt crater about 0.05 m
- **Effect:** it re-takes its mirrored place; it slides on its own side of the centre line, so in the trials it never reaches the player: it hits props, summons and, in waves, a team-mate crossing its line
- **Counter / dodge:** keep off the silver sheen during the lean (team-mates in waves; in the trials it is movement, never an attack on the player)
- **Draw-then-aim:** none special

### A6. Shard volley (cracked mirror and shattering phases)

- **Telegraph:** 0.6 s (trials; every tier and phase in section 6). three shards crack off its own shoulders with a sharp ting, hover in a fan pointing at the player, edges glinting
- **Range / area:** 0 / 10 m; three shards in a 12 degree fan
- **Timing:** active 0.56 s, recovery 0.4 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `stab`, 0.25 kg at 18 m/s, solid glass: it lodges; can_sever false.
- **Push:** 4.5 N s -> dv 0.15 m/s: **rock**.
- **Voxels:** a stab of 1-3 voxels where each shard strikes; the shard lodges in the robe or the flesh and moves with the part (solid matter)
- **Effect:** small wounds and lodged glass; a shard in the wand forearm shakes the line 0.01 of screen height until it is pulled out (a hand swap shakes it loose)
- **Counter / dodge:** sidestep across the fan, a Wall, the Ward, an air spell (blows them off line)
- **Draw-then-aim:** none special

### A7. Shatter burst (shattering phase)

- **Telegraph:** 1 s (trials; every tier and phase in section 6). every crack in its body glows, it crouches, and a rising glass hum builds for a full second
- **Range / area:** 0 / 4 m; glass shards in every direction, 4 m
- **Timing:** active 0.2 s, recovery 1 s, cooldown 12 s.
- **Hit:** `HitEvent` kind `stab`, 0.1 kg at 20 m/s, radius 4 m, a ring of glass shards that lodge; can_sever false.
- **Push:** the blast below (no point push).
- **Push (wave):** blast 20 N s, r 4 m; dv at 1 m: 1.77 (stagger), 2 m: 1.18 (stagger), 3 m: 0.59 (rock).
- **Voxels:** stabs and lodged shards on every part that faces it; cloth slit
- **Effect:** a blast that staggers close wizards and peppers them with glass
- **Counter / dodge:** get past 4 m during the hum, a Wall, the Ward
- **Draw-then-aim:** the hum is long enough to finish a short glyph and fire it into the open crack at its heart

### A8. Mirror law (a known school rings back off its glass)

- **Telegraph:** 0.35 s (trials; every tier and phase in section 6). a spell of a known school (one of the three in its snapshot) meets its glass and is held there 0.35 s in a bright ringing silver flash that spreads from the point (a crack ring, chips, the body rocks), then leaves along the mirror law
- **Range / area:** 0 / 12 m; the player's own spell, back along the mirror law from the facet it struck: square on the chest it comes straight back; off a slanted robe plate or shoulder it skews away (it can hit pillars, props and other creatures)
- **Timing:** active 0.1 s, recovery 0.2 s, cooldown 0 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (the player's own spell at power x0.6).
- **Push:** the returned spell's own push at x0.6 (example: a medium fire Bolt, 18.6 N s x1.15, dv 0.72: rock).
- **Voxels:** as the returned spell; at its glass: one crack ring and 2-4 chips (it shows the hit)
- **Effect:** its first verb: a true mirror. The schools of your habit (your last three releases when the hit lands) do not hurt it; they come back. Angle matters: a shot that meets a slanted plate skews away instead of returning
- **Counter / dodge:** change school (an unknown school hits it); sidestep the return (it comes back on your own line); shoot at its slanted plates so the return skews away; the Ward
- **Draw-then-aim:** a held orb of a known school is a trap: change glyph or wait until three other releases push that school out of its habit
## 5. Mechanic and the 28 schools

**It disrupts habit.** The schools you just used ring back off its glass by the mirror law, and your fresh releases come back as mirrored copies. **The window and the known schools, exactly:** when a preview starts it snapshots the schools of your last three releases; those are known for that preview. The counter window runs from the preview's start until 2 s after its last copy leaves. A spell is judged against the snapshot, never against itself (a counter you release during the preview is not in the snapshot). Outside a preview, known means your last three releases when the hit lands. Each release is copied once. **How the player beats it:** vary your casts. Read the school it holds (the first glyph of the preview, the colour on its wand arm) and hit it with that school's counter within its window, using a school you have not cast in your last three spells. Arcane wipes its memory. Shadow and ice blind it. Sound and earth wear its glass down.

| school | what happens to it |
| --- | --- |
| fire | glass takes x0.4, but fire heats it: a hot Double (two fire hits in 4 s) struck by ice or water cracks x2; if it holds fire, water is its counter and cracks a plane |
| water | a splash (x0.8 blunt); on hot glass thermal shock x2; the counter of fire |
| earth | the best plain damage: blunt x1.5, a crack web and flying chips; stones glance off (no lodging in glass) and fall; the counter of air |
| air | pushes it as a wizard (65 kg); sand-blasts the silvering: its next reflection is power x0.7; the counter of earth |
| ice | frosts the mirror: no preview and no copy for 3 s; frozen glass then struck blunt cracks x2; the counter of water |
| lightning | glass does not conduct: x0.5; on cracked glass the silver backing carries it: x1.2 along the cracks |
| telekinesis | grips a limb and twists (cracks, then snaps: two stages); grips the whole Double (65 kg) and holds it 2 s or throws it; the counter of arcane |
| levitation | lifts it (65 kg): off the floor it cannot mirror-walk or step for 3 s |
| metal | the silver backing is drawn to a magnet: it slides 1 m toward the caster; metal shot is blunt x1.5 |
| psychic | it loses the player's image for 4 s: it walks his path unmirrored (into the places he has just left) and casts at where he was |
| shadow | a reflection needs light: in shadow it cannot preview or copy for 4 s and greys over |
| necromancy | nothing: it was never alive |
| life | nothing: it was never alive |
| blood | a blood spell it copies costs it 3% of its own cells (it bleeds glass to pay); blood cuts glass x0.6 |
| arcane | unbinds the reflection: its pattern is wiped (it forgets the last three casts) and it must wait for three new ones; the counter of space |
| time | rewinds its pattern by one (the newest copy is gone) or, on its tell, delays the reflection 1 s |
| gravity | heavier glass: no mirror step and walk x0.6 for 4 s; a strong well cracks its legs |
| space | a portal between them makes it lose its mirror line for 3 s (it mirrors across the portal instead); its copies use portals like any spell |
| alchemy | glass to stone: a statue for 6 s that cannot reflect or copy, and blunt only x1; glass to ice: it melts at the edges (fire x2) |
| size | shrunk: its copies at size x0.6; grown: x1.2 (a mirror grows its reflection) |
| illusion | an illusory cast fills a slot of its pattern with nothing: a dud copy |
| sound | glass resonance: x1.5 damage and a 0.5 s shiver (its tell is interrupted); a charged sound Nova cracks every limb a step |
| nature | vines bind its legs 3 s: no mirror-walk |
| light | it is a mirror: a known light spell rings back by the mirror law like any known school; an unknown light spell through a crack shines inside it (x1.5); on an uncracked face an unknown light spell reflects at x0.7 (light always obeys the mirror) |
| animation | nothing: it is already animate (the spell fizzles) |
| beasts | a summon is copied as a fizzle; summoned creatures attack it normally |
| chaos | a copied chaos spell is a new roll from the seeded generator |
| blades | cuts glass x0.8; a blade on a cracked limb severs it |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props crack glass x1.5 where they hit; a wizard thrown into it cracks the limb he hits; a falling column shatters it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | copied as a Bolt; an unknown-school counter Bolt in the window is the answer; a known-school Bolt rings back off its glass by the mirror law (A8) |
| burst | copied: the copy fires from it toward the player if he is in range; a point-blank earth Burst cracks glass x1.5 |
| beam | copied as a 1.0 s Beam that sweeps mirrored; a known-school Beam reflects off its facets by the mirror law at x0.6; an unknown Beam cracks along its path |
| wall | copied: it raises its own Wall between them (its cover); the player's Wall blocks its copies |
| nova | copied round itself; a Nova point-blank pushes it as a wizard |
| rune | copied as a Rune laid like a cast Rune: it flies to the spot (mirrored across the line from where the player laid his), lands visibly and arms in 0.5 s before it can trigger; it walks, so it triggers runes like a wizard |
| raise | copied at its own position (it raises cover); a Raise under it knocks it down (glass chips) |
| imbue | copied onto itself: its staff strikes carry that school until the next reflection |

## 6. AI

It is a mirror before it is a fighter: its place is always your reflection. That makes it predictable, and the fight is about what you cast, not where you stand. In waves it reflects the team's leader, which helps the team catch up.

| state | enter when | leave when |
| --- | --- | --- |
| intro | the room's trial starts | 4.5 s |
| mirror | intro done or any move recovered | a move is ready, or it has fallen 2 m behind its mirrored place |
| preview | reflection ready and three fresh (uncopied) releases | the tier and phase preview (section 6 matrix: 0.72 trials, 0.55 hard, 0.45 at the least in the shattering phase) |
| cast_chain | preview done | the last copy has left (0.3 s apart) |
| melee | a wizard within 1.6 m (staff) or 1.2 m on the line (shove) | after recovery |
| step | 2 m behind its mirrored place, step ready | arrived |
| pane | cracked mirror phase or later, the player has cast one school 3 times in his last six | after the tell (the pane stands 4 s on its own) |
| volley | cracked mirror phase or later, volley ready, a clear line | after recovery |
| shatter | shattering phase, a wizard within 4 m, burst ready | after recovery |
| plane_crack | an unknown counter lands in the window, or its head is severed | 1.2 s, into the next phase |
| dead | the last plane cracked, or the torso at 55% lost, or split in two | - |
| mirror_return | a known-school spell meets its glass | 0.35 s ring, then the spell leaves along the mirror law |

- **Target choice:** the wizard it reflects: in the trials the player; in waves the wizard with the most kills in the last 30 s (it is the leader's reflection), changing reflection only when another leads by two, with a 1.0 s head turn as the tell; it copies only its own wizard's casts
- **Spacing:** it stands at its wizard's mirror image across the room's centre line (lateral offset clamped to +-4.5 m, boss_ai.json double_lane_m), 0.15 s late; it never crosses the line: a wizard on the line meets it face to face and is shoved back
- **Cover and breakables:** on symmetric maps it hides behind the mirrored pillar when its wizard hides; it raises copies of the player's Walls and Raises as its own cover; its copies hit cover in the way (cover breaks)
- **In a group:** one Double per wizard; in waves two Doubles reflect two different wizards and keep out of each other's lines

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| planes | 3 | 2 | 3 | 3 |
| preview_telegraph_s | 0.72 | 0.9 | 0.72 | 0.55 |
| chain_gap_s | 0.3 | 0.45 | 0.3 | 0.3 |
| power_k | 0.9 | 0.7 | 0.9 | 1 |
| pane | True | False | True | True |
| volley | True | False | True | True |

**Tells by tier and phase** (s; `-` = the move is not used there; every cell >= 0.3 s, checked by the pure suite). easy has two planes: the second crack in the cracked-mirror phase ends it, and the shattering phase is never reached.

| trials | reflection | cracked mirror | shattering |
| --- | --- | --- | --- |
| reflection | 0.72 | 0.72 | 0.55 |
| mirror_pane | - | 0.6 | 0.6 |
| staff_strike | 0.5 | 0.5 | 0.5 |
| mirror_shove | 0.4 | 0.4 | 0.4 |
| mirror_step | 0.5 | 0.5 | 0.5 |
| shard_volley | - | 0.6 | 0.6 |
| shatter_burst | - | - | 1 |
| mirror_return | 0.35 | 0.35 | 0.35 |

| easy | reflection | cracked mirror |
| --- | --- | --- |
| reflection | 0.9 | 0.9 |
| mirror_pane | - | 0.75 |
| staff_strike | 0.6 | 0.6 |
| mirror_shove | 0.5 | 0.5 |
| mirror_step | 0.5 | 0.5 |
| shard_volley | - | 0.75 |
| mirror_return | 0.35 | 0.35 |

| normal | reflection | cracked mirror | shattering |
| --- | --- | --- | --- |
| reflection | 0.72 | 0.72 | 0.55 |
| mirror_pane | - | 0.6 | 0.6 |
| staff_strike | 0.5 | 0.5 | 0.5 |
| mirror_shove | 0.4 | 0.4 | 0.4 |
| mirror_step | 0.5 | 0.5 | 0.5 |
| shard_volley | - | 0.6 | 0.6 |
| shatter_burst | - | - | 1 |
| mirror_return | 0.35 | 0.35 | 0.35 |

| hard | reflection | cracked mirror | shattering |
| --- | --- | --- | --- |
| reflection | 0.55 | 0.55 | 0.45 |
| mirror_pane | - | 0.5 | 0.5 |
| staff_strike | 0.45 | 0.45 | 0.45 |
| mirror_shove | 0.4 | 0.4 | 0.4 |
| mirror_step | 0.5 | 0.5 | 0.5 |
| shard_volley | - | 0.5 | 0.5 |
| shatter_burst | - | - | 0.8 |
| mirror_return | 0.35 | 0.35 | 0.35 |

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three planes, three phases. Each crack shows its glass breaking a little further and teaches it a new trick: first it reads your habit, then it bursts.

- **Resolve:** its resolve is its mirror planes: 3 (easy 2). An unknown counter in the window cracks one; losing its head cracks one; plain damage cracks one at each 25% of the torso lost; nothing mends a plane
- **The puzzle:** read the school it holds (the first glyph, traced at read size in its mirror plane, the colour up its wand arm), and hit it with that school's counter in the window (from the preview's start to 2 s after its last copy), with a school that is not in its snapshot of your last three releases (a known school rings back by the mirror law). So: vary your spells, keep the counter you need out of your recent casts, or wipe its memory with arcane first
- **Enrage / end:** in the shattering phase every hit on it throws shards (1 m, stab, rock) and its preview shortens (0.55 s; hard 0.45); after 45 s in that phase it copies each fresh release alone, 0.6 s after it (still consumed, still with its own preview). End: the last plane cracked by an unknown counter, a hit on the exposed heart, the torso at 55% lost, or split in two
- **Intro (4.5 s):** a tall standing mirror in the hall; the player's reflection lags, stops, tilts its head, and steps out through the glass as if through a curtain of water; its robe tints to the player's; the empty frame stays (a breakable prop)
- **Defeat (3 s):** it freezes in the player's last pose, a crack runs from the heart to the fingertips, it collapses in large plates; the prism heart rolls out of the shards and the empty mirror frame cracks across (in the trials the heart flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| reflection | the start | reflection, staff_strike, mirror_shove, mirror_step, mirror_return | it mirrors and copies; three planes | - |
| cracked mirror | the first plane cracked | reflection, staff_strike, mirror_shove, mirror_step, mirror_pane, shard_volley, mirror_return | it starts to read habit: the mirror pane against the player's most-used school, and the shard volley | plane crack: a crack across the whole body, it drops to one knee 1.2 s; when it rises the orbiting shards turn to point at the player |
| shattering | the second plane cracked, one left (on easy, with two planes, the second crack is the end) | reflection, staff_strike, mirror_shove, mirror_step, mirror_pane, shard_volley, shatter_burst, mirror_return | its preview drops to 0.45 s, every hit it takes sprays shards 1 m (stab, rock), and the prism heart shows through a crack in the chest: a blunt or sound hit on the heart ends it too | a second crack web; the heart's light shows through the chest; it stops mirroring for 1 s and stands square to the player |

**Core it drops (a proposal for DESIGN "ליבות מהבוסים", whose table still lists Wrecksmith's mythic cores; the name enters i18n/creatures with the core system): Prism Heart** (school: arcane). The faceted crystal from its chest. **Trait:** change of style: a spell of a school that is not among your last three casts is cast at power +10%.

## 7. Where it appears

In waves it is a wave 10 boss that hunts the leader. In deathmatch a lesser Reflection does the same for 60 s.

- **Trials:** chapter 7 boss (arcane, blood, time): the hall of the old standing mirror after the echoes and the toads. Lesson (existing line, kept): counter the spells in the reflection, change your rhythm; it also shows what arcane does (wipes its copies).
- **Waves:** one of the wave 10 bosses: it reflects the wizard with the most kills and changes reflection when another leads (a catch-up for the team); with several players only its wizard's casts are copied, so team-mates can cast the counter freely (they are unknown to it)
- **Deathmatch:** a lesser Reflection as the 60 s creature on maps with a mirror or a still pool: one plane, no pane and no volley; it reflects the leading wizard and copies only his casts at him, and anyone else can crack it with any counter (they are unknown to it); after 60 s it shatters by itself
- **Summon:** not summonable (a boss).

## 8. Sound and VFX cues

Glass and the player's own sounds turned glassy. It looks like the player but never makes a human sound.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| hum | a faint rubbed-glass hum while it mirrors (CC0 wine-glass rub, stylized L1: short loops, almost dry) |
| steps | glass clinks for footsteps, in the player's step rhythm (CC0 glass taps) |
| preview | the player's own drawing sound reversed and glassy (our processing of the game's own stroke cue) |
| cast | each copy's school release with a short glassy slapback (90 ms): the player hears it is his spell coming back |
| mirror_return | a bright ringing glass chime while a known school is held in its glass (CC0 struck-glass, stylized L1), then the spell's own release |
| crack | a long crack like ice on a lake (CC0 ice and glass cracks) for a plane; short ticks for small cracks |
| pane | a bright ting and a rising hum as the pane grows |
| shards | a sharp ting as shards snap off, a whizz, a tinkle on impact |
| shatter | a big dry glass burst (CC0 glass smash, tail cut short) |
| voice | none: it is glass; it never makes a human sound, though it looks like the player |

| VFX cue | what it is |
| --- | --- |
| preview | the first glyph traced mirror-wise at read size (2.8 m) in a vertical mirror plane in front of it, in its school colour; glyphs 2 and 3 small on two shards, each growing to read size one chain gap before its release |
| tint | the held school's colour floods up the wand arm and drains after the copy |
| cracks | crack webs at each hit in the cracks colour; a plane crack crosses the whole body |
| heart | in the shattering phase the prism heart's refracted light shows through the chest crack |
| mirror_return | a bright silver ring spreading from the point where a known school meets its glass, a crack ring and flying chips; the held spell visibly sits in the glass 0.35 s |
| silver_sheen | a faint polished-glass sheen on the floor along the centre line (the mirror), brighter where it will step; never frost (ice reads its own way) |
| hit_read | every hit: one-frame flash, a crack ring at the point, silvered chips flying as pieces, the struck part knocked back |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_double_copy (gate)`:
  - after the player releases fire, ice and earth, it casts fire, ice and earth back in that order 0.3 s apart at power x0.9, keeping form, size, mix and charge, mirrored in space
  - each release is copied once; with fewer than three fresh releases it does not reflect
  - a crumbled cast is copied as a fizzle; a cancelled glyph and a summon are not copied
  - a copied Rune lands visibly and arms >= 0.3 s after it lands
- `test_double_puzzle (gate)`:
  - the known schools are the snapshot at the preview's start; the judged spell never counts against itself
  - holding fire, a water hit in the window (preview start to last copy + 2 s) cracks a plane only if water is not in the snapshot; a known water hit rings back by the mirror law (x0.6) and cracks nothing
  - arcane wipes its pattern
  - severing its head cracks a plane and grows the mirror plate
  - three planes end it (two on easy); a blunt hit on the exposed heart in the shattering phase ends it
- `test_double_mirror (gate)`:
  - its position is the player's reflection across the centre line (+-4.5 m) 0.15 s late; it never crosses the line
  - a wizard on the line is shoved (dv >= 1.0) within 1.2 m
- `test_double_telegraph (gate)`:
  - every cell of the tier x phase matrix is >= 0.3 s; every melee move >= 0.4 s
  - the first glyph is at read size (>= 2.78 m) when the preview starts; glyphs 2 and 3 are at read size >= 0.3 s before their own release
- `test_double_wear (gate)`:
  - with no counters, plain damage cracks a plane at each 25% of the torso lost and ends it at 55%
  - limbs crack, then snap (two stages); a severed wand arm moves its casts to the other hand
- `test_double_determinism (gate)`:
  - the same seed and the same casts give the same copies, ticks and positions
- `test_double_hits (gate)`:
  - a small fire Bolt: the struck part moves >= 5 cm or turns >= 8 degrees, >= 6 chips leave, a crack ring and a hurt cue, all within 0.1 s
  - a known school still rocks it and chips it before it rings back

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro: stepping out of the standing mirror
- the preview at 12 m: the first glyph traced mirror-wise in its mirror plane, glyphs 2 and 3 growing on the shards in colour and in greyscale
- the copy chain flying back at the player
- a counter cracking a plane and the kneel
- a known school ringing back off its glass by the mirror law (and the chips it still takes)
- the shard volley lodging in the robe
- the defeat: collapse in plates and the prism heart
- side by side with the player: the tint reads as his
- side by side with a right-handed player: its wand in its left hand

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:155-183, 225-231, 244-247, 341-352): glass tinted to the player's robe, it mirrors him across the lane up to +-4.5 m, records his last 3 casts and replays them 0.3 s apart; the counter of the copied school, twice, kills it; no body attack, no preview of what it holds beyond a HUD note. Changes: the wizard's body plan in glass with two-stage severing and the crack rule; the mirror-wise glyph preview (traced by its wand into a mirror plane) becomes the tell (no HUD text); known schools ring back by the mirror law (the 'change your style' rule); three planes and three phases; the pane, the volley, the shatter burst, the staff, the shove and the step are new; plain damage wears it for waves; it copies failures as failures.

## 11. Answers to the critique of 80f0414 (late group)

The adversarial review of this group, and Guy's complaint of 20 Dec that monsters do not look affected by the spells that hit them (the old glance said "it does not flinch": now every hit shows). Every number is in the data file; `tests/data/test_bestiary_late_bosses.gd` recomputes them.

### 11.1 Knockback calibrated against real spell momentum

`dv = soft_cap(take_k x push_mult x gain_hit x J x school_k / M)` (docs/bestiary/ch1to4_shared.md 1) on 65 kg of rigid glass (take_k 1.0), tiers as a wizard's. A known school that rings back still pushes it with 30% of its momentum (take_k 0.3) and still chips and cracks it.

**Any unknown school** (take_k 1.0):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 0.45 rock | 1.36 stagger | 1.57 stagger | 0.78 rock | 0.71 rock |
| medium | 1.10 stagger | 3.34 knockdown | 3.88 knockdown | 1.91 stagger | 1.76 stagger |
| great | 4.88 knockdown | 7.00 fly | 7.00 fly | 6.55 fly | 6.31 fly |

**A known school ringing back** (take_k 0.3):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 0.13 rock | 0.41 rock | 0.47 rock | 0.23 rock | 0.21 rock |
| medium | 0.33 rock | 1.00 stagger | 1.16 stagger | 0.57 rock | 0.53 rock |
| great | 1.46 stagger | 4.46 knockdown | 5.17 fly | 2.55 knockdown | 2.35 stagger |

### 11.2 Its own verb: habit and the mirror law (finding 5)

The Wandering Echo (chapter 7, met just before it) re-draws one glyph and returns it at 80%. The Double no longer reads as a big echo:

- **The mirror law (A8) is its first verb.** It is a true mirror: a spell of a known school is held 0.35 s in a ringing silver flash and leaves along the mirror law: square on the chest it comes straight back at the caster, off a slanted robe plate or shoulder it skews away. Angle is a tool: shoot its slanted plates and the return misses you.
- **The copy is the second verb**, slower (5 s cooldown), consumed (each release copied once; three fresh releases needed) and mirrored in space (curves bend the other way, Beams sweep the other way).
- **The mirror pane** reads your most-used school of the last six and turns it back the same way.
- The four rooms that close the trials no longer ask the same thing: the Echo is "read and deflect one glyph", the Double "break your habit and use the angle", the Lecturer "copy before he finishes", the Rector "all of it in a duel".

### 11.3 Reading its preview (findings 3, 4, 8, 16)

- The first glyph (the one the puzzle depends on) is traced by its wand arm into a mirror plane in front of it at the read size: 2.78 m tall (15% of 900 px at 48.6 px/m), lower edge at its knees. Glyphs 2 and 3 hang small (40%) on two orbiting shards; each grows to read size by the time the copy before it leaves, a full chain gap (0.3 s) before its own release.
- The tell has a gesture: a conducting replay with its wand arm, mirror-wise, the wand in the mirrored hand (the left for a right-handed player).
- The known schools are a snapshot taken when the preview starts, and the judged spell never counts against itself; the window is stated in section 5 and in `puzzle_rules.window`.
- A copied Rune is laid like a cast Rune: it flies to its spot, lands visibly and arms in 0.5 s.

### 11.4 Findings answered

| finding | answer |
| --- | --- |
| 3 the counter cancels itself | snapshot at the preview's start; the judged spell is never in it; the window stated in section 5; each release copied once (no free copies when the player stops casting) |
| 4 chest preview too big for its body | the first glyph at 2.78 m in a mirror plane in front of it; glyphs 2 and 3 small on shards, at read size one chain gap before release |
| 5 a big echo; four glyph-read fights | the mirror law is its first verb; the copy is second, consumed and mirrored in space; 11.2 |
| 7 one generic animation row | per-move pose tracks: the conducting replay, the staff's wind-up, hold, contact, overshoot and settle, the shove's recoil, the step's skid and rebound; section 3 |
| 8 the wand on the wrong hand; glyphs just appear | the wand on the mirrored hand; it traces the glyph with its wand arm |
| 9 timing | the shard volley's active time is its flight (10 m at 18 m/s: 0.56 s) |
| 10 hard preview vs shattering | the section 6 matrix: shattering 0.55 (trials, normal), 0.45 (hard); easy never reaches it |
| 12 colour shared with the Lecturer | its cracks keep `#d8f0ff`; the Lecturer's chalk moved to a warm `#f4d6d0`; no accent hex is shared |
| 16 the copied Rune as an instant trap | laid like a cast Rune, visible, 0.5 s to arm |
| 18 frost line, the step, the head | a silvered sheen instead of frost; the step is stated as movement in the trials (it hits only its own side); losing its head cracks a plane and grows a mirror plate over the neck |
| Guy, 20 Dec: monsters do not react | 11.1 and section 3: every hit moves it, cracks it, chips it and sounds; a known school still rocks and chips it before it rings back |

## Conventions (shared by every creature in this group)

- **Bosses (this group: Mother of Moths, Mirror Double, Forgotten Lecturer):** phases run on *resolve*, not hit points.
  A puzzle answer takes a big step of resolve; plain damage wears it down by the wear rule, so a waves team can win
  without the puzzle (slower), and the trial lesson stays the fast way. Every phase change is its own readable
  animation (never an instant swap), and the core is a real piece of the body that falls out of it (in the trials it
  flies to the book).

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/mirror_double.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
