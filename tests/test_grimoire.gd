extends Node
## Save uses a per-process disposable file under --test. The runner clears
## Save before every case, so this suite can exercise the real reload path.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Recorder := preload("res://scripts/ordan/book/cast_record.gd")
var t


func _attempt(state: String, subject := "fire", payload := "water", form := "bolt") -> Dictionary:
	return {"subject": subject, "payload": payload, "form": form, "outcome": state,
		"trace": PackedVector2Array([Vector2(0, 0.5), Vector2(0.5, 0.25), Vector2(1, 0.75)]),
		"surface": "robe", "effect": "A cloud of steam rose on contact."}


func test_empty_book_sightings_and_misses_keep_results_hidden() -> void:
	t.eq(Book.entries().size(), 0, "the book begins empty")
	var seen := Book.record(_attempt("seen"))
	t.eq(seen.key, "fire|water|bolt", "ordered page id")
	t.check(seen.attempts == 0 and seen.hits == 0 and Book.count_for("fire") == 0, "watching is not casting")
	t.check(Book.title(seen) == "?" and Book.effect(seen).is_empty(), "observing gives the line without the answer")
	t.check(seen.alias == "" and seen.surface == "" and seen.effect == "", "no hidden result in save")
	t.eq(seen.trace[0], [0.0, 0.5], "observed glyph retained")
	var miss := Book.record(_attempt("tried"))
	t.check(miss.state == "tried" and miss.attempts == 1 and miss.hits == 0, "a miss counts once")
	t.eq(Book.title(miss), "?", "a miss has no name yet")
	t.check(not Book.rename_spell(miss.key, "Spoiler"), "no renaming locked results")
	Book.record(_attempt("seen"))
	t.eq(Book.entries().size(), 1, "one page for one combination")
	t.eq(Book.entries()[0].state, "tried", "observations never replace attempts")
	t.eq(Book.count_for("fire"), 1, "one tried payload")


func test_contact_unlocks_a_translated_name_and_keeps_the_working_drawing() -> void:
	Book.record(_attempt("tried"))
	var success := _attempt("known")
	success.trace = PackedVector2Array([Vector2.ZERO, Vector2.ONE])
	var known := Book.record(success)
	t.eq(Book.title(known), Loc.t("Steam Cloud") + Book.BETWEEN + "Bolt", "what this order of Steam does (test_book_names.gd)")
	t.eq(Book.title(known.merged({"payload": "earth"}, true)), SpellNames.render(Grammar.name_parts("fire", "earth", "bolt", false)), "else the game grammar, in the current locale")
	t.check(known.attempts == 2 and known.hits == 1, "one miss and one hit")
	t.check(Book.effect(known) == success.effect and known.surface == "robe", "real result retained")
	t.check(Book.rename_spell(known.key, "  אדים\nחמים  "), "Unicode alias")
	var miss := Book.record(_attempt("tried"))
	t.eq(Book.title(miss), "אדים חמים", "custom name survives misses")
	t.eq(miss.trace, [[0.0, 0.0], [1.0, 1.0]], "a miss preserves the successful stroke")
	t.check(miss.hits == 1 and miss.attempts == 3 and miss.state == "known", "discovery never regresses")
	var later := Book.record(success)
	t.check(later.hits == 2 and later.attempts == 4 and Book.title(later) == "אדים חמים", "success keeps alias")
	t.check(Book.rename_spell(known.key, ""), "erase alias")
	t.eq(Book.title(Book.entries()[0]), Book.title(known), "restore grammar title")
	t.check(not Book.rename_spell(known.key, "?"), "reserved discovery marker")


func test_water_screen_and_globe_keep_distinct_titles_on_reload() -> void:
	var screen := Book.record(_attempt("known", "water", "levitation"))
	var globe := Book.record(_attempt("known", "levitation", "water"))
	var screen_title := Book.title(screen)
	var globe_title := Book.title(globe)
	t.check(screen_title != globe_title and screen_title != "?" and globe_title != "?", "two discoveries")
	t.check(Book.rename_spell(globe.key, "Bubble"), "personal name only on the globe")
	Save.reset()
	Save.load_save()
	var pages := Book.entries()
	if not t.check(pages.size() == 2, "both water orders restored"):
		return
	t.eq(Book.title(pages[0]), "Bubble", "custom name survives a reload")
	t.eq(Book.title(pages[1]), screen_title, "the screen keeps its own name")
	t.check(Book.rename_spell(globe.key, ""), "restore localized globe title")
	t.eq(Book.title(Book.entries()[0]), globe_title, "globe returns to its own title")


