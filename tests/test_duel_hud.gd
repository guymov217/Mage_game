extends Node
## The duel's HUD v2 (docs/DESIGN.md "ממשק"; docs/style/hud_hub.md part A, B11 step 1; docs/tech/duel_core.md package C):
## - a calm frame holds at most hud.calm_max elements (the crosshair, the heart and the dial); nothing in the centre box but the
##   crosshair; no focus bar;
## - the quill (not full, the cost preview and the hatched debt, low), the Ward arc (not full, broken, sealed), the dash
##   diamonds (after a dash) show only when they say something, and fade by hud.fade_in_s / linger_s / fade_out_s;
## - the dial: dimmed, full with numerals the last hud.dial_bright_s before the final test and before the end, its notch;
## - the time-out verdict for each of the three outcomes, "Round drawn", Victory / Defeat / Draw;
## - the damage crescent only for a blow from off the view;
## - no line clipped in any of the 16 languages.

const Kit := preload("res://tests/duel_c_kit.gd")
const CODES := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]
const LINES := ["Round %d", "Round drawn", "Bow (click)", "Time. You were wounded less.", "Time. Your foe was wounded less.",
	"Time. Equal wounds: a draw.", "Final test: Wards are sealed, mana flows twice as fast.", "That form has no power in a duel yet.",
	"Initiate", "Student", "Scholar", "Magister", "Archmage", "Replay"]
const WORDS := ["Victory", "Defeat", "Draw"]

var t


func _hud(m: DuelMatch) -> OrdanHud:
	var h: OrdanHud = m.court.hud
	h.set_process(false)   # (driven by hand: tick)
	return h


func _centre() -> Rect2:
	var cb := Tuning.arr("hud.centre_box")
	# The canvas expands to the window aspect, including headless displays.
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs * float(cb[0]), vs * (float(cb[1]) - float(cb[0])))


func test_calm_budget_clear_centre_and_no_focus_bar() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var h := _hud(m)
	h.tick(Tuning.f("hud.foe_name_s") + 0.1)
	await Kit.steps(self, 2)
	h.tick(0.02)
	var vis := h.visible_elements()
	print("   calm: %s" % str(vis))
	t.check(vis.size() <= Tuning.i("hud.calm_max"), "a calm frame: at most %d elements (%s)" % [Tuning.i("hud.calm_max"), str(vis)])
	t.check(vis.has("crosshair") and vis.has("dial"), "the crosshair and the dimmed dial")
	t.check(vis.has("health") and h.rects().has("health"), "health stays visible even at full strength")
	t.check(h.v2 and not h.rects().has("focus") and not vis.has("focus") and not vis.has("mana"), "no duel focus bar")
	# Everything at once: still outside the centre box.
	(m.casters[0] as Caster).pool.mana = 10.0
	(m.casters[0] as Caster).preview = {"school": "fire", "cost": 30.0, "debt": 20.0, "perfect": false}
	var wd := DuelWard.of(m.wizard(0))
	wd.hp = 40.0
	var dd := DuelDodge.of_fighter((m.wizard(0) as Wizard).f)
	dd.charges = 0
	dd.refill = [1.0, 0.0]
	h._show_caption(Loc.t("Final test: Wards are sealed, mana flows twice as fast."), "final_test", 2.0)
	h.tick(0.2)
	var cb := _centre()
	var rs := h.rects()
	for gauge: String in ["quill", "ward", "dash"]:
		t.check(not rs.health.intersects(rs[gauge]), "health above " + gauge)
	for e: String in ["health", "quill", "ward", "dash", "dial", "caption", "prompt", "word", "foe"]:
		var r: Rect2 = rs[e]
		t.check(not r.intersects(cb), "%s stays out of the centre box (%s)" % [e, str(r)])
	(m.casters[0] as Caster).preview = {}
	await Kit.close(self, m)


