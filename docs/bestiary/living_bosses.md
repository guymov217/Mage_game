# Living bosses: how the story's bosses move the fight

Guy, 24 Dec: "I want the boss fights to be more dynamic, and the wizard not to simply stand in place and cast spells." And: "Do the
monsters feel active enough in the fights? Is it clear when they have died?" This file is the answer for the seven story bosses.
Each boss's puzzle stays in its own file; this one says why the player has to be somewhere else every few seconds, when it is safe
to draw, and how each boss falls. Numbers: `data/creatures/living_bosses.json`. No line of text explains any of it: the player reads
the floor and the body.

## The seven verbs

| Boss | Verb | Pressure | The opening, and what earns it | How the arena changes | Death |
|---|---|---|---|---|---|
| **Heart of the Pot** | **circle it** | lanes of roots break out from its foot along his line; thorns erupt round the trunk | a torn root makes it wrench its trunk round and hide the jar behind it; it cannot turn again for a while: walk round, break the glass, hit the heart. A root torn once is dead: the next must be another | 1: single lanes. 2: fans of three with gaps, thorn volleys. 3: two long roots sweep the floor like clock hands (jump them) | felled: the jar bursts, the trunk cracks over its roots and crashes across the hall |
| **Devouring Cloud** | **close in** | bolts march across the floor, hail falls round him, it eats whatever he throws | starved, it opens its eye, and a wall of hail falls round the calm under it: run in under the storm and cast from there; a spell from outside is lost in the hail | 1: the eye stands still. 2: gust lanes cut the hall, and the eye drifts, so he walks while he draws | rains out: it sinks, thins and falls as water, and its frozen kernel drops last |
| **The Open Tome** | **cross** | ink blots and lines; half of the hall is a page, and the book turns the page he stands on | cross the fold; the turning flings the red ribbon out of the leaves for a few seconds: burn it, and while the book is stuck strike its cover | 1: one turn at a time. 2: turns come one after the other with fans of ink; the loose leaf folds up as before | comes apart: spine and boards fall like boards, the pages drift down last |
| **Ink Whale** | **lead it** | its shadow runs after him under the floor, stops, and the stone bursts there | led under a lid he sealed himself, it rams its own head and is thrown out of the last open pool helpless | the player closes the pools; each closed one is also the trap. Later two hunts come in a row | goes stiff, comes down, and runs out over the floor as ink |
| **Moth Mother** | **take cover** | her lamp fills the whole hall with glare; scales fall, wings sweep lanes | behind a screen the glare passes; after it her flame is low and the shutter hangs open: step out and put water in (whom it caught in the open sees the flame only dip) | every screen saves him once and burns, a new one is spun elsewhere; later there are fewer, and two glares in a row | the lamp gutters, the threads let go, it crashes, and the moths flutter down |
| **Mirror Double** | **give ground** | it strides at him and cuts three or four times, each a sweep too wide to sidestep | a last cut that met only the floor holds its staff there and its glass turns nothing back: any direct spell cracks it; only then does it also stop to trace his phrase, with its old answer, the counter | lines of glass between the chases; the last phase chases with one cut more | freezes, cracks through and falls in shards; the staff topples after it |
| **Forgotten Lecturer** | **take your place** | every lesson rings one seat with chalk, and his ruler strikes the rest of the hall until it ends | only from the seat does he hear the answer to his lesson | 2 and 3: the seat changes in the middle of the lesson | crumbles to chalk dust; the cap floats down on it, and the easel falls over |

The table gives each boss's plain rule. The parts that vary it, up to the last stand, are in [boss_fights.md](../tech/boss_fights.md).

## The three beats

Pressure, then an opening earned by being in the right place, then a few seconds to draw. An opening lasts at least 3.4 s after the
player can be in place, which is time for a hand to draw and an orb to fly.

## The ground

`scripts/creatures/boss_ground.gd`. Every danger is one flat shape on the floor (lane, disc, ring, wedge, turning arm).

