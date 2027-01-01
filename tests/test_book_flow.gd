extends Node
## Exercise the AcademySession entry points through HubInput. Neither the
## lesson nor the book should hold ownership of the court after a transition.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
var t


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _press_book_button(view: Control, caption: String) -> bool:
	for button: Button in view.find_children("*", "Button", true, false):
		if button.visible and button.text == Loc.t(caption):
			button.pressed.emit()
			return true
	return false


func test_field_notes_page_number_is_not_a_spell_number() -> void:
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY,[])
	Save.set_value(Book.SAVE_KEY,[])
	for subject: String in ["water","ice","earth","air","lightning","fire"]:
		Book.record({"subject":subject,"form":"bolt","outcome":"known","surface":"body"})
	var view := preload("res://scripts/ordan/book/book_view.gd").new()
	add_child(view)
	await get_tree().process_frame
	t.eq(view.page_count(),"1 / 2","six entries have two spreads")
	var third := view.sheet.get_node("Row2") as Button
	third.pressed.emit()
	t.check(view.active==2 and view.page_count()=="1 / 2","selecting a row stays on the same page")
	t.check(_press_book_button(view,"Next") and view.active==5 and view.page_count()=="2 / 2","next shows the sixth spell")
	t.check(_press_book_button(view,"Previous") and view.active==0 and view.page_count()=="1 / 2","previous restores the first page")
	view.queue_free()
	await get_tree().process_frame
	Save.set_value(Book.SAVE_KEY,snapshot)


## A returning player's page keeps the stroke he once cast. A glyph drawn anew since then shows as it is drawn now, and says so,
## until he has cast it.
func test_an_old_page_shows_the_glyph_as_it_is_drawn_now() -> void:
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY,[])
	var old := PackedVector2Array([Vector2(0,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)])
	Save.set_value(Book.SAVE_KEY,[])
	for subject: String in ["space","fire"]:
		Book.record({"subject":subject,"form":"burst","outcome":"known","surface":"body","trace":old})
	var rows: Array = Save.get_value(Book.SAVE_KEY,[])
	for row: Dictionary in rows:
		row.erase("signs")          # (as saves before that day have it)
	Save.set_value(Book.SAVE_KEY,rows)
	var view := preload("res://scripts/ordan/book/book_view.gd").new()
	add_child(view)
	await get_tree().process_frame
	t.eq(view.rows.map(func(r: Dictionary) -> String: return "%s %s" % [r.subject,r.anew]),["fire ","space space"],"only the glyph drawn anew")
	t.check(view.rows[1].trace==GlyphBank.canonical_path("two_bars"),"the page shows it as it is drawn now")
	t.check(view.rows[0].trace.size()==4,"every other page keeps his own stroke")
	(view.sheet.get_node("Row1") as Button).pressed.emit()
	await get_tree().process_frame
	var said := view.sheet.find_children("*","Label",true,false).map(func(l: Label) -> String: return l.text)
	t.check(Loc.t("New glyph") in said and Loc.t("This school's glyph is drawn anew. The old one is no longer read.") in said,"and says so")
	var lang := Loc.code()
	for language: Array in Loc.LANGS:
		Loc.apply(language[0])
		view._select(1)
		await get_tree().process_frame
		var line := Loc.t("This school's glyph is drawn anew. The old one is no longer read.")
		for l: Label in view.sheet.find_children("*","Label",true,false):
			if l.text==line and l.is_visible_in_tree():
				t.check(l.get_line_count()<=l.get_visible_line_count(),"the whole sentence fits "+language[0])
	Loc.apply(lang)
	view.queue_free()
	Book.record({"subject":"space","form":"burst","outcome":"known","surface":"body","trace":GlyphBank.canonical_path("two_bars")})
	t.eq(Book.redrawn(Book.entries()[0]),"","until he has cast it")
	await get_tree().process_frame
	Save.set_value(Book.SAVE_KEY,snapshot)


func _until(s: AcademySession, state: String) -> bool:
	for i in 600:
		if s.state == state and not s._busy:
			return true
		await get_tree().process_frame
	return false


func _done(s: AcademySession) -> void:
	if s.ui.book != null:
		s.close_book()
	get_tree().paused = false
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	Physique.forced = ""


