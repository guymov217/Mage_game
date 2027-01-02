# The spellbook in the empty hand

Guy, 1 January 2027: in every kind of battle, yes. A real book in the other hand with up to four of the player's own
spells. Not a limit: every other symbol he knows still works. No list of symbols on the screen. Four coloured ribbons, which he
puts in himself in the academy's book, say which four. It is the academy's book: one model, one painter, one way a symbol is drawn.

## What the player does

| Key | |
|---|---|
| F held (left shoulder on a pad) | opens it, held up close |
| let go | it stays beside him, lower, on that page, until the spell on it has left his wand |
| F again | put away; it opens next time where he left it |
| wheel (pad: left, right) | leafs, as long as it is open |
| F held and 1 to 4 | opens at that ribbon, first to last |
| the empty hand's button | the Ward: the book is gone in the same step, and lowering the Ward gives the same page back |
| Esc | lets the mouse go, and puts the book away |

Its size is his choice: "Book size" in the settings, Small, Medium or Large (0.85, 1, 1.2 of `book.size`; `book_size.gd`, saved as
`settings.book_size`). On his own screen alone, and at once; everybody else sees every book in the one size.

He can walk, dash, jump, draw and fire with it open; coming down from his own leap, even when it stings his shins
(`res.fall`), shuts nothing. **The price: no Ward while he reads.** A blow, a push, a fall, a grip,
ice, sleep or a lost hand claps it shut; a page flies out of it and he has lost his place. One hand left: no book.

After a fall it opens again the moment he stands with both hands whole and his flight is over (`Knockback.flights`; never
`Fighter.thrown_t`, which nothing in a duel counts down).

It is told once, in the first story chapter, after two drawings in a row came to nothing (a blurred spell that still worked is
none; `book_after` in
`data/creatures/trial_guidance.json`), and never if he has opened it himself. F stands in the practice court's line of keys
and on the page behind Tab in the campaign. Nothing about it is ever on the battle screen.

The digits are the book's only while F is down (`CasterInput.read_book`, asked before anything else; a guest's through
`DuelCommands.input`). In a fight nothing else uses them but the School Lab, where 1 to 3 choose the target: without F they still do
(`test_book_ribbons.test_the_labs_digits_are_its_own`). In ranked play, the exams and the boss rooms they were free.

## Four ribbons

In the open book (`ribbon_view.gd`, `page_view.gd`), on the page of a spell he has discovered:

| | |
|---|---|
| the ribbon over the page (pad: X) | puts one in, or takes it out |
| 1 to 4 | its ribbon to that place; whose place it was changes with it, so the other two keep their keys |
| a line of the list, dragged | to that one of the four places, the same way |
| pad: shoulders | one place up or down |
| a fifth | the book asks which of the four comes out: a click, a digit, or "Not now" |

