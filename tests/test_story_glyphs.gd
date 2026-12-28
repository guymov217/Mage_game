extends Node
## Keep the old throwaway profile intact even when these run with the entire gate.
const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
var t
var _prior := {}


func _isolate() -> bool:
	if not t.check(Save._scratch and not Save.boxed, "isolated test profile required"):
		return false
	Save._flush()
	_prior = Save.data
	Save.data = Save.DEFAULTS.duplicate(true)
	Save.save()
	return true


func _restore() -> void:
	Save._flush()
	Save.data = _prior
	_prior = {}
	Save.save()


func test_every_story_margin_has_its_own_real_school_and_voice() -> void:
	var schools := {}
	var voices := {}
	t.eq(Story.CHAPTERS.size(), Course.BOOK.size(), "one row per actual story chapter")
	for row: Array in Story.CHAPTERS:
		t.check(row.size() in [3,4], "small groups")
		for id: String in row:
			var glyph: String = Grammar.school(id).get("symbol","")
			t.check(GlyphShapes.has(glyph) and GlyphBank.school_of(glyph) == id and not schools.has(id), "distinct real glyph " + id)
			schools[id] = true
			var voice: String = Story.LINES.get(id, "")
			t.check(not voice.is_empty() and voice.length() <= 80 and not voices.has(voice), "one short memory " + id)
			t.eq(Story.line(id), Loc.t(voice), "localized when read")
			voices[voice] = true
	t.eq(schools.size(), 28, "whole curriculum")
	t.eq(Story.LINES.size(), schools.size(), "no detached stories")
	for glyph: String in GlyphShapes.all_symbols():
		t.check(schools.has(GlyphBank.school_of(glyph)), "includes " + glyph)


func test_passing_a_page_rotates_the_offer_but_never_awards_ink() -> void:
	if not _isolate():
		return
	t.eq(Story.next_school(0), "fire", "a fresh page")
	Save.set_value(Course.BOOK[0], 1)
	t.eq(Story.next_school(0), "water", "skipping an offer never blocks the next one")
	Save.set_value("first_lesson_done", true)
	Save.set_value(Ink.PROMOTIONS, {"unknown":"nature"})
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i], Course.pages(i))
	var before := Save.data.duplicate(true)
	t.eq(Story.known(), {}, "completion and availability alone give no glyphs")
	t.eq(Story.learned_in(4), 0, "no automatic chapter credits")
	t.eq(Story.next_school(7), "sound", "finished lecture can still teach")
	t.eq(Save.data, before, "opening a margin writes nothing")
	_restore()


func test_notes_persist_without_changing_quests_classes_or_the_book() -> void:
	if not _isolate():
		return
	Save.set_value(Course.BOOK[2], 1)
	Save.set_value("settings", {"swap_buttons":true})
	var before := Save.data.duplicate(true)
	Story.note("lightning")
	Story.note("lightning")
	Story.note("bogus")
	t.eq(Save.get_value(Story.KEY), {"lightning":true}, "one valid mark")
	var after := Save.data.duplicate(true)
	after.erase(Story.KEY)
	t.eq(after, before, "no fabricated cast, stamps, chapter progress or settings changes")
	Save._flush()
	Save.data.erase(Story.KEY)
	Save.load_save()
	var remembered := Story.known()
	t.eq(remembered, {"lightning":true}, "reading from disk")
	remembered.clear()
	t.eq(Story.learned_in(2), 1, "a snapshot cannot erase the save")
	t.eq(Story.next_school(2), "gravity", "no forced repeats")
	_restore()


