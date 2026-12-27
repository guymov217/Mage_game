extends "res://tests/pair_contact_kit.gd"
## Test worlds stage cut, footing and coat contact only. The casts are
## drawn through the actual player pen and paid in the live room.


func seed_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, id + " paid " + form)


func seed_ward(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if seed_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("gripped")
			and not marks.has("ash") and not marks.has("sealed"), "Ward before the heat, the seal and the roots")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func seed_choice(order: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "bot has its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false, "airborne":false,
			"down":false, "drawing":false, "vel":Vector3.ZERO, "open_cut":false}
		var offer := func(form: String) -> bool:
			return m.bot._pairs.reasons(me, foe, [form]).any(func(row): return row.pair == order)
		t.check(offer.call("bolt"), "dry still foe offers a shot")
		foe.ward = true
		t.check(not offer.call("bolt"), "Ward removes the shot")
		foe.ward = false
		if order == "fire+life":
			foe.open_cut = true
			t.check(not offer.call("bolt"), "do not seal the enemy's cuts")
			var p := m.wizard(1).f.torso
			p.bleed = 1.0
			t.check(offer.call("imbue"), "save the warm coat for a bleeding caster")
			Matter.current.wet_part(p, 1.0)
			t.check(not offer.call("imbue"), "no wet stitches")
		else:
			foe.vel = Vector3.FORWARD * 5.5
			t.check(not offer.call("bolt"), "a runner can leave the patch")
	await Kit.close(self, m)


func tap_coat(m: DuelMatch, at: VoxelPart) -> void:
	var h := HitEvent.new()
	h.caster_id = 1
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3.LEFT * 9.0
	h.mass_kg = 1.0
	HitQueue.current.push(h, m.wizard(0).f, at, 9.0, at.global_position + Vector3.RIGHT * 0.10, 77, Vector3.LEFT)
