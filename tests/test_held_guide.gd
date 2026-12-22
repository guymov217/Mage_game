extends "res://tests/duel_a_kit.gd"
## Optional G cards shared by free practice and the direct courtyard.
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func test_pen_action_and_tied_score_have_distinct_translations() -> void:
	var previous := Loc.code()
	for lang in Loc.LANGS:
		Loc.apply(lang[0])
		var action := Loc.t("Draw glyph")
		t.check(action != Loc.t("Draw"), "the drawing action is distinct from a tied result in " + str(lang[0]))
		if lang[0] != "en":
			var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/creatures/%s.json" % lang[0]))
			t.eq(action, words["Draw"], "practice and the Academy agree on drawing")
		for swap in [false, true]:
			var controls := preload("res://scripts/ordan/spell_practice.gd").pen_controls(swap)
			t.check(controls.begins_with(("RMB" if swap else "LMB") + "   " + action), "the pen follows the primary button")
			t.check(controls.contains(("LMB" if swap else "RMB") + "   " + Loc.t("Ward")), "the guard uses the other button")
	Loc.apply(previous)


func _next_card(code: Key = KEY_G) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = down
		get_viewport().push_input(key)
	await frames(1)


func test_optional_g_pages_demonstrate_fire_without_advancing_the_lesson() -> void:
	var lab := Lab.open(self, true, true) as Lab
	var c := lab.court
	var slate := Slate.new()
	slate.lab = lab
	c.hud.add_child(slate)
	await Kit.steps(self, 54)
	await _next_card()
	t.eq(slate._example, 0, "G leaves the first lesson alone")
	lab.toggle_lesson()
	for i in 5:
		await _next_card()
	for form: String in ["nova", "imbue"]:
		var n := slate._example
		t.eq(Slate.FORMS[n], form, "G reaches the optional " + form)
		var st := Slate.example(n)
		var split := Slate._hold_split(st)
		if t.check(split > 0, "a visible pause separates M and the ending"):
			var mid := Slate._held_time(st, split, 1.60)
			t.check(mid > st.times[split] and mid < st.times[split + 1], "the chalk waits at the join")
			t.check(is_equal_approx(Slate._held_time(st, split, 3.2), st.released_at), "the whole ending remains visible")
		var before := c.casting.events.size()
		await draw(c, st, c.caster.wand_hand())
		if t.check(c.casting.events.size() == before + 1, "one cast from the displayed " + form):
			var ev: CastEvent = c.casting.events.back()
			t.eq(ev.spec.form, form, "the live hand recognized the G page")
			t.check(ev.spec.subject == "fire" and ev.spec.payload.is_empty(), "one Fire glyph")
			t.check(ev.result.charge_s > 0.40 and ev.mana_before > ev.mana_after, "the optional pause charged a paid cast")
			t.check(not c.caster.charged(), "no aim click required")
		await Kit.steps(self, 50)
		c.hud.set_motion_preference("off")
		await _next_card()
	for school: String in ["air", "telekinesis"]:
		var page := slate._example
		t.eq(page, Slate.mark_slot(school), "the placed mark and practice card agree")
		t.eq(Slate.SCHOOL[page].to_lower(), school, "school after Imbue")
		var read := c.casting.recognizer.recognize(Slate.example(page), c.casting.read_opts())
		t.check(read.ending == "mark" and read.glyphs.size() == 1 and Grammar.school_of(read.subject()) == school
				and c.casting.form_allowed("mark", read), "usable single " + school + " Mark")
		t.check(Slate.mark_hint(page, true).begins_with(Loc.t(Slate.SCHOOL[page])), "reticle names the active school")
		await _next_card()
	for page: int in [Slate.EARTH_ORBIT, Slate.AIR_ORBIT, Slate.AIR_TETHER]:
		t.eq(slate._example, page, "the physical forms follow both Marks")
		var read := c.casting.recognizer.recognize(Slate.example(page), c.casting.read_opts())
		t.eq(read.ending, Slate.FORMS[page], "complete ending recognized")
		t.eq(Grammar.school_of(read.subject()), Slate.SCHOOL[page].to_lower(), "matching school")
		t.check(c.casting.form_allowed(read.ending, read), "admitted in free practice")
		t.eq(c.casting.will_charge(read), page == Slate.AIR_TETHER, "only the line requires aiming")
		await _next_card()
	t.eq(slate._example, Slate.mark_slot("ice"), "Ice Mark follows Air Tether")
	var ice := c.casting.recognizer.recognize(Slate.example(Slate.ICE_MARK), c.casting.read_opts())
	t.check(ice.ending == "mark" and Grammar.school_of(ice.subject()) == "ice" and c.casting.form_allowed("mark", ice), "usable diagram for Ice")
	t.check(Slate.mark_hint(Slate.ICE_MARK, true).begins_with(Loc.t("Ice")), "the live reticle identifies Ice")
	await _next_card()
	t.eq(slate._example, Slate.ICE_TETHER, "Ice Tether follows Ice Mark")
	var cord := c.casting.recognizer.recognize(Slate.example(Slate.ICE_TETHER), c.casting.read_opts())
	t.check(cord.ending == "tether" and Grammar.school_of(cord.subject()) == "ice"
			and c.casting.form_allowed("tether", cord) and c.casting.will_charge(cord), "the lasso waits for aim")
	await _next_card()
	t.eq(slate._example, 0, "the next G returns to Fire Mark")
	t.eq(lab.lesson_step, 0, "neither example completes a lesson step")
	lab.queue_free()
	await Kit.steps(self, 3)
	Physique.forced = ""