func test_current_then_earlier_gaps_and_post_graduation_catchup() -> void:
	if not _isolate():
		return
	t.eq(Story.next_school(5), "light", "a direct visit teaches a local technique first")
	for id: String in Story.CHAPTERS[5]:
		Story.note(id)
	t.eq(Story.next_school(5), "blood", "an earlier gap remains available")
	for id: String in Story.CHAPTERS[0]:
		Story.note(id)
	t.eq(Story.next_school(0), "", "no spoilers from unvisited chapters")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i], Course.pages(i))
	var remaining := 28 - Story.known().size()
	for i in remaining:
		var next := Story.next_school(Course.resume_chapter())
		t.check(not next.is_empty() and not Story.known().has(next), "post-graduation choices advance")
		Story.note(next)
	t.eq(Story.known().size(), 28, "all skipped drawings reachable")
	for i in Story.CHAPTERS.size():
		t.eq(Story.next_school(i), "", "full course stops offering")
		t.eq(Story.learned_in(i), Story.CHAPTERS[i].size(), "all marks in this chapter")
	_restore()


func test_honor_real_class_tower_scroll_and_clean_trial_drawings() -> void:
	if not _isolate():
		return
	Save.set_value(Lesson.KEY, 1 << Lesson.SUBJECTS.find("earth"))
	Save.set_value(Tower.RECORD, {"space":true, "fire":true, "nature":1})
	Save.set_value(Ink.SAVE, {"time":true})
	Save.set_value("trial_read_v1", {"page 0":1, "read water>/burst":1, "cast fire>/bolt":1.0, "cast light>sound/beam":1})
	t.eq(Story.known(), {"earth":true,"space":true,"fire":true,"light":true,"sound":true}, "checked seals and clean cast keys only")
	Save.set_value(Course.BOOK[2], Course.pages(2))
	t.check(Ink.decipher("gravity", Ink.pattern("gravity")), "the player's own tracing")
	t.check(Ink.learn("metal"), "a successful return drawing from RivalInk")
	t.eq(Story.learned_in(2), 2, "gravity and space")
	t.eq(Story.learned_in(3), 1, "metal")
	t.check(not Save.data.has(Story.KEY), "the old records remain their own source")
	_restore()


func test_a_personal_recorded_hit_teaches_the_order_but_sightings_do_not() -> void:
	if not _isolate():
		return
	var ink := PackedVector2Array([Vector2.ZERO, Vector2(0.4,0.7), Vector2.ONE])
	Book.record({"subject":"air","form":"bolt","outcome":"seen","trace":ink})
	Book.record({"subject":"size","form":"beam","outcome":"tried","trace":ink})
	Book.record({"subject":"life","payload":"beasts","form":"burst","outcome":"known","surface":"body"})
	t.eq(Story.known(), {}, "no passive, missed or trace-free shared credit")
	Book.record({"subject":"ice","payload":"nature","form":"wall","outcome":"known","surface":"wall","trace":ink})
	t.eq(Story.known(), {"ice":true,"nature":true}, "both schools drawn in one successful cast")
	t.eq(Book.entries().size(), 4, "book untouched")
	_restore()


func test_malformed_data_does_not_invent_a_lesson() -> void:
	if not _isolate():
		return
	Save.set_value(Story.KEY, {"air":1,"gravity":"true","missing":true})
	Save.set_value(Lesson.KEY, 1.5)
	Save.set_value("trial_read_v1", {"cast earth>/fake":1,"cast bad>water/bolt":1,"cast size>fake/bolt":1,
		"cast fire>/bolt":true,"cast time>/bolt/x":1,"cast water>>air/beam":1,"cast shadow>/rune":0})
	Save.set_value(Book.SAVE_KEY, [{"subject":"shadow","form":"wall","key":"shadow||wall","state":"known",
		"surface":"wall","hits":1,"trace":[[0,0],[0,0],[0,0]]}])
	t.eq(Story.known(), {}, "bad flags, invented orders and zero-length strokes are ignored")
	t.eq(Story.next_school(-1), "", "invalid earlier chapter")
	t.eq(Story.next_school(8), "", "invalid later chapter")
	t.eq(Story.learned_in(-1), 0, "out-of-range count")
	t.eq(Story.line("missing"), "", "no untrusted dialogue")
	Save.set_value(Story.KEY, ["fire"])
	Story.note("time")
	t.eq(Story.known(), {"time":true}, "a genuine note repairs a malformed slot")
	_restore()