func test_health_follows_the_body_and_never_the_ward() -> void:
	var m := Kit.start(self)
	t.check(await Kit.fight(self, m), "fight starts")
	var h := _hud(m)
	var f := m.wizard(0).f
	t.eq(h.health_fraction(), 1.0, "whole body")
	m.wizard(1).f.blood = 12.0
	DuelWard.of(m.wizard(0)).hp = 1.0
	t.eq(h.health_fraction(), 1.0, "injured enemy and nearly broken Ward do not lower your health")
	f.blood = 73.0
	t.eq(OrdanHud.health_percent(h.health_fraction()), 73, "blood loss")
	f.head.hp = 36.0
	t.eq(OrdanHud.health_percent(h.health_fraction()), 36, "head is more urgent than blood")
	f.torso.hp = 23.0
	t.eq(OrdanHud.health_percent(h.health_fraction()), 23, "torso is more urgent than head")
	f.heart_t = 1.5
	t.eq(OrdanHud.health_percent(h.health_fraction()), 10, "heart can take priority too")
	f.heart_t = 0.01
	t.eq(OrdanHud.health_percent(h.health_fraction()), 1, "a sliver of life is still life")
	t.eq(OrdanHud.health_percent(0.9999), 99, "only whole is full")
	f.die("heart")
	t.eq(h.health_fraction(), 0.0, "death, even with blood remaining")
	await Kit.close(self, m)


func test_health_in_practice_and_after_a_cut() -> void:
	var c := Courtyard.open(self, true, true)
	await Kit.steps(self, 8)
	var f: Fighter = c.wizards[0].f
	var h := c.hud
	t.check(not h.v2 and h.visible_elements().has("health"), "health without a duel binding")
	for key: String in ["mana", "focus"]:
		t.check(not h.rects().health.intersects(h.rects()[key]), "health clear of " + key)
	var before := h.health_fraction()
	Kit.cut(f)
	await Kit.steps(self, 60)
	t.check(h.health_fraction() < before and h.health_fraction() == f.vitality(), "health tracks bleeding from a real wound")
	c.queue_free()
	await Kit.steps(self, 3)


func test_quill_states_and_fade_timing() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var h := _hud(m)
	var cs: Caster = m.casters[0]
	cs.set_physics_process(false)   # (the pool held where the test puts it)
	var mx := Tuning.f("mana.max")
	cs.pool.mana = mx
	h.tick(Tuning.f("hud.linger_s") + Tuning.f("hud.fade_out_s") + 0.1)
	h.tick(0.01)
	t.check(not h.visible_elements().has("quill"), "mana full and still: no quill")
	cs.pool.mana = 60.0
	h.tick(Tuning.f("hud.fade_in_s") * 0.5)
	var half := float(h.alpha["quill"])
	h.tick(Tuning.f("hud.fade_in_s") * 0.5 + 0.01)
	t.check(half > 0.3 and half < 0.7 and float(h.alpha["quill"]) > 0.99, "not full: the quill fades in over hud.fade_in_s (%.2f at half)" % half)
	cs.pool.mana = mx
	h.tick(0.01)
	h.tick(Tuning.f("hud.linger_s") - 0.05)
	t.check(float(h.alpha["quill"]) > 0.99, "full again: it lingers hud.linger_s")
	h.tick(0.1 + Tuning.f("hud.fade_out_s") * 0.5)
	var mid := float(h.alpha["quill"])
	h.tick(Tuning.f("hud.fade_out_s") * 0.5 + 0.02)
	t.check(mid > 0.2 and mid < 0.8 and float(h.alpha["quill"]) < 0.01, "then fades out over hud.fade_out_s (%.2f half way)" % mid)
	cs.preview = {"school": "ice", "cost": 30.0, "debt": 0.0, "perfect": false}
	h.tick(0.2)
	t.check(h.visible_elements().has("quill"), "drawing: the cost preview shows the quill even full")
	cs.preview = {}
	cs.pool.mana = Tuning.f("hud.low_mana") - 5.0
	h.tick(Tuning.f("hud.linger_s") + Tuning.f("hud.fade_out_s") + 0.5)
	h.tick(0.01)
	t.check(h.visible_elements().has("quill"), "low: the quill stays")
	await Kit.close(self, m)