func test_direct_practice_g_forms_are_available_with_swapped_buttons() -> void:
	var c := Courtyard.open(self, true, true)
	preload("res://scripts/ordan/spell_practice.gd").attach(c)
	DuelSpells.attach(c)
	var slate := Slate.new()
	slate.practice = c
	c.hud.add_child(slate)
	c.caster.swap_buttons = true
	await Kit.steps(self, 25)
	for i in Slate.FORMS.size():
		t.eq(slate._example, i, "the direct practice lane shows the same sequence")
		var got := c.casting.recognizer.recognize(Slate.example(i), c.casting.read_opts())
		t.eq(got.ending, Slate.FORMS[i], "the drawing matches the title")
		t.check(c.casting.form_allowed(got.ending, got), "the form works here")
		await _next_card()
	t.eq(Slate.FORMS.size(), 14, "the two ice exercises follow the wind line")
	t.eq(slate._example, 0, "all examples cycle")
	t.check(c.caster.swap_buttons and c.casting.events.is_empty(), "turning pages never casts or changes controls")
	c.queue_free()
	await Kit.steps(self, 4)
	Physique.forced = ""


func test_chalk_pages_can_go_back_and_leave_the_active_orbit() -> void:
	var lab := Lab.open(self, true, true) as Lab
	var c := lab.court
	var slate := Slate.new()
	slate.lab = lab
	c.hud.add_child(slate)
	await Kit.steps(self, 54)
	await _next_card(KEY_PAGEUP)
	t.eq(slate._example, 0, "no shortcuts in the lesson")
	lab.toggle_lesson()
	await _next_card(KEY_PAGEUP)
	t.eq(slate._example, Slate.ICE_TETHER, "a single back step from Fire reaches Ice Tether")
	await _next_card(KEY_PAGEDOWN)
	t.eq(slate._example, 0, "PgDown wraps")
	for i in Slate.FORMS.size():
		t.check(not Slate.card_hint(i).is_empty(), "each exercise includes a hint")
		if Slate.FORMS[i] == "mark":
			var demo := Slate.example(i)
			var join := Slate._hold_split(demo, true)
			if t.check(join > 0 and join + 2 < demo.size(), "separate tick and glyph for mark %d" % i):
				var pause := demo.times[join + 1] - demo.times[join]
				t.check(pause >= 0.2 and pause < Tuning.f("casting.comma_pause_s"), "the demonstration is one glyph")
				t.check(Slate._held_time(demo, join, 1.4) < demo.times[join + 1], "chalk pauses before the tick")
	c.hud.set_motion_preference("off")
	await draw(c, Slate.example(Slate.EARTH_ORBIT))
	await Kit.steps(self, 55)
	var suggestion := slate._suggestion(c)
	t.eq(suggestion.get("slot", -1), Slate.EARTH_ORBIT, "Earth Orbit overrides the Fire page")
	t.eq(suggestion.get("hint", ""), Slate.orbit_hint(Slate.EARTH_ORBIT), "displays the correct counter")
	await _next_card()
	t.eq(slate._example, Slate.AIR_ORBIT, "G steps forward from the visible card")
	t.check(slate._suggestion(c).is_empty(), "turning the page dismisses just this cast")
	t.check(c.get_node("SchoolOrbit").left() > 0, "turning the page does not consume the spell")
	await Kit.steps(self, 45)
	await draw(c, Slate.example(Slate.AIR_ORBIT))
	await Kit.steps(self, 45)
	t.eq(slate._suggestion(c).get("slot", -1), Slate.AIR_ORBIT, "a fresh orbit suggests its own card")
	await _next_card(KEY_PAGEUP)
	t.eq(slate._example, Slate.EARTH_ORBIT, "previous also uses the shown page")
	lab.queue_free()
	await Kit.steps(self, 4)
	Physique.forced = ""
