extends "res://tests/pair_robe_kit.gd"
## Bone fixtures only stock the room. Every cast is drawn and paid.


func bone_at(yard: Courtyard, at: Vector3) -> SolidPieces.Piece:
	var p := yard.solid.spawn({"mat":"bone_chunk", "school":"necromancy", "cls":"bone", "form":"bolt",
		"size_m":0.19, "mass_kg":0.45, "pos":at + UP * 0.11, "vel":Vector3.ZERO, "clash":false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func bone_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, "paid " + id + " " + form)


func bone_raised(m: DuelMatch, id: String) -> Node:
	var foot := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.72
	var piece := bone_at(m.court, foot)
	var c := await cast_pair(m, BOOK[id], "raise", foot)
	if not bone_paid(c, id, "raise") or not t.check(is_instance_valid(c.walker), "rises from cold bone"):
		return null
	t.check(piece.state == SolidPieces.GONE and c.spent_bone, "real bone spent once")
	t.check(c.walker.get_meta(&"raised_by", -1) == m.wizard(0).f.get_instance_id(), "registered to its summoner")
	t.check(c.walker.torso.alive_count > 0 and Fire.is_burning(c.walker), "real burnable rib core")
	return c


func ward_bones(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	bone_at(m.court, foot_of(m.wizard(0).f) + Vector3.RIGHT)
	var c := await rival_casts(m, BOOK[id])
	if bone_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("raised") and not marks.has("hem"), "Ward intercepts before a raise or a pin")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func bone_decision(order: String, running: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false, "airborne":false,
			"down":false, "drawing":not running, "vel":Vector3.RIGHT * 5.1 if running else Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == order)
		t.check(offered.call(), "the rival offers " + order)
		foe.ward = true
		t.check(not offered.call(), "the shield changes the plan")
		foe.ward = false
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "wait for the opening")
	await Kit.close(self, m)
