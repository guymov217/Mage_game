# Lessons in the margins

The missing page leaves a memory from each chapter. A memory offers one drawing.
Students can go straight on with Enter and can dismiss the drawing with Esc.
There is no mana cost, clock, new chapter requirement, or change to the spell list.

* At a chapter giver, Enter, a click, or controller A begins or resumes the story. Back leaves. No other action competes with the quest. The Classes tab in the journal points to the teachers and has Lio’s questions.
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

## Academy conversations

A chapter giver asks one question. Enter, a click, or A accepts. Back declines.
Pupils asking a quiz still need a real answer. Move the highlight or select an answer directly.
Optional study stays available from Classes in the journal, including Lio during his own chapter.
In the courtyard use F4 or Y, move one tab left, then select a class with Up or Down and confirm.
Y keeps its original use inside other panels and never opens the journal in the practice yard.
Pen exercises still use a mouse. After a victory, learning a glyph is optional and never a condition of continuing.

Run test_study_choices, test_people_lio and test_journal_pad. The people_shots probe checks
the academy, both of Lio's roles, the journal and a complete Chaos drawing with a fresh profile.

## Tracing a difficult glyph

Press the red dot to trace in place. The example stops moving while the pen is down.
Only a short section ahead of the pen stays bright. The cursor follows nearby samples
in stroke order so crossing another part of the same line does not skip to the end.
Starting elsewhere or straying away leaves a still reference for drawing freehand.
Both paths score the original screen coordinates on release. No combat template,
input tolerance, school unlock or spell is changed.
