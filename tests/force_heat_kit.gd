extends "res://tests/boil_kit.gd"
## Paid hand and room checks from the mixed-price kit. Both of these
## orders quote normal mana. Hand positions, hits and soak are real.


func casting_reason(order: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "real bot reading its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.3, "vel":Vector3.ZERO, "slot":0, "airborne":false,
			"down":false, "drawing":false, "ward":false}
		var choose := func() -> String:
			for reason: Dictionary in m.bot._pairs.reasons(me, foe, ["bolt", "wall", "beam", "nova"]):
				if reason.pair == order:
					return reason.form
			return ""
		t.eq(choose.call(), "bolt", "long sight")
		foe.pos = me.pos + Vector3.LEFT * 4.71
		t.eq(choose.call(), "beam", "steady target")
		foe.vel = Vector3.RIGHT * 4.2
		t.eq(choose.call(), "wall", "a running lane")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		t.eq(choose.call(), "nova", "the closing rush comes first")
		foe.ward = true
		t.eq(choose.call(), "", "no wasted strike on Ward")
		foe.ward = false
		foe.airborne = true
		t.eq(choose.call(), "", "no grounded counter without dry footing")
	await Kit.close(self, m)


func coat_contact(id: String, expected: String) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	var other := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "imbue", other.torso.global_position, 0.16)
	if boil_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var records: Dictionary = c.struck
		var art := []
		c.paint(art)
		t.check(c.coat > 0.0 and art.size() > 33, "both palms carry the paid contact")
		boil_blow(m)
		await Kit.steps(self, 7)
		t.check(marks.has("shed") and records.is_empty(), "shot from the far lane is outside palm reach")
		other.teleport(foot_of(me) + Vector3.RIGHT * 1.43, true)
		await Kit.steps(self, 9)
		boil_blow(m)
		t.check(await until(34, func(): return marks.has(expected)) and records.has(other.get_instance_id()), "the close attacker takes the palm contact")
		t.check(not records.has(me.get_instance_id()) and not ClothLayer.on_fire(me), "no reflected injury on the wearer")
	await Kit.close(self, m)


func stop_dart(id: String, counter: String, reason: String) -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if boil_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "real projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var before := p.vel.normalized()
		if id == "pressed_brand":
			t.check(is_equal_approx(p.mass_kg, float(Grammar.element("arcane").mass)), "ordinary Arcane material")
		pairs_of(m).touch(counter, "bolt", p.pos)
		t.check(marks.has(reason), "a true mid-flight counter")
		if counter == "space":
			t.check(not p.in_flight(), "the force was swallowed whole")
		else:
			t.check(before.dot(p.vel.normalized()) < 0.77, "the water turns the fireball aside")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not marks.has("sealed") and not marks.has("branded"), "no remote injury")
	await Kit.close(self, m)
