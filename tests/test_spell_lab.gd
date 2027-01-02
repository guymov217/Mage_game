extends "res://tests/duel_a_kit.gd"
## Real controls throughout. The lab does not synthesize casts or change the save.
const Recorder := preload("res://scripts/ordan/book/cast_record.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _open(lesson := false) -> Lab:
	var lab := Lab.open(self, true, lesson) as Lab
	await Kit.steps(self, 54)
	return lab


func _close(lab: Lab) -> void:
	lab.queue_free()
	await Kit.steps(self, 3)
	Physique.forced = ""


func _key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(1)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await frames(1)


func test_target_keys_aim_a_real_ray_and_reset_rebuilds_the_court() -> void:
	var lab := await _open()
	var c := lab.court
	t.eq(c.casting.read_opts().symbols,GlyphShapes.all_symbols(),"all 28 in free practice")
	lab.toggle_lesson()
	t.eq(c.casting.read_opts().symbols,Caster.mvp_symbols(),"first lesson keeps its own alphabet")
	lab.toggle_lesson()
	t.eq(c.casting.read_opts().symbols,GlyphShapes.all_symbols(),"free practice restores the whole book")
	var f: Fighter = c.wizards[1].f
	var dist: float = f.torso.global_position.distance_to(c.wizards[0].f.torso.global_position)
	t.check(absf(dist - 12.0) < 0.15, "12 metre wizard lane")
	t.check(c.casting.forms_allowed.is_empty() and c.casting.draw_then_aim, "all practice forms and duel aiming")
	for i in [1, 2, 0]:
		await _key(KEY_1 + i)
		t.eq(lab.selected, i, "selected by number")
		var hit := c.magister.aim_hit()
		if i == 0:
			t.check(hit.collider is VoxelPart and hit.collider.fighter == f, "crosshair actually meets the wizard")
		else:
			t.check(hit.collider == (lab.screen if i == 1 else lab.stone), "crosshair meets selected cover " + str(i))
	var rebuilt := []
	lab.court_ready.connect(func(next: Courtyard): rebuilt.append(next))
	lab.screen.struck(lab.screen.global_position + Vector3.UP, 750.0, Vector3.DOWN)
	t.check(not lab.select_target(1), "broken wood cannot be selected")
	await _key(KEY_R)
	await Kit.steps(self, 3)
	t.check(not is_instance_valid(c) and rebuilt.size() == 1 and rebuilt[0] == lab.court, "one new recorder binding")
	t.eq(lab.court.casting.read_opts().symbols,GlyphShapes.all_symbols(),"free practice survives reset")
	t.check(lab.select_target(1) and not lab.screen.broken and lab.screen.hp == lab.screen.hp_max, "fresh cover")
	var cs := lab.court.casting
	var ci := lab.court.caster
	ci.begin(ci.wand_hand())
	cs.part_schools = ["space", ""]
	t.eq(Slate.brush_label(lab.court),Loc.t("Space"),"a pause keeps the actual school in view")
	t.check(not Slate.example_matches(lab.court,0),"no Fire card while drawing Space")
	cs.part_schools = ["fire", ""]
	t.check(Slate.example_matches(lab.court,0),"keep the relevant example")
	cs.part_schools[1] = "space"
	t.eq(Slate.brush_label(lab.court),Loc.t("Fire")+"  ›  "+Loc.t("Space"),"both parts in drawing order")
	t.check(not Slate.example_matches(lab.court,0),"single example steps aside for a pair")
	ci.cancel("round")
	t.eq(Slate.brush_label(lab.court),"","clear the label on cancellation")
	t.check(Slate.example_matches(lab.court,0),"return the idle card")
	await _close(lab)


func test_air_bolt_explains_the_stop_and_manual_aim_beats_the_lesson() -> void:
	var lab := await _open(true)
	var c := lab.court
	lab.lesson_step = 1
	await draw(c, stroke("wave", "bolt", 0.23, 0.20))
	await tap(c)
	await _key(KEY_2)
	await Kit.steps(self, 78)
	t.eq(lab.selected, 1, "do not pull the camera away from the player's choice")
	lab.lesson_step = 3
	await draw(c, stroke("spiral", "bolt", 0.23, 0.20))
	t.check(c.caster.charged() and c.casting.charge.school == "air", "Air prepared with the wrong ending")
	t.eq(lab.instruction(), Loc.t("Click to fire. Try again and stop moving before you release."), "specific help while still aiming")
	await tap(c)
	t.eq(lab.lesson_step, 3, "a real Air Bolt still needs a retry")
	t.eq(lab.notice, Loc.t("Stop moving the mouse at the end. Then release for a Burst."), "specific help after firing")
	await _close(lab)


func test_lesson_requires_real_strokes_shield_and_dash() -> void:
	var lab := await _open(true)
	var c := lab.court
	var completed := []
	lab.lesson_finished.connect(func(): completed.append(true))
	for lesson: Array in [["M", "burst"], ["wave", "bolt"], ["square", "wall"], ["spiral", "burst"]]:
		var before := lab.lesson_step
		var goal: Array = Lab.LESSON[before]
		var shown := SpellNames.render(Grammar.name_parts(goal[0], "", goal[2], false), c.casting.language)
		t.check(shown in lab.title() and Loc.t(Slate.NAMES[before]) in lab.title(), "connect the lesson and the book")
		await draw(c, stroke(lesson[0], lesson[1], 0.23, 0.20))
		if lesson[1] != "burst":
			t.eq(lab.lesson_step, before, "charging alone does not pass")
			t.check(c.caster.charged(), "a real charged " + lesson[1])
			await tap(c)
		t.eq(lab.lesson_step, before + 1, "completed " + str(lesson))
		if before == 1:
			t.eq(lab.selected, 0, "the camera stays on Water in flight")
		await Kit.steps(self, 78)
		if before == 1:
			t.eq(lab.selected, 2, "then aim the wall away from the pair exercise")
	c.caster.press(L)
	await Kit.steps(self, 3)
	t.check(lab.ward.up and lab.lesson_step == 5, "empty hand raised the pane")
	c.caster.unpress(L)
	await Kit.steps(self, 2)
	c.caster.keys.w = true
	c.caster.dodge()
	c.caster.keys.w = false
	await Kit.steps(self, 75)
	t.check(lab.lesson_step == 6 and lab.dodge.dashes.size() == 1, "dash from real input")
	for order: Array in [["M", "wave"], ["wave", "M"]]:
		await draw(c, stroke(order[0], "bolt", 0.23, 0.25, 2, {"symbols": order, "speed": 1.2, "comma_s": 0.55}))
		await tap(c)
		await Kit.steps(self, 70)
	t.check(completed.size() == 1 and lab.lesson_step == lab.LESSON.size(), "both orders complete the lesson exactly once")
	t.eq(lab.spells.casts, 6, "all six casts actually fired")
	await _close(lab)


func test_reverse_order_compare_uses_two_physical_impacts_and_survives_reset() -> void:
	var lab := await _open()
	var recorder := Recorder.attach(lab.court, [lab.court.casting]) as Recorder
	recorder.entry.connect(lab.on_entry)
	# Exercise the real UI's responsive controls under the dummy renderer too.
	var slate := Slate.new()
	slate.lab = lab
	lab.court.hud.add_child(slate)
	for order: Array in [["M", "wave"], ["wave", "M"]]:
		var c := lab.court
		lab.select_target(0)
		await draw(c, stroke(order[0], "bolt", 0.23, 0.25, 2, {"symbols": order, "speed": 1.2, "comma_s": 0.55}))
		await tap(c)
		var spec := c.casting.events.back().spec as SpellSpec
		await Kit.steps(self, 86)
		t.check(lab.last.get("state") == "known" and lab.last.get("surface") == "body" and
			lab.last.get("subject") == spec.subject and lab.last.get("payload") == spec.payload,
			"recorder notified the lab of a real impact")
		t.check(float(lab.last.get("momentum", 0)) > 0.0 and float(lab.last.get("distance", 0)) > 9.0,
			"measured physical contact " + str(order))
		await frames(8)
	t.check(lab.comparing and lab.comparison.size() == 2, "both orders available")
	if lab.comparison.size() == 2:
		const Pages := preload("res://scripts/ordan/book/grimoire.gd")
		t.check(Pages.caption(lab.comparison[0]) != Pages.caption(lab.comparison[1]), "two reaction titles despite the common Steam Lance noun")
		t.check(lab.comparison[0].subject == lab.comparison[1].payload and
			lab.comparison[0].payload == lab.comparison[1].subject, "compare only reverse pairs")
	lab.reset_room()
	await frames(5)
	t.eq(lab.comparison.size(), 2, "results retained through a reset")
	lab.on_entry({"subject":"fire", "payload":"water", "form":"bolt",
		"state":"known", "outcome":"tried", "surface":"body", "effect":"Earlier hit"})
	t.check(lab.last.state == "tried" and lab.last.surface == "" and lab.last.effect == "",
		"a miss stays a miss even if the grimoire remembers the spell")
	lab.on_entry({"subject":"air", "payload":"", "form":"burst", "state":"tried"})
	t.check(not lab.comparing and lab.last.subject == "air", "new single result visible")
	await _key(KEY_C)
	t.check(lab.comparing and lab.comparison.size() == 2, "comparison is recallable")
	await _close(lab)


func test_book_overlay_suspends_input_and_shortcuts_resume() -> void:
	var lab := await _open()
	var go := []
	lab.duel_requested.connect(func(): go.append(true))
	lab.court.caster.keys.w = true
	lab.suspend(true)
	t.check(not lab.court.caster.can_process() and not lab.court.caster.keys.w, "the book freezes the practice court")
	await _key(KEY_ENTER)
	t.check(go.is_empty(), "no underlying lab shortcut")
	lab.suspend(false)
	# F let go while the academy's book lay over the court: the one in his hand does not stay held up close.
	var mine: Node = DuelMatch.Glance.of(lab.court)
	lab.court.caster.book_key.emit(true)
	t.check(mine.is_open() and mine.showing, "held up close")
	lab.suspend(true)
	lab.suspend(false)
	t.check(mine.is_open() and not mine.showing, "the court frozen and back: beside him, still open")
	lab.court.caster.book(false)
	await _key(KEY_L)
	await _key(KEY_ENTER)
	t.check(lab.lesson and lab.court.caster.can_process() and go.size() == 1, "lesson and duel keyboard paths")
	await _close(lab)


func test_lesson_pairs_count_an_actual_raise_and_require_the_reverse_order() -> void:
	var lab := await _open(true)
	lab.lesson_step = 6
	var c := lab.court
	var finished := []
	lab.lesson_finished.connect(func(): finished.append(true))
	var progress := [0.0]
	c.caster.stroke_started.connect(func(_hand: int, _at: Vector3): progress[0] = lab.pause_progress())
	var pair := stroke("M", "raise", 0.23, 0.12, 2, {"symbols": ["M", "wave"], "speed": 1.2, "comma_s": 0.55})
	await draw(c, pair)
	t.eq(progress[0], 0.0, "the pause gauge starts empty")
	t.check(c.caster.charged() and lab.lesson_step == 6, "still have to fire the charge")
	await tap(c)
	t.eq(c.casting.last_event.spec.form, "raise", "the exact ending from the playtest")
	t.eq(lab.lesson_step, 7, "fire then water advances even with Raise")
	await Kit.steps(self, 80)
	await draw(c, stroke("M", "burst", 0.23, 0.12, 2, {"symbols": ["M", "wave"], "speed": 1.2, "comma_s": 0.55}))
	t.eq(lab.lesson_step, 7, "the same order cannot finish the lesson")
	await Kit.steps(self, 80)
	await draw(c, stroke("wave", "burst", 0.23, 0.12, 2, {"symbols": ["wave", "M"], "speed": 1.2, "comma_s": 0.55}))
	t.check(lab.lesson_step == 8 and finished.size() == 1, "reverse order without a flick finishes once")
	await _close(lab)


func test_lesson_pause_gauge_tracks_the_recognizer_and_next_symbol() -> void:
	var lab := await _open(true)
	lab.lesson_step = 6
	var c := lab.court
	var ci := c.caster
	var first := lab.instruction()
	var glyph := stroke("M", "burst", 0.22, 0.12, 2)
	ci.press(R)
	for i in range(1, glyph.size()):
		ci.look(glyph.points[i] - glyph.points[i - 1])
		await frames(1)
	await frames(20)
	t.check(lab.pause_progress() > 0.0 and lab.pause_progress() < 1.0, "pause underway")
	await frames(36)
	t.check(lab.pause_progress() == 1.0 and lab.instruction() != first and "~" in lab.instruction(), "cue the wave when the comma is real")
	ci.look(Vector2(10, -5))
	await frames(2)
	t.eq(lab.pause_progress(), 1.0, "the second glyph cannot clear the signal")
	ci.cancel()
	ci.unpress(R)
	t.eq(lab.pause_progress(), 0.0, "the next attempt starts with an empty ring")
	await _close(lab)
