# Amusing injuries and funny crashes: the list

Guy, 2 Jan 2027, on the film of six spells: "Rubber was not bad. I would be glad to see these spells cause FUNNY CRASHES and AMUSING INJURIES", and right
after it: "AND PHYSICAL HITS, OF COURSE."

Drawing of the eight best, on the game's own man in the game's own halls: `tests/draw_injuries.gd` (`-- --probe draw_injuries`), laid out by
`tools/injury_sheet.py`. **Nothing here is built.** What was measured and what is only judged stands in section 8.

**In one sentence:** he gets up with dignity and has not noticed what he is wearing.

## 1. Laws

1. **The contact writes it.** An injury starts from one line of `CrashWounds.log` (or the same four facts from a landing): WHICH part met it, WHERE on that part, WHICH WAY and HOW
   FAST, and WHAT it was. No contact, no injury. Another throw gives another injury. No spell may name an injury; it may only bring the man to a thing.
2. **On top of the wound, never instead of it.** Voxels go at the point of impact as they do today, the cloth tears as `wounds_and_tears.md` says (its section 14 wins). This chapter
   adds what he KEEPS. It takes no voxel, opens no cloth and sends no `BlowMark` of its own; where it colours cloth it asks the cloth team's surface.
3. **Silly, never cruel.** No more blood, no bare skin where clothes were (linen, always), no lasting lameness made fun of. A broken leg is a broken leg (Guy's rule of the portal
   fall) and is not on this list.
4. **His face stays his face.** Eyes, nose and beard are seen in every one, except the hat over the eyes, which lasts 1.6 s.
5. **It costs next to nothing.** Who wins does not change. The numbers are in each row; where there is a cost it is the same for both men.
6. **Nobody is out of control one step longer** than the crash itself has him (`party.smash lie_s`, 3.4 s in all). Every gesture ends at the first step, line, Ward or blow of his.
7. **At most three things on one man**, one on a limb, twelve in a hall. A new one takes the place of the old one on that limb, and the old one falls and lies there.
8. **The impressive spell stays impressive.** There the injury is one of the quiet ones (white with plaster, a smoking sleeve), not a table round his hips.
9. Social rooms only (`party.fun injuries`, its own switch), as all physical gags. Ranked, exams and the campaign: off.
10. **The order of a joke** (out/injuries/seen.md, from the five best moments of five films): one sees it coming half a second early; he stays serious; the blow has weight; a
    pause; ONE small thing comes last.

## 2. What physics chooses

Read from the contact, top to bottom; the first line that fits. `n` is the thing's face in the frame of the part he met it with (`log.n`), `v` the speed (`log.speed`).

| The part that met it | How | What it was | What he keeps |
| --- | --- | --- | --- |
| head | `n` within 35 degrees of the head's own axis (crown first), v from 3.5 m/s, hat on | anything | **3** the hat rammed down |
| head | the same | something hollow (gourd, pumpkin, bucket, kettle) | **5** it is round his head |
| head | from the side, front or back, v from 3.0 | stone, metal, wood | **7** the bump, at that very spot of the skull |
| trunk and both thighs within 0.15 s | feet or seat first, his way within 40 degrees of the slab's own normal | a slab that broke (table, stall, bench, lid) | **2** he wears it |
| forearm or upper arm | a piece whose long side (from 0.5 m) lies within 30 degrees of the arm | wood, pole, broom, bone | **1** it goes through the sleeve |
| head, then both shoulders | head first, and the piece has a hole or a middle no thicker than 4 cm | stool, sign, sled, board | **2b** he wears it round his neck |
| hand or foot | from 2.5 m/s, a piece with a mouth (`MOUTHS`: pot, bucket, can, mug) whose mouth faces the limb | clay, wood, tin | **4** it is on his hand, on his boot |
| hand or forearm | under something heavy (from 120 N s) that lies or falls on it | bell, boiler, block, lid | **8** the hand swells |
| back of the trunk | flat, `n` within 30 degrees of his back | a board, a sign, a door | **9** he carries it on his back |
| front or back, two parts and more at once | v from 5 | wall, pillar, plaster | **6** he is white on that side, and he is IN the wall |
| seat (lower third of the trunk, thighs from behind) | sitting | embers, brazier, lamp oil | **10** his seat is on fire |
| seat or thigh from behind | from 2.2 | wood, cactus, hedge | **12** splinters, needles |
| anything | every crash | whatever small lay there (flower, page, fish fin, cherry, saucer) | **11** one small thing, in the collar, the beard, the hat band |

