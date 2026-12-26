extends "res://tests/duel_a_kit.gd"
## The saved path alone cannot tell a Bolt from a Ray.
const Guide := preload("res://scripts/ordan/book/ending_help.gd")
const View := preload("res://scripts/ordan/book/book_view.gd")
const Practice := preload("res://scripts/ordan/spell_practice.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func test_book_and_practice_explain_the_same_timing_in_each_language() -> void:
	var previous := Loc.code()
	var view := View.new()
	for lang in Loc.LANGS:
		Loc.apply(lang[0])
		var ray := "Ray" if Loc.code() == "en" else Loc.t("Beam")
		var rule := Guide.comparison()
		var threshold := "%.2f" % Tuning.f("casting.beam_hold_s")
		t.check(Loc.t("Bolt") in rule and ray in rule and threshold not in rule and Loc.t("hold until it lights up") in rule, "both finishes in " + Loc.code())
		t.check(rule in view._primer_cue({"subject": "water"}) and rule in Practice.glyph_hint(), "same lesson in " + Loc.code())
		t.check(rule not in view._primer_cue({"subject": "earth"}), "leave Wall instructions alone")
		t.check(view._formula({"subject": "water", "payload": "", "form": "beam"}).ends_with(ray), "match the live Ray label")
		t.check(view._formula({"subject": "water", "payload": "", "form": "bolt"}).ends_with(Loc.t("Bolt")), "match the Bolt label")
		for hand in [Loc.t("left"), Loc.t("right")]:
			t.eq(Guide.aim("bolt", hand), Loc.t("Aim now. Click the %s mouse button to fire.") % hand, "Bolt fires on click")
			t.eq(Guide.aim("beam", hand), Loc.t("Aim and hold the %s mouse button to fire.") % hand, "Ray needs a held button")
	Loc.apply(previous)
	view.free()


func test_water_ray_gets_a_timing_correction_then_water_bolt_advances() -> void:
	var lab := Lab.open(self, true, true) as Lab
	await Kit.steps(self, 54)
	var c := lab.court
	lab.lesson_step = 1
	t.check(Guide.comparison("\n") in lab.instruction(), "show both endings before drawing")
	await draw(c, stroke("wave", "beam", 0.23, 0.0, 2, {"beam_hold_s": Tuning.f("casting.beam_hold_s") + 0.2}))
	t.check(c.caster.charged() and c.casting.charge.form == "beam", "held wave becomes a Ray")
	for swapped in [true, false]:
		c.caster.swap_buttons = swapped
		t.eq(lab.instruction(), Guide.aim("beam", Loc.t("right") if swapped else Loc.t("left")), "held Ray uses casting hand")
	await tap(c)
	t.eq(lab.lesson_step, 1, "a Ray does not pass the Bolt exercise")
	t.eq(lab.notice, Loc.t("You held too long. Release as soon as the flick ends."), "fix timing instead of changing the angle")
	await Kit.steps(self, 78)
	await draw(c, stroke("wave", "bolt", 0.23, 0.20))
	await tap(c)
	t.eq(lab.lesson_step, 2, "a quick release passes the same exercise")
	lab.queue_free()
	await Kit.steps(self, 3)
	Physique.forced = ""
