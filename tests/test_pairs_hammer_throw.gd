extends "res://tests/pair_robe_kit.gd"
const BATCH := ["hammer_throw"]


func test_hammer_throw_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.hammer_throw), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "metal then telekinesis")
	await forms_on_a_man(BATCH)


func test_hammer_throw_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("hammer_throw")


func test_hammer_throw_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "metal" and c.spec.payload == "telekinesis" and c.spec.form == form, "paid " + form)


func test_hammer_throw_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.hammer_throw)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_hammer_throw_follow_through() -> void:
	var m := await duel()
	await lane(m, 8.1)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hammer_throw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("swing")), "a slug becomes the handle"):
			t.check(marks.has("lodged") and float(marks.get("weight_N", 0.0)) > 1.0, "the host bears real weight")
			t.check(f.state == "down" and not RuneTrap.claim_control(f, 0.1), "one control reservation")
			var pivot: Vector3 = marks.swing
			var prev := (Knockback.com(f) - pivot).slide(UP)
			var angle := 0.0
			var tip := Vector3.ZERO
			var start := Knockback.com(f)
			var peak := 0.0
			for i in ceili(1.4 * HZ):
				if i == 41:
					tip = f.torso.global_position + Vector3.FORWARD * 9.0
					aim_at(m, tip)
				await get_tree().physics_frame
				var radial := (Knockback.com(f) - pivot).slide(UP)
				if prev.length() > 0.03 and radial.length() > 0.03:
					angle += prev.signed_angle_to(radial, UP)
				prev = radial
				peak = maxf(peak, (Knockback.com(f) - start).slide(UP).length())
				if marks.has("launched") or marks.has("cut"):
					break
			print("HAMMER body radians ", angle, ", width ", peak, ", events ", marks.keys())
			t.check(angle > TAU * 0.72 and angle < TAU * 1.26 and peak > 0.39, "actual mass turns once around the off-centre pivot")
			if t.check(marks.has("launched") and marks.has("torn"), "release and a real local tear"):
				await Kit.steps(self, 4)
				var v := Knockback.com_velocity(f)
				t.check(v.z < -0.54, "the redirected wand sends the body across the original line")
				t.check(marks.launched.length() <= Tuning.f("combo.max_push") + 0.001 and c.left_for(f) >= 0.0, "bounded release and combined budget")
				t.eq(marks.turns, 1, "one turn")
			t.check(await until(HZ * 3, func(): return f.alive and f.state == "stand"), "standing again after the throw")
	await Kit.close(self, m)


func test_hammer_throw_arcane_opens_the_hand() -> void:
	var m := await duel()
	await lane(m, 7.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hammer_throw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("swing")), "grip caught"):
			var q: Dictionary = c.slugs[0]
			pairs_of(m).touch("arcane", "blunt", q.link.at())
			t.check(q.spin.is_empty() and q.link.holds() and c.slugs.has(q), "arcane breaks only the grip")
			t.check(marks.has("severed") and f.down_timer < 0.35, "release the ragdoll early")
			await Kit.steps(self, HZ)
			t.check(not marks.has("launched") and not marks.has("torn"), "the throw cannot come back")
	await Kit.close(self, m)


func test_hammer_throw_lightning_unseats_before_grip() -> void:
	var m := await duel()
	await lane(m, 7.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hammer_throw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lodged")), "a visible telegraph before the grip"):
			var q: Dictionary = c.slugs[0]
			pairs_of(m).touch("lightning", "burn", q.link.at())
			t.check(c.slugs.is_empty() and marks.has("unseated") and marks.has("fallen_iron"), "real weight knocked off")
			await Kit.steps(self, HZ)
			t.check(not marks.has("swing") and not marks.has("launched"), "no lingering throw")
	await Kit.close(self, m)


func test_hammer_throw_lightning_turns_flight() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hammer_throw, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "swept physical slug"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("lightning", "burn", p.pos)
		t.check(p.vel.angle_to(v) > 0.78 and p.get_meta(&"lightning_bent", false), "one shock spoils the lock")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not marks.has("lodged"), "the original target escapes")
	await Kit.close(self, m)


func test_hammer_throw_held_beam_cannot_spin_twice() -> void:
	var m := await duel()
	await lane(m, 8.1)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hammer_throw, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		var spent: Dictionary = c._given
		for i in HZ * 2:
			aim_at(m, f.torso.global_position)
			await get_tree().physics_frame
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.eq(marks.get("turns", 0), 1, "holding the beam can only turn him once")
		var j := float(spent.get(f.get_instance_id(), 0.0))
		t.check(j > budget * 0.17 and j <= budget + 0.001, "several contacts, one combined limit")
	await Kit.close(self, m)


func test_hammer_throw_imbue_catches_a_close_blow() -> void:
	var m := await lab_match(BOOK.hammer_throw)
	await lane(m, 1.45)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.hammer_throw, "imbue", f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3(-6.0, 0.0, 0.0)
		h.mass_kg = 0.9
		HitQueue.current.push(h, me, me.torso, h.momentum(), me.torso.global_position + Vector3.RIGHT * 0.12, 6688, Vector3.LEFT)
		t.check(await until(HZ, func(): return marks.has("parried") and marks.has("swing")), "gauntlet catches a nearby real attacker")
	await Kit.close(self, m)


func test_hammer_throw_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "metal+telekinesis")
		t.check(offered.call(), "catch a planted target")
		foe.vel = Vector3.FORWARD * 4.4
		t.check(not offered.call(), "avoid a moving throw")
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
