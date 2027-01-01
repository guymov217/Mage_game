# The spellbook in the empty hand

Guy, 1 January 2027: in every kind of battle, yes. A real book in the other hand with up to four of the player's own
spells. Not a limit: every other symbol he knows still works. No list of symbols on the screen. Until the four favourites
(coloured ribbons, approved the same day) are joined in, the rule below chooses.

## What the player does

| Key | |
|---|---|
| F held (left shoulder on a pad) | opens it, held up close |
| let go | it stays beside him, lower, on that page, until the spell on it has left his wand |
| F again | put away; it opens next time where he left it |
| wheel (pad: left, right) | leafs, as long as it is open |
| the empty hand's button | the Ward: the book is gone in the same step, and lowering the Ward gives the same page back |
| Esc | lets the mouse go, and puts the book away |

He can walk, dash, jump, draw and fire with it open; coming down from his own leap, even when it stings his shins
(`res.fall`), shuts nothing. **The price: no Ward while he reads.** A blow, a push, a fall, a grip,
ice, sleep or a lost hand claps it shut; a page flies out of it and he has lost his place. One hand left: no book.

It is told once, in the first story chapter, after two drawings in a row came to nothing (`book_after` in
`data/creatures/trial_guidance.json`), and never if he has opened it himself. F stands in the practice court's line of keys
and on the page behind Tab in the campaign. Nothing about it is ever on the battle screen.

## Which pages

`glance_pages.gd`, `pages(caster)`, and nowhere else. First the spells he has really cast: those he has named himself, then
the latest. Blank pages left over: symbols he has been taught (`StoryGlyphs.known`, and what the first chapter explained to
him), each as a plain Bolt, the last taught first. Nothing cast and nothing taught: the four symbols of the first lessons
(Fire, Water, Earth, Air), so that the book is never empty. Otherwise never a symbol he was not taught; never one the room has
banned or this caster cannot read. Chosen favourites are a third source in front of these, in this function. It reads the
saved rows through `Grimoire.handy`, which stops at four: opening the book with a full grimoire costs no frame.

## What is on a page

The drawing is one line, so there is ONE red dot, on the first symbol, where the pen goes down. A faint dotted way leads over
the gutter to the second symbol ("Pause": stop there a moment), and a red arrow goes on from the last symbol's end the way the
ending is drawn (`EndingHelp.TAIL`, the same for every book that draws one). A single symbol has the second page to itself and
its name the first. Each of these is a function of its own in `held_volume.gd` (`_draw_sign`, `_draw_start`, `_draw_link`,
`_draw_arrow`, `_board_cells`, `_spine_cells`, `_leaf_cells`, `_scrawl_cells`), to be given another look.

His open hand gives way to one that holds the book: the palm under the spine, four fingers behind the cover, the thumb on the
page (`_hold`, drawing only; `book.grip`, `book.arm_mark`). His own hand is back the moment the book is shut.

## The parts

* `scripts/ordan/book/off_hand_book.gd`: one on every duellist's body, the referee's. Open or not, why it was shut, and
  the arm's mark (meta `ord_book`, read by `Wizard.drive_input`). It runs only while the book is open. It holds no page.
* `scripts/ordan/book/combat_glance.gd` ("QuickBook"): one per screen, the reader's. Keys, page, leafing. Not on a server.
* `scripts/ordan/book/held_volume.gd`: the book itself, built when first needed. Its reader's pages face his own camera.
  Anybody else sees covers, and over his shoulder two pages of scribble. No weight, no collision, no shadow.
* `OrdanHud._not_over`: the name of a spell ("Fizzled ...") is never written over the open pages.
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

`book.*` in `data/tuning.json`. Tests: `tests/test_combat_glance.gd`. Pictures and film: `tests/film_book.gd`. The recording of a match: `tests/test_duel_full_replay.gd`.

The same duel: `-- --probe film_book same [bare|read]` (headless, each run a process of its own) prints both bodies, the lost
voxels and the log once a second for 12 s of a ranked duel against a bot. With shut books and with none at all the output is
equal to the last digit; with a book opened and put away at set seconds two runs are equal to each other. Inside one process two
duels of one seed differ a little with or without a book (`test_duel_match.test_the_same_seed_gives_the_same_round_log` is red
on the base too), so that is not the yardstick.