func test_floating_water_effects_include_the_coat_exception_in_each_language() -> void:
	var previous := Loc.code()
	var english := ["Each drop stops one shot from either side.", "The water globe traps solid shots, then lets them fall.",
		"Your water coat slows the first shot. It can still hit you."]
	var pages := []
	for args: Array in [["water", "levitation", "bolt"], ["levitation", "water", "bolt"], ["levitation", "water", "imbue"]]:
		var event := _attempt("known", args[0], args[1], args[2])
		event.effect = ""
		pages.append(Book.record(event))
	for locale: Array in Loc.LANGS:
		var code := String(locale[0])
		Loc.apply(code)
		var seen := {}
		for i in pages.size():
			var actual := Book.effect(pages[i])
			t.eq(actual, Loc.t(english[i]), code + " expected water effect")
			t.check(not actual.is_empty() and (actual == english[i]) == (code == "en"), code + " translated")
			seen[actual] = true
		t.eq(seen.size(), 3, code + " screen, globe and coat are distinct")
	Loc.apply(previous)


func test_direction_and_form_are_distinct_but_count_each_payload_once() -> void:
	var a := _attempt("known")
	a.effect = ""
	var steam := Book.record(a)
	var b := _attempt("known", "water", "fire")
	b.effect = ""
	var reverse := Book.record(b)
	t.check(steam.key != reverse.key and Book.effect(steam) != Book.effect(reverse), "ordered matrix effects")
	Book.record(_attempt("tried", "fire", "water", "beam"))
	Book.record(_attempt("known", "fire", ""))
	Book.record(_attempt("seen", "fire", "earth"))
	Book.record(_attempt("known", "fire", "fire"))
	t.eq(Book.entries().size(), 6, "reverse, another form and single school are separate")
	t.eq(Book.entries()[0].key, "fire|fire|bolt", "newest first")
	t.eq(Book.count_for("fire"), 2, "water once across forms, fire once, untried earth excluded")
	t.eq(Book.count_for("water"), 1, "reverse belongs to the other school")
	Book.record(a)
	t.eq(Book.entries()[0].key, steam.key, "most recent personal cast first")
	var pit := _attempt("known", "earth", "", "raise")
	pit.inverse = true
	var row := Book.record(pit)
	t.eq(Book.title(row), SpellNames.render(Grammar.name_parts("earth", "", "raise", true)), "inverse noun")


func test_first_lesson_effects_follow_the_current_language_after_discovery() -> void:
	var previous := Loc.code()
	var pages := []
	for order: Array in [["fire", "water"], ["water", "fire"]]:
		var row := Recorder.receive({"slot": 0, "subject": order[0], "payload": order[1], "form": "bolt",
			"inverse": false, "trace": PackedVector2Array([Vector2.ZERO, Vector2.ONE]),
			"mixed": true, "outcome": "known", "surface": "wood"}, 0)
		if not t.check(row.get("state") == "known", "ordered lesson result reached the book"):
			return
		pages.append(row)
	var saved := Book.entries()
	Loc.apply("en")
	var original := {}
	for row: Dictionary in pages:
		var legacy := row.duplicate()
		legacy.effect = ""
		original[row.key] = Book.effect(legacy)
	for locale: Array in Loc.LANGS:
		var code := String(locale[0])
		Loc.apply(code)
		var captions := []
		for row: Dictionary in pages:
			var caption := Book.caption(row)
			captions.append(caption)
			t.eq(caption, Book.effect(row), code + " result card and book agree")
			t.check(not caption.is_empty() and (caption == row.effect) == (code == "en"),
				code + " localized reaction " + row.effect)
			var legacy := row.duplicate()
			legacy.effect = ""
			var summary := Book.effect(legacy)
			t.check(not summary.is_empty() and (summary == original[row.key]) == (code == "en"),
				code + " older page without a recorded effect")
		t.check(captions[0] != captions[1], code + " reversing the glyphs changes the steam caption")
		for subject: String in ["fire", "water", "air", "ice", "blades", "shadow"]:
			var damage := String(Grammar.school(subject).damage).capitalize()
			var effect := Book.effect({"state": "known", "subject": subject, "form": "bolt"})
			t.check(not effect.is_empty() and (effect == damage) == (code == "en"),
				code + " localized single-school effect " + damage)
	Loc.apply(previous)
	t.eq(Book.entries(), saved, "language switching leaves the original discovery keys intact")