func test_journal_from_the_book_and_story_from_lesson() -> void:
	var s := AcademySession.start(self, true, "hub")
	await _key(KEY_B)
	t.check(s.ui.book != null, "book open in the hall")
	await _key(KEY_F4)
	t.check(s.ui.book == null and s.overlay != null and not get_tree().paused, "class journal takes over and unpauses")
	await _key(KEY_ESCAPE)
	s.enter_lab(true)
	if not t.check(await _until(s, "lab"), "lesson opens"):
		await _done(s)
		return
	await _key(KEY_F5)
	t.check(not s._busy and s.state == "lab", "no switch while a spell is being taught")
	var lab := s.scene as Lab
	lab.lesson_step = Lab.LESSON.size()
	t.check(lab.story_shortcut() and "F5" in lab.instruction(), "story route advertised on completion")
	await _key(KEY_F5)
	t.check(await _until(s, "course") and s.scene.get("mode") == "story", "direct story route")
	t.check(not is_instance_valid(lab) and not get_tree().paused, "the old yard is completely gone")
	var encounter: CreatureDirector = s.scene.trial
	var ci := encounter.yard.caster
	ci.keys.w = true
	encounter.guard_button = 1
	await _key(KEY_B)
	t.check(s.ui.book != null and get_tree().paused, "story book pauses the real fight")
	t.check(not ci.keys.w and encounter.guard_button == 0, "no stuck move or guard in the book")
	var stopped := encounter.clock
	await _key(KEY_HOME)
	await _key(KEY_ENTER)
	t.check(encounter.clock == stopped and not s._busy, "no enemy attack, retry or skip under the book")
	if s.ui.book != null:
		await _key(KEY_B)
	t.check(not get_tree().paused and s.ui.book == null and s.state == "course" and s.scene.trial == encounter, "return to the same room")
	await _key(KEY_ESCAPE)
	t.check(await _until(s,"hub"), "Esc still leaves the story")
	await _done(s)


func test_book_pauses_lab_then_lesson_duel_and_forfeit_return() -> void:
	var s := AcademySession.start(self, true, "lab")
	if not t.check(await _until(s, "lab") and s.scene is Lab, "direct laboratory entry"):
		await _done(s)
		return
	var lab := s.scene as Lab
	var ci := lab.court.caster
	t.check(not lab.lesson and ci.can_process(), "the lab opens in free practice")
	ci.keys.w = true
	ci.press(ci.wand_hand())
	t.check(ci.drawing, "drawing just before study")
	await _key(KEY_B)
	t.check(s.ui.book != null and get_tree().paused and not ci.can_process(), "B freezes the world and opens the book")
	t.check(not ci.keys.w and not ci.drawing and lab.spells.casts == 0, "no movement or unintentional shot")
	s.close_book()
	await get_tree().process_frame
	t.check(s.ui.book == null and not get_tree().paused and ci.can_process() and lab.process_mode == Node.PROCESS_MODE_PAUSABLE,
		"resume the original court and restore its process policy")
	await _key(KEY_B)
	if not t.check(s.ui.book != null, "reopen the book"):
		await _done(s)
		return
	t.check(Book.entries().is_empty(), "lesson examples are outside the save")
	t.check(_press_book_button(s.ui.book, "First lesson"), "the empty book offers a first lesson")
	t.check(s.scene == lab and lab.lesson and not get_tree().paused and s.ui.book == null,
		"begin a lesson without replacing an active court")
	lab.duel_requested.emit()
	if not t.check(await _until(s, "duel") and s.scene is DuelMatch, "duel shortcut leads to a match"):
		await _done(s)
		return
	var m := s.scene as DuelMatch
	t.check(m.bot != null and not m.networked and not is_instance_valid(lab), "a fresh, offline training duel")
	await _key(KEY_ESCAPE)
	s.ui.pause_action.emit("forfeit")
	t.check(s.ui.menu == "forfeit" and not m.decided, "asks before forfeiting")
	s.ui.pause_action.emit("forfeit_yes")
	t.check(m.decided and m.winner == 1, "the confirmed forfeit ends the match")
	t.check(await _until(s, "hub") and s.in_hub and not get_tree().paused and s.ui.book == null,
		"return to a live academy")
	await _done(s)


