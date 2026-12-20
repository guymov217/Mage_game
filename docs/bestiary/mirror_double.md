# Mirror Double (`mirror_double`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "כפיל המראה: העיצוב המפורט"). Data: `data/creatures/bestiary/mirror_double.json` (every number). Trial chapter 7. Disrupts: **habit: your own pattern of spells comes back at you, and repeated schools stop working on it**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The academy's oldest standing mirror has watched students practise for centuries. One night a reflection did not step back when its student did. The Mirror Double is your reflection set free: your wizard in silvered glass. It walks your path mirrored across the room and draws your glyphs mirror-wise on its chest. Then it casts your last three spells back at you. Repeat yourself and it learns you: the schools you just used slide off its glass. To break it you must change your style. Cast the counter of what it holds, using a school it has not seen from you.

## 1. Concept, silhouette, matter, readability, colour

It is the player's own wizard (the FineBody plan, robe, hat and wand) cut in silvered glass and tinted toward his robe colour, so it reads as his. Its only colour is magic: the school it holds floods up its wand arm, and its three glyphs show mirror-wise on its chest at the read size. Its cracks glow as its planes break.

- **Silhouette:** the player's own wizard, robe, sleeves, hat and wand, in silvered glass: flat mirror facets catch the room's light, the robe's folds are plates of glass, and three small shards orbit its shoulders; the glass carries a tint of the player's robe colour so his reflection reads as his
- **Original:** not a doppelganger spirit or an evil twin from a story: it is a reflection that the academy's old standing mirror let go of; it is glass all through and does only what a mirror does: it reverses (it walks your path mirrored and draws your glyphs mirror-wise) and it returns (your spells)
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

