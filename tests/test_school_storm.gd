extends "res://tests/duel_a_kit.gd"
## A paid drawing in both orders. Each test observes the ordinary sweep,
## the delayed response, the hit queue and the shared control ledger.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Storm := preload("res://scripts/duel/school_storm.gd")
const StormLook := preload("res://scripts/duel/school_storm_art.gd")
const LAND := Vector3(7.4, 0, -1.5)


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("three_arcs").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["Z","three_arcs"]})
	t.check(await Kit.fight(self, m), "school lab ready")
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.wizard(1).f.teleport(Vector3(6, 0, -1.5), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	return m


func _launch(m: DuelMatch, charged: bool, direct: bool, hits: Array) -> Storm:
	var cs: Caster = m.casters[0]
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var hud := m.court.hud
	hud.set_process(false)
	hud.set_motion_preference("off")
	var order := ["three_arcs","Z"] if charged else ["Z","three_arcs"]
	var st := Pen.new(12).draw({"symbols":order, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true})
	await draw(m.court, st)
	if not t.check(cs.charge != null, "charged " + str(order)):
		return null
	var ev := cs.last_event
	t.eq([ev.spec.subject,ev.spec.payload], [GlyphBank.school_of(order[0]),GlyphBank.school_of(order[1])], "glyph order")
	if not t.check(Storm.matches(ev) and Trial.Wire.paid(m, ev), "single paid Bolt"):
		return null
	t.check(hud.caption_kind == "guide" and hud.caption_text().contains(Picker.bolt_hint(order)), "guide follows the paid order")
	ev.result.echo = true
	t.check(not Storm.matches(ev), "an Echo cannot arm a second front")
	ev.result.echo = false
	m.court.hits.landed.connect(func(_ev, f, _part, _res): hits.append(f.slot))
	if not t.check(cs.fire({"point":m.wizard(1).f.torso.global_position if direct else LAND}), "release"):
		return null
	var carrier := lab.last_body
	lab.launch(ev)
	if not t.check(carrier != null and lab.last_body == carrier, "same event cannot fire twice"):
		return null
	for i in 90:
		await Kit.steps(self, 1)
		if lab.storm != null or carrier.ward_hit or carrier.contacts > 0:
			break
	await Kit.steps(self, 3)
	return lab.storm


func test_flash_warns_then_the_front_spends_one_control_or_meets_a_counter() -> void:
	for mode in ["open", "ward", "cover", "air"]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		var hits := []
		var spell := await _launch(m, false, false, hits)
		if t.check(spell != null and spell.stage == "flash", "paid flash first"):
			var before := f.torso.global_position
			var dist := (before - spell.origin).slide(Vector3.UP).length()
			var ci: CasterInput = m.inputs[1]
			if mode == "ward":
				var way := spell.origin - before
				var yaw := atan2(way.x, way.z)
				m.wizard(1).face_yaw = yaw
				if is_instance_valid(m.cams[1]):
					m.cams[1].yaw = yaw
				ci.press(1 - ci.wand_hand())
			elif mode == "cover":
				var mid := spell.origin.lerp(before, 0.5)
				m.court.add_wood_screen(mid.slide(Vector3.UP), PI * 0.5)
			elif mode == "air":
				SpellPhysics.bolt({"cast":7901, "school":"air", "from":spell.origin + Vector3.UP,
					"to":spell.origin, "size":0, "J":6.0, "speed":20.0, "caster":f})
			await Kit.steps(self, 15)
			t.check(not lab.ready_at.has(1) and spell.radius == 0.0, "no pressure during warning")
			await Kit.steps(self, 110)
			var r := spell.last
			print("   thunder ", mode, " ", r, " travel ", (before - f.torso.global_position).x)
			t.check(hits.is_empty() and lab.contact.last.is_empty(), "floor impact adds no hit or generic contact")
			t.check(spell.stage.is_empty() and not lab.ready_at.has(0), "no self-control or permanent zone")
			t.check(is_equal_approx(float(r.lead) + float(r.reserve), float(r.budget)), "shared momentum")
			if mode == "open":
				var due := Tuning.f("combo.thunder.warning_s") + dist / Tuning.f("combo.thunder.speed_mps")
				t.check(r.contact == "boom" and absf(float(r.delay) - due) < 0.04, "front arrives by distance")
				t.check(r.impulse.x < -0.15 and f.torso.global_position.x < before.x - 0.03, "real outward displacement")
				t.check(lab.ready_at.has(1) and not RuneTrap.claim_control(f, 0.1), "one shared immunity")
			elif mode == "air":
				t.eq(r.result, "dispelled", "Air Bolt hits the flash")
			else:
				t.check(not lab.ready_at.has(1) and r.impulse.is_zero_approx(), "front blocked by " + mode)
				t.eq(r.contact, "cover" if mode == "cover" else "protected", "crossing is spent")
				if mode == "ward":
					ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_static_waits_on_a_real_body_for_water_or_expires_harmlessly() -> void:
	for mode in ["dry", "wet", "ground", "floor"]:
		var m := await _room()
		var f := m.wizard(1).f
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var hits := []
		var spell := await _launch(m, true, mode != "floor", hits)
		if not t.check(spell != null, "ordered reaction owns the hit"):
			await Kit.close(self, m)
			continue
		if mode == "floor":
			t.check(spell.stage.is_empty() and hits.is_empty() and not lab.ready_at.has(1), "a miss cannot plant Static")
			await Kit.close(self, m)
			continue
		await Kit.steps(self, 35)
		t.check(spell.stage == "charged" and f.slow_timer <= 0.0 and not lab.ready_at.has(1), "the dry coat merely sparks")
		if mode == "wet":
			m.court.matter.wet_part(f.torso, 0.8)
			await Kit.steps(self, 3)
			t.check(spell.last.contact == "wet" and spell.last.result == "discharged" and f.slow_timer > 0.0, "wet coat discharges once")
			t.check(lab.ready_at.has(1) and not RuneTrap.claim_control(f, 0.1), "existing control immunity")
			t.check(spell.last.slow_s <= float(lab.cfg.echo_s), "bounded stumble")
		elif mode == "ground":
			var free := "L" if m.wizard(1).wand_side() == "R" else "R"
			var shape := BoxShape3D.new()
			shape.size = Vector3.ONE * 0.09
			Breakable.make(m.court, "", "stone", f.hand_world(free), 0.0, shape, Vector3.ZERO, [], {}, false)
			await Kit.steps(self, 3)
			t.eq(spell.last.result, "grounded", "touching stone with the empty hand drains Static")
		await Kit.steps(self, ceili(Tuning.f("combo.static.hold_s") * Engine.physics_ticks_per_second) + 3)
		t.eq(hits, [1], "one body contact, no secondary hit")
		t.check(spell.stage.is_empty() and f.slow_timer <= 0.0 and not lab.ready_at.has(0) and lab.contact.last.is_empty(), "clean exit")
		if mode != "wet":
			t.check(not lab.ready_at.has(1) and spell.last.slow_s == 0.0, "no discharge")
		if mode == "dry":
			t.eq(spell.last.result, "dry", "no automatic reply")
		await Kit.close(self, m)


func test_the_impact_and_remaining_static_charge_are_visible() -> void:
	var art := StormLook.new()
	add_child(art)
	var limits := PackedFloat32Array()
	limits.resize(StormLook.N)
	limits.fill(1.4)
	for mode in ["flash", "front", "charged"]:
		art.paint(mode, 0.11, 1.2, limits)
		t.eq(art.pen.get_surface_count(), 1, "one surface for " + mode)
		t.check(art.get_aabb().size.length() > 0.2, "visible signal")
	art.queue_free()


func test_both_storm_tips_fit_the_desk_and_caption_in_each_language() -> void:
	var old := Loc.code()
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	for locale: Array in Loc.LANGS:
		Loc.apply(locale[0])
		var face := OrdanFonts.name_font(locale[0])
		var seen := []
		for pair: Array in [["Z","three_arcs"],["three_arcs","Z"]]:
			var tip := Picker.bolt_hint(pair)
			t.check(not tip.is_empty() and tip not in seen, str(locale[0]) + " distinct storm advice")
			seen.append(tip)
			var desk := HubFonts.face(true).get_string_size(Loc.t("Bolt") + "   ·   " + tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			t.check(desk.x <= 888, str(locale[0]) + " fits picker")
			var first := GlyphBank.school_of(pair[0])
			var second := GlyphBank.school_of(pair[1])
			var order := "1  %s    2  %s" % [Loc.t(first.capitalize()), Loc.t(second.capitalize())]
			var local_name := SpellNames.render(Grammar.name_parts(first,second,"bolt",false),locale[0])
			for canvas in [Vector2(1600,900),Vector2(1280,720),Vector2(1200,900)]:
				var width := float(canvas.x) * Tuning.f("hud.caption_max_w_frac")
				var px := roundi(float(canvas.y) * Tuning.f("hud.caption_px") / 900.0)
				var line := OrdanHud.guide_line(order,local_name,tip,face,px,width)
				var extent := face.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,width,px,-1,flags)
				var lines := roundi(extent.y / maxf(1.0,face.get_height(px)))
				t.check(line.contains(tip) and line.begins_with(order) and extent.x <= width + 0.5
					and lines <= Tuning.i("hud.caption_max_lines"), str([locale[0],pair,canvas,lines,extent]))
	Loc.apply(old)


func test_static_requires_actual_metal_or_hand_contact() -> void:
	for mode: String in ["metal", "touch"]:
		var m := await _room()
		var f := m.wizard(1).f
		var src := m.wizard(0).f
		var hits := []
		var spell := await _launch(m, true, true, hits)
		if t.check(spell != null and spell.stage == "charged", "sparks are armed by Sound then Lightning"):
			await Kit.steps(self, 18)
			t.check(spell.stage == "charged" and f.slow_timer <= 0.0, "distance alone never triggers a shock")
			if mode == "metal":
				var at := f.torso.global_position
				var bolt := SpellPhysics.bolt({"cast":7921, "school":"metal", "from":at + Vector3.BACK,
					"to":at, "size":0, "J":1.4, "speed":16.0, "caster":src})
				await Kit.steps(self, 18)
				t.check(bolt.contacts > 0, "physical ingot touched the charged wizard")
			else:
				# Bring a live body into reach of the dry wizard's empty hand.
				var free := "L" if m.wizard(1).wand_side() == "R" else "R"
				src.teleport(f.hand_world(free))
				await Kit.steps(self, 3)
			t.eq(spell.last.contact, mode, "trigger came from the expected collider")
			t.check(spell.last.result == "discharged" and f.slow_timer > 0.0, "short shock on the marked wizard")
			t.check(spell.stage.is_empty() and src.slow_timer <= 0.0, "the charge cannot bounce back")
		await Kit.close(self, m)
