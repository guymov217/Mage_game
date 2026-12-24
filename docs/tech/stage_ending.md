# How a stage ends

The complaint (Guy, 24 December 2026): the "Clear" message at the end of a stage is too simple.
**His decision, the same day: variant A only, the bestiary page inked in stroke by stroke and sealed with wax in the colour of
the school that won. After he saw the ordinary ending: the same page and seal for the bosses, the chapters, the puzzles and
the defeat.** A defeat page never carries the seal: it is unfinished, not failed.

## The order of things

1. **The beat.** The last blow lands and nothing covers it (`beat`). The death of the creature belongs to this time.
2. **The winner stands.** Knocked down by his own last blow, he gets up at once; the page waits for him, at most `stand_s`.
3. **The eye** eases from the player's own view to one that holds him whole in the left part of the screen, with what is left
   beside him. It never cuts. With camera motion off or reduced it keeps its side and only settles.
4. **The page** comes up from the remains as a rolled scroll, opens, and is written: the drawing, the name, one line, the facts.
5. **The seal** is pressed with a knock, a few sparks and one short light in the colour of the school.

## The five weights (`times` in `data/creatures/trial_ending.json`)

| Weight | When | What is different | Seal lands after the beat |
|---|---|---|---|
| ordinary | a room won for the first time | | 1.65 s |
| short | a room already won before | everything at once, no chapter leaf | 0.75 s |
| boss | a boss, and the last room of a chapter | longer beat, gilt edge, larger seal | 2.75 s |
| leaf | the end of a chapter, on top of its room's page | the chapter's name, its great seal, one star for each of its rooms, the story line, the trail to the next chapter | 1.45 s after it starts |
| defeat | any room | a begun drawing, the pen's blot, a dotted place where the seal goes, "This page is not finished yet." | none |

In the story every boss closes its chapter, so a boss page without a leaf is seen only in the free trials.

A puzzle room has no creature, so its page holds the glyph that answered it, in one brush stroke (two when a second school
was carried).

## The words

* The title is the creature's own name, or the room's.
* One line of what happened: the story line of that room when it has one, else a line for the school that struck last.
* At most three facts, read from the fight: a first meeting, the spell that ended it, untouched, the time. What was not
  measured is not said. No score, no rank, no reward.
* The hint offer after repeated defeats stands under the defeat page and nowhere else.

## The keys

They stand small under the page and work the instant they show. A key that was down when the last blow landed does nothing
until it was let go, and none works in the first `arm_s`. Esc always works. Space or a click finishes the page on top; a second
one the chapter's leaf. Enter goes on without waiting for either.

## Where it lives

| | |
|---|---|
| `scripts/creatures/trial_ending.gd` | when and where: the weights, the facts, the shot, the flight, the keys |
| `scripts/creatures/ending_page.gd` | **the whole look**: paper, drawing, words, wax, die. A note on the style is applied here once |
| `scripts/creatures/creature_ink.gd` | the drawing, made from the creature's own voxels. A paper crane is a few cubes thick, so it is drawn from facets in the data (`folded`) |
| `data/creatures/trial_ending.json` | every number |
| `tests/test_stage_ending.gd` | the weights, the facts, the keys, the shot in five screen shapes, the plates, 16 languages |

`tests/ending_sheet.gd` shows pages alone; `tests/campaign_frames.gd` with `AFTER` photographs them in their rooms.
Only for one player: it lives in the campaign's trials, so no other player's camera is ever moved.
