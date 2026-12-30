# Eight ordinary fights that go on

Guy, 25 Dec: fights are to be challenging, fun and unique, the wizard has to move, no creature is a statue and it is clear when it
dies. Eight ordinary fights of the story were over in two to seven seconds: one right answer and the creature was gone. They now last 30 to 45
seconds with a player who plays well. No creature has more health for it. The first right answer opens the rest of the fight, and each rest
is of another kind. What was measured before and after: [boss_fights.md](../tech/boss_fights.md), "The eight ordinary fights".

| Stage (from 0) | Creature | What the first answer opens | What he does | How it ends |
|---|---|---|---|---|
| 2 | **Library crane** | the leaves of its book slide off the shelves, two and three at a time, one after another edge-on across the place where he stands, each folding into another shape; the last three are cranes that fly in line, wing by wing, down three strips | sorts them: fire where it catches, opens a box, steps between two wings | the last page burns out |
| 5 | **Root Lurker** | cut, it goes under the floor and runs at him there, only its crest of leaves above the boards; later its runs leave thorn hedges, and the last time it closes a ring round him with one gap and bursts up in the middle | keeps off its line, or strikes the crest: then it comes up dazed and bare | the fifth cut is the last |
| 8 | **The two mirrors** | they fly to two sides of him and whirl, and a knee-high ray between them goes round like a clock's hand; the last one sends its light from splinter to splinter | jumps the ray or walks round with it, slows it with frost, breaks the stones the light would turn at | each loses its outer facets once, then shatters |
| 17 | **Mana leeches** | the vault's ink rises three times, and each time another part of the hall stays dry: one half, an island, a strip | finds the dry floor and strikes them in the ink with lightning, which runs through all of it (through him too) | the brood is spent and the ink runs off |
| 22 | **Glyph moths** | the flock writes: every moth goes down one line of a figure drawn round him; more hang in their silk and hatch, one at first and then two at a time | steps out of the figure; one in its dust loses only the dust to a spell, so he burns them where they rest, their dust spent; fire on the silk only wakes the one in it | the last wings burn |
| 26 | **Wandering Echo** | broken, it winds itself up and runs the way he has just gone, and every step he took rings again; later there are two behind him, then faster | keeps walking and never turns back into his own way; a spell shortens its run | the fourth break |
| 28 | **Alchemy Toad** | it leaps at him from across the hall, and what it has brewed decides what the landing does: fire stays, frost runs out in waves, the last boils | is not where the shadow is; when it is out of breath, goes in | the last brew runs out and its head is hit |
| 31 | **The Bell** | it comes off its beam and rolls through the hall on its rim; whatever stops it makes it toll | lets it roll past, stands between the rings; struck while it takes its run it loses its count and lies down sooner | three cracks, the third goes through |

## How it is built

`scripts/creatures/courses/course.gd` is the base, with one file per creature beside it and one row per creature in
`data/creatures/living_fights.json`. `CreatureDirector` opens a course when the fight is the story's own page (`fights` in the row
file: creature and stage), and asks it five things:

- `falls(a)`: it would fall now. True: it does not, the fight goes on.
- `drives(a, dt)`: true while the course moves the body itself; the creature's own brain waits.
- `guards(a)`: true while a blow only chips it, as a boss's puzzle part is chipped.
- `took(a, ...)`: a spell met it, and the course has answered.
- `tick(dt)`, `sent(ev)`: every step, and every spell he sends.

What strikes him is the bosses' own ground (`boss_ground.gd`, [living_bosses.md](living_bosses.md), "The ground"): what is seen is what
hurts, a walk leaves every danger after its aim has locked. A body that comes with its blow (a wing, a crest, the bell) does not strike by itself:
its strip strikes at the moment the body reaches him (`sweep`), and the body goes through him without grinding him (`ghost`).

The Master's room, practice, the hard page, co-op and lessons keep the plain creature. A test that wants the plain creature on a story
page sets the meta `plain`.