func test_hub_book_links_to_lab_and_l_starts_the_first_lesson() -> void:
	Book.record({"subject": "fire", "payload": "", "form": "bolt", "outcome": "known",
		"surface": "wood", "trace": PackedVector2Array([Vector2.ZERO, Vector2.ONE])})
	var s := AcademySession.start(self, true)
	await get_tree().process_frame
	await _key(KEY_B)
	if not t.check(s.ui.book != null and get_tree().paused, "B opens the book in the academy"):
		await _done(s)
		return
	(s.ui.book.find_child("Title", true, false) as Button).pressed.emit()          # (pressing its name writes a new one)
	var edit := s.ui.book.find_child("PersonalName", true, false) as LineEdit
	if not t.check(edit != null, "a known cast can be renamed"):
		await _done(s)
		return
	edit.grab_focus()
	await _key(KEY_B)
	t.check(s.ui.book != null and edit.has_focus(), "letters belong to the editor")
	edit.text = "Brass ember"
	edit.text_submitted.emit(edit.text)
	await get_tree().process_frame
	t.eq(Book.title(Book.entries()[0]), "Brass ember", "renamed entry persists")
	t.check(_press_book_button(s.ui.book, "Enter the lab"), "a discovery links to free practice")
	if not t.check(await _until(s, "lab") and s.scene is Lab, "enter the lab from the book"):
		await _done(s)
		return
	t.check(not (s.scene as Lab).lesson and s.ui.book == null and not get_tree().paused, "free practice")
	await _key(KEY_ESCAPE)
	if not t.check(await _until(s, "hub") and s.in_hub, "Esc returns to the hub"):
		await _done(s)
		return
	await _key(KEY_L)
	t.check(await _until(s, "lab") and s.scene is Lab and (s.scene as Lab).lesson and
		(s.scene as Lab).lesson_step == 0, "L starts the first exercise in a new lab")
	await _done(s)


func test_technique_is_hidden_until_observed_then_stays_on_its_own_page() -> void:
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY, [])
	Save.set_value(Book.SAVE_KEY, [])
	var attempt := {"subject": "size", "payload": "ice", "form": "bolt", "outcome": "known", "surface": "body"}
	Book.record(attempt)
	var view := preload("res://scripts/ordan/book/book_view.gd").new()
	add_child(view)
	await get_tree().process_frame
	t.check(not is_instance_valid(view._note), "a clean hit does not spoil the pin")
	t.eq(Book.effect(view.rows[0]), Loc.t("A spike of ice pierces the target."), "ordinary hit does not reveal the surface trick")
	var older: Dictionary = view.rows[0].duplicate()
	older.effect = "Impact"
	t.eq(Book.effect(older), Loc.t("Impact"), "preserve older and networked contact descriptions")
	t.check(Book.observe("size", "ice", "bolt", "icicle_pin"), "the pin is recorded")
	view._reload()
	await get_tree().process_frame
	t.check(is_instance_valid(view._note) and view._note.visible, "observed technique on its own page")
	view.edit.text = "Frost Needle"
	view._rename()
	await get_tree().process_frame
	t.check(view.rows[0].alias == "Frost Needle" and is_instance_valid(view._note), "renaming keeps the field note")
	Book.record({"subject": "size", "payload": "ice", "form": "burst", "outcome": "known", "surface": "body"})
	view._reload()
	await get_tree().process_frame
	t.check(not is_instance_valid(view._note), "a different ending has its own page")
	view._select(1)
	await get_tree().process_frame
	t.check(is_instance_valid(view._note) and view._note.visible, "return to the annotated page")
	view.queue_free()
	await get_tree().process_frame
	Save.set_value(Book.SAVE_KEY, snapshot)


func test_learned_techniques_fit_the_spellbook_in_each_language() -> void:
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY, [])
	var lang := Loc.code()
	Save.set_value(Book.SAVE_KEY, [])
	for pair: String in Book.FIELD_IDS:
		var schools := pair.split("+")
		Book.record({"subject": schools[0], "payload": schools[1], "form": "bolt", "outcome": "known", "surface": "body"})
		t.check(Book.observe(schools[0], schools[1], "bolt", Book.FIELD_IDS[pair]), "view fixture " + pair)
	var view := preload("res://scripts/ordan/book/book_view.gd").new()
	add_child(view)
	for language: Array in Loc.LANGS:
		Loc.apply(language[0])
		for i in view.rows.size():
			view._select(i)
			await get_tree().process_frame
			var l: Label = view._note
			if not t.check(is_instance_valid(l), "note visible " + language[0]):
				continue
			var row: Dictionary = view.rows[i]
			var key: String = Book.FIELD_IDS[row.subject + "+" + row.payload]
			var english: String = view.NOTES[key]
			t.eq(l.text, Loc.t(english), "correct observation for " + key)
			t.check(language[0] == "en" or l.text != english, "translated " + key + " " + language[0])
			t.check(l.get_line_count() <= l.get_visible_line_count() and l.position.y + l.size.y < 473,
				"full observation fits before effect " + key + " " + language[0])
	Loc.apply(lang)
	view.queue_free()
	await get_tree().process_frame
	Save.set_value(Book.SAVE_KEY, snapshot)
