# The academy tells you where to go

The player's report: the lobby is messy in terms of quests and stages, and the world should say where to go and whom to
talk to. `tests/guide_audit.gd` measured it. A fresh save met 42 things to use, 16 of them the same "Talk to the students",
nothing in the world that said which came next, and a journal with four lists and a dozen hotkeys on one page.

## One line of steps

`scripts/ordan/hub/academy_path.gd` reads the existing save and returns one next step. It stores nothing of its own.

1. The first lesson, at the Lab Tower's door.
2. The eight story chapters. Each has a person who asks for it: Nera, Liri, Lio, Teo, Orin, Arden, Fenn, Wynn.
3. A short class (one of the four seals) as a breather before chapters 2 to 5. It is offered only until that chapter is
   started, so an older save is never sent back.
4. The Rector, at the desk in the great hall. After the diploma: any seal still missing, then the creature trials at the Waystand.
   Then nothing: the academy is the player's.

A player who skipped the lesson and already has story pages is not sent back to it.

## Two strengths

**A new player is led by the hand** until the first chapter, The missing page, is read (`AcademyPath.newcomer()`): everything below.

**After that the academy steps back.** One small star, without a path, a ring, a beam or a light, hangs over the next person. If they are
beyond the court, it hangs in the doorway that leads to them. The porter stands easy and nobody calls out a line. The screen is empty. The journal's
first page still says what is now.

**Unless the player asks.** "Follow the star" in the journal ([F4], or [E] beside Bram) leads them to this one step as a new player is led. So does
picking a class there. Once the step is done, the guide steps back again.

## In the world

This is the full guide, for a new player or one who asked.


- **The gold star.** One, never more. It hangs over the person or door that matters, with a gold ring on the floor (and a thin shaft of light over a door or a corner).
  When that place is out of sight, the star waits at the next corner on the way and moves on as you come close.
- **The path.** Small gold inlays light up in the paving ahead of you, to the star. They stand still in the paving; you do not push them along.
  `scripts/ordan/hub/hub_walk.gd` finds the way over `data/hub_walk.json`, a half-metre map of where feet can go. The map is measured from the
  built academy by `tests/hub_walk_bake.gd`. `test_academy_guide` fails if the two part.
- **Bram, the porter.** He stands by the arrival arch with a lantern. He waves, mumbles and says one line, then points along the
  path. [E] beside him opens the journal, so it has a place in the world.
- **The person who needs you** waves when you come near and asks in one line. One button starts it.
- **Other pupils.** The four teachers in the court offer their own class by name. The other twelve groups wave and go on with
  their work without a prompt.

## On the screen

- One short line at the top left: the step and who or where. It dims after a few seconds. A small arrow at the edge only while the star is outside the view.
- The journal has four pages. The first is **now, next, done**. The others (chapters, creature trials, classes) are one key or
  click away. Every old hotkey still works on every page and in the court.

## The view

The crowns of the court's four trees dissolve between the camera and the player, and the one by the lab's door stands further from the way.

## Freedom

Nothing is locked by the guide. Every place, class and hotkey works at any time. Picking a class in the journal moves the star to it
until it is passed or the star is called back. Settings has "Guidance on / off". Off removes the star, the path, the porter's line and the screen
line, and gives all sixteen groups their class prompt.

Numbers: `guide.*` in `data/tuning.json`. Tests: `tests/test_academy_guide.gd`. A walk with real input: `tests/guide_walk.gd`.
