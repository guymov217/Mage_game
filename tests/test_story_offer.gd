extends Node
## The giver can point to a lesson, but cannot grant credit or start it alone.
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Route := preload("res://scripts/ordan/hub/academy_path.gd")
const Glyphs := preload("res://scripts/ordan/hub/story_glyphs.gd")
const SAVES := [Glyphs.KEY, "trial_read_v1", "academy_rival_glyphs_v1", "grimoire", "study_seals_v1"]
var t


func _blank() -> Dictionary:
	var kept := {}
	for key: String in SAVES + Route.Course.BOOK:
		kept[key] = Save.get_value(key, null)
		Save.set_value(key, 0 if key in Route.Course.BOOK or key == "study_seals_v1" else {})
	return kept


func _restore(kept: Dictionary) -> void:
	for key: String in kept:
		if kept[key] == null:
			Save.erase(key)
		else:
			Save.set_value(key, kept[key])


func _offer(step: Dictionary, calls: Array) -> Offer:
	var panel := Offer.new()
	add_child(panel)
	panel.finished.connect(func(action: String, target: int): calls.append([action, target]))
	panel.setup(step)
	return panel


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func test_g_and_a_left_click_request_only_the_current_chapter() -> void:
	var kept := _blank()
	for chapter: int in [0, 2]:
		var calls := []
		var panel := _offer(Route.find("chapter_%d" % chapter), calls)
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(calls.is_empty() and not panel.leaving, "no automatic lesson or story")
		t.check(not panel.offered_school().is_empty() and panel.buttons.has(4), "a chapter with an unseen glyph")
		t.eq(panel.buttons.size(), 4, "one optional choice")
		for id: int in [1, 2, 3]:
			t.check(panel.buttons.has(id) and not Offer.LEARN.intersects(panel.buttons[id]), "separate from choice %d" % id)
		t.check(Offer.PLATE.encloses(Offer.LEARN), "lesson fits the panel")
		var click := InputEventMouseButton.new()
		click.position = panel.corner + Offer.LEARN.get_center() * panel.scale_ui
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		var repeated := _key(KEY_G)
		repeated.echo = true
		panel.handle_input(repeated)
		t.check(calls.is_empty(), "a held key cannot enter")
		if chapter == 0:
			panel.handle_input(_key(KEY_G))
		else:
			t.eq(panel.hit(click.position), 4, "actual drawn button")
			panel.handle_input(click)
		t.eq(calls, [["story_glyph", chapter]], "a request with its own chapter index")
		panel.handle_input(_key(KEY_ENTER))
		panel.handle_input(click)
		t.eq(calls.size(), 1, "no follow-up can advance the story")
		panel.free()
	t.eq(Save.get_value(Glyphs.KEY), {}, "the offer grants no progress")
	_restore(kept)


func test_known_or_invalid_lesson_cannot_start_from_a_key_or_old_button() -> void:
	var kept := _blank()
	var calls := []
	var panel := _offer(Route.find("chapter_0"), calls)
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(panel.buttons.has(4), "the first lesson was available")
	Save.set_value(Glyphs.KEY, {"fire":true, "water":true, "earth":true, "air":true})
	panel.choose(4)
	panel.handle_input(_key(KEY_G))
	t.check(calls.is_empty(), "the old button rechecks the current record")
	panel.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(panel.offered_school().is_empty() and not panel.buttons.has(4) and panel.buttons.size()==3, "original choices only")
	Save.set_value(Glyphs.KEY, {})
	for bad: Dictionary in [{}, Route.class_step(0), {"kind":"chapter", "chapter":-1}, {"kind":"chapter", "chapter":8},
			{"kind":"chapter", "chapter":"0"}, {"kind":"chapter", "chapter":0, "station":-2}]:
		panel.setup(bad)
		panel.handle_input(_key(KEY_G))
		panel.choose(4)
		t.check(panel.offered_school().is_empty() and calls.is_empty(), "invalid step ignored")
	panel.handle_input(_key(KEY_ESCAPE))
	t.eq(calls, [["", -1]], "can always close the panel")
	panel.free()
	_restore(kept)


func test_start_class_back_and_journal_keep_their_shortcuts() -> void:
	var kept := _blank()
	for row: Array in [[KEY_ENTER, "story", -1], [KEY_1, "talk", Route.LIO], [KEY_ESCAPE, "", -1], [KEY_F4, "journal", -1]]:
		var calls := []
		var panel := _offer(Route.find("chapter_2"), calls)
		panel.handle_input(_key(row[0]))
		t.eq(calls, [[row[1], row[2]]], "the original action is independent of the lesson")
		panel.free()
	_restore(kept)