The four stand first in the list. They are kept in the profile (`Grimoire.ribbons`, `set_ribbons`, key `grimoire_ribbons`: the
spells' keys in order) and never trusted when read: unknown, tried but never cast, twice, more than four, or a spell the game no
longer has: no ribbon, and the next one moves up. A save from before has none. A name or a ribbon changed while a court stands is
told to the book in his hand (group `ordan_quick_book`, `renew`).

B or F opens the same book in the friends' waiting room (`queue_view.gd`, `open_book`), on a dark desk in a viewport of its own. It
shuts when the room goes on.

## Which pages

`glance_pages.gd`, `pages(caster)`, and nowhere else. First the ribbons, in their order. Room left: the spells he has really cast,
those he has named himself, then the latest. Still room: symbols he has been taught (`StoryGlyphs.known`, and what the first chapter
explained to him), each as a plain Bolt, the last taught first. Nothing cast and nothing taught: the four symbols of the first
lessons (Fire, Water, Earth, Air), so that the book is never empty. Otherwise never a symbol he was not taught; never one the room
has banned or this caster cannot read: then the next ribbon has its page, and the ribbon itself waits in the profile.

They are chosen and cut from cells once, when the court is built (`combat_glance.gd`, `renew`), a leaf a frame. Every cut cloth and
ribbon is kept for the whole session (`spell_cloth.gd`, `book_model.gd`), so a later round and a new body cut nothing. F, the wheel and a digit only
show what is there. What he discovers in a fight has its page in the next round.

## What is on a page

What `book_paint.gd` cuts (`size "hand"`): one cloth a leaf, the first symbol left, the second right, its ending with the last one.
A single symbol has the right leaf and its name the left. Over the cloths the spell's name and the ending's word, in letters that
become smaller and break at a space or a hyphen, and are never cut in any of the 16 languages. The symbols stand up in the order of
the hand the first time a page is seen in a fight, 0.25 s, once the leaf is there to be seen; after that, and for who leafs on fast,
they lie ready. A ribbon in the hand has the signs and
beside them the ending as a sign of its own (`Paint._badge`): on the last sign it would be too small to tell one ending from another. Its edge
is dark, on brown and black cloth cream.

A sign whose line comes back to its start (square, triangle, drop ..) has its nail on that point, and the ending's arrow begins a gap further
on: else the nail looks like the arrow's tail and nobody sees which way is first.

**Read at any size of hand.** The shown line of every pair with every ending is read as that spell at the usual size
(`ORDAN_EVERY_PAIR=1`, `test_spell_line`, 8316 lines). `tools/steady_endings.gd` draws it smaller and larger too: 623 of 7560 (without Burst) were then something
else at one size or more, among them Air + Shadow / Wall (a Bolt); now 99. Their endings are a little longer, shorter or flatter than after another sign.

**One name, one drawing.** The grammar gives both orders of 28 pairs one name. `Grimoire.OWN_NAMES` has the words for those that go by what
they do ("Steam Cloud · Bolt", "Steam Lane · Bolt"), everywhere a book writes a name; the other 27 still share theirs and stand in
`tests/test_book_names.gd`, WAITING.

His open hand gives way to one that holds the book: the palm under the spine, four fingers behind the cover, the thumb on the
page (`_hold`, drawing only; `book.grip`, `book.arm_mark`). His own hand is back the moment the book is shut.

## The parts

* `scripts/ordan/book/off_hand_book.gd`: one on every duellist's body, the referee's. Open or not, why it was shut, and
  the arm's mark (meta `ord_book`, read by `Wizard.drive_input`). It runs only while the book is open. It holds no page.
* `scripts/ordan/book/combat_glance.gd` ("QuickBook"): one per screen, the reader's. Keys, page, leafing. Not on a server.
* `scripts/ordan/book/held_volume.gd`: what the hand does with the book: where it is held, unfolding, the turning leaf, clapping
  shut, the page that flies out, the hand round it. The book in it is `book_model.gd`, as on the academy's lectern. Its reader's pages
  face his own camera. Anybody else sees covers, over his shoulder two pages of scribble, and ribbons without a symbol. No weight,
  no collision, no shadow.
* `OrdanHud._not_over`: the name of a spell ("Fizzled ...") is never written over the open pages.
* `CasterInput`: `read_book(event)` takes the keys (signals `book_key`, `book_leaf`, `book_page`), `book(open)` is the virtual
  controller's (`book_asked`), `off_hand` says the empty hand's button went down. Where no QuickBook listens (the
  academy's halls, where F is "use") the keys are left alone.

Installed beside the Ward and the dash: `DuelMatch._duellists` (local, ranked, casual, friends, open arena, bots, School
Lab rooms), `OpenArena.restore` (a new body), `CreatureDirector.open` (campaign fights and bosses), `SpellPractice`, `SpellLab`.

## The wire (duel protocol 19)

* To the host: `DuelCommands.BOOK`, one more input op after `HAT`: `(BOOK, 1 or 0, 0)`, open or put away.
* From the host: `"book": true` in a fighter's pose, only while it is open. Missing means shut.
* Which page is on nobody's wire. A guest's own screen shows the book at once; the host's word settles it after at most
  `book.confirm_s`. That holds for every change he makes himself, the Ward's button too: a pose sent before the host heard of it
  changes nothing (`OffHandBook._mine`, `told`). Two changes within one answer's time: the first word that agrees may still be an
  old one, so the whole `confirm_s` is waited out.
* A guest's empty hand counts as taken from the button on (`CasterInput.off_hand_down`, `guarding`), as on the host. Whatever
  clears his input (Esc, the window left, a new life) always sends "put away".

## Numbers

`book.*` in `data/tuning.json`. Tests: `tests/test_combat_glance.gd`, `tests/test_book_ribbons.gd`, `tests/test_book_cloths.gd`, `tests/test_book_names.gd`. Pictures and film: `tests/film_book.gd`, `tests/book_round.gd`, `tests/book_look_open.gd`. The blind test (covered pages, and what the recognizer reads in the lines somebody drew after them): `tests/book_blind.gd`, `tools/read_blind.gd`. The recording of a match: `tests/test_duel_full_replay.gd`.

The same duel: `-- --probe film_book same [bare|read]` (headless, each run a process of its own) prints both bodies, the lost
voxels and the log once a second for 12 s of a ranked duel against a bot. With shut books and with none at all the output is
equal to the last digit; with a book opened and put away at set seconds two runs are equal to each other. Inside one process two
duels of one seed differ a little with or without a book (`test_duel_match.test_the_same_seed_gives_the_same_round_log` is red
on the base too), so that is not the yardstick.