Two rows can come from one crash (a table round the hips AND a cherry in the beard). Never three.

## 3. The list

Laugh: 1 to 5, the designer's own judgement from the drawing, tried on nobody. Work: S (a day's piece or less for one of us), M, L.

### 1. The pole through the sleeves (the scarecrow) — laugh 4, work S
- **From 10 m:** a cross. A man with both arms out, who turns as a whole. **Near:** the stall's own post goes in at one cuff and comes out at the other; a rag of the awning and the
  lantern still hang from its ends.
- **Cause:** he flies arms spread (`AirBody` has them so) into stall, rail, bookcase or trellis, and a piece from 0.5 m lies along his forearm at the contact. Under 1.2 m it is only through ONE sleeve: a
  board sticking out at the elbow. Both sleeves only when the piece is long enough to reach the other arm: that is rare, and so remembered.
- **How he carries it:** he tries to put the arm down; it springs back up. In a doorway he stops, backs off, and goes through sideways (he is not blocked: see cost). He casts on, by turning his whole trunk.
- **Stays:** until he shakes it off (key H), a blow on it, or 12 s. **Ends:** he lets both arms fall, it slides out of one sleeve, and what hung on it drops after it.
- **Costs him:** nothing in aim, mana or pace. The pole stops no spell and is stopped by nothing (drawn; its ends may knock a cup off a table, which costs a few lines more and is step 2).
- **Exists:** the named pieces of all furniture (`Breakable.template`, `PartyFurniture.joint_index`), the contact, the arm gate `AirBody.drive_arm`. **New:** the shared keep (section 4), the arm held along the piece.

