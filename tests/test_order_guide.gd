extends Node
## The selected pair supplies two templates. Its order must not override
## the real gesture or advertise an unavailable effect after F2 closes.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/test_school_tides.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
var t


func test_paid_bolt_uses_the_drawn_order_through_aim_and_release() -> void:
	var scene := Room.new()
	scene.t = t
	add_child(scene)
	for reverse in [true, false]:
		var m := await scene._room()
		var hud := m.court.hud
		var cs: Caster = m.casters[0]
		hud.set_process(false)
		hud.set_motion_preference("off")
		if not reverse:
			hud._seen["water|gravity|bolt"] = Tuning.i("hud.name_teach_casts")
		var symbols := ["X","wave"] if reverse else ["wave","X"]
		t.eq(m.opts.school_symbols, ["wave","X"], "same desk for both drawings")
		if await scene._draw(m, symbols):
			var tip := Picker.bolt_hint(symbols)
			var line := hud.caption_text()
			var first := Loc.t("Gravity" if reverse else "Water")
			var last := Loc.t("Water" if reverse else "Gravity")
			t.check(line.begins_with(first + "   ›   " + last) and line.contains(tip),
				"ordered, translated advice appears before the click")
			t.check(hud.caption_kind == "guide" and hud.caption.visible and hud.reduce_motion, "static existing caption")
			var screen := hud.bars.get_viewport_rect().size
			var safe := Rect2(screen * 0.3, screen * 0.4)
			t.check(not hud.caption.get_rect().intersects(safe), "reticle area left clear")
			var guide := hud.caption.get_rect()
			t.check(guide.position.y >= screen.y * 0.78 and guide.end.y < hud.rects().quill.position.y,
				"guide below the projected seals and above the mana display")
			var mana := cs.pool.mana
			if reverse:
				t.check(cs.fire({"point":Room.LAND}), "aim and release")
				hud.tick(0.8)
				t.eq(hud.caption_text(), line, "the delayed spell name cannot erase the advice")
				t.eq(hud._seen.get("gravity|water|bolt"), 1, "one discovery, one cast")
				hud.tick(2.1)
				t.eq(hud.caption_text(), "", "lesson expires")
			else:
				var learned := String(cs.charge.ev.name_local)
				t.check(not learned.is_empty() and line.contains(learned) != hud.cast_text().contains(learned),
					"the learned spell is named in exactly one place")
				t.eq(hud._seen.get("water|gravity|bolt"), Tuning.i("hud.name_teach_casts"), "aiming does not count an extra cast")
				cs.drop_charge("fizzled")
				t.check(not hud.caption.visible and hud.caption_text().is_empty(), "cancel immediately removes the tip")
			t.check(is_equal_approx(cs.pool.mana, mana), "no additional payment")
		await Kit.close(self,m)
	scene.queue_free()


func test_urgent_caption_survives_a_new_cast() -> void:
	var scene := Room.new()
	scene.t = t
	add_child(scene)
	var m := await scene._room()
	var hud := m.court.hud
	hud.set_process(false)
	var notice := Loc.t("Final test: Wards are sealed, mana flows twice as fast.")
	m.first_matches = true
	hud._pending_caption = {"text":"Earlier spell", "at":hud.t + 0.3}
	hud._on_phase("final_test", 1)
	hud.tick(0.31)
	t.eq(hud.caption_text(), notice, "new warning cancels a name queued before it")
	if await scene._draw(m, ["wave","X"]):
		t.eq(hud.caption_text(), notice, "critical message while aiming")
		t.check(m.casters[0].fire({"point":Room.LAND}), "the warning does not block firing")
		hud.tick(0.7)
		t.eq(hud.caption_text(), notice, "critical message after the click")
	await Kit.close(self,m)
	scene.queue_free()


