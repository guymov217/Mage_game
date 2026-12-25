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

| Boss | right | learns, seeds 1 to 5 | still | out of range |
|---|---|---|---|---|
| Heart of the Pot, before | W 40 | W 46, L 33, 20, 32, 47 | L 32, 30, 30 | |
| **now** | W 71, 48, 62 | W 128, 75, 197, 182, unfinished at 300 | L 37, 38, 38 | one 48 (60 to 90 is meant); a slow hand goes round and round |
| Devouring Cloud, before | W 40 | W 29, 23, L 36, 35, W 22 | L 72, 81, 24 | |
| **now** | L 93, W 90, 99 | W 91, 96, 88, 112, 122 | L 39, 51, 38 | |
| The Open Tome, before | W 20 | L 35, 16, W 26, 22, L 24 | L 12, 15, 19 | |
| **now** | W 94, 100, 81 | L 146, 137, 132, W 114, 97 | L 20, 24, 15 | one 81 |
| Ink Whale, before | W 66 | W 41, L 73, W 38, 37, 39 | L 36, 35, 34 | |
| **now** | W 118, 194, 99 | W 96, 81, 118, L 129, W 98 | L 43, 43, 31 | one 194 |
| Moth Mother, before | W 18 | W 17, L 22, W 20, 21, 22 | L 12, 11, 17 | |
| **now** | L 121, W 154, 140 | L 120, W 131, L 96, W 117, L 220 | L 58, 39, 48 | one 154, one 220; the right player lost one |
| Mirror Double, before | W 28 | W 24, L 23, 22, 36, 19 | L 34, 31, 32 | |
| **now** | W 80, 77, 79 | W 80, 92, L 93, 94, 113 | L 38, 36, 37 | about 11 s under 90 for the right player |
| Forgotten Lecturer, before | L 69 | L 76, 34, 43, 29, 27 | L 14, 17, 17 | |
| **now** | W 85, 76, 115 | W 75, 119, 118, L 172, W 101 | L 16, 17, 17 | 85 and 76 are under 90 |

Meant: the right player wins in 90 to 150 s (the Pot, the first boss: 60 to 90), the learner wins at least two of five, and who stands
still loses. Since the "before" runs the scripted player has got a player's gaze and dashes no longer drive him into walls.

**Was he warned?** Blows the learner took, and how many had their warning in his picture; the rest were shown at the edge of the picture,
or only heard.

| Boss | normal gaze: blows, in picture, edge, heard only | never looks off the body (seeds 1 to 3) | his fights then |
|---|---|---|---|
| Heart of the Pot | 73, 70, 1, 2 | 40, 26, 10, 4 | W 106, 149, 180 |
| Devouring Cloud | 36, 31, 5, 0 | 21, 10, 11, 0 | W 113, L 90, W 117 |
| The Open Tome | 68, 59, 6, 3 | 32, 10, 21, 1 | W 103, 102, 102 |
| Ink Whale | 38, 35, 3, 0 | 12, 12, 0, 0 | W 86, 110, 80 |
| Moth Mother | 44, 35, 8, 1 | 15, 9, 5, 1 | W 116, 117, 154 |
| Mirror Double | 37, 31, 6, 0 | 18, 17, 1, 0 | L 79, W 81, L 109 |
| Forgotten Lecturer | 38, 34, 4, 0 | 23, 9, 14, 0 | W 82, 106, 98 |

Every danger is heard as it opens, those in "heard only" too; the edge shows one danger at a time, the one that strikes first.

Before, every fight was too short, and five of them asked one question three times.

## A slow hand keeps what it has done (the Heart of the Pot)

Guy, 25 Dec. Once he has broken its jar and the glass has grown back before he reached the heart, that glass is a thin skin with
amber seams: as soon as the next root is out it bursts by itself. A crown of thorns that has burnt does not close again before the
next blow on the heart. Roots he has torn out stay counted. And each time it drinks again before he has broken the glass, the next
thirst is 4 s longer (three times at most, `dry_s`): this is where a slow player lost most of his time. He still has to tear a root out and go round it. A blow on the heart
makes everything whole again (`heart_acts.gd`: `thin`, `regrown`, `struck`, `outlasted`).

The learner, seeds 1 to 12, each fight in a run of its own:

| | won | mean | longest |
|---|---|---|---|
| before | 11 of 12 | 101 s | 229 s |
| **now** | 11 of 12 | 88 s | 135 s |