func test_ward_arc_and_dash_diamonds() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var h := _hud(m)
	h.tick(Tuning.f("hud.linger_s") + Tuning.f("hud.fade_out_s") + 3.5)
	t.check(not h.visible_elements().has("ward") and not h.visible_elements().has("dash"), "full Ward, both dashes: neither shows")
	var wd := DuelWard.of(m.wizard(0))
	wd.hp = Tuning.f("defense.ward_durability") * 0.5
	h.tick(0.2)
	t.check(h.visible_elements().has("ward"), "a struck Ward: the arc shows")
	wd.hp = Tuning.f("defense.ward_durability")
	wd.sealed = true
	h.tick(Tuning.f("hud.linger_s") + Tuning.f("hud.fade_out_s") + 0.5)
	t.check(h.visible_elements().has("ward"), "sealed (the final test): the sealed mark stays")
	wd.sealed = false
	var dd := DuelDodge.of_fighter((m.wizard(0) as Wizard).f)
	dd.charges = Tuning.i("defense.dodge_charges") - 1
	dd.refill = [Tuning.f("defense.dodge_recharge_s") * 0.5]
	h.tick(0.2)
	t.check(h.visible_elements().has("dash"), "after a dash: the diamonds show (refill %.2f)" % float((dd.state().refill as Array)[0]))
	dd.charges = Tuning.i("defense.dodge_charges")
	dd.refill = []
	h.tick(Tuning.f("hud.linger_s") + Tuning.f("hud.fade_out_s") + 0.5)
	t.check(not h.visible_elements().has("dash") and not h.visible_elements().has("ward"), "refilled: both fade away")
	await Kit.close(self, m)


func test_the_dial() -> void:
	var m := Kit.start(self, {"round_s": 30.0, "final_test_at_s": 20.0})
	await Kit.fight(self, m)
	var h := _hud(m)
	m.set_physics_process(false)   # (the clock put where the test wants it)
	var b := Tuning.f("hud.dial_bright_s")
	var dim := Tuning.f("hud.dial_alpha")
	m.clock = 1.0
	t.check(absf(h.dial_alpha() - dim) < 1e-4 and h.dial_numeral() == -1, "early: dimmed, no numerals")
	m.clock = 20.0 - b + 0.5
	t.check(h.dial_alpha() == 1.0 and h.dial_numeral() == int(ceil(b - 0.5)), "the last %.0f s before the final test: full, counting (%d)" % [b, h.dial_numeral()])
	m.clock = 20.0 - b - 0.5
	t.check(absf(h.dial_alpha() - dim) < 1e-4, "before that: dimmed")
	m.phase = "final_test"
	m.clock = 30.0 - 3.2
	t.check(h.dial_alpha() == 1.0 and h.dial_numeral() == 4, "the last seconds of the round: full, counting (%d)" % h.dial_numeral())
	m.phase = "fight"
	m.set_physics_process(true)
	await Kit.close(self, m)