func test_spring_caption_follows_the_charged_order_and_draw_button() -> void:
	const Guide := preload("res://tests/test_school_picker.gd")
	const Pilot := preload("res://tests/test_spring_pair.gd")
	var rig := Pilot.new()
	rig.t = t
	add_child(rig)
	for reverse: bool in [false,true]:
		var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,
			"school_symbols":["S","omega"],"clear_lane":true,"arena":"courtyard",
			"round_s":120.0,"final_test_at_s":110.0})
		var c := m.court
		var ci := c.caster
		ci.swap_buttons = reverse
		ci.human = false
		ci.frame_clock = true
		c.magister.frame_clock = true
		if not t.check(await Kit.fight(self,m),"spring lab open"):
			await Kit.close(self,m)
			continue
		await Kit.steps(self,48)
		var hud := c.hud
		hud.set_process(false)
		hud.set_motion_preference("off")
		var picker := c.get_node("SchoolPicker") as Picker
		picker.open()
		t.eq(picker._draw_button_name(), Loc.t("right") if reverse else Loc.t("left"), "F2 follows the physical draw button")
		picker.close()
		var pair := ["omega","S"] if reverse else ["S","omega"]
		var pen := Guide.GuidePen.new(12)
		pen.direction = Picker.flick(pair[-1])
		var path := pen.draw({"symbols":pair,"ending":"bolt","size":0.23,"noise":0.0,"speed":1.2,
			"comma_s":0.55,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
		var hand := ci.hand_of_button(MOUSE_BUTTON_RIGHT if reverse else MOUSE_BUTTON_LEFT)
		await rig.draw(c,path,hand)
		if t.check(ci.charged(),"real charge on the selected mouse button"):
			var ev := c.casting.charge.ev as CastEvent
			var tip := Picker.bolt_hint(pair)
			var line := hud.caption_text()
			var order := "%s   ›   %s" % [Loc.t(ev.spec.subject.capitalize()),Loc.t(ev.spec.payload.capitalize())]
			t.eq(m.opts.school_symbols, ["S","omega"], "the picker never changed order")
			t.check(ev.mana_before>ev.mana_after and ev.result.glyphs.size()==2 and tip.contains(Loc.t("Aim between you and a foe. The steel disc throws back whatever hits it.")
				if reverse else Loc.t("Levitation")),"paid instruction for this order")
			t.check(hud.reduce_motion and hud.caption_kind=="guide" and hud.caption.visible
				and line.begins_with(order) and line.contains(tip),"caption follows the paid drawing before shooting")
			if reverse:
				await Kit.steps(self,12)
				var at := m.wizard(0).f.torso.global_position.lerp(m.wizard(1).f.torso.global_position,0.25)
				at.y = 0.0
				rig._aim(c,at)
				await rig.tap(c,hand)
				t.check(ev.fired_at>ev.charged_at and not ev.auto_fired,"manual click after drawing")
				hud.tick(0.8)
				t.eq(hud.caption_text(),line,"tip survives release")
			else:
				c.casting.drop_charge("fizzled")
				t.check(not hud.caption.visible,"no stale floor hint on cancellation")
		await Kit.close(self,m)
	rig.queue_free()


func test_all_advice_lines_fit_the_existing_caption_in_every_language() -> void:
	var examples := [["Y","Y"],["three_arcs","three_arcs"],["horseshoe","spiral"],["spiral","horseshoe"],["two_bars","claws"],["claws","two_bars"],["wave","X"],["X","wave"],
		["three_arcs","hourglass"],["hourglass","three_arcs"],["Z","crescent"],["crescent","Z"],
		["S","triangle"],["S","square"],["triangle","S"],["square","S"],["S","omega"],["omega","S"],
		["triangle","crescent"],["crescent","triangle"]]
	var old := Loc.code()
	var total := 0
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var face := OrdanFonts.name_font(lang[0])
		for pair: Array in examples:
			var a := GlyphBank.school_of(pair[0])
			var b := GlyphBank.school_of(pair[1])
			var order := "%s   ›   %s" % [Loc.t(a.capitalize()),Loc.t(b.capitalize())]
			var name_local := SpellNames.render(Grammar.name_parts(a,b,"bolt",false),lang[0])
			var tip := Picker.bolt_hint(pair)
			for canvas in [Vector2(1600,900),Vector2(1280,720),Vector2(1200,900)]:
				var width := float(canvas.x) * Tuning.f("hud.caption_max_w_frac")
				var px := roundi(float(canvas.y) * Tuning.f("hud.caption_px") / 900.0)
				var line := OrdanHud.guide_line(order,name_local,tip,face,px,width)
				var extent := face.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,width,px,-1,flags)
				var lines := roundi(extent.y / maxf(1.0,face.get_height(px)))
				t.check(line.contains(tip) and line.begins_with(order) and extent.x <= width + 0.5
					and lines <= Tuning.i("hud.caption_max_lines"), str([lang[0],pair,canvas,lines,extent]))
				total += 1
	Loc.apply(old)
	t.eq(total,examples.size()*Loc.LANGS.size()*3,"each order in every locale at three canvas sizes")
