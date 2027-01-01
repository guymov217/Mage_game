# The book: clearer spells, then five improvements

Picture: `plan.png` beside this file. It is painted over real game pictures from the numbers below; no engine ran and the recogniser read nothing here. The drawing rules exist as code in `plan_work/emb.py`; `plan_work/twelve.png` shows all twelve hard pairs.
Paths: LOOK = `/home/user/work/styleb/scripts/ordan/book/`, HAND = `/home/user/work/book/scripts/ordan/book/`. A cell on the page is 1.25 mm, in the hand 2.5 mm (about half a screen pixel at 1280x720).

## Part 1. The clearer drawing

**Why it is unclear now.** Both signs share one field. In 276 of 756 pairs more than 15 % of the second sign lies on the first (Air+Shadow 98 %, Air+Alchemy 84 %, Ice+Blood 81 %). In the hand the nail hides the square's corner and the orange M sinks into the red cloth.

**The one rule that solves most of it:** two cloths side by side, one sign on each, for every pair, on the page, in the list, on the ribbons and in the hand. Left is first. Two signs can then never cross.

| | Page | Hand | List and ribbon |
|---|---|---|---|
| Field | 246x150 cells, seam at 38-50 % of the width | one sign a leaf, 130x126 | two cloths, 110x64 |
| Stroke | 12-13 cells | 13 | 8 (ribbon 6 of its own cells) |
| Dark edge 34182a | 2 | 3 | 1 |
| Sign | fills its cloth to 8 cells from the frame | at least 80 % of the cloth's height or width | same drawing, smaller |
| Frame | 2 cells, no cream trim lines | 2, no trim | 1 |
| Cloth grain | 5 % | 4 % | none |
| Ending | arrow length .42 of the sign | .16, parts at .80 size | as the page; no brick joints |