func test_saved_book_roundtrips_without_mutating_the_profile_or_exposing_references() -> void:
	Save.set_value("untouched", {"value": 77})
	var row := Book.record(_attempt("known"))
	Book.rename_spell(row.key, "Long ".repeat(15))
	Book.record(_attempt("seen", "air", "ice"))
	Save.reset()
	Save.load_save()
	var rows := Book.entries()
	t.eq(rows.size(), 2, "actual JSON reload")
	t.check(rows[0].state == "seen" and rows[1].hits == 1, "order and numeric counters survive")
	t.check(rows[1].alias.length() <= Book.MAX_ALIAS and rows[1].alias.length() > 0, "alias bounded")
	t.eq(Save.get_value("untouched"), {"value": 77.0}, "other save fields survive")
	row.trace[0][0] = 9.0
	rows[1].trace[0][0] = 42
	rows[1].state = "tried"
	t.check(Book.entries()[1].trace[0][0] == 0.0 and Book.entries()[1].state == "known", "read views are detached")


func test_normalized_trace_preserves_aspect_endpoints_and_finite_bounds() -> void:
	var s := Stroke.new()
	s.add(Vector2(50, 40), 0)
	s.add(Vector2(50, 40), 0.1)
	s.add(Vector2(150, 90), 0.2)
	var line := Book.trace_of(s)
	t.check(line.size() == 2 and line[0].is_equal_approx(Vector2(0, 0.25)) and line[-1].is_equal_approx(Vector2(1, 0.75)), "short line centred and not stretched")
	for n in 2000:
		s.add(Vector2(151.0 + n, 85.0 + sin(n * 0.03) * 20.0), 0.21 + n * 0.001)
	s.add(Vector2(NAN, INF), 3.0)
	line = Book.trace_of(s)
	t.check(line.size() == Book.MAX_TRACE and is_zero_approx(line[0].x) and is_equal_approx(line[-1].x, 1.0), "long trace bounded and ending intact")
	for p in line:
		t.check(p.is_finite() and p == p.clamp(Vector2.ZERO, Vector2.ONE), "safe page coordinate")
	t.check(Book.trace_of(null).is_empty() and Book.trace_of(Stroke.new()).is_empty(), "missing line")


func test_bad_rows_are_isolated_and_unreadable_attempts_do_not_add_spells() -> void:
	for bad: Dictionary in [{"subject": "missing"}, {"payload": 23}, {"form": "missing"}, {"outcome": "maybe"}]:
		var attempt := _attempt("known")
		attempt.merge(bad, true)
		t.check(Book.record(attempt).is_empty(), "reject invalid identity or state")
	t.check(Book.entries().is_empty() and not Book.rename_spell("bogus", "x"), "no accidental unlock")
	var row := Book.record(_attempt("known"))
	row.trace = [[1, INF], "bad", [-1, 2]]
	row.hits = "bad"
	row.attempts = -20
	Save.data[Book.SAVE_KEY] = [null, "noise", {"state": "known"}, row, row]
	var rows := Book.entries()
	t.check(rows.size() == 1 and rows[0].hits == 1 and rows[0].attempts == 1, "isolate malformed and duplicate rows")
	t.eq(rows[0].trace, [[0.0, 1.0]], "bad coordinates cleaned")
	Save.data[Book.SAVE_KEY] = "corrupt"
	t.check(Book.entries().is_empty(), "bad top level")
	t.eq(Book.record(_attempt("tried")).attempts, 1, "new progress still saves")



func test_many_hits_keep_the_latest_page_across_an_immediate_reload() -> void:
	for i in 12:
		Book.record(_attempt("known"))
	Save.set_value("untouched", "new value")
	for i in 7:
		Book.record(_attempt("tried"))
	t.eq(Book.entries()[0].attempts, 19, "the page updates on the same frame")
	Save.reset()
	Save.load_save()
	var page: Dictionary = Book.entries()[0]
	t.eq(page.attempts, 19, "no newer entry was overwritten by an old snapshot")
	t.eq(page.hits, 12, "all successes persist")
	t.eq(Save.get_value("untouched"), "new value", "normal profile updates serialize behind the writer")


