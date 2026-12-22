extends "res://tests/duel_a_kit.gd"
## Route checks under --test's own throwaway profile. The two actual duel
## forfeits below exercise the end signal, not combat or victory coverage.
const Demo := preload("res://scripts/ordan/hub/local_demo.gd")
const Page := preload("res://scripts/ordan/hub/demo_page.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Profile := preload("res://scripts/autoload/save.gd")


func _until(s: Demo, target: String) -> bool:
	for i in 900:
		if s.state == target and not s._busy:
			return true
		await get_tree().process_frame
	return false


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)
	await frames(1)


func _visit() -> Demo:
	var s := Demo.new()
	s.headless = true
	add_child(s)
	await frames(3)
	t.check(s.state == "language" and s._league_address.is_empty(), "language before the offline title")
	s.title._set_lang_focus(0, false)
	await _key(KEY_ENTER)
	t.check(s.state == "title" and s.title.focused_id() == "start", "Start is the only play route")
	s._on_title("settings")
	t.check(s.ui.paused and s.ui.menu == "settings", "settings still work before drawing")
	s.pause_back()
	await _key(KEY_ENTER)
	if not t.check(await _until(s,"maker"), "Start opens the maker"):
		return s
	s.maker.set_key("robe","wine")
	s.maker.apply()
	t.check(await _until(s,"lab"), "Done goes directly into the first lesson")
	return s


func _close(s: Demo) -> void:
	s.queue_free()
	await frames(4)
	Physique.forced = ""
	Loc.apply("en")
	t.check(not get_tree().paused and not is_instance_valid(DuelMatch.current), "no pause or duel left behind")


func test_demo_profile_in_memory_even_with_other_switches() -> void:
	Save.set_value("lesson_marker", "campaign")
	var before := FileAccess.get_file_as_string(Save.path)
	for args in [["--demo"], ["--friend", "--demo", "--first-run", "--duel-queue", "--maker"]]:
		var fresh := Profile.new()
		fresh.path = Save.path
		fresh._open_profile(PackedStringArray(args))
		t.check(fresh.path.is_empty() and fresh.get_value("lesson_marker") == null, "no migration or read")
		fresh.set_value("look", LookData.default_look())
		fresh.set_value("grimoire", [{"key":"demo"}], true)
		t.check(fresh._writer < 0 and not fresh._dirty, "a cast cannot start a journal writer")
		fresh.load_save()
		t.check(fresh.get_value("look") is Dictionary and fresh.get_value("lesson_marker") == null,
			"the session retains its own look and cannot reopen the normal save")
		fresh.free()
	t.eq(FileAccess.get_file_as_string(Save.path), before, "prior save byte-for-byte unchanged")


func test_live_lesson_duel_end_rematch_and_study_again() -> void:
	var s := await _visit()
	var lab := s.scene as Lab
	if not t.check(lab != null and lab.lesson and lab.lesson_step == 0, "new first lesson"):
		await _close(s)
		return
	var c := lab.court
	t.eq(c.wizards[0].look.robe, "wine", "wear the chosen robe")
	t.check(not lab.story_available, "the standalone demo never advertises or unlocks the campaign")
	for action: Array in [["M","burst"], ["wave","bolt"], ["square","wall"]]:
		await draw(c, stroke(action[0], action[1], 0.23, 0.2))
		if action[1] != "burst":
			await tap(c)
		await frames(78)
	t.eq(lab.lesson_step, 3, "three starter exercises through CasterInput")
	t.check(Book.entries().any(func(row: Dictionary) -> bool: return row.state == "known"),
		"at least one confirmed spell for the end page")
	await _key(KEY_ENTER)
	if not t.check(await _until(s,"duel"), "Enter leads to the duel"):
		await _close(s)
		return
	var duel := s.scene as DuelMatch
	t.check(not duel.networked and duel.opts.mode == "bot" and duel.bot != null
		and duel.opts.bot_tier == Tuning.i("bot.default_tier"), "actual beginner opponent")
	t.check(duel.archive == null and not duel.opts.full_replay, "no archive")
	t.check(not Save.get_value("first_lesson_done", false), "skipping grants no lesson award")
	duel.forfeit(1)
	if not t.check(await _until(s,"demo_end"), "the match signal opens the final page"):
		await _close(s)
		return
	t.check(get_tree().paused and s.ui.menu == "demo" and s.ui.focused_id() == "again", "Play again in focus")
	var page := s.ui.pause.get_node("last_page") as Page
	t.check(not page.spell.is_empty() and page.spell in Book.entries(), "the pupil's own successful stroke")
	s.ui.pause_action.emit("again")
	if not t.check(await _until(s,"duel"), "a second match starts"):
		await _close(s)
		return
	t.check(not is_instance_valid(duel) and not get_tree().paused and s.scene.opts.seed == 2, "fresh match, seeded once")
	(s.scene as DuelMatch).forfeit(0)
	if t.check(await _until(s,"demo_end"), "loss has the same choices"):
		s.ui.pause_action.emit("learn")
		t.check(await _until(s,"lab") and s.scene.lesson_step == 0, "retry lesson from the start")
		t.check(not Book.entries().is_empty(), "the same visit keeps discoveries")
		await _key(KEY_ESCAPE)
		t.check(await _until(s,"title") and s.title.focused_id() == "start", "Esc from lab returns to Start")
	await _close(s)


func test_demo_rejects_ranked_and_forfeits_to_its_own_title() -> void:
	var s := await _visit()
	s._to_duel("ranked")
	t.check(s.state == "lab" and not s._busy, "no lobby transition")
	await _key(KEY_ENTER)
	if t.check(await _until(s,"duel"), "skip to the duel"):
		s.open_pause()
		s.ui.pause_action.emit("forfeit")
		t.eq(s.ui.menu, "forfeit", "confirmation required")
		s.ui.pause_action.emit("forfeit_yes")
		t.check(await _until(s,"title") and s.ui.pause == null, "no final page or hub on confirmed exit")
		t.check(s.scene is AcademyHub and s.scene.wizard == null, "title backdrop only")
		await _key(KEY_ENTER)
		t.check(await _until(s,"maker"), "Start cannot take the main game's Continue path")
	await _close(s)