- **Stroke.** One width for both signs. Never wider than the sign can carry: share of its diagonal .058 Chaos, .062 Psychic, .066 Necromancy, .072 Air, Sound, Gravity, .08-.085 Nature, Beasts, Light, Time, Shadow, Arcane, Size, Blades, .11 the rest (hand: 12 % wider, at most .15). Test of it: the cloth between two turns is never narrower than the stroke.
- **Colour.** Both signs cream ffedc4. Only the start and the ending are brass. Cream on cloth is 5.2 or better everywhere. Brass on cream is only 1.6, so brass never touches cream without the dark edge between them. Darken Air and Ice cloth by 10 %: brass on them is 3.2 and 3.4 now, aim 3.5.
- **Edge and shadow.** Every board has the dark edge on both sides, then a true shadow down and to the right. No nicks, no specks, no glow. Sharp corners stay sharp, with no round caps added.
- **Crossings.** Where a sign crosses itself the later stretch lies on top, and its dark edge cuts the earlier one for 2 cells on each side (3 in the hand).
- **Height.** Cloth 1, sign 5, ending 8, arrow head and its thing 9. The ending always lies over its sign, never under.
- **Start.** One large brass nail, radius .60 of the stroke, standing just before the first stroke, never on a corner; on the start only where there is no room (the spiral's heart). The second sign gets a small one (.36), pushed along the stroke until the ending leaves it free.
- **Which way first.** One dark notch a little after the nail, only on the nine signs where the line returns to its start: Earth, Ice, Psychic, Shadow, Necromancy, Life, Blood, Arcane, Time. All others show it by the nail alone. No arrows along the way, no numbers.
- **The rest between the signs** is the seam itself. No ring. If a test player lifts the wand or rushes, add one small cream ring on the seam, smaller than the nail, and test again.
- **Sizes.** Both signs at the same scale, the first at most 1.15 larger on the page (1.3 in the hand). The seam moves so that the smaller sign gets as large as it can.

**The eleven endings**, each another outline at 20 pixels. Arrow shaft .80 of the stroke, head 1.9 long and 2.4 wide:
Bolt: slanted arrow. Ray: the same arrow ending in a small ring (the hourglass goes, it is Time's sign). Wall: level arrow into an upright brick wall. Rune: arrow down into a diamond with a dark heart. Raise: arrow up carrying a flat slab. Burst: eight short teeth around the sign's end, no arrow. Nova: ring around the whole sign, one head; it opens at the nail. Imbue: hook up, over and down. Mark: a tick. Tether: a loop without a head. Orbit: a flat ring under the sign.

**Where the ending stands.** Of the recogniser's own ways, sides and lengths, take the one that lies clearest of the sign; if none is clear, step aside by 1.25 to 3 strokes with a square corner. Shafts lying more than 20 % on their own sign fall from 44 of 280 to 26. Those 26 are set by hand, Life, Arcane and Psychic first; the last resort is brass on top with the dark edge on both sides.
**Nothing is shown that the game does not read.** Each of the 28 + 308 drawings goes through `SpellReader` as its own path. Where it fails, the recogniser's present way stays.

**The twelve hardest pairs**
1. **Earth + Fire, Wall (Magma Wall).** Nail left of the square's corner, all four corners seen, notch to the right. M alone on red, arrow level from its foot into the bricks.
2. **Air + Blood, Bolt.** Spiral alone, thin stroke, nail in its heart. The drop's arrow leaves from its tip to the upper right, away from the drop.
3. **Air + Shadow, Wall** (98 % covered now). Crescent on its own cloth. The arrow steps up over the horn and goes left into the bricks, clear of the curve.
4. **Ice + Psychic, Ray.** Nail on the triangle's top, notch on the right side. The eye stays whole; the arrow leaves the pupil down and out, ring at its end outside the lid.
5. **Lightning + Light, Raise** (76 %). Z and 4 apart. The arrow steps right of the 4's stem, then up with the slab; the small nail slides free of it.
6. **Fire + Time, Wall** (100 % on its own top edge). The arrow climbs one step above the hourglass and runs level over it into the bricks.
7. **Water + Earth, Rune** (100 % on the square's left side). The arrow steps out to the left and goes down beside the square, the diamond below it.
8. **Psychic + Arcane, Bolt.** The eye fills its cloth. The arrow starts at the crossing and leaves up and left through the loop, with dark edge both sides; small nail and notch on the other loop.
9. **Gravity + Necromancy, Raise.** Anchor with the nail on its ring. The star is thin, its crossings cut by the edge; the arrow steps out at the lower left and goes up outside the star.
10. **Fire + Blades, Imbue** (76 %). The blade lies alone. The hook crosses it once, high over it, head ending below on bare cloth.
11. **Beasts + Nature, Raise** (94 % on its own stem). Arrow one step left of the stem, slab under the leaf, not touching it.
12. **Sound + Chaos, Orbit.** Chaos uses the wider loops the recogniser already knows, so the three eyes stay open. The flat ring lies wholly under them.

**Files.** LOOK `book_paint.gd` (`emblem`, `panel`, `_arrow`, `_nail`, `_seal`, `_hourglass` out), `spell_line.gd` (the shown way), `book_relief.gd` (edge), `page_view.gd` (`_big_line`, `_small_line`), `book_model.gd` (ribbon keyed by the ending too); HAND `held_volume.gd`, `glance_pages.gd`.

**Gate before the owner sees it.** A fresh reader who never saw the game redraws twelve covered pages in order and direction, at page size and at hand size: 12 of 12. Also: 28 signs and 11 endings in one grid at 20 pixels, none confused; no two strokes closer than 2 cells except at real crossings; contrast test; `tests/test_spell_line.gd` with `ORDAN_EVERY_PAIR=1`; the darkest and the brightest map; both hands.

## Part 2. Five improvements, in order of worth

**Step 0, first.** Join `look/book-world-e` (LOOK) with `game/spellbook-2027-01-01` (HAND), so there is one painter for both, and save the four favourites (`ribbon_view.gd` keeps them only until the game closes). Then Part 1, then these.

### 1. The signs stand up in the order of your hand
- **Seen.** 0.00 s: the page lies open with the whole spell as dark seats sunk in the cloth, so it reads from the first frame. 0.05: the first sign stands up from its nail and drops into its seat: tock, a breath of paper dust. 0.20: the second: tock. 0.32: the ending slams in: TOCK, and the leaf jumps one cell. 0.45: still. It teaches the order without a word.
- **In battle.** All done in 0.25 s, quieter, no dust. Turning the wheel fast shows pages already lying; only the page he stops on moves. A page once seen in this fight lies still.
- **Files.** `book_model.gd`, `art/shaders/book/emblem.gdshader` (it already raises boards along the hand's way), `book_paint.gd` (new: the seat, cloth colour at 42 %), `held_volume.gd`. Pages are cut before the fight; nothing is cut when F is pressed.
- **Limits.** Never delays drawing or closing; drawing at once shows the finished page. At most three sounds, no repeat, no loop.
- **Tests.** Whole by 0.45 / 0.25 s; the order equals `Ink.timeline`; no frame over budget on opening; ten fast wheel steps end on a whole page.
- **Off.** Reduced camera motion (`BookLook.still()`), plus its own line "Moving pages" in settings: everything lies from the start.

### 2. A calm page with light in it
- **Seen.** Nothing to wait for. Title, three small boards (school, school, ending), the large cloths, one short sentence, two boards below. The leaf darkens towards the spine and is warm at the outer corner. Red and yellow slabs become a walnut board (Close) and a brass signpost (Lab).
- **Out.** "Stone ·", counters, the name field and its Rename button (click the title to rename), the hint line, greyed buttons, the red button on the line, cream trim. At most five colours on a page besides wood and paper.
- **Right words.** `grimoire.gd` `effect()` ignores the ending, so Magma Wall tells of the Bolt. One true sentence for each ending, or none until it exists.
- **Titles.** At the lectern one line over the whole leaf, shrunk to fit, never split. In the hand a strip would break in the gutter, so the own name stands left and the ending's word right, with `short_name` and `fit`, which already know 16 languages.
- **Files.** `book_view.gd`, `page_view.gd`, `book_stage.gd`, `book_model.gd`, `grimoire.gd`, `held_volume.gd`.
- **Limits.** Nothing touches an edge; no new light source; every button still has its key and its mouse area.
- **Tests.** `test_book_flow.gd` with renaming by the title; the longest names in 16 languages; no undiscovered name anywhere. **Off:** not needed, nothing moves.

### 3. What you have drawn lies down
- **Seen.** He holds the book open and draws. The moment the first sign is taken, its boards sink flat into their seats with a soft tock, and only the second still stands: that is what is left. When the spell flies, the leaf is turned or torn as today.
- **Files.** `caster.gd` (signal `live_read`, `part`, only listened to), `combat_glance.gd`, `held_volume.gd`.
- **Limits.** Only when the sign read is this page's first school; if unsure, nothing happens. It never says "wrong". Only on his own screen. Needs the book to stay visible at the first stroke (it lowers now): lower it by a third, not wholly.
- **Tests.** Right sign sinks within 0.1 s; another sign changes nothing; cancel raises it again; recognition results are the same with and without the book. **Off:** same "Moving pages" line: the boards change without moving.

### 4. Shut on his own thumb
- **Seen.** F is let go. 0.00 the book claps; 0.08 it bounces a finger's width, the thumb still inside; 0.18 he pulls the thumb out; 0.30 shakes the hand once, a small "nh". Others see all of it; on his own screen the book is gone at once and only the sound remains.
- **Files.** `held_volume.gd` (the thumb `_grip` is already a part of its own), `off_hand_book.gd`, sound cue.
- **Limits.** At most once a round, never while he draws, is hit or aims; the hand is free for the game from the first frame. A leaf that flies out shows scribble to others, his real page only to him.
- **Tests.** `test_combat_glance.gd`: closing takes no longer than today; once a round; the same on both machines; both hands. **Off:** "Moving pages" off gives the plain clap.

### 5. A cloth sampler in place of the filter
- **Seen.** One leaf for each first sign. On it, up to 28 small places, always in the same order: each pair he has found is a patch of cloth sewn on with its second sign; the rest is bare paper with a tiny stitch. He points at a patch and the page opposite is that spell; the endings he has found stand there as brass signposts. A new find is sewn on in 0.4 s the next time he opens it.
- **Files.** `book_view.gd` (`_filter`, Next out), `page_view.gd`, `grimoire.gd` (`entries` by first school), `book_paint.gd`.
- **Limits.** From eight found spells on; before that the plain list. Bare places never show a colour, sign, name or count. Not checked: whether the game already tells that there are 28 schools; if not, show places only for schools he has met.
- **Tests.** Any known spell in three presses or fewer; an empty book gives nothing away; keyboard only; 1, 8 and 784 entries. **Off:** the sewing follows "Moving pages"; the plain list stays as a choice.

## Left out, one line each
- **Little theatre on the page:** worth it, but needs recordings of real casts; third wave, pilot of ten spells. **Puppet theatre:** the same place on the page, twice the work.
- **Cover from his robe's cloth:** others enjoy it, he hardly sees it; next wave. **Fresh leaves that flutter:** next wave, after the page is right.
- **Book grows fat:** small gain, touches the model and the grip. **Beginner's book:** explanations belong in chapter 1 only.
- **Hand gone, book stays open:** funny but rare; after the injuries are settled. **Mended blow marks:** makes the calm page busy again.
- **Draw on the page from memory:** a second lab. **Peg board:** the sampler does it better.
- **All words as handles:** only the ending signposts are kept. **Book that cannot keep quiet:** hurts in battle.
- **Page remembers whom it hit:** text or faces on a page that must be calm. **Book feels what the arm feels:** only the ribbons lift with speed.
- **Four-step sewn page:** two states (tried, known) are enough. **Ask the book with the wand:** collides with casting.
- **Ribbon by dragging:** F with 1-4 is quicker. **Ending sticking out of the book:** hides the hat and breaks in the hand.
- **Black rings, chevrons, numbers and a repeating wave along the line:** the technical diagram he refused.
