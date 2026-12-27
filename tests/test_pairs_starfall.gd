extends "res://tests/pair_robe_kit.gd"
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Brow := preload("res://scripts/duel/pairs/stone_brow.gd")
const BATCH := ["starfall"]


func test_starfall_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.starfall), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth then psychic")
	await forms_on_a_man(BATCH)


func test_starfall_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("starfall")


func test_starfall_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "earth" and c.spec.payload == "psychic" and c.spec.form == form, "paid " + form)


func test_starfall_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.starfall)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _step(w: Wizard) -> Vector3:
	var drive := w.drive_input()
	return Quaternion(Vector3.UP, w.f.yaw) * Vector3(float(drive.mx), 0.0, float(drive.mz))


func test_starfall_body_never_dazes() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.starfall, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("body_hit")), "a chest shot is an ordinary rock")
		t.check(not marks.has("stars") and marks.has("paid_off") and Mind.current(f) == null, "no confusion from the wrong part")
	await Kit.close(self, m)


func test_starfall_back_of_head_and_light() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var w := m.wizard(1)
	var f := w.f
	aim_at(m, f.torso.global_position + Vector3.RIGHT * 8.0, 1)
	await Kit.steps(self, 21)
	var hat := Brow.hat(f)
	var c := await cast_pair(m, BOOK.starfall, "bolt", f.head.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("stars")), "the blow works with his back turned"):
			t.eq(marks.head, f.head, "an actual head contact")
			if is_instance_valid(hat):
				t.check(marks.has("cushion") and hat.flown and is_instance_valid(hat.body_), "hat absorbs and tumbles")
			t.check(not RuneTrap.claim_control(f, 0.1), "shares the control window")
			var ci: CasterInput = m.inputs[1]
			ci.move_axis = Vector2(0.82, 0.0)
			await Kit.steps(self, 4)
			var requested := w.move_world
			var aim := w.face_yaw
			t.check(requested.length() > 0.1 and _step(w).dot(requested) < -0.03, "actual drive opposite to the control")
			t.check(w.move_world == requested and w.face_yaw == aim, "inputs and aim themselves stay untouched")
			pairs_of(m).touch("light", "blunt", f.head.global_position)
			t.check(Mind.current(f) == null and _step(w).dot(requested) > 0.03, "light restores the same input immediately")
			t.check(not Mind.invert(c, f, 0.12), "one cast cannot reapply")
			ci.move_axis = Vector2.ZERO
	await Kit.close(self, m)


func test_starfall_next_hit_cures() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.starfall, "bolt", f.head.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("stars")), "first contact"):
			await Kit.steps(self, 4)
			t.check(Mind.owns(c, f), "the initiating wound does not undo itself")
			var h := HitEvent.new()
			h.caster_id = m.wizard(0).f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.RIGHT * 5.0
			h.mass_kg = 1.0
			HitQueue.current.push(h, f, f.torso, h.momentum(), f.torso.global_position - Vector3.RIGHT * 0.15, 3283, Vector3.RIGHT)
			await Kit.steps(self, 4)
			t.check(Mind.current(f) == null and not RuneTrap.claim_control(f, 0.15), "a new blow restores control without resetting immunity")
	await Kit.close(self, m)


func test_starfall_air_moves_stone_before_contact() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.starfall, "bolt", f.head.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "a solid projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var dir := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("air", "blunt", p.pos)
		t.check(dir.angle_to(p.vel) > 0.67, "air turns its path")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not marks.has("stars"), "a deflected shot cannot confuse at a distance")
	await Kit.close(self, m)


func test_starfall_rune_warns_before_impact() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var site := foot_of(f)
	f.teleport(site + Vector3.FORWARD * 4.4, true)
	var c := await cast_pair(m, BOOK.starfall, "rune", site)
	if _paid(c, "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		f.teleport(site, true)
		if t.check(await until(HZ, func(): return marks.has("above")), "stone visible overhead"):
			t.check(not marks.has("paid_off") and marks.above.y > f.head.global_position.y, "still time to dodge")
			f.teleport(site + Vector3.FORWARD * 3.1, true)
			await Kit.steps(self, HZ)
			t.check(not marks.has("paid_off") and marks.has("miss"), "committed stone lands at the marked position")
	await Kit.close(self, m)


func test_starfall_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "earth+psychic")
		t.check(offered.call(), "hit the head when he draws")
		var plan: Array = m.bot._pairs.reasons(me, foe, ["bolt"]).filter(func(r): return r.pair == "earth+psychic")
		if not plan.is_empty():
			foe.head = m.wizard(0).f.head.global_position
			var target := BotAim.target(me, foe, 0.0, 19.0, 0.0, false, plan[0].get("high", false), "bolt", 4.0)
			t.eq(target, foe.head, "uses the actual visible head estimate")
		foe.drawing = false
		t.check(not offered.call(), "wait for his gaze to settle")
		foe.ward = true
		foe.drawing = true
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
