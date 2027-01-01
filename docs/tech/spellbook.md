# The spellbook in the empty hand

Guy, 1 January 2027: in every kind of battle, yes. A real book in the other hand with up to four of the player's own
spells. Not a limit: every other symbol he knows still works. No list of symbols on the screen. Choosing the four by hand
waits for his approval of pictures; until then the rule below chooses.

## What the player does

| Key | |
|---|---|
| F held (left shoulder on a pad) | opens it, held up close |
| let go | it stays beside him, lower, on that page, until the spell on it has left his wand |
| F again | put away; it opens next time where he left it |
| wheel (pad: left, right) | leafs, as long as it is open |
| the empty hand's button | the Ward: the book is gone in the same step, and lowering the Ward gives the same page back |
| Esc | lets the mouse go, and puts the book away |

He can walk, dash, jump, draw and fire with it open. **The price: no Ward while he reads.** A blow, a push, a fall, a grip,
ice, sleep or a lost hand claps it shut; a page flies out of it and he has lost his place. One hand left: no book.

It is told once, in the first story chapter, after two drawings in a row came to nothing (`book_after` in
`data/creatures/trial_guidance.json`), and never if he has opened it himself. F stands in the practice court's line of keys
and on the page behind Tab in the campaign. Nothing about it is ever on the battle screen.

## Which pages

`glance_pages.gd`, `pages(caster)`, and nowhere else. First the spells he has really cast: those he has named himself, then
the latest. Blank pages left over: symbols he has been taught (`StoryGlyphs.known`, and what the first chapter explained to
him), each as a plain Bolt, the last taught first. Never a symbol he was not taught, one the room has banned, or one this
caster cannot read. Chosen favourites would be a third source in front of these two, in this function.

## The parts

* `scripts/ordan/book/off_hand_book.gd`: one on every duellist's body, the referee's. Open or not, why it was shut, and
  the arm's mark (meta `ord_book`, read by `Wizard.drive_input`). It runs only while the book is open. It holds no page.
* `scripts/ordan/book/combat_glance.gd` ("QuickBook"): one per screen, the reader's. Keys, page, leafing. Not on a server.
* `scripts/ordan/book/held_volume.gd`: the book itself, built when first needed. Its reader's pages face his own camera.
  Anybody else sees covers, and over his shoulder two pages of scribble. No weight, no collision, no shadow.
* `CasterInput`: `read_book(event)` takes the keys (signals `book_key`, `book_leaf`), `book(open)` is the virtual
  controller's (`book_asked`), `off_hand` says the empty hand's button went down. Where no QuickBook listens (the
  academy's halls, where F is "use") the keys are left alone.

Installed beside the Ward and the dash: `DuelMatch._duellists` (local, ranked, casual, friends, open arena, bots, School
Lab rooms), `OpenArena.restore` (a new body), `CreatureDirector.open` (campaign fights and bosses), `SpellPractice`, `SpellLab`.

## The wire (duel protocol 17)

* To the host: `DuelCommands.BOOK`, one more input op after `HAT`: `(BOOK, 1 or 0, 0)`, open or put away.
* From the host: `"book": true` in a fighter's pose, only while it is open. Missing means shut.
* Which page is on nobody's wire. A guest's own screen shows the book at once; the host's word settles it after at most
  `book.confirm_s`.

## Numbers

`book.*` in `data/tuning.json`. Tests: `tests/test_combat_glance.gd`. Pictures and film: `tests/film_book.gd`.
