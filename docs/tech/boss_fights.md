# The seven story bosses: length, danger and what each asks

Guy, 24 Dec 2026: the boss fights must not be too short, and must be challenging, fun and unique. How the ground, the bodies and the
deaths work: [living_bosses.md](../bestiary/living_bosses.md). This page holds the numbers and the plan.

## How it is measured

`tests/living_bosses.gd`, headless, in the story's own room, against the real AI, with real key and mouse events and real glyphs.

- **right**: he knows the fight, sees a danger 0.3 s after it opens, walks, dashes, and hits what he aims at. The shortest win.
- **learns** (5 seeds): he knows the fight, but sends 35% of his spells wide, rests 0.2 to 0.9 s between two, forgets one dash in four,
  and answers an attack late the first times he meets it (0.5 s, then 0.4 s, then 0.3 s from the third time on).
- **still** (3 seeds): he draws every right answer and never takes a step.

## Before and after

W won, L lost; seconds. Both halves are played by the same three players, so they compare like with like.

| Boss | right | learns, seeds 1 to 5 | still |
|---|---|---|---|
| Heart of the Pot, before | W 40 | W 46, L 33, 20, 32, 47 | L 32, 30, 30 |
| Devouring Cloud, before | W 40 | W 29, 23, L 36, 35, W 22 | L 72, 81, 24 |
| The Open Tome, before | W 20 | L 35, 16, W 26, 22, L 24 | L 12, 15, 19 |
| **The Open Tome, after** | W 103, L 176, W 106 | W 113, 108, L 102, W 100, 106 | L 12, 15, 21 |
| Ink Whale, before | W 66 | W 41, L 73, W 38, 37, 39 | L 36, 35, 34 |
| Moth Mother, before | W 18 | W 17, L 22, W 20, 21, 22 | L 12, 11, 17 |
| **Moth Mother, after** (being measured again) | W 137, 130, 119 | W 128, L 125, 144, 125, 120 | L 42, 41, 62 |
| Mirror Double, before | W 28 | W 24, L 23, 22, 36, 19 | L 34, 31, 32 |
| Forgotten Lecturer, before | L 69 | L 76, 34, 43, 29, 27 | L 14, 17, 17 |

Before, every fight was too short, and five of them asked one question three times.

## No dead ends

Every part can be won with the schools the rooms up to that boss have shown him (`hints` in `encounters.json`), and
`tests/test_boss_acts.gd` plays each part with those alone. A school the Mirror Double wears is fresh again as soon as he has sent two
others. The Lecturer asks only schools from that list.

## In this fight you ...

1. **Heart of the Pot**: run round a tree, because it turns its heart away from you.
2. **Devouring Cloud**: feed it: what it swallows decides how low it hangs and when it bursts.
3. **The Open Tome**: choose which half of the floor to give up, and burn the page it has just thrown down there.
4. **Ink Whale**: are the bait: where you stand is where it breaks through, so you make it break its own head.
5. **Moth Mother**: live in shadows: hide from her light, put out the candles she feeds on, then walk with the last shadow.
6. **Mirror Double**: may not repeat yourself: it gives your own last spells back, and only its missed lunge holds it still.
7. **Forgotten Lecturer**: sit an exam: the right spell, from the right seat, before the chalk runs out.

## The phases planned

Each phase changes the arena, the attacks and the way it is hurt. The last stand asks for everything he has learned, once.

| Boss | 1 | 2 | 3 | Last stand |
|---|---|---|---|---|
| Heart of the Pot (60 to 90 s) | roots drink: tear three, each on another side | it hides the jar behind its trunk, hedges grow: round it, break the glass | the heart is bare, two roots sweep like clock hands: jump, and hit it | it closes its crown over the heart: burn the crown open while all its roots strike |
| Devouring Cloud | starved, it opens its eye: into the calm under it | it hangs too high: feed it earth or water until its weight brings it down | two clouds that share one hunger: let one eat, strike the other | it eats the hail wall itself and closes in: overfeed it from the calm |
| The Open Tome | cross the fold, burn the ribbon, strike the binding | torn pages stay on the floor and take the room away: burn them | the boards clap shut at him: lure it over the fold, wedge a stone between them | pages turn on both sides in turn, the ribbon out all the time |
| Ink Whale | hunted: bait it under a sealed lid | the lids crack, it leaps through them: bait it into the wall | the floor floods: islands of stone only, ice makes a new one | it circles the last island: seal its way out as it passes |
| Moth Mother | shutters closed: shade, then crack the glass while she is low | the flame: two glares in a row, wings sweep, shade, then water | ember: she is dark and hunts from above; candles feed her: put them out | she burns up all she has: one screen, and its shadow turns with her |
| Mirror Double | its chase: give ground, strike it while its staff is stuck | panes of glass cut the hall: its own lunge has to break them | it plays his last spells back: only a school he has not used cracks it | two reflections, one casts no shadow: only the true one gets stuck |
| Forgotten Lecturer | lesson and seat | the seat changes in the middle of the lesson | he rubs out half of the board: remember the lesson | the examination: every lesson once more, faster, seat to seat |

## Getting back what was lost

A fight twice as long needs a way back up, and it has to be a decision. **What a blow knocks out of him lies on the floor.** Every blow
of a story boss throws a lump of his own voxels about three metres on, and it glows there for some seconds. If he walks over it, it goes
back into the hole it came from and gives back most of what that blow took. So he has to choose: back into the danger for it, or on with
the fight. He who stands still never gets one, and nobody gets back more than he lost. No drops, no potions and no number on the screen.
Rules and numbers: `rules.lump` in `living_bosses.json`.