### 2. He wears the table — laugh 5, work M, the best of all
- **From 10 m:** a man in a stiff round wooden skirt, one and a half metres across. **Near:** splinters stand up round his hips, and on the rim the teapot still stands, and one cup, steaming.
- **Cause:** he comes down THROUGH it: feet or seat first, trunk and thighs within 0.15 s, his way near the slab's own normal. Flat through the edge of it he gets nothing of this: that is a smash as it is today.
- **How he carries it:** he puts both hands on it, looks at the cup, then walks; it tips to the side of each step (the hips' own tilt, twice). He reaches for the cup. It goes over the edge when he has nearly got it.
- **Stays:** 6 s, or H, or any blow on it. **Ends:** it splits along its own joints and falls round his feet as the pieces it is made of; the cup is the last thing.
- **Costs him:** pace x 0.92 while he wears it; it takes the FIRST blow that hits the slab (up to 25 J) and breaks for it. So it is a bad shield for a moment: that pays for the pace.
- **Exists:** the round table, the tea table, stool, stall and bench with named pieces; `FurnitureMess` (the boards already fold round whoever comes through). **New:** the slab stays one piece with a hole: `collapse` frees only the pieces his
  trunk's box meets and hands him the rest as one.

- **Its small brother, the collar:** head first through something with a hole or a thin middle (stool, sign board, sled, picture, drum of the bench): it stays round his NECK like a ruff. The same code, other joint; laugh 4, work S after the table.

### 3. The hat down over his eyes — laugh 5, work S
- **From 10 m:** a hat with a mouth. **Near:** the brim lies on his nose, the cone is pressed into folds like a concertina, the lower half of his face goes on being dignified.
- **Cause:** crown first into a wall, floor, lid or ceiling at 3.5 m/s and more. Under it, and from any other side, the hat flies off as today.
- **How he carries it:** both hands out before him, three careful steps, one of them wrong. Then both hands to the brim, a tug, a second tug; it comes up with a jerk and stays up, crumpled.
- **Stays:** over the eyes 1.6 s at most; the folds to the end of the round. **Ends:** his own pull (any act of his does it at once). The crumpled hat goes on being his hat: it flies off at the next hard blow like any hat.
- **Costs him:** nothing. The player sees all the time (the camera is behind him); it does not hold his arms against a line, a Ward or a step.
- **Exists:** `WizardHat.tilt`, `HatGesture` (both the hand to the brim and the sleeve that slides down), each hat cell its own transform. **New:** one function that re-lays the hat (`hat_shape`), the hands held forward.

### 4. The pot on his wand hand, the bucket on his foot — laugh 4, work S
- **From 10 m:** the foe is being threatened with a flower. **Near:** the hand is in the pot to the wrist, the plant hangs out of it, earth trickles; the wand's tip looks out of the hole in the bottom.
  The bucket: one leg ends in a bucket, and each second step rings.
- **Cause:** hand or foot first into the potting bench, the market stall, a pail.
- **How he carries it:** he shakes it: once, twice; looks into it; casts with it. The bolt leaves through the hole, with a puff of earth the first time. The bucket: he walks on, clank, and looks back to see who it is.
- **Stays:** to the next bolt he fires (it bursts the pot: the best ending), or 10 s. The bucket: H, a blow, or 10 s. **Costs him:** nothing; the bolt starts where it always does. Steps with a bucket are heard 1.5 times as far.
- **Exists:** pots, bucket, can as pieces; `hand_world`, the steps' own sound. **New:** the keep, `MOUTHS` (the side and the width of each hollow piece: a small table in the data).

### 5. The pumpkin round his head — laugh 4, work S
- **From 10 m:** an orange head under a hat. **Near:** his face looks out of the hole his face made, eyes, nose, mouth and beard free; the hat sits on top where it was; seeds in the brows.
- **Cause:** head first into pumpkin, melon or the spell Cushion's gourd. A bucket or a kettle does the same with the rim on the forehead.
- **How he carries it:** he nods, to see whether it is true. It nods later than he does.
- **Stays:** 8 s, or a blow on the head, which it takes instead of him (once, up to 20 J). **Ends:** halves fall left and right, the hat comes down on his own head, askew.
- **Costs him:** nothing; it gains him one blow. **Exists:** the stall's pumpkin and melons, `heavy_gourd.gd`. **New:** the keep; a shell with a hole (few hundred cells, made once and kept).

### 6. Himself in the wall — laugh 5, work M
- **From 10 m:** a dark man-shaped hole with a pointed hat, and beside it a white man. **Near:** plaster on everything that faced the wall, and clean round the eyes, which he had screwed shut.
- **Cause:** front or back into stone or plaster at 5 m/s and more with two parts at once. The print is his real outline at that step (the parts' own boxes and the hat's tip, thrown on the wall's plane), so arms up give arms up.
- **How he carries it:** he steps out of it, turns round, looks at it; straightens his collar; the print's hat tip crumbles last. Every blow on him afterwards knocks a puff of white out of his robe.
- **Stays:** the print to the end of the round; the white until water, or 20 s (it falls off him as he walks, from the hem up). **Costs him:** nothing; a white man is seen better in the dark and that is the price.
- **Exists:** `PartySmash.stick`, `answer` (the stone chips where he struck), `bell_print.gd` (the face in the bell), the crash's contacts. **New:** the outline on the wall; the coat on the cloth, which is the cloth team's `scrape` with its
  plaster: it must be ONE dust function, theirs.

### 7. The bump under the hat — laugh 5, work S
- **From 10 m:** the hat stands a hand's breadth over the head on a pink post. **Near:** a smooth bump of his own skin's voxels, redder to the top; he feels for the hat and finds something else.
- **Cause:** the head, from the side, front or back, on something hard from 3.0 m/s; where on the skull is where it grows, straight out of it. Only on the crown does it lift the hat; on the forehead it pushes the brim up; on the back of the head it pushes the hat over his eyes.
- **How he carries it:** the stars that exist (`PartyThrow.show_stars`) go round it; it grows in 0.5 s, in two starts. He presses it down with a flat hand. It comes up again. He decides not to have noticed.
- **Stays:** 9 s, then goes down in three steps with a pause after each, and the hat with it. **Costs him:** nothing. It is no voxel of his body: a blow on it is a blow on his head.
- **Exists:** the head's contact, the stars, `HatGesture._on_crown`. **New:** the swelling: a shell of skin cells on the head, its size a number from 0 to 1.

### 8. The hand that swells — laugh 4, work S
- **From 10 m:** one hand as large as his chest. **Near:** a red glove of a hand, his own, each finger apart; he holds it up and blows on it.
- **Cause:** the free hand under something heavy: the bell's rim, the boiler's lid, a block, a table he was thrown at with a table. The WAND hand does not swell (he must go on drawing): there it is the sleeve that is squashed flat and fills again.
- **How he carries it:** holds it up, blows on it, shakes it. He has to put it down when he runs; the fingers drag.
- **Stays:** 7 s at 2.2 to 3 times its size, then 1 s back with a sound like a tired bagpipe. **Costs him:** the off hand cannot open the book in that time. (His Ward stays.) If that is thought too much: nothing.
- **Exists:** all of it: `Growing.hand(wizard, side, k, {hold_s})`, its own model and poses. **New:** the red, and the call. To be looked at: today a large hand swats; an injured one must not.

### 9. The board on his back — laugh 3, work S
- **From 10 m:** a man with a sign. **Near:** the robe hangs on two nails of the board he broke; a corner of linen shows.
- **Cause:** flat on his back through sign, shelf, door or cabinet wall. **How he carries it:** he feels that somebody is standing behind him, turns round quickly, and again. In a turn the board is late.
- **Stays:** 10 s, H, or a blow from behind, which it takes (once, up to 25 J). **Ends:** one nail lets go, it swings, the other lets go. **Costs him:** nothing, gains one blow from behind. **Exists:** keep, pieces. **New:** a hinge drawn by one spring.

### 10. The seat on fire, and the drawers — laugh 5, work M
- **From 10 m:** smoke and flames from behind, both hands fanning. **Near:** a round hole with a black rim, under it stout striped linen with one red patch, sewn on by somebody who was in a hurry.
- **Cause:** he sits down in embers, a brazier, a broken lamp, the boiler's fire box: the real fire (`Fire`), at the place that touched it.
- **How he carries it:** he looks round for what is burning. Then he knows. He runs by himself no faster than the player runs him; if there is water within 4 m (fountain, pool, ice hole) his HEAD turns to it, that is all the hint the player gets. Sitting in it: a hiss, a white cloud, and he stays seated one second with his eyes shut.
- **Stays:** fire 3 s at most (a robe's fire today: as it is), the hole to the end of the round. **Costs him:** the fire costs what fire costs today. Nothing new.
- **Exists:** `ClothLayer.ignite`, `soak`, linen under every hole. **New:** the drawers' stripes and patch (linen's colour by place, one function), hands behind him, the hiss.

### 11. One small thing of it stays on him — laugh 3, each time another; work S
- **From 10 m:** only with the hat band or the collar (a flower, a fish's tail, a page). **Near:** a cherry in the beard, a saucer on the hat, a feather behind the ear, a page on the forehead.
- **Cause:** EVERY crash into something that had small things on it. The nearest small piece to the contact goes where the contact was: collar, belt, beard, hat band, cuff.
- **How he carries it:** not at all. He does not know. This is the one that is never explained to him.
- **Stays:** to the next crash or the end of the round. **Costs:** nothing. **Exists:** small named pieces of all the furniture. **New:** the keep and eight named places on him (`SEATS`).

### 12. Splinters in the seat — laugh 4, work S
- **From 10 m:** hardly seen; what is seen is the walk. **Near:** five slivers stand in his seat like a hedgehog's.
- **Cause:** wood or cactus with the seat or the back of the thighs. The slivers exist (`CrashWounds._stick`) and stay all round.
- **How he carries it:** standing still for 1.5 s he reaches behind him, pulls ONE out (a small jump), looks at it, throws it away. One every 4 s, until they are gone. Sitting down he gets up again at once.
- **Costs him:** nothing. **New:** the gesture, which is the cloth team's "hand to the place" with an ending.

### 13. The beard frozen as the wind blew it — laugh 4, work M
- **From 10 m:** a white bar sticks out of his chin to one side. **Near:** it is his beard, with icicles along its underside.
- **Cause:** frost (spell, lake water, the ice block) on a man who is moving: the beard stays as the air laid it at that moment (from his own speed, so thrown backwards it stands forward).
- **How he carries it:** he turns his head, and it knocks against something. He takes hold of it to bend it back. Crack.
- **Stays:** until he bends it (H), warmth, or 8 s. **Ends:** the outer half snaps and falls, ringing; he keeps a short beard to the end of the round. His own hair, no flesh. Only men with a beard; the others get it with the sleeve (`frost` of the cloth).
- **Exists:** frost on cloth, each beard cell its own transform. **New:** bending the beard, snapping it at a cell row, the piece.

### 14. Smoke out of the sleeves — laugh 3, work S
- **From 10 m:** two thin plumes and a third from the hat's tip. **Near:** the hat's seam is open at the top, like a chimney.
- **Cause:** the boiler, lightning, an exploding spell within 1.5 m. Impressive spells may use it.
- **How he carries it:** he lifts an arm and looks up the sleeve; a ring of smoke comes out. **Stays:** 5 s. **Costs:** nothing. **Exists:** `Fx` smoke, hat tip's place. **New:** three mouths it comes from. His face is never blackened.

### 15. The bell in him — laugh 4, work S
- **From 10 m:** he trembles to the bell's beat. **Near:** the bell's raised border is printed in reverse across his forehead and brim, in his own skin, one cell deep.
- **Cause:** the head or chest on the market's bell. The bell already keeps HIS face; now he keeps the bell's. The same for a lattice, a grid, a book's spine: the thing's pattern on the part that met it.
- **How he carries it:** for 1.2 s his outline shakes at 9 Hz, 1 cm; a cup near him shakes with him. When he opens his mouth a small bell is heard. **Stays:** the print 10 s. **Costs:** nothing: the wand hand does not shake.
- **Exists:** `bell_print.gd`, `bruise` shape. **New:** patterns as small bit maps (six).

### 16. He spits one out — laugh 3, work S
- **Near only:** he moves his jaw, stops, and spits one small white voxel. It rolls. He looks after it.
- **Cause:** the chin or mouth as the point of contact, from 3.5 m/s. One voxel, once a round; no red. His mouth is as before.

**Ruled out.** *Head turned the wrong way:* not funny near, and from 10 m not seen; it reads as a broken neck. *A limb rolled flat:* breaks the look of soft fine voxels (the sleeve may be flat, the arm not).
*A soot-black face:* never; soot goes on hat and robe. *Hopping on one leg:* waits for Guy (J12). *Face in reverse, eyes crossed for long, drool:* mockery. *A tooth gap:* his mouth is his.

## 4. One shared piece: the keep

`scripts/duel/keepsake.gd`, numbers in `party.injuries`. Every spell, throw, fall and map thing gets all of it without asking, because it listens where all of them end.

```gdscript
Keepsake.of(f).met(entry)                     # one line of CrashWounds.log; CrashWounds calls it itself, last in _wound. Chooses by section 2.
Keepsake.of(f).give(what, part, at, n, o)     # the same by hand, for a spell whose own thing it was: o = {piece: Breakable.Piece, by: cast}
Keepsake.of(f).shed(why, part := null)        # H, a blow on it, a second crash, its time. What it was falls from where it is.
Keepsake.of(f).worn() -> Array                # tests, the wire, a late guest
```

Four ways to stay on him, and no more:

| Way | Injuries | How |
| --- | --- | --- |
| **piece** | 1, 2, 4, 5, 9, 11, (12) | The very `Breakable.Piece` that lay nearest to the contact is taken out of the physics, its mesh hung on his part (`part.add_child`), its kilos on the part (at most 2.5). When it is shed it is a body again, at that place, with that part's speed. |
| **hat** | 3, 5, 7 | The hat's cells laid anew by one function of height and place; the old places are in `WizardHat.cell_xf`, so it can always go back. |
| **swell** | 7, 8 | A number 0 to 1 over time. 7: a shell of cells on the head. 8: `Growing.hand`. |
| **coat** | 6, 13, 14, (15) | A colour on cells of cloth, hat, head; through `ClothSurface`, so that wash, burn and tear go on working. The cloth team owns it. |

- **When.** Chosen on the step of the wound, put on him one step later (never in the step that opens the flesh), seen when the dust has gone (0.2 s). The gesture comes when he stands.
- **Which piece.** Only pieces of the thing he broke (new: `Breakable._release` writes the prop's `pid` and the joint's number on the piece, two lines), within 0.6 m of the contact, that fit the row of section 2. None fits: nothing. No piece is ever made up. The one exception is a
  thing that did not break: there is only 7, 3, 6 or 15.
- **H.** The key that straightens the hat (`HatGesture`) first takes off what he wears, the newest first, one a press. With nothing on him it is the hat again. That is his own act, as Guy wants it; time ends it otherwise.
- **A blow on it** is a blow on him, except where the row says it takes one. No new collider on him, ever: a worn thing that collides with its wearer is how physics games throw men to the ceiling.
- **The wire.** One cue `["keep", slot, way, pid, joint, part, place, turn, seed]`, place and turn in the part's own frame, rounded; `["shed", slot, n, why]`. A guest takes his own copy of that piece; if he has not got it he makes one from the template. Who comes late is told `worn()`.
  The replay of the end page shows poses only (wounds chapter, 14.5) and shows none of this either.
- **Bots** see nothing and need nothing. They press H 2 s after they stand.
- **Who dies** keeps it on: a fallen man under his own table is the picture of the round.

**Build first, as one piece of work:** **2** the table round the hips (the lead's "best thing of the week", and what makes the others possible: piece, seat on the body, shed), **11** the small thing (a row in a table once 2 is there), **3** the hat over the eyes, **7** the bump,
**1** the pole or board through the sleeve. These five use three of the four ways (piece, hat, swell), come from every hall and nearly every throw, and need nobody's branch but the join. Then 2b, 5, 9 and 12 are only rows in a table, 8 is one call, and **6** the wall waits for the
cloth team's dust and for a cheap outline.

## 5. Laugh per cost

| | Injury | Laugh | Work | ms once | ms a step | Seen from 10 m | Risk |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 3 | hat over the eyes | 5 | S | 6 to lay it: over 3 frames | 0 | yes | six hats, each laid by the same function: look at all |
| 7 | the bump | 5 | S | 0.2, made beforehand (11 if not) | 0.1 while it grows | yes | must not read as horror: pink, smooth, never purple |
| 1 | pole through the sleeves | 4 | S | 0.2 | 0 | yes | arms held against GetUp and the large hand: one owner of the arm at a time |
| 5 | the pumpkin | 4 | S | 0.2, made beforehand (38 if not) | 0 | yes | face free |
| 8 | the swollen hand | 4 | S | 0 (model is there) | as `Growing.hand` | yes | it swats; the book hand |
| 4 | pot, bucket | 4 | S | 0.5 | 0 | yes | the bolt must start where it did |
| 2 | he wears the table | 5 | M | 1 to 2 | 0.05 | yes | the slab with a hole; the table's own smash must not get smaller for it |
| 11 | one small thing | 3 | S | 0.3 | 0 | partly | clutter: one at a time |
| 12 | splinters pulled out | 4 | S | 0 | 0 | no | gesture at a bad time: first act of his ends it |
| 15 | the bell in him | 4 | S | 0.5 | 0 | partly | the shake must not reach the wand |
| 10 | the seat on fire | 5 | M | as fire | as fire | yes | decency: linen, always |
| 6 | himself in the wall | 5 | M | 100 to 200 in plain script: over 30 steps, or the outline as one mesh | 0 | yes | outline over a pilaster; the wall's block may fall and take it along (good) |
| 13 | the frozen beard | 4 | M | 3 | 0 | yes | two of six faces have a beard |
| 9 | board on his back | 3 | S | 0.3 | 0.02 | yes | none |
| 14 | smoke | 3 | S | 0 | 0.05 | yes | none |
| 16 | spits one out | 3 | S | 0 | 0 | no | near only |

Sorted by laugh per cost. The table (2) stands seventh only because it is the larger piece of work; it goes first all the same, since the keep it needs is what 1, 2b, 4, 5, 9 and 11 are made of.

The ms once of 1, 3, 5, 6 and 7 lean on section 8's measurements; all others are estimates. The law is the wounds chapter's: a blow's median 5.9 ms and worst 31 ms must not get worse. So nothing is put on him in the step of the blow.

## 6. The funny crash

For all: **cause** one sees half a second early, **beat** the blow and the pause after it, **last** the one small thing. If nothing small can fall, the silence is the joke.

| Into | What makes it funny (cause) | The beat | The last thing |
| --- | --- | --- | --- |
| **Stall** | He looks at the seller's wares as he comes. | Through the counter; the awning, which has lost its posts, comes down over him slowly; a shape walks about under it. | One melon rolls out, as far as the caster's foot. |
| **Table** | From above, not from the side: he comes down standing. | It takes him to the hips. Silence. Everything on it is still standing. | The cup he reaches for. |
| **Flower bed** | Head first and straight down, so that it can only go one way. | He stands in it on his head; the legs are still walking. The skirt falls over the trunk (long drawers). | He rises with earth on the brim, and the flower on it stands up straight. |
| **Pillar** | He meets it with the whole front and stays there for the length of a breath (`stick_s`). | He slides down it with his cheek on the stone. Then the pillar thinks it over. | It falls the OTHER way. One drum comes back. |
| **Bell** | Head first. | The note; he stays inside it, shaking; one sees only the boots. | When he says something the bell answers. His face in the bronze, the bell's rim on his brow. |
| **Fountain** | He is on fire, or very dignified. | No splash at all for an instant, then all of it. He sits in it up to the chest; the jet comes up under his hat and carries it. | The water stops; the hat comes down on him. |
| **Boiler** | One sees the needle go round. | He is stuck to the lid as it goes. Nobody in the hall. One looks up. | A rivet. |
| **Tomb** | The lid is moved by his own seat. | He is gone. Two hands come up at the edge: one of them is his. | The skull's jaw. |
| **Cactus** | Everybody knows what a cactus is. | He embraces it. He does not move at all, because every movement is worse. He lets go finger by finger. | The flower, on his hat. |
| **Ice** | He sees that he cannot stop. | He sits down; goes on, seated, past the caster, at eye level, turning slowly; both look at each other once round. | The ice creaks when he has come to rest and wants to get up. |
| **The other wizard** | They see each other. Both do the same side step. | Chest to chest; both hats change heads if they come down so. They hold each other so as not to fall. | They let go at the same moment, and both fall. |
| **The false landing** | He comes down perfectly, on both feet, arms out. | He straightens his robe. One sees what he is standing on (a plank on a barrel, thin ice, the lid of the open tomb, the stair's last step) before he does. | It is the thing under him that waits; he goes straight down, in the same pose. |

Three rules for all of them:

1. **Weight first.** Full speed until the contact (Guy, on Freefall), a stop, and only then anything silly. No crash is made lighter because it is funny.
2. **The break is a smash as today**, by its point and its strength. The gag is what is left over, never a smaller smash.
3. **Keep the thing in the picture.** He must come to lie on this side of the wreck, not behind it: of the 37 spells filmed the man was small, dark, lying or behind something in 7.

## 7. Finding something worth crashing into

The first proposal was to bend the throw by up to 25 degrees over 5 m. The lead has withdrawn it as a silent correction (14:03, ruling 1): the plan's rule "no hidden pull" stands. So:

**The one rule: the spell takes its stand so that the thing lies in his way, and shows it; after he has left the ground nothing bends his path.**

`Worth.near(from, way, o) -> {thing, at, by, turn}` (one pure function, the same on every peer, called ONCE, when the spell is cast, before its tell):

1. **Who counts:** a `Breakable` still standing that is furniture, statue, pillar, bell, bed, tomb or map thing; the other wizard when he stands there; the wall last.
2. **How near:** within 5 m along his way and within 25 degrees of it, measured from where he stands to the thing's nearest face, and the spell's own throw must reach it with 4 m/s left (the ballistic it uses anyway).
3. **How good:** `worth x (1 - turn / 25) x (1 - far / 7)`. Worth: table and stall 1.0; bed, bell, fountain, pillar 0.9; statue, cabinet, tomb 0.8; the other man 0.8; low wall 0.5; wall 0.4. A thing somebody already crashed into this round: half. Equal: the lower `pid`.
4. **Free:** one ray from hip to hip; what stands before the thing is then the thing.
5. **What the spell does with it:** it turns ITS OWN matter, in the tell, by at most `turn`: the stump leans, the carpet rises at the near edge, the gourd swells on the far side of him, the bubble rolls, the sign hangs there. The tell lasts 0.35 s at least, so he has the time to step aside.
6. **Nothing found:** the spell goes straight. Then its own thing is what he crashes into (the gourd splits, the post breaks). Never into empty floor.

An aimed telekinetic throw is never touched: the player aims it himself, and a miss is his.

## 8. What was measured, and what was not

Measured, one to three runs each, on a machine shared with eight other agents (so read them as an order of size), script time only, no drawing: `tests/draw_injuries.gd` prints them.

| What | ms |
| --- | --- |
| a named piece of furniture hung on him (`Breakable.piece_mesh` + `add_child`) | 0.09 to 0.41 |
| the whole hat laid anew (4382 cells), one go | 1.6 to 6.4 |
| a bump made cell by cell, 2955 cells, in script | 11.3 |
| a pumpkin with a hole made cell by cell, 5485 cells, in script | 38.4 |
| the white coat and the man's shape in the wall, all in one step, in script | 94 to 206 |
| eyes, brows and mouth drawn anew on the fine head | 1.3 to 15.7, mostly 1.3 to 2.9 |

What follows from it: a kept PIECE is as good as free, which is one more reason to build that family first. The hat goes over two or three frames. The bump and the pumpkin must be made once, beforehand, and only scaled or hung on.
The wall's shape with its coat is today some thirty times too dear for one step: spread, and the shape as ONE mesh, or not at all.

Seen, in the eight pictures: each is a real posed wizard with the game's hat, robe, head and hall pieces; the arms are held by the motors. The injuries themselves were SET there by the probe. None of them came out of a flight or a contact.
The pumpkin shell, the bump, the shape in the wall, the pole, the torn awning, splinters, drawers, flames and smoke are boxes the probe laid; table, teapot, cup, lantern, melon and fruit are the game's own pieces.

Two of the eight are not good enough yet, and the build must do better: the shape in the wall still shows the grid of its cells (it must be one dark, deep surface), and both ends of the pole should be seen whole with what hangs on them. The pole is the weakest of the eight; if it does not read
at once in the game either, the stool round the neck (2b) takes its place among the first five.

Left out of the drawing after looking: the pot on the hand (one sees a strange fruit, not a pot: it needs the pot's wall between flower and sleeve) and the frozen beard (understood, but the frost on the robe was speckled; it must be few large fields).

**Not measured, not tried:** whether anybody laughs; any of it moving (the gestures, the tipping, the cup that falls last); any cost in the game, since nothing is built; the choice of section 2 against real throws: how often each row comes up in a hundred throws into each hall is the first thing to
count, from `CrashWounds.log`, before the second injury is built. Speeds in section 2 are first guesses from `knockback.crash` and `party.smash`.

## 9. Tests to write with it

- `injury_from_contact`: forty throws, seeded; every keepsake's part is the part of a log line of that flight and its piece is a piece of that thing. None without a contact.
- `injury_another`: the same man thrown at the same stall with arms, head, seat and back first gives four different ones.
- `injury_free`: with and without the switch the same throws give the same damage, voxels lost, time without control and winner (pace x 0.92 of row 2 alone excepted, and it is told).
- `injury_limit`: three on a man, twelve in a hall, and all gone at the round's end.
- `injury_same`: host, guest and late guest have the same `worn()`.
- `injury_let_go`: line, Ward, step, dash and blow each end the gesture in the same step.
- `injury_cost`: `tests/blow_speed.gd` before and after, in turn.
- Six hats, three frames, a man grown to 2.9 m and one of 0.9 m: pictures, looked at.
