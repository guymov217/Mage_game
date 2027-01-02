extends "res://tests/pair_duel_kit.gd"
## The size of the book in his hand, a choice in the settings (docs/tech/spellbook.md): on his own screen and at once; nobody else's.
const Size := preload("res://scripts/ordan/book/book_size.gd")
const Grimoire := preload("res://scripts/ordan/book/grimoire.gd")
const Book := preload("res://scripts/ordan/book/off_hand_book.gd")


func test_a_word_it_does_not_know_is_medium() -> void:
	for raw: Variant in [null, 12, "huge", {}, {"book_size": 1.2}, {"book_size": "LARGE"}, {"book_size": null}]:
		t.eq(Size.times(raw), 1.0, "%s is the size it was drawn for" % [raw])
	var prefs := {}
	for want: String in ["large", "small", "medium"]:
		prefs.book_size = Size.next(prefs)
		t.eq(prefs.book_size, want, "one press, one step")


func test_the_settings_page_has_it_and_keeps_it() -> void:
	var saved: Variant = Save.get_value("settings", {})
	var place: Variant = Save.get_value("hub_place", "")
	Save.set_value("settings", {"arrive": "court", "camera_motion": "off"})
	var s := AcademySession.start(self, true)
	await frames(2)
	s.open_pause("settings")
	t.check(s.ui.items.has(["book_size", "Book size", "Medium"]), "its row, Medium to begin with")
	s.ui.pause_action.emit("book_size")
	t.check(s.ui.items.has(["book_size", "Book size", "Large"]), "Large after one press")
	var prefs: Dictionary = Save.get_value("settings", {})
	t.check(prefs.book_size == "large" and prefs.camera_motion == "off" and prefs.arrive == "court", "kept, and nothing else touched")
	s.close_pause()
	s.queue_free()
	await frames(3)
	Save.set_value("settings", saved)
	Save.set_value("hub_place", place)
	Physique.forced = ""


func test_his_own_book_changes_at_once_and_nobody_elses() -> void:
	var saved: Variant = Save.get_value("settings", {})
	var known: Variant = Save.get_value(Grimoire.SAVE_KEY, [])
	Save.set_value("settings", {"book_size": "small"})
	Save.set_value(Grimoire.SAVE_KEY, [])
	Grimoire.record({"subject": "earth", "payload": "fire", "form": "wall", "outcome": "known"})
	var m := Kit.start(self, {"round_s": 60.0, "final_test_at_s": 50.0, "clear_lane": true, "probe": true})
	t.check(await Kit.fight(self, m), "both wizards bowed")
	await key_ev(KEY_F, true)
	await Kit.steps(self, 120)
	var b := Book.of(m.wizard(0))
	if t.check(b.open, "it is open"):
		var v: Node3D = b.volume
		var mine: Camera3D = v.reader
		var wide := func() -> float: return v.global_basis.x.length()
		v.set_process(false)          # (the same moment in every size)
		var own := {}
		var theirs := {}
		var eye := Camera3D.new()
		add_child(eye)
		for word: String in Size.STEPS:
			get_tree().call_group(&"ordan_book_size", "set_book_size", {"book_size": word})
			mine.current = true
			v._process(0.0)
			own[word] = wide.call()
			eye.current = true
			v._process(0.0)
			theirs[word] = wide.call()
		mine.current = true
		v.set_process(true)
		for i in 3:
			t.check(absf(own[Size.STEPS[i]] / own.medium - Size.TIMES[i]) < 0.02, "%s is %.2f of Medium" % [Size.STEPS[i], own[Size.STEPS[i]] / own.medium])
			t.check(is_equal_approx(theirs[Size.STEPS[i]], theirs.medium), "another eye sees the one size (%s)" % Size.STEPS[i])
		eye.queue_free()
	await key_ev(KEY_F, false)
	await Kit.close(self, m)
	Save.set_value("settings", saved)
	Save.set_value(Grimoire.SAVE_KEY, known)
