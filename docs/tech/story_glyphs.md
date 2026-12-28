# Lessons in the margins

The missing page leaves a memory from each chapter. A memory offers one drawing.
Students can go straight on with Enter and can dismiss the drawing with Esc.
There is no mana cost, clock, new chapter requirement, or change to the spell list.

* At the chapter giver, G or the Learn button opens the margin. The same person still starts the quest.
* After a story win, G opens the offered drawing. The result is paused during the exercise. Returning to it after a successful trace removes the invitation for this room. An uncompleted drawing can be retried. The room is already saved, and Enter still turns the page.
* F4 in the academy opens the journal. On Chapters, highlight a visited or current chapter and use J or the Learn button to revisit a margin. G in the journal keeps its existing guidance binding. The page returns to the same row.
* Nothing opens during combat. No drawing in this panel becomes a combat cast, story victory, class seal, or book hit. Free trials and multiplayer retain their own rules.

The four first chapters cover four schools each. Each of the last four has three.
See `scripts/ordan/hub/story_glyphs.gd` for the exact order. A skipped drawing waits while other examples are shown.
The current chapter takes priority. Earlier gaps can resurface, and students who finished the story can return through the journal.
Existing personal evidence from actual lessons and drawings counts. Merely reading about another wizard's spell does not.

Practice begins at the red dot. A moving pen shows the direction, with an arrow and a static alternative for reduced motion.
Players can draw anywhere on the screen away from the button, including outside the example.
The exercise compares all schools, checks direction and allows a retry. It neither changes combat recognition nor adds a calibration sample.

## Regression checks

Use an isolated Godot test profile. Run test_story_glyphs, test_story_glyph_panel, test_story_offer, and test_story_margin.
These cover the model, recognition from input, a sequence of chapter bookmarks, returning to the journal and an actual campaign room.
The victory fixture settles the room to test navigation. It is separate from playing through the enemies.
The story_shots probe uses a new directory in ORDAN_STORY_SHOTS to render the conversation and two examples in isolation.