The wizard's own body plan, in glass: every limb can crack and then snap, in DESIGN's two stages; the torso can be split in two; the prism heart sits inside. It weighs about what a wizard weighs, so the same knockback model pushes it as it pushes the player.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| torso (root: chest, belly, hips, the prism heart) | 26 | silvered glass, prism heart | root | cannot come off; a great cut or blast through it splits it in two (the body-in-two rule, in glass): dead |
| head (hat, brim, mask) | 6 | silvered glass | cone (neck) on `torso`, axis y, limit 0.8 rad, kp 180 / kd 12 | cracks, then snaps off (two stages); headless it keeps fighting and its glyph preview moves to its chest |
| upper_arm_l | 3 | silvered glass | cone (shoulder) on `torso`, axis z, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the shoulder (two stages) |
| upper_arm_r | 3 | silvered glass | cone (shoulder) on `torso`, axis z, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the shoulder (two stages) |
| forearm_l (hand) | 2.5 | silvered glass | hinge (elbow) on `upper_arm_l`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the elbow |
| forearm_r (hand, glass wand) | 2.5 | silvered glass | hinge (elbow) on `upper_arm_r`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps; without its wand arm it casts from the other hand (it mirrors you: your wand hand is its other hand) at preview +0.2 s |
| thigh_l | 5 | silvered glass | cone (hip) on `torso`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the hip; one-legged it hops (speed x0.4) and cannot mirror-step |
| thigh_r | 5 | silvered glass | cone (hip) on `torso`, axis x, limit 1.3 rad, kp 180 / kd 12 | as the left |
| shin_l (foot) | 3 | silvered glass | hinge (knee) on `thigh_l`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the knee |
| shin_r (foot) | 3 | silvered glass | hinge (knee) on `thigh_r`, axis x, limit 1.3 rad, kp 180 / kd 12 | cracks, then snaps at the knee |
| robe plates (4) | 6 | thin silvered glass plates | hinge (hip) on `torso`, axis x, limit 0.6 rad, kp 30 / kd 3 | a plate shatters off in one blunt hit (the glass robe's clothes rule: no wound under it) |

- **Total mass:** 65 kg. **Wear rule:** glass by the crack rule: every hit leaves a crack web at the point of impact, and cracks that meet join; it takes x1.5 from blunt matter and sound, x0.8 from cuts, x0.4 from fire (but hot glass struck by ice or water cracks x2), x0.2 from a school it has copied (a glance). A plane cracks at each 25% of the torso's cells lost, so the waves can win without the puzzle; the torso at 55% lost shatters it
- **Poise (pushes on it):** as heavy as a wizard (65 kg against 59.3) and pushed by the same model: dv = 2 J / 65; a medium bolt (31 N s) rocks it 0.95 m/s, a great charged earth bolt throws it off its feet. Glass does not stagger softly: a stagger-tier hit cracks the struck limb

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
| mirror_step | 9 | 0.45 | a slide on frosted floor to re-take its mirrored place when it has fallen behind by more than 2 m (A5) |
| limp | 0.8 | 1 | with a leg gone it hops on the other, mirrored still |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 1.2 / 2.4 | 0.3 | mirrored from the player's own idle + procedural glints | it does what the player does, mirror-wise and 0.15 s late; when the player is still for 2 s it drifts out of sync: tilts its head, flexes the wand hand, looks at its own glass palm; the three shards orbit its shoulders |
| locomotion | 0 / 0.45 / 0.9 | 0.2 | keyed walk + IK feet (mirrored) | the wizard's walk and run cycles reversed left for right, glass plates of the robe swinging |
| turn | 0 / 0.3 | 0.15 | keyed + IK | it turns as the player turns, mirrored: always facing him across the line |
| alert | 0 / 0.5 | 0.1 | keyed | the moment it stops mirroring: it freezes, tilts its head, then raises its wand a beat before the player does |
| attack_anticipation | 0 / 0.36 / 0.72 | 0.05 | keyed + the glyphs' own strokes | reflection: the three glyphs it copied appear on its chest face one above another, drawn mirror-wise at read size, the first in its school colour flooding up the wand arm; staff: the glass wand raised over the shoulder with a glint running along it (0.5 s); shove: it plants its back foot and turns its palm out (0.4 s); volley: three shards crack off its shoulders and fan out (0.6 s); burst: every crack glows and it crouches, humming (1.0 s) |
| attack_active | 0 / 0.3 / 0.6 | 0 | keyed + the spell executor | the copies leave its wand 0.3 s apart in the player's order; the staff swing; the palm shove; the shards fly |
| attack_recovery | 0 / 0.5 | 0.1 | keyed | the preview glyphs fade from its chest; the tint drains to silver; it falls back into mirroring |
| plane_crack | 0 / 0.15 / 1.2 | 0 | physics + keyed | the puzzle's beat: a counter lands, it jerks back, a bright crack runs from the hit across the whole body with a sound like ice on a lake, it drops to one knee for 1.2 s, its copies wiped |
| glance | 0 / 0.2 | 0 | keyed | a known school slides off: a flat silver flash and the spell skids away; it does not flinch |
| pane | 0 / 0.3 / 0.6 | 0.05 | keyed | it draws a square in the air with its wand and a pane of mirror glass grows from the floor in front of it |
| hurt_flinch | 0 / 0.08 / 0.35 | 0 | physics (slack) + keyed recovery | by direction and strength, as a wizard: the struck part is knocked back by the impulse and a crack web blooms at the point; small hits rock it, medium ones turn it at the shoulder; it rights stiffly, glass grinding |
| stagger | 0 / 0.5 / 0.9 | 0 | physics + IK step | a stagger-tier push: a stiff step back, the struck limb cracking, and it loses its mirror lag (it is 0.5 s behind until it catches up) |
| knockdown_getup | 0 / 0.6 / 1.4 / 2 | 0 | physics (the angular lock released) + righting | a knockdown-tier hit throws it as a wizard would be thrown; it lands with a clatter, plates chip off, and it rises the way the player rises, mirrored (righting torque, 2.0 s) |
| death | 0 / 0.4 / 1.5 | 0 | physics + keyed by cause | by cause: the last plane cracked: it freezes in the player's pose and collapses in plates; shattered by damage: it bursts; frozen: frosted pieces; burned then quenched: a white crack web and it slides apart; cut in two: two reflecting halves |

## 4. Attacks

The reflection is the mechanic; the pane and the volley come with the first crack; the shatter burst comes with the last. The staff, the shove and the step keep the player off the centre line and punish him for crowding it.

### A1. Reflection (your last three spells, back at you)

- **Telegraph:** 0.72 s. the three glyphs it holds appear on its chest face one above another, drawn mirror-wise at the 15% read size and in their school colours; the first one's colour floods up its wand arm; then they leave in order
- **Range / area:** 0 / 12 m; the player's last three released spells (its pattern), cast in his order at him
- **Timing:** active 0.6 s, recovery 0.5 s, cooldown 3.2 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as each copied spell
- **Effect:** a copy of each of the player's last three spells at power x0.9 (same school, form, size, mix, charge); a crumbled or misfired cast is copied as that same failure (it fizzles: the mirror copies mistakes too); a cancelled glyph is never copied; summons are copied as a fizzle
- **Counter / dodge:** sidestep, the Ward, the counter glyph on each copy (DESIGN's deflect), a Wall; better, cast short and varied so what it holds is weak; arcane on it wipes its pattern
- **Draw-then-aim:** it hears your releases, never your drawing; a held orb is copied only when it is fired

### A2. Mirror pane (it reads your habit)

- **Telegraph:** 0.6 s. it draws a square in the air with its wand; a pane of mirror glass grows from the floor in front of it, tinted the colour of the player's most-used school
- **Range / area:** 0 / 1.5 m; a 1.6 x 2.0 m pane 1 m in front of it, facing the player
- **Timing:** active 4 s, recovery 0.3 s, cooldown 9 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none; broken, the pane falls as solid glass pieces
- **Effect:** spells of the player's habit school that meet the pane come back along the mirror law at x0.7 (beams and light reflect exactly; bolts and bursts bounce); any other school cracks it and a second hit breaks it; it reads only the history of released casts, as a human foe would
- **Counter / dodge:** change school, go round it, break it with two hits of anything else
- **Draw-then-aim:** a held orb of the habit school is useless while the pane stands: change glyph

### A3. Staff strike

- **Telegraph:** 0.5 s. it lifts its glass wand over its shoulder, the player's own wand pose mirrored, and a glint runs up the shaft
- **Range / area:** 0 / 1.6 m; a downward arc in front of it
- **Timing:** active 0.15 s, recovery 0.6 s, cooldown 2.5 s.
- **Hit:** `HitEvent` kind `blunt`, 4 kg at 9 m/s, a glass edge: it slits cloth; can_sever false.
- **Push:** 36 N s -> dv 1.21 m/s: **stagger**.
- **Voxels:** a blunt crater about 0.04 m; the glass edge slits the robe along the arc
- **Effect:** a stagger; struck on the wand arm, a stroke in progress is cut
- **Counter / dodge:** step back past 1.6 m during the lift, the Ward, a Wall
- **Draw-then-aim:** it strikes the wand arm of a wizard who draws within its reach

### A4. Mirror shove

- **Telegraph:** 0.4 s. face to face on the centre line it copies the player's stance exactly, then plants its back foot and turns its palm out
- **Range / area:** 0 / 1.2 m; a palm to the chest
- **Timing:** active 0.12 s, recovery 0.5 s, cooldown 4 s.
- **Hit:** `HitEvent` kind `blunt`, 65 kg at 1 m/s; can_sever false.
- **Push:** 65 N s -> dv 2.19 m/s: **stagger**.
- **Voxels:** a shallow blunt mark; the robe creases (no tear)
- **Effect:** a stagger back over the line; it is how it keeps the player on his own side of the mirror
- **Counter / dodge:** do not stand on the line; step aside during the plant; the Ward halves it
- **Draw-then-aim:** none special

### A5. Mirror step

- **Telegraph:** 0.5 s. frost runs along the floor ahead of it toward its mirrored place and it leans into the line
- **Range / area:** 0 / 4 m; a straight slide on its own side of the centre line
- **Timing:** active 0.45 s, recovery 0.4 s, cooldown 5 s.
- **Hit:** `HitEvent` kind `blunt`, 65 kg at 2 m/s; can_sever false.
- **Push:** 130 N s -> dv 4.38 m/s: **knockdown**.
- **Voxels:** a shoulder blow: a blunt crater about 0.05 m
- **Effect:** it re-takes its mirrored place; a wizard standing in the frost line is knocked down
- **Counter / dodge:** keep off the frost line during the lean
- **Draw-then-aim:** none special

### A6. Shard volley (cracked mirror and shattering phases)

- **Telegraph:** 0.6 s. three shards crack off its own shoulders with a sharp ting, hover in a fan pointing at the player, edges glinting
- **Range / area:** 0 / 10 m; three shards in a 12 degree fan
- **Timing:** active 0.3 s, recovery 0.4 s, cooldown 6 s.
- **Hit:** `HitEvent` kind `stab`, 0.25 kg at 18 m/s, solid glass: it lodges; can_sever false.
- **Push:** 4.5 N s -> dv 0.15 m/s: **rock**.
- **Voxels:** a stab of 1-3 voxels where each shard strikes; the shard lodges in the robe or the flesh and moves with the part (solid matter)
- **Effect:** small wounds and lodged glass; a shard in the wand forearm shakes the line 0.01 of screen height until it is pulled out (a hand swap shakes it loose)
- **Counter / dodge:** sidestep across the fan, a Wall, the Ward, an air spell (blows them off line)
- **Draw-then-aim:** none special

### A7. Shatter burst (shattering phase)

- **Telegraph:** 1 s. every crack in its body glows, it crouches, and a rising glass hum builds for a full second
- **Range / area:** 0 / 4 m; glass shards in every direction, 4 m
- **Timing:** active 0.2 s, recovery 1 s, cooldown 12 s.
- **Hit:** `HitEvent` kind `stab`, 0.1 kg at 20 m/s, radius 4 m, a ring of glass shards that lodge; can_sever false.
- **Push:** none.
- **Push (wave):** blast 20 N s, r 4 m; dv at 1 m: 1.77 (stagger), 2 m: 1.18 (stagger), 3 m: 0.59 (rock).
- **Voxels:** stabs and lodged shards on every part that faces it; cloth slit
- **Effect:** a blast that staggers close wizards and peppers them with glass
- **Counter / dodge:** get past 4 m during the hum, a Wall, the Ward
- **Draw-then-aim:** the hum is long enough to finish a short glyph and fire it into the open crack at its heart

## 5. Mechanic and the 28 schools

**It disrupts habit.** Your spells come back at you, and the schools you just used stop working on it. **How the player beats it:** vary your casts. Read the school it holds (the first glyph of the preview, the colour on its wand arm) and hit it with that school's counter within its window, using a school you have not cast in your last three spells. Arcane wipes its memory. Shadow and ice blind it. Sound and earth wear its glass down.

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
| light | it is a mirror: light spells reflect straight back at x0.7 off an uncracked face, but through a crack they shine inside it (x1.5) |
| animation | nothing: it is already animate (the spell fizzles) |
| beasts | a summon is copied as a fizzle; summoned creatures attack it normally |
| chaos | a copied chaos spell is a new roll from the seeded generator |
| blades | cuts glass x0.8; a blade on a cracked limb severs it |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props crack glass x1.5 where they hit; a wizard thrown into it cracks the limb he hits; a falling column shatters it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | copied as a Bolt; the counter Bolt in the window is the answer (if its school is unknown); known-school Bolts glance |
| burst | copied: the copy fires from it toward the player if he is in range; a point-blank earth Burst cracks glass x1.5 |
| beam | copied as a 1.0 s Beam; a known-school Beam reflects back along itself at x0.7; an unknown Beam cracks along its path |
| wall | copied: it raises its own Wall between them (its cover); the player's Wall blocks its copies |
| nova | copied round itself; a Nova point-blank pushes it as a wizard |
| rune | copied as a Rune under the player's feet at the fire moment; it walks, so it triggers runes like a wizard |
| raise | copied at its own position (it raises cover); a Raise under it knocks it down (glass chips) |
| imbue | copied onto itself: its staff strikes carry that school until the next reflection |

## 6. AI

It is a mirror before it is a fighter: its place is always your reflection. That makes it predictable, and the fight is about what you cast, not where you stand. In waves it reflects the team's leader, which helps the team catch up.

| state | enter when | leave when |
| --- | --- | --- |
| intro | the room's trial starts | 4.5 s |
| mirror | intro done or any move recovered | a move is ready, or it has fallen 2 m behind its mirrored place |
| preview | reflection ready and its pattern holds a spell | 0.72 s (0.45 s in the shattering phase) |
| cast_chain | preview done | the last copy has left (0.3 s apart) |
| melee | a wizard within 1.6 m (staff) or 1.2 m on the line (shove) | after recovery |
| step | 2 m behind its mirrored place, step ready | arrived |
| pane | cracked mirror phase or later, the player has cast one school 3 times in his last six | after the tell (the pane stands 4 s on its own) |
| volley | cracked mirror phase or later, volley ready, a clear line | after recovery |
| shatter | shattering phase, a wizard within 4 m, burst ready | after recovery |
| plane_crack | an unknown counter lands in the window | 1.2 s, into the next phase |
| dead | the last plane cracked, or the torso at 55% lost, or split in two | - |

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

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three planes, three phases. Each crack shows its glass breaking a little further and teaches it a new trick: first it reads your habit, then it bursts.

- **Resolve:** its resolve is its mirror planes: 3 (easy 2). An unknown counter in the window cracks one; plain damage cracks one at each 25% of the torso lost; nothing mends a plane
- **The puzzle:** read the school it holds (the first glyph of its preview, the colour up its wand arm), and hit it with that school's counter in the window, but only with a school that is not one of your last three casts (a known school glances). So: vary your spells, keep the counter you need out of your recent casts, or wipe its memory with arcane first
- **Enrage / end:** in the shattering phase every hit on it throws shards (1 m, stab, rock) and its preview is 0.45 s; after 45 s in that phase it copies each cast alone, 0.6 s after it (no more waiting for three). End: the last plane cracked by an unknown counter, a hit on the exposed heart, the torso at 55% lost, or split in two
- **Intro (4.5 s):** a tall standing mirror in the hall; the player's reflection lags, stops, tilts its head, and steps out through the glass as if through a curtain of water; its robe tints to the player's; the empty frame stays (a breakable prop)
- **Defeat (3 s):** it freezes in the player's last pose, a crack runs from the heart to the fingertips, it collapses in large plates; the prism heart rolls out of the shards and the empty mirror frame cracks across (in the trials the heart flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| reflection | the start | reflection, staff_strike, mirror_shove, mirror_step | it mirrors and copies; three planes | - |
| cracked mirror | the first plane cracked | reflection, staff_strike, mirror_shove, mirror_step, mirror_pane, shard_volley | it starts to read habit: the mirror pane against the player's most-used school, and the shard volley | plane crack: a crack across the whole body, it drops to one knee 1.2 s; when it rises the orbiting shards turn to point at the player |
| shattering | the second plane cracked, one left (on easy, with two planes, the second crack is the end) | reflection, staff_strike, mirror_shove, mirror_step, mirror_pane, shard_volley, shatter_burst | its preview drops to 0.45 s, every hit it takes sprays shards 1 m (stab, rock), and the prism heart shows through a crack in the chest: a blunt or sound hit on the heart ends it too | a second crack web; the heart's light shows through the chest; it stops mirroring for 1 s and stands square to the player |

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
| glance | a flat silver ping as a known school slides off |
| crack | a long crack like ice on a lake (CC0 ice and glass cracks) for a plane; short ticks for small cracks |
| pane | a bright ting and a rising hum as the pane grows |
| shards | a sharp ting as shards snap off, a whizz, a tinkle on impact |
| shatter | a big dry glass burst (CC0 glass smash, tail cut short) |
| voice | none: it is glass; it never makes a human sound, though it looks like the player |

| VFX cue | what it is |
| --- | --- |
| preview | three mirror-wise glyphs on its chest face at the 15% read size in their school colours, the first one brightest |
| tint | the held school's colour floods up the wand arm and drains after the copy |
| cracks | crack webs at each hit in the cracks colour; a plane crack crosses the whole body |
| glance | a flat silver flash where a known school slides off |
| frost_line | a faint frost line on the floor at the centre line (the mirror), brighter where it will step |
| heart | in the shattering phase the prism heart's refracted light shows through the chest crack |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_double_copy (gate)`:
  - after the player releases fire, ice and earth, it casts fire, ice and earth back in that order 0.3 s apart at power x0.9, keeping form, size, mix and charge
  - a crumbled cast is copied as a fizzle; a cancelled glyph and a summon are not copied
- `test_double_puzzle (gate)`:
  - holding fire, a water hit cracks a plane only if water is not among the player's last three casts; otherwise it glances (x0.2) and nothing cracks
  - arcane wipes its pattern
  - three planes end it (two on easy); a blunt hit on the exposed heart in the shattering phase ends it
- `test_double_mirror (gate)`:
  - its position is the player's reflection across the centre line (+-4.5 m) 0.15 s late; it never crosses the line
  - a wizard on the line is shoved (dv >= 1.0) within 1.2 m
- `test_double_telegraph (gate)`:
  - the preview shows >= 0.3 s before the first copy on every tier and phase (0.45 s at worst)
  - every melee move has a tell >= 0.4 s
- `test_double_wear (gate)`:
  - with no counters, plain damage cracks a plane at each 25% of the torso lost and ends it at 55%
  - limbs crack, then snap (two stages); a severed wand arm moves its casts to the other hand
- `test_double_determinism (gate)`:
  - the same seed and the same casts give the same copies, ticks and positions

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro: stepping out of the standing mirror
- the preview at 12 m: three mirror-wise glyphs on its chest in colour and in greyscale
- the copy chain flying back at the player
- a counter cracking a plane and the kneel
- a known school glancing off
- the shard volley lodging in the robe
- the defeat: collapse in plates and the prism heart
- side by side with the player: the tint reads as his

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:155-183, 225-231, 244-247, 341-352): glass tinted to the player's robe, it mirrors him across the lane up to +-4.5 m, records his last 3 casts and replays them 0.3 s apart; the counter of the copied school, twice, kills it; no body attack, no preview of what it holds beyond a HUD note. Changes: the wizard's body plan in glass with two-stage severing and the crack rule; the mirror-wise glyph preview on its chest becomes the tell (no HUD text); known schools glance (the 'change your style' rule); three planes and three phases; the pane, the volley, the shatter burst, the staff, the shove and the step are new; plain damage wears it for waves; it copies failures as failures.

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
