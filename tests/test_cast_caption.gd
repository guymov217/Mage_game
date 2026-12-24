extends Node
## Your own cast is always named (docs/tech/glyph_reading.md part B): instant and charged, clean and crumbled, first and
## twentieth; a fizzle and a refused form say why; the name has a line of its own that no notice takes and that fits in
## one line in every language.
## THE FOE'S spell name (D4; Guy, 24 December 2026): practice shows it beside the glyph, every other fight hides it.
const Kit := preload("res://tests/duel_c_kit.gd")
const Kind := preload("res://scripts/duel/fight_kind.gd")
const Tag := preload("res://scripts/duel/foe_name_tag.gd")
const CODES := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]
var t


func _start(opts := {}) -> DuelMatch:
	var o := {"mode":"net", "probe":true, "clear_lane":true, "round_s":90.0, "final_test_at_s":80.0}
	o.merge(opts, true)
	var m := Kit.start(self, o)
	t.check(await Kit.fight(self, m), "fight open")
	m.court.hud.set_process(false)
	for slot in 2:
		m.inputs[slot].frame_clock = true
		m.inputs[slot].human = false
	return m


func test_every_cast_is_named() -> void:
	var m := await _start()
	var h: OrdanHud = m.court.hud
	var cs: Caster = m.casters[0]
	for i in 8:   # (more than hud.name_teach_casts)
		var ev := CastEvent.new()
		ev.spec = Grammar.compose(_result("wave", "burst"), CastContext.new())
		ev.result = _result("wave", "burst")
		ev.name_local = SpellNames.of(ev.spec, "en")
		h._on_cast(ev)
		t.eq(h.cast_text(), "", "not under the verdict of the last one, %d" % i)
		h.tick(Tuning.arr("hud.caption_s")[0] + 0.05)
		t.eq(h.cast_text(), ev.name_local, "cast %d is named" % i)
		t.check(h.visible_elements().has("cast"), "and counted")
		h.tick(Tuning.arr("hud.caption_s")[1] + 0.05)
		t.eq(h.cast_text(), "", "and goes")
	# a charged spell: at once, until it is fired and a moment after
	var waiting := CastEvent.new()
	waiting.result = _result("M", "bolt")
	waiting.spec = Grammar.compose(waiting.result, CastContext.new())
	waiting.name_local = SpellNames.of(waiting.spec, "en")
	cs.charged.emit(waiting)
	t.eq(h.cast_text(), waiting.name_local, "charged: named at once")
	h.tick(4.0)
	t.eq(h.cast_text(), waiting.name_local, "and still while it waits")
	waiting.name_local = "Fire & Water Bolt"   # (TeamCast: a partner's spell joined it)
	h.tick(0.02)
	t.eq(h.cast_text(), waiting.name_local, "a shared spell takes its new name")
	cs.charge_ended.emit(waiting, "fired")
	h.tick(Tuning.f("hud.cast_line_after_fire_s") - 0.1)
	t.eq(h.cast_text(), waiting.name_local, "fired: a moment more")
	h.tick(0.2)
	t.eq(h.cast_text(), "", "then it goes")
	cs.charged.emit(waiting)
	cs.charge_ended.emit(waiting, "fizzled")
	t.eq(h.cast_text(), "Fizzled  ·  The charge was lost with the wand", "a lost charge says so")
	await Kit.close(self, m)


func _result(symbol: String, ending: String) -> RecognitionResult:
	return Recognizer.new().recognize(StrokeSynth.new(4).draw({"symbol":symbol, "ending":ending, "noise":0.0, "charge_s":0.0}))