func test_ap_guide_by_order_form_and_first_glyph() -> void:
	# Default, normal flight, Nova, Imbue. Ray also has its own lens action.
	var samples := {}
	var cues := {
		"necromancy+size": ["carry", "carry", "without raising bones", "Shrinks your attacker"],
		"size+necromancy": ["room to rise", "stomping giant", "room to rise", "without raising a walker"],
		"size+blades": ["wider cuts", "old wound", "wider cuts", "cuts and pushes"],
		"lightning+size": ["topple", "topple", "topple", "changes their size"],
		"size+lightning": ["wet foes", "wet foes", "wet foes", "without jumping"],
		"levitation+size": ["either side", "either side", "either side", "either side"],
	}
	for pair: String in cues:
		var ids := pair.split("+")
		for form: String in ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]:
			for inverse: bool in [false, true]:
				var row := {"subject": ids[0], "payload": ids[1], "form": form, "inverse": inverse,
					"state": "known", "surface": "body", "effect": ""}
				var index := 1 if not inverse and form in ["bolt", "burst", "beam"] else 0
				if form == "nova":
					index = 2
				if form == "imbue":
					index = 3
				var cue: String = "Tow the lens" if pair == "levitation+size" and form == "beam" else cues[pair][index]
				var label := "%s %s inverse=%s" % [pair, form, inverse]
				var line := Book.effect(row)
				t.check(line.contains(cue) and line.length() <= 60, label + " " + line)
				samples[line] = row.duplicate()
				row.surface = "ward"
				t.eq(Book.effect(row), Loc.t("Ward"), label + " blocked")
				row.effect = "Impact"
				t.eq(Book.effect(row), Loc.t("Impact"), label + " saved")
				for state: String in ["seen", "tried", "unknown"]:
					row.state = state
					t.eq(Book.effect(row), "", label + " " + state)
					row.effect = ""
	var previous := Loc.code()
	for locale: Array in Loc.LANGS:
		Loc.apply(locale[0])
		for english: String in samples:
			var actual := Book.effect(samples[english])
			t.eq(actual, Loc.t(english), "guide follows active language")
			t.check(not actual.is_empty() and (actual == english) == (locale[0] == "en"), locale[0] + " " + english)
	Loc.apply(previous)
	var other := Grammar.matrix_entry("fire", "water")
	t.eq(Book.effect({"subject":"fire", "payload":"water", "form":"bolt", "state":"known"}),
		Loc.t(String(other.result).split(". ")[0] + "."), "unrelated matrix fallback")


# Capture the actual wrapped Practice copy without a second simulated court.
class PracticeSlate extends "res://scripts/ordan/book/lab_slate.gd":
	var lines := []

	func _draw() -> void:
		_width = 365.0
		_outcome(Vector2.ZERO)

	func _wrap(at: Vector2, words: String, px: int, width: float, colour: Color, strong := false) -> void:
		lines.append(words)
		super(at, words, px, width, colour, strong)


func test_ap_discovery_in_book_and_practice() -> void:
	var lab := preload("res://scripts/ordan/book/spell_lab.gd").new()
	var attempt := {"subject":"size", "payload":"blades", "form":"bolt", "surface":"body", "outcome":"known"}
	var row := Book.record(attempt)
	var line := Book.effect(row)
	lab.on_entry(row)
	t.eq(Book.effect(lab.last), line, "practice uses discovered effect")
	var slate := PracticeSlate.new()
	slate.lab = lab
	lab.comparing = true
	add_child(slate)
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(line in slate.lines, "Practice comparison draws the learned tactic")
	slate.free()
	Book.rename_spell(row.key, "Edge")
	attempt.outcome = "tried"
	row = Book.record(attempt)
	row.outcome = "tried"
	lab.on_entry(row)
	t.eq(Book.effect(lab.last), "", "practice miss after discovery")
	t.eq(Book.effect(row), "", "no guide on raw miss receipt")
	lab.free()
	var view := preload("res://scripts/ordan/book/book_view.gd").new()
	add_child(view)
	await get_tree().process_frame
	t.eq(Book.title(view.rows[0]), "Edge", "alias survives")
	t.eq(view.rows[0].effect, "", "guide never stored")
	var shown := false
	for label: Label in view.find_children("*", "Label", true, false):
		if label.text == Loc.t("Body") + "   ·   " + line:
			shown = true
	t.check(shown, "open page shows surface and learned tactic after a miss")
	view.queue_free()
	await get_tree().process_frame