- **What is seen is what hurts.** The drawing, the blow and the tests ask the same function (`inside`). The rim of the shape lies whole
  on the floor from the first frame, its middle fills from the boss outward until the strike, points of the coming matter break the
  tiles, the boss coils (body) and creaks (sound).
- **Aim follows, then locks.** A followed danger tracks him until `lock` before the strike, then it stays. A walking player leaves every
  danger after the lock; the way out never needs more than a walk (2.1 m/s) for a player who is already moving, and a dash for one who stood.
- **Tells** are never under 0.6 s. Dangers whose way out is far (a page, a screen, a seat) grow their tell with the distance.
- **Mercy.** A blow of the ground throws him and takes voxels, and leaves him alone for 0.8 s; a man on the floor is not struck (for 5 s: he who cannot rise has lost) and
  nothing new is aimed at him until 0.5 s after he stands. A blow of the ground meets the trunk, never the legs he needs to answer it.
  In the story no boss blow leaves the trunk a wound that bleeds him to death.
  The blows land beside one another on his trunk (`rules.spots_m`), so that many of them never bore one hole clean through him.
- **He stays in sight.** What rises between the camera and the wizard stands at a fifth of its height there (`boss_ground_look.gd`, `_low`).
- **The tree's words can be read**: each line of the strip stays at least 0.8 s before his eyes (`acts.way.read_s`; not counted while he draws, when the
  strip is away), whatever comes next. Dangers are not said there: they glow on the floor.
- **The tree never leads him on past a free shot**: a line with room on every side that has been open for 0.8 s (`acts.way.give_s`) is promised from
  wherever he stands. The Tab page says "Leave the glowing lane" only while one glows under him.
- **The tree drinks** (`drink` in its `story` row): each root that strikes him makes the next one harder (25 % a time, three times at the
  most), and he sees it: the roots stand higher and their points turn from green to red. Stepping out of one danger that was meant for
  him empties it at once. So whoever never steps off the glowing floor loses most times, and one mistake costs what it did before.
  In exchange its lanes are a fifth narrower (`slim`) and warn a quarter of a second longer after their aim has locked (`warn_s`), and one that he does not see shows at the edge
  of his picture half a second earlier (`show_s`): he who steps off at once is not followed.
- **Heard and, when he looks elsewhere, shown at the edge** of his picture (boss_fights.md, "A danger he does not see").
- **Lumps.** What a blow knocks out of him lies on the floor for some seconds and can be fetched (boss_fights.md, "Getting back what was lost").
- **Cover** (`cover`): a glare is cast from a height, and the rays on the floor stop at whatever stands in them.
- The ground never strikes while the boss's own blow is on its way, while it holds him, or while the room fires.
- **Dash and jump** (`DuelDodge`) work in the academy's rooms as in a duel: a dash passes aimed bolts, a jump clears low roots.

## Between the blows

`scripts/creatures/boss_life.gd`. It shifts its weight, leans after him, draws back while he draws, starts at a spell that passes close,
coils before a blow, and hangs over while it is open. Drawn over the bodies, so no hit test and no push depends on it. Any creature can have one.

## Death

`scripts/creatures/boss_death.gd`. Its light flickers and goes out in 0.35 to 0.8 s, the body gives way in its own manner and to the side the last
blow sent it, across the player's view and never onto him; the matter that killed it stays on it; all dangers sink back at once; then
nothing moves. The ending page waits for it.

## The levels

The story has no choice of level: it plays at `tiers.story`, which is the normal level. The Master's trials play at `tiers.hard`: tells x 0.88
(never under the floor), blows x 1.25, rests x 0.75.

## Numbers to test (`tests/living_bosses.gd`, real key and mouse events)

- A wizard who draws every right answer and never takes a step loses to every boss.
- A scripted player who walks, with 0.3 s to react, wins with a fair part of his health.
- No danger needs more than a walk to leave (`no_way` 0).
- A boss does nothing for less than 15% of the fight.
- `tests/test_living_bosses.gd` holds the rules: the shapes, the openings, the deaths.