func test_what_went_wrong_is_said() -> void:
	var m := await _start()
	var h: OrdanHud = m.court.hud
	var ev := CastEvent.new()
	ev.result = _result("wave", "bolt")
	ev.result.quality = RecognitionResult.Quality.CRUMBLE
	ev.spec = Grammar.compose(ev.result, CastContext.new())
	ev.name_local = SpellNames.of(ev.spec, "en")
	h._name_cast(ev, false)
	t.eq(h.cast_text(), ev.name_local + "  ·  Crumbled", "a crumble keeps its name")
	ev.result.unclear = RecognitionResult.UNCLEAR_ENDING
	h._name_cast(ev, false)
	t.eq(h.cast_text(), ev.name_local + "  ·  Unclear ending", "and an unsure form its reason")
	m.casters[0].fizzled.emit(Stroke.new(), Vector3.ZERO, "unreadable")
	t.eq(h.cast_text(), "Fizzled  ·  The line could not be read", "a fizzle")
	m.casters[0].fizzled.emit(Stroke.new(), Vector3.ZERO, "no_echo")
	t.eq(h.cast_text(), "Fizzled  ·  Nothing to repeat", "an Echo of nothing")
	# a refused form is named, and a notice and a name never share a line
	var no := CastEvent.new()
	no.result = _result("wave", "raise")
	no.spec = Grammar.compose(no.result, CastContext.new())
	h._on_refused(no)
	t.eq(h.caption_text(), "Raise  ·  That form has no power in a duel yet.", "the refused form is named")
	h._name_cast(ev, false)
	h.tick(0.02)
	var rs := h.rects()
	t.check(h.caption.visible and h.cast_text() != "", "both show")
	t.check(not (rs.cast as Rect2).intersects(rs.caption), "on two lines: %s %s" % [rs.cast, rs.caption])
	# what a guest is told reads the same on his machine
	var wire: Dictionary = bytes_to_var(var_to_bytes(OrdanHud.duel_notice(ev, false, "wait")))
	h._clear_cast()
	h.apply_notice(wire)
	t.eq(h.cast_text(), ev.name_local + "  ·  Unclear ending", "a guest's charged spell")
	h.apply_notice(bytes_to_var(var_to_bytes(OrdanHud.duel_notice(no, true))))
	t.eq(h.caption_text(), "Raise  ·  That form has no power in a duel yet.", "a guest's refused form")
	h.apply_notice({"fizzled":"fizzled"})
	t.eq(h.cast_text(), "Fizzled  ·  The charge was lost with the wand", "a guest's lost charge")
	await Kit.close(self, m)


func test_the_setting() -> void:
	var ev := CastEvent.new()
	ev.result = _result("wave", "bolt")
	ev.spec = Grammar.compose(ev.result, CastContext.new())
	var seen := {}
	for i in Tuning.i("hud.name_teach_casts"):
		SpellLabel.caption_kind(ev, seen)
	t.eq(SpellLabel.caption_kind(ev, seen, false, "always"), "spell", "always: every cast")
	t.eq(SpellLabel.caption_kind(ev, seen, false, "discoveries"), "", "discoveries: not one he knows")
	t.eq(SpellLabel.caption_kind(ev, {}, false, "off"), "", "off: none")
	t.eq(OrdanHud.name_mode(), "always", "the default")


func test_one_line_in_sixteen_languages() -> void:
	# the name and what became of it, side by side from the quill to well short of the prompt's corner
	var was := Loc.code()
	var room := 1600.0 * 0.6
	var px := int(round(Tuning.f("hud.caption_px")))
	var widest := 0.0
	for code: String in CODES:
		Loc.apply(code)
		var font := OrdanFonts.name_font(code)
		var lines := []
		for form: String in Tuning.arr("duel.forms"):
			for pair: Array in [["telekinesis", "water"], ["lightning", "earth"], ["blades", "telekinesis"]]:
				lines.append(SpellNames.render(Grammar.name_parts(pair[0], pair[1], form, true), code) + "  ·  " + Loc.t("Unclear ending"))
		for why: String in ["unreadable", "no_echo", "fizzled", "dropped"]:
			lines.append(Loc.t("Fizzled") + "  ·  " + OrdanHud.fizzle_line(why))
		for line: String in lines:
			var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			widest = maxf(widest, wide)
			t.check(wide <= room and OrdanFonts.covers(font, line), "%s: %s (%.0f px)" % [code, line, wide])
	print("   widest cast line: %.0f px of %.0f" % [widest, room])
	Loc.apply(was)


# ------------------------------------------------------------------------------------------------ the foe's name (D4)

func _kind(opts: Dictionary, mode := "") -> String:
	var m := DuelMatch.new()
	m.opts = {"mode":"bot", "foe":"bot", "players":2}
	m.opts.merge(opts, true)
	m.networked = m.opts.mode == "net"
	m.rector = m.opts.get("rector", false)
	var session: AcademySession = null
	if mode != "":
		session = AcademySession.new()   # (never in the tree: only its record of the door he came through)
		session.duel_mode = mode
		session.add_child(m)
	var kind: String = Kind.of(m)
	t.eq(Kind.names_foe(m), kind in ["practice", "school_lab"], "%s: %s" % [kind, opts])
	m.free()
	if session != null:
		session.free()
	return kind


