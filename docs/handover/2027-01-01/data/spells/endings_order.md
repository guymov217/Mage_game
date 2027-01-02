# Which injuries, how often, in what order, and the ten best endings

2 Jan 2027. Read: the 72 endings of waves 1, 2 and 3 (24 lines each) as one evening of play, `docs/tech/funny_injuries.md` with the critic's orders, `seen.md`, `keepsake.gd` of 3b3fadfa, the lead's notes up to 16:23.
**Nothing was run.** Every count below is a count of lines in the three files, not of throws in the game. Every "funny" is a judgement, tried on nobody.

## 1. What the shared piece must offer, and how often it is called

Each pair is counted once, by its USUAL ending. "Also" is where another contact in the same spell gives it. 17 + 27 + 20 + 8 = 72.

| The approved eight | Usual ending of | w1 | w2 | w3 | Also |
| --- | --- | --- | --- | --- | --- |
| Hat over the eyes (Frenzy: folded only, not over the eyes) | 4: Momentum Mine, Springpost, Slapping Hand, Frenzy | 1 | 2 | 1 | Springboard under a roof, Rubber, Plumage |
| Bump | 3: Smoke Lid, Hollow Stair, Giant Prop | 1 | 1 | 1 | Momentum Mine, Inflate, Drizzle |
| Wears the table | 2: Tumble, Rubber | 1 | 1 | 0 | Effigy, Seesaw, Backfire |
| Pumpkin round the head | 2: Cushion (gourd), Paper Jelly | 0 | 1 | 1 | Backfire; Drizzle (pail, rare) |
| Swollen hand | 2: Iron Exit, Golden Fist | 0 | 1 | 1 | Frozen Dead |
| Scarecrow | 2: Briar Cradle (own thorn trunk), Backfire (stall's post with the awning) | 0 | 1 | 1 | Repelling Palm |
| Sat in the embers | 1: Fool's Gold | 1 | 0 | 0 | Hotfoot |
| Himself in the wall | 1: Concussion, and there it is the stone head's print, not his | 0 | 0 | 1 | Even Step, Wall Wrestler; Iron Exit has his shape in its door |

| The same code, another thing or place | Usual ending of | w1 | w2 | w3 |
| --- | --- | --- | --- | --- |
| **A spell's own small mesh on a named place of him** | **18**: Amber Statue, Frozen Dead, Fish; Treetop, Mooring, Juggler; Piggyback, Rusty Armour, Growth Rings, Hotfoot, Flinch, Cowhide, Mockingbird, Biting Flower, Tailoring, Seesaw, Red Wheel, Hanging Beat | 3 | 3 | 12 |
| Something on his back | 3: Inflate (board), Half and Half (half a table), Static Drift (ray) | 0 | 3 | 0 |
| One small thing of what he hit | 3: Weathering (pot), Plumage (page), Drizzle (sprat); and beside every other crash | 1 | 1 | 1 |
| Something round his neck | 2: Head Rush (stool), Grandfather Clock (dial) | 0 | 1 | 1 |
| A slat through ONE sleeve | 1: Carousel | 1 | 0 | 0 |

| Not the shared piece's | Usual ending of | Whose |
| --- | --- | --- |
| Colour on the cloth, with an edge | 6: Even Step, Springboard, Thaw, Rain Veil, Vine Pass, Still Smoke (and the white coat of Concussion, the grey of Weathering) | the cloth team's ONE dust function: a colour, a shape or plane as its edge, a time |
| A cut, a line, a hole | 11: Pea and Boulders, Late Light, Rolling Saw, Pure Edge, Material Swap, Slow Feather, Seed Ice, Hanging Lens, Spinner, Blade Clock, Pendulum | `ClothLayer` as it stands; only Pure Edge asks for something new (a cut that waits) |
| His own shape | 3: Seeking Pod (sleeve), Spinning Top (wound up), Boilover (loose robe) | each pair's own file |
| Nothing of their own, on purpose | 8, all in wave 1: Rainbow, Sundial, Black Sun, Time Crown, Even Current, Wall Wrestler, Repelling Palm, Effigy | the contact gives what it gives |

What follows from it:

1. **The most called thing is not one of the eight.** It is `give(what, part, at, n, {mesh, seconds})` with a spell's own small mesh: 18 pairs, 12 of them in wave 3. Briar Cradle, Half and Half, Static Drift and the clock's dial need it too: **22**. One row, no code per spell.
2. Places it must know: hat band and hat's cone, beard (**and the collar for a face without one**; the lines name both), neck resting on the shoulders, shoulder, breast, belly flat, back at the sash, cuff, belt behind, round the hips, sole. Round the hips and across the shoulders: level with the floor while he lies.
3. What falls on him from above (snowman, ring, acorn's cup, pail, sprat, feather) is not in `CrashWounds.log`. It needs the same small door as the stone on the hand: `met(entry)` with the head as the part. Nobody is to write it six times.

## 2. In what order to build

0. **The hat's question, the choice when the crash closes, and one cup proved on him, off him, guest, late guest, film strip.** As the critic ordered; the skeleton has the first two, not yet run.
1. **The table round the hips.** It makes the piece, and Rubber is the spell Guy named.
2. **The spell's own mesh on a named place**, with the small thing (11), the neck and the back as rows. Moved up from "later": most calls, least work once 1 stands, and wave 2's repair waits for it.
3. **The hat over the eyes**, with "folded, but not over the eyes" as one number of the same function (Frenzy). Most called of the eight, every hall, every wall.
4. **The pumpkin**, one ready mesh in two colours (pumpkin, Cushion's gourd).
5. **The bump**, with the limit of 1.2 m/s for a man without sight.
6. **The swollen hand**, drawn only, with its door for what falls on it.
7. **The embers.** 8. **The scarecrow** (a post of the stall and the thorn trunk; both ends whole). 9. **Himself in the wall**, last: only contact calls it with his own body.

3, 5, 6 and 7 are the body team's and can go beside 1, 2, 4 and 8.

The pairs:

- **Wave 2, now.** Whole, one after another: Rubber, Cushion, Hollow Stair, Inflate; then Head Rush, Half and Half, Static Drift; then Plumage, Treetop, Juggler's last bat, Briar Cradle's ring that closes, Slow Feather into the bed, Vine Pass nearer. Mooring, Springpost, Frenzy, Iron Exit, Seeking Pod and Spinning Top keep their takes and only get their row. Seed Ice and Hanging Lens are not built and lose nothing by waiting.
- **Wave 1, after the shared piece is judged** (ruling 16:16): first the six lines in `loose_room.gd`, then Tumble, Smoke Lid, Fool's Gold, Springboard, Frozen Dead, Fish. Rainbow, Pea and Boulders, Black Sun and Even Current need nothing.
- **Wave 3 is designed, not built:** the ending goes in with the spell. Concussion, Golden Fist, Cowhide, Hotfoot, Backfire first. Tailoring waits for the true change of size. Growth Rings last (its own critic said so).

**To measure before anybody films:**

- Time without control, where the line stands close to 3.4 s: Rubber's Rune 3.28 (as it is today), Juggler about 3.2, Springpost's Beam 3.18 and Head Rush 3.18 (today), Cushion about 3.1, Spinning Top 3.02, Inflate about 3.0. First to be cut is the prelude, never the crash. **The last small thing waits for nobody: he is free before it comes.**
- Endings that hang on a thing really falling on him: Flinch's ring, Tailoring's snowman, Seesaw's cup, Weathering's pot, Paper Jelly's pumpkin, Cushion's hat. Ten throws each; if it meets him in fewer than five, the second ending of that line becomes the usual one. It is never led to him.
- Near things on paper: Hotfoot's counter (37 N s against 35.5), Hanging Beat's stall (push now 4.9 m/s), Boilover's bench, the tea table under Tumble.

## 3. The ten that will make people laugh most

1. **Rubber** (w2): the bounces grow, everybody sees the table coming before he does, he walks off in it, and the cup goes on hopping where he should have stayed.
2. **Cushion** (w2): the soft thing that saves him throws him up and takes him in again head first, so the rescue itself is the accident.
3. **Concussion** (w3): three faces of the same man in one picture, his, the stone one and the one in the wall, and only the wall looks hurt.
4. **Half and Half** (w2): his own sawn table comes back from both sides, and he sits in it for one breath as if waiting for dinner.
5. **Frenzy** (w2, built and liked): a dignified old man turns into a charging curtain, there is a silence in which he thinks it is over, and then comes the pillar.
6. **Cowhide** (w3): he turns to the foe with all his dignity, and the tail he does not know about turns after him.
7. **Hotfoot** (w3): he hops over hot gold into two melons, finds it pleasant, and squelches back into the duel in them.
8. **Smoke Lid** (w1): one sees a robe without a head and a hat sailing above it walk straight at a pillar, and afterwards the hat no longer fits.
9. **Golden Fist** (w3): he is proud of the weapon until it falls off and shows what it has done to his hand.
10. **Grandfather Clock** (w3): it knocks from inside, his head comes up through the empty face, and under his beard it goes on ticking.

Close behind: Mockingbird, Backfire, Springpost, Head Rush, Seeking Pod, Tumble. They share one thing with the ten: he is serious, and the last thing is small.

## 4. What was mended in the files (37 of 72 lines)

**Wave 2's file was called ready at 16:20 and its teams may have read the older text: these 14 lines are new since then:** Inflate, Static Drift, Plumage, Treetop, Mooring, Frenzy, Spinning Top, Head Rush, Vine Pass, Juggler, Slow Feather, Briar Cradle, Hanging Lens, Spinner.

- **Told twice:** the ruff (Juggler has a card in the hat band now; the clock keeps the dial); the feather (Mockingbird's second ending; Plumage has the page); the board on the back (Inflate's; Time Crown's slides off him); stall post with awning (Backfire's; Repelling Palm only by contact); hat on a gourd (Cushion's; Paper Jelly keeps the hat in his hand); walking on in the wrong shoes (Hotfoot's; Seesaw's clogs hold three steps); the acorn (Seesaw's, out of Treetop); a stamp on the belly (Hanging Beat's; Hanging Lens has no ring); somebody's hands on him, and he notices (Piggyback's; Frozen Dead does not notice); cloth that falls later than the cut (Rolling Saw's and Pure Edge's; Blade Clock's opens with the stall); the cup that falls last (out of Even Step and Sundial); a page (out of Momentum Mine); the strip of cape (Frenzy).
- **Cruel or not decent enough:** the splinter under the chin (Mooring), the dark swollen face (Head Rush), soot on the face (Backfire), arms at the throat (Piggyback rests on the shoulders), the robe open from the collar down (Blade Clock: from the belt).
- **Not physics:** Spinning Top bent his way after the blow (now the wobble leans, seen, and the pillar blow stays as it is); Drizzle needed a pail that falls on him by luck (now the table is a roof with a gap; the pail is the rare one); Flinch's ring came sideways (now it falls straight from where the chain hung); a clean ring from a flat seat on a round chest.
- **Steps or hops made for the player** (Fool's Gold, Momentum Mine): cut, his feet are his.
- **Longer than 3.4 s as written:** Inflate's beats (4.2 s, now 2.9), Concussion and Giant Prop (a limit is written in), Mockingbird (the bow comes at 1.7 s instead of 2.3, or hardly anybody would still be sitting there).
- **Rulings of 16:16 to 16:22 worked in:** Springboard, Smoke Lid, Even Current, Treetop, Juggler, Head Rush, Slow Feather, Briar Cradle, Vine Pass. Writing in the world: the clock's figures are strokes.

## 5. Open

- The order gave 23, 24, 24 lines; the files hold 24, 24, 24. Wave 1 has no double and nothing was struck there.
- Left as it is although it rhymes: three bites (fish, beak, flower's teeth), two prints (stone wall, steel door), Growth Rings' barrel beside the table. Do not film them in one reel.
- The lead's ruling said "Mockingbird keeps the feather", but that line had meanwhile been given a beak on the beard. Kept: the beak first, the feather when the beak does not catch. If the lead wants only the feather, it is one line.
- How often each of the eight really comes from a throw in each hall: not known until `tests/injury_throws.gd` has counted it. A row under one in thirty: move the row's limit, never the man.