func test_ringside_guide_after_a_real_entry() -> void:
	var prev := Loc.code()
	Loc.apply("en")
	for payload: String in ["animation", "chaos"]:
		var ev := CastEvent.new()
		ev.spec = SpellSpec.new()
		ev.spec.subject = "metal"
		ev.spec.payload = payload
		ev.spec.form = "bolt"
		ev.spec.quality = RecognitionResult.Quality.CLEAN
		ev.set_meta(&"field_cast", true)
		var row := Recorder.trial(ev, "body")
		var guide := Book.effect(row)
		t.check(guide.contains("glove" if payload == "animation" else "bank off"), "local field discovery shows the tactic")
		var pages := Book.entries().filter(func(item):return item.key == row.key)
		if t.check(pages.size() == 1, "saved one discovery on the correct page"):
			t.eq(Book.effect(pages[0]), guide, "reopened page")
		t.eq(Book.effect(Recorder.trial(ev, "ward")), "Ward", "no launch after a block")
		t.eq(Book.effect(Recorder.trial(ev, "")), "", "no trick revealed by a miss")
		row.effect = String(Grammar.school("metal").damage).capitalize()
		t.eq(Book.effect(row), guide, "a legacy damage label no longer hides the tactic")
		row.effect = "Impact"
		t.eq(Book.effect(row), "Impact", "keep a more specific observation")
	Loc.apply(prev)


func test_ringside_effects_follow_the_language_and_the_form() -> void:
	var prev := Loc.code()
	Loc.apply("en")
	var keys := {}
	for payload: String in ["animation", "chaos"]:
		for form: String in Book.FIELD_FORMS:
			var row := {"subject":"metal", "payload":payload, "form":form, "state":"known", "surface":"body"}
			var effect := Book.effect(row)
			if payload == "animation":
				t.check(effect.contains("second punch"), form + " teaches timing")
			else:
				t.check(effect.contains("bank off") == (form == "bolt"), form + " only Bolt banks")
			keys[effect] = row
	t.eq(keys.size(), 3, "three distinct guides")
	for locale: Array in Loc.LANGS:
		Loc.apply(locale[0])
		for english: String in keys:
			var translated := Book.effect(keys[english])
			t.check(not translated.is_empty() and (english == translated) == (locale[0] == "en"), str(locale[0]) + " learned hint " + english)
	Loc.apply(prev)


func test_echo_guide_after_a_real_entry() -> void:
	var prev := Loc.code()
	Loc.apply("en")
	for subject: String in ["alchemy", "sound"]:
		var ev := CastEvent.new()
		ev.spec = SpellSpec.new()
		ev.spec.subject = subject
		ev.spec.payload = "sound" if subject == "alchemy" else "alchemy"
		ev.spec.form = "bolt"
		ev.spec.quality = RecognitionResult.Quality.CLEAN
		ev.set_meta(&"field_cast", true)
		var row := Recorder.trial(ev, "body")
		var guide := Book.effect(row)
		t.check(guide.contains("Stop to brake" if subject == "alchemy" else "Cross slowly"), "a paid encounter reveals the right counter for this order")
		var pages := Book.entries().filter(func(item): return item.key == row.key)
		if t.check(pages.size() == 1, "one entry for this order"):
			t.eq(Book.effect(pages[0]), guide, "reopen the correct page")
		t.eq(Book.effect(Recorder.trial(ev, "ward")), "Ward", "a blocked cast stays blocked")
		t.eq(Book.effect(Recorder.trial(ev, "")), "", "a miss never reveals a tactic")
		row.effect = String(Grammar.school(subject).damage).capitalize()
		t.eq(Book.effect(row), guide, "the old generic label gives way to the tactic")
		row.effect = "Impact"
		t.eq(Book.effect(row), "Impact", "keep a specific observation")
	Loc.apply(prev)


func test_echo_guides_follow_order_form_and_language() -> void:
	var prev := Loc.code()
	Loc.apply("en")
	var keys := {}
	for form: String in Book.FIELD_FORMS:
		var bell := {"subject":"alchemy", "payload":"sound", "form":form, "state":"known", "surface":"body"}
		var lane := {"subject":"sound", "payload":"alchemy", "form":form, "state":"known", "surface":"body"}
		var fragile := form in ["nova", "rune"]
		t.check(Book.effect(bell).contains("shatters" if fragile else "fling you forward"), form + " bell behaviour")
		t.check(Book.effect(lane).contains("sideways"), form + " piano direction")
		keys[Book.effect(bell)] = bell
		keys[Book.effect(lane)] = lane
	t.eq(keys.size(), 3, "break, launch and piano")
	for locale: Array in Loc.LANGS:
		Loc.apply(locale[0])
		for english: String in keys:
			var line := Book.effect(keys[english])
			t.check(not line.is_empty() and (english == line) == (locale[0] == "en"), str(locale[0]) + " echo tactic")
	Loc.apply(prev)
