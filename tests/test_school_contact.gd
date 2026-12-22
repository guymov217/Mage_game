extends "res://tests/duel_a_kit.gd"
## A vertical limb launch and a lightning fork take opposite turns at
## the same real target. The probe pays the actual cast and reads the
## existing simulator, never manufacturing a hit, charge or status.
const Kit := preload("res://tests/duel_c_kit.gd")
const Contact := preload("res://scripts/duel/school_contact.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")


func _path(m: DuelMatch, symbols: Array, form: String) -> Stroke:
	var cs: Caster = m.casters[0]
	var pen := StrokeSynth.new(643)
	for _i in 48:
		var sample := pen.draw({"symbols":symbols, "ending":form, "noise":0.0, "size":0.23,
			"speed":1.2, "comma_s":0.60, "events":true})
		var rec := cs.recognizer.recognize(sample, cs.read_opts())
		if rec.ending == form and rec.quality == RecognitionResult.Quality.CLEAN and rec.glyphs.size() == 2 \
				and rec.subject().symbol == symbols[0] and rec.payload().symbol == symbols[1] \
				and rec.subject().polarity == RecognitionResult.Polarity.NORMAL:
			return sample
	return null


func _exercise(form: String, symbols: Array, block := false) -> Dictionary:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
		"round_s":120.0, "final_test_at_s":110.0, "school_symbols":symbols})
	if not t.check(await Kit.fight(self, m), "lab ready"):
		await Kit.close(self, m)
		return {}
	var f := m.wizard(1).f
	f.teleport(Vector3(6,0,-1.5), true)
	m.wizard(0).f.teleport(Vector3(6,0,3), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var cs: Caster = m.casters[0]
	var path := _path(m, symbols, form)
	if not t.check(path != null, "read " + str(symbols) + " " + form):
		await Kit.close(self, m)
		return {}
	await draw(m.court, path)
	var feet := RuneTrap.feet_of(f)
	var at := ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
	at.y = 0.0
	if form == "bolt":
		at = f.torso.global_position
	if not t.check(cs.charge != null and cs.fire({"point":at}), "release from player wand"):
		await Kit.close(self, m)
		return {}
	var s := cs.last_event.spec
	t.eq([s.subject, s.payload, s.form], [GlyphBank.school_of(symbols[0]), GlyphBank.school_of(symbols[1]), form], "paid recipe")
	t.check(cs.pool.mana < Tuning.f("mana.max"), "paid from real resources")
	var live: Contact = m.court.get_node("PartyMagic").lab.contact
	var trap: RuneTrap
	var rise: Rising
	for node in m.court.get_children():
		if node is RuneTrap and node.school == s.subject:
			trap = node
		elif node is Rising and node.spec == s:
			rise = node
	var first_tick := -1
	var next_tick := -1
	var ward := Knockback.rune_ward_check
	var max_y := 0.0
	var baseline := f.torso.global_position.y
	var biased := Vector3.ZERO
	var lifted := 0.0
	var leg_contact := false
	if form == "rune" and block:
		Knockback.rune_ward_check = func(who: Fighter) -> float: return 80.0 if who == f else -INF
	var cover := false
	var actual_field := false
	for i in 157:
		await Kit.steps(self, 1)
		if not live.pending.is_empty() and first_tick < 0:
			first_tick = i
			if block:
				Knockback.rune_ward_check = func(who: Fighter) -> float: return 80.0 if who == f else -INF
		elif first_tick >= 0 and live.pending.is_empty() and next_tick < 0:
			next_tick = i
		max_y = maxf(max_y, f.torso.global_position.y - baseline)
		if is_instance_valid(trap):
			biased = trap.record.get("payload_motion", Vector3.ZERO)
			lifted = float(trap.record.get("drive_h", 0.0))
			var bodies: Array = trap.record.get("bodies", [])
			leg_contact = leg_contact or (bodies.size() == 1 and bodies[0].blows > 0)
		if is_instance_valid(rise):
			cover = cover or is_instance_valid(rise.column)
			actual_field = actual_field or (rise.coupling != null and rise.coupling.spent and not rise.coupling.lines.is_empty())
	Knockback.rune_ward_check = ward
	var report := live.last.duplicate()
	if form == "rune":
		t.check(report.is_empty() and first_tick < 0, "no second hit or control claim for a rune")
		t.check(leg_contact, "real shin contact, same spell")
		if block:
			t.check(biased.is_zero_approx() and lifted == 0.0 and max_y < 0.04, "looking-down Ward cancels buoyancy")
		else:
			t.check(not biased.is_zero_approx() and biased.length() <= 1.0001 and absf(biased.x) > 0.001, "vertical rune takes the lateral payload")
			t.check(lifted > 0.0 and lifted <= 0.2561 and max_y > 0.045 and max_y < 0.45, "visible bounded buoyancy on the living target")
	else:
		if form == "raise":
			t.check(actual_field and not cover, "one marked lane, no stand-in cover")
		if t.check(not report.is_empty(), "one paired response on " + form):
			t.eq([report.a, report.b], [s.subject, s.payload], "reaction order")
			t.check(first_tick > 0 and next_tick > first_tick, "two distinct beats")
			var lead: Vector3 = report.first
			var reply: Vector3 = report.reply
			t.check(lead.length() + reply.length() <= float(report.budget) + 0.0001, "one shared motion budget")
			if block:
				t.check(reply.is_zero_approx() and report.outcome == "protected", "Ward between beats prevents reply")
			else:
				t.check(not lead.is_zero_approx() and not reply.is_zero_approx() and report.outcome == "resolved", "physical follow-through")
				if s.subject == "levitation":
					t.check(max_y > 0.01, "living torso moved upwards")
	print("   ", symbols, " ", form, " frames ", first_tick, " / ", next_tick, " rise ", max_y, " motion ", report)
	await Kit.close(self, m)
	return report


func test_actual_bolt_and_secondary_ward() -> void:
	await _exercise("bolt", ["omega", "Z"])
	await _exercise("bolt", ["omega", "Z"], true)


func test_actual_field_both_orders() -> void:
	var one := await _exercise("raise", ["omega", "Z"])
	var two := await _exercise("raise", ["Z", "omega"])
	if not one.is_empty() and not two.is_empty():
		t.check(one.first != two.first and one.reply != two.reply, "reversing order changes both impulses")


func test_actual_rune_redirects_its_single_push() -> void:
	await _exercise("rune", ["omega", "Z"])
	await _exercise("rune", ["omega", "Z"], true)
