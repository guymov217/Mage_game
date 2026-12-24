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
  click away. Every old hotkey still works on every page and in the court, but M is the map outside the Classes page.

## The view

The crowns of the court's four trees dissolve between the camera and the player, and the one by the lab's door stands further from the way.

## The map

**M** (**View** on a pad) opens and closes a parchment sheet anywhere the player walks in the academy; Esc and B close it too. It is also in the pause menu and at the foot of the journal's first page. There is no minimap: the star leads, and the screen stays clear. In the journal M turns to the map, except on the Classes page, where M is still the library masterclass that page names.

- **The plan** is drawn from `data/hub_walk.json`, the floor as measured, so it follows the building. A drawing with the building's own roof stands on each of the 14 landmarks. The academy has one floor; the steps to the Great Hall are ruled across.
- **Marks.** The player's red arrow with their facing, one gold star with the dashed way to it, and the teachers and givers as small figures. A blue figure has something for the player now, a pale one's chapter is not open yet, and a check is done. A badge tells the kind of place: classes, story, duel, practice, the library, look and wand. The legend names them all.
- **Choosing.** Mouse, arrow keys or WASD, d-pad or left stick. The side of the sheet says what is done at the place. Enter, A or a click folds the map and sends the star (`academy_guide.visit`), also with the guidance off. At the place the star goes back to the story; for a person, once the player walks on. The map opens on the current goal, so M and Enter mean "lead me". It never moves the player: the longest walk between two places is about 43 s, and from the arrival arch 33 s.
- **Safety.** Opening lets go of a stroke and of the walk keys, and no key or click reaches the academy until the sheet has folded (`guide.map_open_s`). It does not open over a menu, the book, a loading page or once an opponent is found, and it folds when one is found. Ways keep off the duel and training circles, so following the star never joins a queue.
- **Learning it.** Bram says it once to a new player, after the first greeting, and never after the first chapter or once the map has been opened.

Code: `academy_places.gd` (the list and the states), `academy_map.gd` (the sheet), `academy_map_ink.gd` (the drawing). `test_academy_map` fails when a spot, an arrival, a tower or a circle lies in no place of the list, when a place has no walk to it, or when a text does not fit in one of the 16 languages. `tests/map_sheet.gd` draws the sheet alone in any language.

## Freedom

Nothing is locked by the guide. Every place, class and hotkey works at any time. Picking a class in the journal moves the star to it
until it is passed or the star is called back. Settings has "Guidance on / off". Off removes the star, the path, the porter's line and the screen
line, and gives all sixteen groups their class prompt.

Numbers: `guide.*` in `data/tuning.json`. Tests: `tests/test_academy_guide.gd`. A walk with real input: `tests/guide_walk.gd`.
