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

## The compass (Guy, 25 December 2026)

He asked for a compass at the top that points to the next task, only while there is one, in place of the star, the path and the arrow.

`class_guide.gd` draws it, `academy_guide.gd` knows where it points. It is a strip at the top centre of the screen: the way to turn, the task's
name, and how far. When the goal is behind a building it points at the next corner of the way (`hub_walk.gd` over `data/hub_walk.json`, a
half-metre map of where feet can go, measured from the built academy by `tests/hub_walk_bake.gd`).

- **Only in the academy, only while there is a task.** The story is led up to the diploma. After it there is no compass, until the player picks a
  place on the map or a class in the journal.
- **Nothing in the world.** No star, ring, beam, path or arrow is hung or laid there.
- **A sign over what can be used** (`hub_signs.gd`): an icon, with the name when near. The one who matters now carries the story's mark.

## In the world

- **Bram, the porter.** He stands by the arrival arch with a lantern. He waves, says one line to a new player, then points along the
  way. [E] beside him opens the journal.
- **The person who needs you** waves when you come near and asks in one line. There is one answer: one button starts it, and one goes back.
- **Classes are optional** and named by what happens in them. They are in the journal and at the four teachers in the court. The other groups go on
  with their work without a prompt.

## On the screen

- **The prompt** (key, name, what is offered) stands beside the person or thing it belongs to, never on the player's own back: right of it, else left, else above
  (`HubUI.beside`). It keeps clear of the player's body, of what somebody is saying, of the compass and of every other person near enough to be taken for its owner; a small corner of the plate points at the one it belongs to. It stays on its side while the view sways. `tests/test_prompt_beside.gd`. A quiet dark plate no bigger than its words backs it (`hub.prompt_plate_a`).
- The journal has four pages. The first is **now, next, done**. The others (chapters, creature trials, classes) are one key or
  click away. Every old hotkey still works on every page and in the court, but M is the map outside the Classes page.

## The view

The crowns of the court's four trees dissolve between the camera and the player, and the one by the lab's door stands further from the way.

## The map

**M** (**View** on a pad) opens and closes a parchment sheet anywhere the player walks in the academy; Esc and B close it too. It is also in the pause menu and at the foot of the journal's first page. There is no minimap: the compass leads. In the journal M turns to the map, except on the Classes page, where M is still the library masterclass that page names.

- **The plan** is drawn from `data/hub_walk.json`, the floor as measured, so it follows the building. A drawing with the building's own roof stands on each of the 14 landmarks. The academy has one floor; the steps to the Great Hall are ruled across.
- **Marks.** The player's red arrow with their facing, the goal with the dashed way to it, and the teachers and givers as small figures. A blue figure has something for the player now, a pale one's chapter is not open yet, and a check is done. A badge tells the kind of place: classes, story, duel, practice, the library, look and wand. The legend names them all.
- **Choosing.** Mouse, arrow keys or WASD, d-pad or left stick. The side of the sheet says what is done at the place. Enter, A or a click folds the map and turns the compass there (`academy_guide.visit`), also with the guidance off. At the place it goes back to the story; for a person, once the player walks on. The map opens on the current goal, so M and Enter mean "lead me". It never moves the player: the longest walk between two places is about 43 s, and from the arrival arch 33 s.
- **Safety.** Opening lets go of a stroke and of the walk keys, and no key or click reaches the academy until the sheet has folded (`guide.map_open_s`). It does not open over a menu, the book, a loading page or once an opponent is found, and it folds when one is found. Ways keep off the duel and training circles, so following the compass never joins a queue.
- **Learning it.** Bram says it once to a new player, after the first greeting, and never after the first chapter or once the map has been opened.

Code: `academy_places.gd` (the list and the states), `academy_map.gd` (the sheet), `academy_map_ink.gd` (the drawing). `test_academy_map` fails when a spot, an arrival, a tower or a circle lies in no place of the list, when a place has no walk to it, or when a text does not fit in one of the 16 languages. `tests/map_sheet.gd` draws the sheet alone in any language.

## Freedom

Nothing is locked by the guide. Every place, class and hotkey works at any time. Picking a class in the journal turns the compass to it
until it is passed or the story is called back. Settings has "Guidance on / off". Off removes the compass and the porter's line, and gives all sixteen groups their class prompt.

Numbers: `guide.*` in `data/tuning.json`. Tests: `tests/test_academy_guide.gd`. Walks with real input: `tests/guide_walk.gd`, and `tests/lobby_walk.gd`
(the compass still, the push into a passer-by, the way to the one who asks, one answer; and the court without a task).