func test_only_practice_names_the_foe() -> void:
	t.eq(_kind({}, "training"), "practice", "the training dais")
	t.eq(_kind({"practice":true}), "practice", "the desktop's bot")
	t.eq(_kind({"rival_lesson":"fire"}, "training"), "practice", "a tower's rival")
	t.eq(_kind({"school_lab":true, "party":true}, "training"), "school_lab", "the school lab")
	t.eq(_kind({"school_lab":true, "party":true, "practice":true}), "school_lab", "the lab from the desktop")
	t.eq(_kind({}, "duel"), "duel", "the hub's duel")
	t.eq(_kind({}, "chapter"), "chapter", "a chapter's duel")
	t.eq(_kind({"rector":true}, "rector"), "rector", "the final exam")
	t.eq(_kind({}), "", "a fight nobody named")
	t.eq(_kind({"mode":"net"}), "network", "a duel against a person, a practice room too")
	t.eq(_kind({"mode":"net", "practice":true, "school_lab":true}), "network", "whatever else it claims")
	t.eq(_kind({"replica":true, "practice":true}), "network", "a guest's copy")
	t.eq(_kind({"mode":"net", "ranked":true}, "ranked"), "ranked", "ranked")
	t.eq(_kind({"ranked":true, "practice":true}, "training"), "ranked", "ranked, whatever else it claims")
	t.eq(_kind({"mode":"net", "cup":true}), "cup", "a tournament")
	t.eq(_kind({"coop":true, "foe":"coop", "players":1, "practice":true}), "coop", "co-op")
	t.eq(_kind({"players":4, "training":true, "practice":true}), "room", "a room of bots")
	t.eq(_kind({"foe":"beginner", "practice":true}), "", "a foe nobody listed")


func _foe_casts(opts: Dictionary) -> Array:
	var m := await _start({"mode":"bot", "foe":"bot", "bot_tier":2}.merged(opts, true))
	m.bot.set_physics_process(false)
	var tag := m.court.get_node_or_null("FoeNameTag")
	var ci: CasterInput = m.inputs[1]
	ci.begin(ci.wand_hand())
	await Kit.steps(self, 1)
	var from := ci.pen
	for k in 12:
		ci.pen_to(from + Vector2(12.0 * k, 24.0 * sin(k)))
		await Kit.steps(self, 1)
	var ev := CastEvent.new()
	ev.caster = m.wizard(1)
	ev.slot = 1
	ev.result = _result("M", "bolt")
	ev.spec = Grammar.compose(ev.result, CastContext.new())
	ev.name_local = SpellNames.of(ev.spec, "ja")   # (his own tongue is not the reader's)
	(m.casters[1] as Caster).charged.emit(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var seen := ""
	if tag != null:
		tag._seen = true
		tag._process(0.0)
		seen = tag.text()
		if seen != "":
			var name_at: Rect2 = tag.label.get_global_rect()
			var cam := get_viewport().get_camera_3d()
			t.check(not name_at.intersects(Tag._box(cam, tag.glyph)), "clear of the glyph")
			var head := cam.unproject_position(m.wizard(1).f.head.global_position)
			t.check(not name_at.grow(2.0).has_point(head), "and of the foe")
			t.check(name_at.size.y < get_viewport().get_visible_rect().size.y * 0.05, "small")
	var over := m.court.find_children("*", "SpellLabel", true, false)
	t.check(over.is_empty(), "no name hangs over anyone")
	var want := SpellNames.of(ev.spec, (m.casters[0] as Caster).language)
	var own: String = (m.court.hud as OrdanHud).cast_text()
	t.eq(own, "", "and his spell is never on my own line")
	await Kit.close(self, m)
	return [seen, want]


func test_the_tag_shows_in_practice_and_nowhere_else() -> void:
	var got := await _foe_casts({"practice":true})
	t.eq(got[0], got[1], "practice: his spell, in my language")
	got = await _foe_casts({})
	t.eq(got[0], "", "any other offline fight: nothing")


func test_the_tag_stands_clear() -> void:
	var view := Vector2(1600, 900)
	var size := Vector2(180, 28)
	for man_x in [120.0, 800.0, 1480.0]:
		for dx in [-60.0, 0.0, 60.0]:
			var man := Rect2(man_x - 60, 300, 120, 300)
			var drawn := Rect2(man_x + dx - 65, 380, 130, 130)
			var at := Rect2(Tag.place(drawn, man, size, view, 11.0), size)
			t.check(not at.intersects(man) and not at.intersects(drawn) and Rect2(Vector2.ZERO, view).encloses(at),
				"man at %d, glyph %+d: %s" % [man_x, dx, at])