It is no easier to win, and nobody goes round and round any more. (Older figures from several seeds in one run are too harsh: the
scripted player's dash clock went over from one fight to the next, so he could not dash at first. `living_legs.gd` resets it now.)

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

## The parts of each fight

Every part changes the arena, the attacks and the way the boss is hurt. The last one asks for everything he has learned, once. Each
boss's parts live in a file of their own (`scripts/creatures/*_acts.gd`), its numbers under `acts` in `living_bosses.json`.

| Boss (file) | The parts |
|---|---|
| Heart of the Pot (`heart_acts`) | **1** one root torn out lets it thirst: round the trunk, break its jar, hit its heart. **2** it drinks through two roots, and thorn hedges grow from its trunk: round them, over them, or through them with fire. **Last** it closes a crown of thorns over its bare heart while its roots sweep: burn the crown open |
| Devouring Cloud (`storm_acts`) | **Eye** starved, it opens its eye in a wall of hail: only from the calm under it does steam reach its heart. **Heavy** it hangs too high: stone and water in its belly drag it down, and then whatever burns bursts it. **Twins** two of it share one hunger: what one eats springs the other's eye open. **Last** it draws its hail in over itself, and the calm shrinks: from inside, make it eat until it bursts |
| The Open Tome (`tome_acts`) | **Read** it turns the half of the hall he stands on, and its ribbon flies out: burnt, the book jams. **Pages** torn leaves stay where they fell and strike whoever steps on them: they burn, and light one another. **Clap** its boards clap shut over him: a stone between them holds them open. **Last** both sides in turn, then one more clap |
| Ink Whale (`whale_acts`) | **Lid** led under a lid he sealed, it breaks its head on it. **Leap** its lids burst and it leaps over him: with a wall close behind him it hits that. **Flood** the hall is full of ink with islands of stone, and it breaks each one it comes up under: ice he makes himself holds. **Circle** it swims round the last island: ice in its way stops it |
| Moth Mother (`moth_acts`) | **Glass** her glare heats her shutters: only just after it does stone crack them. **Flame** she burns twice in a row: two screens, then water on the wick. **Candles** an ember: her moths carry fire to her from the candles, so he puts those out. **Last** she burns up all she has and flies round the one great screen: its shadow turns with her |
| Mirror Double (`prism_acts`) | It is open only while its staff is fast in the floor, after a chase whose last cut met nothing. **Chase** give ground, then strike. **Panes** glass cuts the hall and saves its blade: he stands so that it cuts through its own panes. **Echo** it wears the colours of his last spells and gives those back: another school cracks it. **Twins** two close in, and one throws no shadow |
| Forgotten Lecturer (`exam_acts`) | **Lecture** one glyph, one seat. **Move** two glyphs, and a new seat in the middle of the lesson. **Memory** two at once, and he rubs them out: by heart, each from its own seat. **Repeat** what he answered before, faster. **Final** one of two glyphs, and the other one comes for him |

## No trick ends a fight, and none ends the player

- **A ward is no hiding place.** The Mirror's cut (`ward_k`) breaks the ward he holds. The ward is seen to run out while the cut is
  still being announced, and what goes through it is `rules.ward_through` of the blow.
- **Hurt legs are felt, and do not end him.** In the story's boss fights a cut spine leaves him `rules.cord_least` (0.7) of his legs, and
  a leg broken through becomes a cracked one. He walks at 2.0 m/s whole, 1.64 with a cut spine, 1.86 on a cracked leg and 1.54 with both;
  before, he crawled at 0.6 for the rest of the fight. Every warning grows by as much as he is slower. The Master's trials spare him nothing. The parts of a fight belong to the story: in the Master's trials and in lessons a boss keeps its older, shorter plan.
- **The wall lets him go.** A dash stops before a wall (`docs/tech/duel_core.md`, "The dash at a wall"). `boss_ground._off_the_wall` is
  the last resort for a blow that throws him into one.

## A danger he does not see

He looks up at a body over him, and the floor under him is about to strike. Three things answer that:

- every danger is heard as it opens, from its own side (`rules.warn_sound`, by its look);
- the points of the coming matter stand out of the floor along its whole rim;
- when he stands in a danger that strikes within `rules.edge.show_s` and none of it near him is in his picture, points of its matter
  rise at the edge of the picture, from the side it lies on (`boss_edge.gd`). One danger at a time, the one that strikes first, no
  words, and nothing the moment he sees it.

`tests/living_eyes.gd` gives the scripted player a player's gaze: on the fight and the floor, up only for what leaps, at his mark only to
send. Of every blow he takes it asks: was its warning in his picture for 0.2 s of the last second? `LOOK=body` is the worst case: he
never takes his eyes off its body.

## Getting back what was lost

A fight twice as long needs a way back up, and it has to be a decision. **What a blow knocks out of him lies on the floor.** Every blow
of a story boss throws a lump of his own voxels about three metres on, and it glows there for some seconds. If he walks over it, it goes
back into the hole it came from and gives back most of what that blow took. So he has to choose: back into the danger for it, or on with
the fight. He who stands still never gets one, and nobody gets back more than he lost. No drops, no potions and no number on the screen.
Rules and numbers: `rules.lump` in `living_bosses.json`.