func test_the_verdicts_and_the_words() -> void:
	t.eq(OrdanHud.verdict_of({"cause": "time", "winner_slot": 0}, 0), "Time. You were wounded less.", "time, you won")
	t.eq(OrdanHud.verdict_of({"cause": "time", "winner_slot": 1}, 0), "Time. Your foe was wounded less.", "time, the foe won")
	t.eq(OrdanHud.verdict_of({"cause": "draw", "winner_slot": -1}, 0), "Time. Equal wounds: a draw.", "time, equal")
	t.eq(OrdanHud.verdict_of({"cause": "decap", "winner_slot": -1}, 0), "Round drawn", "a simultaneous out: a drawn round")
	t.eq(OrdanHud.verdict_of({"cause": "decap", "winner_slot": 0}, 0), "", "a head off: the world says it")
	t.eq([OrdanHud.word_of(0, 0), OrdanHud.word_of(1, 0), OrdanHud.word_of(-1, 0)], ["Victory", "Defeat", "Draw"], "the match's words")
	# The caption a real time-out shows (the three outcomes, through the HUD as bound to a duel).
	var m := Kit.start(self, {"round_s": 0.6, "final_test_at_s": 0.5, "rounds_to_win": 9, "max_rounds": 9})
	var h := _hud(m)
	await Kit.fight(self, m)
	await Kit.wait_phase(self, m, "over", 240)
	t.eq(h.caption_text(), Loc.t("Time. Equal wounds: a draw."), "a real equal time-out says so")
	for info: Dictionary in [{"cause": "time", "winner_slot": 0}, {"cause": "time", "winner_slot": 1}, {"cause": "draw", "winner_slot": -1}]:
		h._on_round_ended(info)
		t.eq(h.caption_text(), Loc.t(OrdanHud.verdict_of(info, 0)), "the verdict caption: %s" % OrdanHud.verdict_of(info, 0))
	h._on_match_ended(-1, [0, 0])
	h.tick(0.01)
	t.check(h.visible_elements().has("word") and h.word.text == Loc.t("Draw"), "a drawn match: Draw")
	for winner in [0, 1, -1]:
		h._on_round_ended({"cause": "time" if winner >= 0 else "draw", "winner_slot": winner})
		h._on_match_ended(winner, [0, 0])
		h.tick(0.01)
		var heading := h.word.get_rect()
		var reason := h.caption.get_rect()
		t.check(h.word.visible and h.caption.visible, "the match word and time verdict both show")
		t.check(reason.position.y >= heading.end.y, "the time verdict is below the match word")
		t.check(not reason.intersects(_centre()), "the time verdict keeps the centre clear")
	h._on_round_ended({"cause": "time", "winner_slot": 1})
	h._on_match_ended(-1, [1, 1])
	t.eq(h.word.text, Loc.t("Draw") + "   1 – 1", "a split match shows the tied score above the last round")
	h._on_round_ended(m.last)
	h._on_match_ended(0, [1, 0])
	t.eq(h.caption_text(), Loc.t("Round drawn"), "a 1-0 match ends on a tied round")
	t.eq(h.word.text, Loc.t("Victory"), "the match winner still wins")
	await Kit.close(self, m)


func test_the_damage_crescent_only_from_off_the_view() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var h := _hud(m)
	var cam: MagisterCam = m.cams[0]
	var me: Wizard = m.wizard(0)
	h._on_hit(me.f, {})
	h.tick(0.01)
	t.check(not h.visible_elements().has("crescent"), "a blow from the foe in view: no crescent")
	cam.yaw += PI
	h._on_hit(me.f, {})
	h.tick(0.01)
	var vis := h.visible_elements()
	var r: Rect2 = h.rects()["crescent"]
	var band := Tuning.f("hud.edge_band")
	var vs := get_viewport().get_visible_rect().size
	var inner := Rect2(vs * band, vs * (1.0 - 2.0 * band))
	t.check(vis.has("crescent") and not inner.encloses(r), "from behind: a crescent on the edge band (%s)" % str(r))
	h.tick(Tuning.f("hud.dmg_crescent_s"))
	t.check(not h.visible_elements().has("crescent"), "gone after hud.dmg_crescent_s")
	cam.yaw -= PI
	await Kit.close(self, m)


func _lang(code: String) -> Dictionary:
	if code == "en":
		var d := {}
		for k: String in LINES + WORDS:
			d[k] = k
		return d
	var f := FileAccess.open("res://i18n/%s.json" % code, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f != null else {}


func test_no_line_clipped_in_sixteen_languages() -> void:
	var w := 1600.0 * Tuning.f("hud.caption_max_w_frac")
	var lines_max := Tuning.i("hud.caption_max_lines")
	var bad := []
	var n := 0
	for code: String in CODES:
		var d := _lang(code)
		var font := OrdanFonts.name_font(code)
		for k: String in LINES + WORDS:
			var s := String(d.get(k, ""))
			if s == "":
				bad.append("%s '%s' missing" % [code, k])
				continue
			if s.contains("%d"):
				s = s % 3
			var word := WORDS.has(k)
			var px := int(round(Tuning.f("hud.word_px" if word else "hud.caption_px")))
			var lh := font.get_height(px)
			var sz := font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w, px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
			var lines := int(round(sz.y / maxf(1.0, lh)))
			n += 1
			if sz.x > w + 0.5 or lines > (1 if word else lines_max):
				bad.append("%s '%s': %.0f px wide, %d lines" % [code, s, sz.x, lines])
	print("   %d lines measured in %d languages" % [n, CODES.size()])
	t.check(bad.is_empty(), "no line clipped or past its lines: %s" % str(bad))
